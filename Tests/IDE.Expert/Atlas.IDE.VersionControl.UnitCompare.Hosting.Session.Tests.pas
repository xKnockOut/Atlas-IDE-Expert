/// <summary>Ablauf des Fensters „Atlas-Vergleich“ (#2055) mit echtem Frame und nachgestellten Ständen und Server.
/// </summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Session.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Frame,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Session;

type
  /// <summary>Stände, die vorgegebene Units liefern und die Anfragen merken.</summary>
  TFakeCompareStands = class(TInterfacedObject, IAtlasUnitCompareStands)
  public
    /// <summary>Ergebnis von Read.</summary>
    Reading: TAtlasCompareReading;
    /// <summary>Letzte Anfrage.</summary>
    Query: TAtlasCompareQuery;
    /// <summary>Gelesene Units mit dem Text aus dem Editor, z. B. „U1.pas=neu|“.</summary>
    ReadUnits: string;
    /// <summary>ReadUnit scheitert mit einer Ausnahme.</summary>
    Broken: Boolean;
    /// <summary>Ergebnis von ReadUnit; bei allem außer Ok ist die Unit unlesbar.</summary>
    Outcome: TAtlasVcsOutcome;
    function Read(const AQuery: TAtlasCompareQuery): TAtlasCompareReading;
    function ReadUnit(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
      const AEditorText: string): TAtlasCompareUnit;
  end;

  /// <summary>TAtlasUnitCompareSession.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareSessionTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FFrame: TAtlasUnitCompareFrame;
    FStands: TFakeCompareStands;
    FStandsRef: IAtlasUnitCompareStands;
    FSession: IAtlasUnitCompareSession;
    /// <summary>Unit im Editor und aktives Projekt.</summary>
    FUnit: string;
    FProject: string;
    /// <summary>Text der Unit im Editor.</summary>
    FText: string;
    /// <summary>Zahl der Anfragen an den Server und Rückruf der offenen.</summary>
    FAskCount: Integer;
    FReply: TProc<string>;
    /// <summary>Der Server läuft.</summary>
    FServer: Boolean;
    /// <summary>Hält die Ergebnisse aus dem Hintergrund zurück, bis FinishWork sie holt.</summary>
    FHold: Boolean;
    FHeld: TProc;
    /// <summary>Meldungen nach außen: „open C:\k\U.pas:3|“.</summary>
    FCalls: string;
    /// <summary>Dienste, die sofort und im selben Thread antworten.</summary>
    function Services: TAtlasUnitCompareServices;
    /// <summary>Beantwortet die offene Anfrage: Methode Go geändert, Bar verschoben.</summary>
    procedure Reply;
    /// <summary>Holt das zurückgehaltene Ergebnis.</summary>
    procedure FinishWork;
    /// <summary>Stände mit ACount Units, die auf den Vergleich warten.</summary>
    procedure SetUnits(ACount: Integer);
    /// <summary>Texte der Knoten, durch „|“ getrennt.</summary>
    function Nodes: string;
  public
    /// <summary>Frame mit Fenster und Ablauf mit nachgestellten Diensten; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Beendet den Ablauf und gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Unit im Editor gegen den letzten Commit, mit dem Text aus dem Editor.</summary>
    [Test]
    procedure ComparesActiveUnit;
    /// <summary>Ohne Unit im Editor steht das da, und nichts wird gelesen.</summary>
    [Test]
    procedure NoUnitIsSaid;
    /// <summary>Lassen sich die Stände nicht lesen, steht der Grund im Fenster.</summary>
    [Test]
    procedure FailedReadingIsNamed;
    /// <summary>Ohne Server gilt der Zeilenvergleich.</summary>
    [Test]
    procedure WithoutServerByLines;
    /// <summary>Fassungen einer Datei, die kein Pascal ist, vergleicht das Fenster ohne den Server nach Zeilen.
    /// </summary>
    [Test]
    procedure OtherFilesByLines;
    /// <summary>Beim Branch werden die Units eine nach der anderen gelesen und verglichen.</summary>
    [Test]
    procedure BranchComparesUnitsInTurn;
    /// <summary>Scheitert das Lesen einer Unit im Hintergrund, steht das da statt „unverändert“.</summary>
    [Test]
    procedure FailedUnitIsNotSame;
    /// <summary>Neue und entfernte Units brauchen keinen Server und zeigen keine Einträge.</summary>
    [Test]
    procedure NewUnitNeedsNoServer;
    /// <summary>„Aktualisieren“ lässt den alten Vergleich stehen, bis der neue da ist.</summary>
    [Test]
    procedure RefreshKeepsOldUntilDone;
    /// <summary>„Aktualisieren“ nimmt die Unit, die jetzt im Editor steht; ohne eine die bisherige.</summary>
    [Test]
    procedure RefreshFollowsEditor;
    /// <summary>Die Antwort eines früheren Vergleichs verfällt.</summary>
    [Test]
    procedure AnswerOfEarlierRunExpires;
    /// <summary>Der Filter im Fenster zeigt Verschobenes; eine unveränderte Einstellung stellt ihn nicht
    /// zurück.</summary>
    [Test]
    procedure FilterShowsMoved;
    /// <summary>Zwei Texte aus dem Verlauf: „Aktualisieren“ vergleicht dieselben, die Auswahl „Stand“ führt zurück.
    /// </summary>
    [Test]
    procedure TextsStayUntilBaseChanges;
    /// <summary>„Zur Stelle“ öffnet die Datei an der Zeile.</summary>
    [Test]
    procedure OpensPlace;
    /// <summary>Nach Close erreicht eine späte Antwort das Fenster nicht mehr.</summary>
    [Test]
    procedure LateAnswerAfterClose;
    /// <summary>„Zur Stelle“ trifft auch, wenn im Editor inzwischen Zeilen davor dazugekommen sind.</summary>
    [Test]
    procedure OpenFollowsEditedText;
    /// <summary>„Aktualisieren“ während des Laufs zeigt wieder Zwischenstände.</summary>
    [Test]
    procedure RefreshDuringRunShowsProgress;
    /// <summary>Nach Cancel wird keine Unit mehr gelesen; EnsureData beginnt den Vergleich neu.</summary>
    [Test]
    procedure CancelStopsReading;
    /// <summary>Ohne fertigen Lauf hat Cancel keine Wirkung.</summary>
    [Test]
    procedure CancelAfterRunKeepsResult;
    /// <summary>Fehlt die Anmeldung, werden die übrigen Units nicht mehr versucht.</summary>
    [Test]
    procedure LoginNeededStopsReading;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Plan;

