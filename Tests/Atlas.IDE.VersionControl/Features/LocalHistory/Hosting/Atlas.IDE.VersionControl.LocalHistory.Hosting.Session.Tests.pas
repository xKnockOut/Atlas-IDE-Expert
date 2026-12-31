unit Atlas.IDE.VersionControl.LocalHistory.Hosting.Session.Tests;

// Ablauf hinter dem Fenster „Atlas-Lokaler Verlauf“ (#4005): Fenster, Leser und Befehle hängen zusammen, gelesen wird
// nur, solange das Fenster zu sehen ist, und nach dem Ende erreicht nichts mehr das Fenster.

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Frame,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Session,
  Atlas.Tests.LocalHistoryAccess,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistorySessionTests = class
  private
    FLanguage: TAtlasLanguage;
    FFolder: TLocalHistoryFolder;
    /// <summary>Hält FDouble am Leben.</summary>
    FAccess: IAtlasLocalHistoryAccess;
    FDouble: TLocalHistoryAccessDouble;
    FForm: TForm;
    FFrame: TAtlasLocalHistoryFrame;
    FSession: IAtlasLocalHistorySession;
    /// <summary>Was die Dienste der Reihe nach gefragt wurden.</summary>
    FLog: string;
    /// <summary>Dienste für den Ablauf.</summary>
    function Services: TAtlasLocalHistoryWindowServices;
    /// <summary>Speichert AName zur Minute AMinute mit dem Text AText.</summary>
    procedure Save(const AName, AText: string; AMinute: Integer);
    /// <summary>Neues Fenster mit Frame, verdrahtet und zu sehen.</summary>
    procedure Open;
    /// <summary>Gibt das Fenster frei, wie die IDE es tut.</summary>
    procedure FreeWindow;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OpenWindowFillsItself;
    [Test]
    procedure HiddenWindowWaits;
    [Test]
    procedure ChosenStandShowsItsFiles;
    [Test]
    procedure SearchReachesTheReader;
    [Test]
    procedure CommandsReachTheServices;
    [Test]
    procedure MarkGoesToTheHistory;
    [Test]
    procedure EnsureDataReadsAgain;
    [Test]
    procedure NextWindowShowsTheSameState;
    [Test]
    procedure ClosedSessionLeavesTheWindow;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Vcl.Controls,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Providers.OwnMark,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.View,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Plan;

{ TAtlasLocalHistorySessionTests }

procedure TAtlasLocalHistorySessionTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFolder := TLocalHistoryFolder.Create;
  FDouble := TLocalHistoryAccessDouble.Create(FFolder.History);
  FAccess := FDouble;
  FLog := '';
  Save('A.pas', 'eins', 1);
  Save('B.pas', 'zwei', 2);
  FSession := TAtlasLocalHistorySession.Create(Services,
    function: TAtlasLocalHistoryFrame
    begin
      Result := FFrame;
    end);
end;