const
  cAnswer = '{"tree":{"parsed":true,"entries":[' +
    '{"state":"changed","kind":"routine","name":"Go","old":[2,2],"new":[2,2]},' +
    '{"state":"moved","kind":"routine","name":"Bar","old":[1,1],"new":[3,3]}]}}';

{ TFakeCompareStands }

function TFakeCompareStands.Read(const AQuery: TAtlasCompareQuery): TAtlasCompareReading;
begin
  Query := AQuery;
  Result := Reading;
  Result.Units := Copy(Reading.Units);
end;

function TFakeCompareStands.ReadUnit(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
  const AEditorText: string): TAtlasCompareUnit;
begin
  ReadUnits := ReadUnits + ExtractFileName(AUnit.FileName) + '=' + AEditorText + '|';
  if Broken then
  begin
    raise EConvertError.Create('Kodierung');
  end;
  Result := AUnit;
  Result.OldText := 'a'#10'b';
  Result.NewText := 'b'#10'B'#10'a';
  Result.Outcome := Outcome;
  if Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Result.Progress := TAtlasCompareProgress.Unreadable;
  end;
end;

{ TAtlasUnitCompareSessionTests }

function TAtlasUnitCompareSessionTests.Services: TAtlasUnitCompareServices;
begin
  Result.Frame :=
    function: TAtlasUnitCompareFrame
    begin
      Result := FFrame;
    end;
  Result.Plan := TAtlasUnitComparePlan.Create;
  Result.Stands := FStandsRef;
  Result.Ask :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      Inc(FAskCount, Ord(Result));
      FReply := ADone;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := True;
      try
        AWork();
      except
        // Wie TAtlasBackgroundJobs: Eine Ausnahme im Hintergrund hält das Ergebnis nicht auf.
        on EConvertError do
          Result := True;
      end;
      if FHold then
      begin
        FHeld := ADone;
        Exit;
      end;
      ADone();
    end;
  Result.ActiveUnit :=
    function: string
    begin
      Result := FUnit;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  Result.MainBranch :=
    function(AProject: string): string
    begin
      Result := 'trunk von ' + ExtractFileName(AProject);
    end;
  Result.EditorText :=
    function(AFileName: string): string
    begin
      Result := FText;
    end;
  Result.OpenFile :=
    procedure(AFileName: string; ALine: Integer)
    begin
      FCalls := FCalls + Format('open %s:%d|', [AFileName, ALine]);
    end;
end;

procedure TAtlasUnitCompareSessionTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FUnit := 'C:\k\U0.pas';
  FProject := 'C:\k\K.dproj';
  FText := 'im Editor';
  FServer := True;
  FHold := False;
  FAskCount := 0;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 480;
  FForm.Height := 500;
  FFrame := TAtlasUnitCompareFrame.Create(FForm);
  FFrame.Align := alClient;
  FFrame.Parent := FForm;
  FFrame.HandleNeeded;
  FStands := TFakeCompareStands.Create;
  FStandsRef := FStands;
  SetUnits(1);
  FSession := TAtlasUnitCompareSession.Create(Services, True);
  FSession.Wire(FFrame);
end;

procedure TAtlasUnitCompareSessionTests.TearDown;
begin
  FSession.Close;
  FSession := nil;
  FReply := nil;
  FHeld := nil;
  FStandsRef := nil;
  FreeAndNil(FForm);
  FUnit := '';
  FProject := '';
  FText := '';
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasUnitCompareSessionTests.SetUnits(ACount: Integer);
var
  mIndex: Integer;
begin
  FStands.Reading.Outcome := TAtlasVcsOutcome.Ok;
  FStands.Reading.Kind := TAtlasVcsKind.Git;
  FStands.Reading.Units := nil;
  SetLength(FStands.Reading.Units, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    FStands.Reading.Units[mIndex].FileName := Format('C:\k\U%d.pas', [mIndex]);
    FStands.Reading.Units[mIndex].OldText := 'a'#10'b';
    FStands.Reading.Units[mIndex].NewText := 'b'#10'B'#10'a';
  end;
end;

procedure TAtlasUnitCompareSessionTests.Reply;
var
  mReply: TProc<string>;
begin
  mReply := FReply;
  FReply := nil;
  mReply(cAnswer);
end;

procedure TAtlasUnitCompareSessionTests.FinishWork;
var
  mHeld: TProc;
begin
  mHeld := FHeld;
  FHeld := nil;
  mHeld();
end;

function TAtlasUnitCompareSessionTests.Nodes: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to Integer(FFrame.Tree.Items.Count) - 1 do
  begin
    Result := Result + FFrame.Tree.Items[mIndex].Text + '|';
  end;
end;

procedure TAtlasUnitCompareSessionTests.ComparesActiveUnit;
begin
  Assert.AreEqual('Eine Unit im Editor öffnen und „Aktualisieren“ wählen.', FFrame.EmptyNote.Caption);
  FHold := True;
  FSession.EnsureData;
  Assert.AreEqual('Beide Stände werden gelesen …', FFrame.EmptyNote.Caption);
  Assert.AreEqual('C:\k\U0.pas', FStands.Query.FileName);
  Assert.AreEqual('im Editor', FStands.Query.NewText);
  FinishWork;
  Assert.AreEqual('Beide Stände werden verglichen …', FFrame.EmptyNote.Caption);
  Reply;
  Assert.AreEqual('Go · geändert|', Nodes);
  Assert.AreEqual('1 geändert · 1 verschoben · 0 neu · 0 entfernt', FFrame.StatusLabel.Caption);
  FSession.EnsureData;
  Assert.AreEqual(1, FAskCount);
end;

procedure TAtlasUnitCompareSessionTests.NoUnitIsSaid;
begin
  FUnit := '';
  FSession.CompareActive;
  Assert.AreEqual('Im Editor ist keine Unit offen, die Atlas vergleichen kann.', FFrame.EmptyNote.Caption);
  Assert.AreEqual(0, FAskCount);
end;

procedure TAtlasUnitCompareSessionTests.FailedReadingIsNamed;
begin
  FStands.Reading.Outcome := TAtlasVcsOutcome.TimedOut;
  FStands.Reading.Units := nil;
  FSession.CompareActive;
  Assert.Contains(FFrame.EmptyNote.Caption, 'hat nicht rechtzeitig geantwortet');
  SetUnits(1);
  FSession.CompareActive;
  Reply;
  Assert.AreEqual('Go · geändert|', Nodes);
end;

procedure TAtlasUnitCompareSessionTests.WithoutServerByLines;
begin
  FServer := False;
  FSession.CompareActive;
  Assert.StartsWith('Der Atlas-Server läuft nicht.', FFrame.NoteLabel.Caption);
  Assert.IsFalse(FFrame.Tree.Visible);
  Assert.IsTrue(Length(FFrame.Lines.Lines) > 0);
end;

procedure TAtlasUnitCompareSessionTests.OtherFilesByLines;
var
  mQuery: TAtlasCompareQuery;
begin
  FStands.Reading.Units[0].FileName := 'C:\k\U3.dfm';
  mQuery := Default(TAtlasCompareQuery);
  mQuery.Source := TAtlasCompareSource.Texts;
  mQuery.OldFileName := 'C:\k\U3.dfm.~2~';
  mQuery.OldText := 'alt';
  mQuery.NewText := 'neu';
  FSession.Compare(mQuery);
  Assert.AreEqual('C:\k\U3.dfm', FStands.Query.FileName);
  Assert.AreEqual(0, FAskCount, 'keine Anfrage an den Server');
  Assert.StartsWith('Die Datei ist kein Pascal-Quelltext.', FFrame.NoteLabel.Caption);
  Assert.IsTrue(Length(FFrame.Lines.Lines) > 0);
end;

procedure TAtlasUnitCompareSessionTests.BranchComparesUnitsInTurn;
begin
  FSession.CompareActive;
  Reply;
  SetUnits(3);
  FStands.Reading.Units[1].Progress := TAtlasCompareProgress.Unreadable;
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual<TAtlasCompareSource>(TAtlasCompareSource.BranchPoint, FStands.Query.Source);
  Assert.AreEqual('C:\k\K.dproj', FStands.Query.FileName);
  Assert.AreEqual('trunk von K.dproj', FStands.Query.MainBranch);
  Assert.AreEqual('U0.pas=im Editor|', FStands.ReadUnits);
  Assert.AreEqual(3, Integer(FFrame.Tree.Items.Count), 'Namen stehen sofort da');
  Reply;
  Assert.AreEqual('U0.pas=im Editor|U2.pas=im Editor|', FStands.ReadUnits);
  Assert.AreEqual('Go · geändert', FFrame.Tree.Selected.Text);
  Assert.Contains(FFrame.StatusLabel.Caption, '1 Unit wird noch verglichen');
  Reply;
  Assert.AreEqual(5, Integer(FFrame.Tree.Items.Count));
  Assert.DoesNotContain(FFrame.StatusLabel.Caption, 'noch verglichen');
end;

procedure TAtlasUnitCompareSessionTests.FailedUnitIsNotSame;
begin
  FStands.Broken := True;
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual(0, FAskCount);
  Assert.Contains(FFrame.Tree.Items[0].Text, 'nicht lesbar');
end;

procedure TAtlasUnitCompareSessionTests.NewUnitNeedsNoServer;
begin
  FStands.Reading.Units[0].Kind := TAtlasCompareUnitKind.NewUnit;
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual(0, FAskCount);
  Assert.AreEqual(1, Integer(FFrame.Tree.Items.Count));
  Assert.Contains(FFrame.Tree.Items[0].Text, 'neue Unit');
  Assert.IsTrue(Length(FFrame.Lines.Lines) > 0);
end;

procedure TAtlasUnitCompareSessionTests.RefreshKeepsOldUntilDone;
begin
  FSession.CompareActive;
  Reply;
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Assert.AreEqual('Go · geändert|', Nodes);
  Assert.IsFalse(FFrame.EmptyNote.Visible);
  Assert.AreEqual('Beide Stände werden gelesen …', FFrame.StatusLabel.Caption);
  Reply;
  Assert.AreEqual('1 geändert · 1 verschoben · 0 neu · 0 entfernt', FFrame.StatusLabel.Caption);
end;

procedure TAtlasUnitCompareSessionTests.RefreshFollowsEditor;
begin
  FSession.CompareActive;
  Reply;
  FUnit := 'C:\k\U7.pas';
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Assert.AreEqual('C:\k\U7.pas', FStands.Query.FileName);
  Assert.IsTrue(FFrame.EmptyNote.Visible, 'eine andere Unit beginnt von vorn');
  FUnit := '';
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Assert.AreEqual('C:\k\U7.pas', FStands.Query.FileName);
end;

procedure TAtlasUnitCompareSessionTests.AnswerOfEarlierRunExpires;
var
  mEarlier: TProc<string>;
begin
  FSession.CompareActive;
  mEarlier := FReply;
  FUnit := 'C:\k\U7.pas';
  FSession.CompareActive;
  mEarlier(cAnswer);
  Assert.AreEqual('Beide Stände werden verglichen …', FFrame.EmptyNote.Caption);
  Reply;
  Assert.AreEqual('Go · geändert|', Nodes);
end;

procedure TAtlasUnitCompareSessionTests.FilterShowsMoved;
begin
  FSession.CompareActive;
  Reply;
  FFrame.HideMovedBox.Checked := False;
  Assert.AreEqual(2, Integer(FFrame.Tree.Items.Count));
  FSession.SetHideMoved(True);
  Assert.AreEqual(2, Integer(FFrame.Tree.Items.Count));
  FSession.SetHideMoved(False);
  FSession.SetHideMoved(True);
  Assert.AreEqual(1, Integer(FFrame.Tree.Items.Count));
  Assert.IsTrue(FFrame.HideMovedBox.Checked);
end;

procedure TAtlasUnitCompareSessionTests.TextsStayUntilBaseChanges;
var
  mQuery: TAtlasCompareQuery;
begin
  mQuery := Default(TAtlasCompareQuery);
  mQuery.Source := TAtlasCompareSource.Texts;
  mQuery.FileName := 'C:\k\U3.pas';
  mQuery.OldLabel := 'U3.~2~';
  mQuery.OldText := 'alt';
  mQuery.NewText := 'neu';
  FSession.Compare(mQuery);
  Reply;
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Reply;
  Assert.AreEqual<TAtlasCompareSource>(TAtlasCompareSource.Texts, FStands.Query.Source);
  Assert.AreEqual('alt', FStands.Query.OldText);
  Assert.AreEqual(2, FFrame.BaseBox.ItemIndex);
  FFrame.BaseBox.ItemIndex := 0;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual<TAtlasCompareSource>(TAtlasCompareSource.LastCommit, FStands.Query.Source);
  Assert.AreEqual('C:\k\U3.pas', FStands.Query.FileName);
end;

procedure TAtlasUnitCompareSessionTests.OpensPlace;
begin
  FSession.CompareActive;
  Reply;
  FText := FStands.Reading.Units[0].NewText;
  FFrame.OpenButton.OnClick(FFrame.OpenButton);
  Assert.AreEqual('open C:\k\U0.pas:1|', FCalls);
end;

procedure TAtlasUnitCompareSessionTests.LateAnswerAfterClose;
begin
  FSession.CompareActive;
  FSession.Close;
  Reply;
  Assert.AreEqual('Beide Stände werden verglichen …', FFrame.EmptyNote.Caption);
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Assert.AreEqual(1, FAskCount);
end;

procedure TAtlasUnitCompareSessionTests.OpenFollowsEditedText;
begin
  FSession.CompareActive;
  Reply;
  FText := '1'#10'2'#10'3'#10'b'#10'B'#10'a';
  FFrame.OpenButton.OnClick(FFrame.OpenButton);
  Assert.AreEqual('open C:\k\U0.pas:4|', FCalls);
end;

procedure TAtlasUnitCompareSessionTests.RefreshDuringRunShowsProgress;
begin
  SetUnits(3);
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Reply;
  FFrame.RefreshButton.OnClick(FFrame.RefreshButton);
  Reply;
  Assert.Contains(Nodes, 'Go · geändert');
  Assert.Contains(FFrame.StatusLabel.Caption, '2 Units werden noch verglichen');
end;

procedure TAtlasUnitCompareSessionTests.CancelStopsReading;
begin
  SetUnits(3);
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Reply;
  FSession.Cancel;
  FStands.ReadUnits := '';
  Reply;
  Assert.AreEqual('', FStands.ReadUnits);
  FSession.EnsureData;
  Assert.AreEqual('U0.pas=im Editor|', FStands.ReadUnits, 'beginnt neu');
  Assert.AreEqual<TAtlasCompareSource>(TAtlasCompareSource.BranchPoint, FStands.Query.Source);
end;

procedure TAtlasUnitCompareSessionTests.CancelAfterRunKeepsResult;
begin
  FSession.CompareActive;
  Reply;
  FSession.Cancel;
  FSession.EnsureData;
  Assert.AreEqual(1, FAskCount);
  Assert.AreEqual('Go · geändert|', Nodes);
end;

procedure TAtlasUnitCompareSessionTests.LoginNeededStopsReading;
begin
  SetUnits(3);
  FStands.Outcome := TAtlasVcsOutcome.LoginNeeded;
  FFrame.BaseBox.ItemIndex := 1;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
  Assert.AreEqual('U0.pas=im Editor|', FStands.ReadUnits);
  Assert.AreEqual(3, Integer(FFrame.Tree.Items.Count));
  Assert.EndsWith('nicht lesbar: Git braucht eine Anmeldung am Server.', FFrame.Tree.Items[2].Text);
end;

end.