procedure TAtlasLocalHistorySessionTests.TearDown;
begin
  FSession.Close;
  FSession := nil;
  FreeWindow;
  FAccess := nil;
  FDouble := nil;
  FLog := '';
  FreeAndNil(FFolder);
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasLocalHistorySessionTests.Services: TAtlasLocalHistoryWindowServices;
begin
  Result := Default(TAtlasLocalHistoryWindowServices);
  Result.Access := FAccess;
  Result.Plan := TAtlasLocalHistoryPlanProvider.Create;
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := Now;
    end;
  Result.Buffers :=
    function(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := nil;
    end;
  Result.CurrentText :=
    function(AFileName: string): string
    begin
      Result := TFile.ReadAllText(AFileName);
    end;
  Result.Compare :=
    procedure(const ATitle, AOld, ANew: string)
    begin
      FLog := FLog + Format('Vergleich %s / %s|', [AOld, ANew]);
    end;
  Result.SetOwnMark :=
    function(ADone: TProc<string, TAtlasLocalHistoryOutcome>): Boolean
    begin
      Result := (TAtlasLocalHistoryOwnMark.Create as IAtlasLocalHistoryOwnMark).Ask(FAccess,
        function: string
        begin
          Result := 'vor dem Umbau';
        end, ADone);
    end;
end;

procedure TAtlasLocalHistorySessionTests.Save(const AName, AText: string; AMinute: Integer);
begin
  FFolder.Write(AName, AText, AMinute);
  FFolder.Minute := AMinute;
  FFolder.Saved(AName);
end;

procedure TAtlasLocalHistorySessionTests.Open;
begin
  FreeWindow;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 600;
  FForm.Height := 600;
  FFrame := TAtlasLocalHistoryFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FSession.Wire(FFrame);
  FForm.Show;
end;

procedure TAtlasLocalHistorySessionTests.FreeWindow;
begin
  // Beim Freigeben fragt der Ablauf noch nach dem Frame.
  FreeAndNil(FForm);
  FFrame := nil;
end;

procedure TAtlasLocalHistorySessionTests.OpenWindowFillsItself;
begin
  Open;
  Assert.IsTrue(string(FFrame.Parts.Empty.Caption).Contains('gelesen'));
  FDouble.Drain;
  Assert.AreEqual(2, Integer(FFrame.Parts.Entries.Items.Count));
  Assert.AreEqual(0, FFrame.Parts.Entries.ItemIndex);
  Assert.AreEqual('B.pas', FFrame.Parts.Files.Items[0].Caption);
end;

procedure TAtlasLocalHistorySessionTests.HiddenWindowWaits;
begin
  Open;
  FDouble.Drain;
  FFrame.Visible := False;
  Save('C.pas', 'drei', 3);
  FDouble.Notify;
  Assert.IsFalse(FDouble.Step, 'verborgen wird nichts gelesen');
  FFrame.Visible := True;
  FDouble.Drain;
  Assert.AreEqual(3, Integer(FFrame.Parts.Entries.Items.Count));
end;

procedure TAtlasLocalHistorySessionTests.ChosenStandShowsItsFiles;
begin
  Open;
  FDouble.Drain;
  FFrame.Parts.Entries.ItemIndex := 1;
  FDouble.Drain;
  Assert.AreEqual('A.pas', FFrame.Parts.Files.Items[0].Caption);
  Assert.AreEqual(1, FFrame.Parts.Entries.ItemIndex);
end;

procedure TAtlasLocalHistorySessionTests.SearchReachesTheReader;
begin
  Open;
  FDouble.Drain;
  FFrame.Parts.Search.Edit.Text := 'A.pas';
  FFrame.Parts.Search.FilterNow;
  FDouble.Drain;
  Assert.AreEqual(1, Integer(FFrame.Parts.Entries.Items.Count));
end;

procedure TAtlasLocalHistorySessionTests.CommandsReachTheServices;
begin
  FFolder.Write('B.pas', 'anders', 5);
  Open;
  FDouble.Drain;
  FFrame.Parts.Compare.Click;
  FDouble.Drain;
  Assert.AreEqual('Vergleich zwei / anders|', FLog);
end;

procedure TAtlasLocalHistorySessionTests.MarkGoesToTheHistory;
begin
  Open;
  FDouble.Drain;
  FFrame.Parts.Mark.Click;
  FDouble.Drain;
  Assert.AreEqual(3, Integer(Length(FFolder.History.Index.Entries)));
  Assert.IsTrue(FFrame.Parts.Entries.Items[0].SubItems[0].Contains('vor dem Umbau'));
end;

procedure TAtlasLocalHistorySessionTests.EnsureDataReadsAgain;
begin
  Open;
  FDouble.Drain;
  Save('C.pas', 'drei', 3);
  FSession.EnsureData;
  FDouble.Drain;
  Assert.AreEqual(3, Integer(FFrame.Parts.Entries.Items.Count));
end;

procedure TAtlasLocalHistorySessionTests.NextWindowShowsTheSameState;
begin
  Open;
  FDouble.Drain;
  FFrame.Parts.Search.Edit.Text := 'A.pas';
  FFrame.Parts.Search.FilterNow;
  FDouble.Drain;
  Open;
  Assert.AreEqual('A.pas', FFrame.Parts.Search.FilterText);
  Assert.AreEqual(1, Integer(FFrame.Parts.Entries.Items.Count));
end;

procedure TAtlasLocalHistorySessionTests.ClosedSessionLeavesTheWindow;
begin
  Open;
  FDouble.Drain;
  FSession.Close;
  Assert.IsFalse(FDouble.Heard);
  FFrame.Parts.Compare.Click;
  FFrame.Parts.Entries.ItemIndex := 1;
  Assert.IsFalse(FDouble.Step);
  FSession.Close;
  FSession.EnsureData;
  Assert.AreEqual(2, Integer(FFrame.Parts.Entries.Items.Count), 'der letzte Stand bleibt stehen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistorySessionTests);

end.
