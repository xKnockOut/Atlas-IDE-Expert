unit Atlas.IDE.Build.RuleGaps.Hosting.Dialog.Tests;

// Dialog „Atlas-Regellücken“ (#3933): entsteht mit Fenster für sich und alle Steuerelemente (TAtlasDialogSmoke), liest
// die Lücken über den Dienst, zeigt Leertext und Fehler, sperrt Knöpfe beim Warten, entfernt Einträge, springt zur
// Stelle und verträgt eine Antwort nach dem Schließen.

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  System.Types,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.Dialog,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapDialogTests = class
  private
    FDialog: TAtlasRuleGapDialog;
    FServerRuns: Boolean;
    FState: TAtlasRuleGapState;
    /// <summary>Zuletzt geschickter Befehl, seine Argumente und sein Antwortweg.</summary>
    FCommand: string;
    FArguments: string;
    FAnswer: TProc<string>;
    FJumpFile: string;
    FJumpLine: Integer;
    FCopied: string;
    FSaved: TSize;
    /// <summary>Antwort auf die Frage vor dem Leeren.</summary>
    FConfirm: Boolean;
    /// <summary>Während der Frage endet ein Bau.</summary>
    FReloadOnConfirm: Boolean;
    /// <summary>Zahl der Anfragen an den Server.</summary>
    FRequests: Integer;
    FCaseText: string;
    function Services: TAtlasRuleGapServices;
    /// <summary>Beantwortet die letzte Anfrage.</summary>
    procedure Answer(const AText: string);
    /// <summary>Liest die Lücken und beantwortet die Anfrage mit AText.</summary>
    procedure Load(const AText: string);
    procedure AssertNote(AId: TAtlasRuleGapTextId);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure BuildsWithWindowAndShowsGroups;
    [Test]
    procedure FirstGroupAndSiteAreSelected;
    [Test]
    procedure ButtonsWaitForTheAnswer;
    [Test]
    procedure EmptyStoreShowsEmptyText;
    [Test]
    procedure MissingServerShowsReason;
    [Test]
    procedure UnreadableAnswerKeepsTheList;
    [Test]
    procedure NoteTellsWhenTheBuildWasNotCompared;
    [Test]
    procedure JumpsToTheSelectedSite;
    [Test]
    procedure RemovesSiteOrWholeCode;
    /// <summary>Entf in den Codes braucht keine gewählte Stelle.</summary>
    [Test]
    procedure RemovesWholeCodeWithoutSite;
    [Test]
    procedure SelectionSurvivesReload;
    [Test]
    procedure ClearAsksFirst;
    /// <summary>Ist die Liste nicht zu lesen (Zeitgrenze, defekter Speicher), lässt sich der Speicher trotzdem
    /// leeren.</summary>
    [Test]
    procedure ClearWorksAfterFailedList;
    /// <summary>Nur eine Anfrage an den Speicher zugleich, sonst zeigt der Dialog einen überholten Stand: Endet
    /// währenddessen ein Bau, liest er danach neu.</summary>
    [Test]
    procedure ReloadWaitsForTheOpenRequest;
    /// <summary>Endet ein Bau, während die Frage offen ist, geht das bestätigte Leeren nicht verloren.</summary>
    [Test]
    procedure ConfirmedClearWaitsForTheOpenRequest;
    /// <summary>Der Server konnte den Speicher nicht schreiben: Der Dialog nennt den Grund, die Liste bleibt.</summary>
    [Test]
    procedure ServerErrorIsShown;
    [Test]
    procedure CopiesTheDraft;
    [Test]
    procedure CaseIsPassedOn;
    [Test]
    procedure ReloadDuringCaseKeepsWaiting;
    [Test]
    procedure MissingCaseShowsReason;
    [Test]
    procedure SizeIsRestoredAndSaved;
    [Test]
    procedure LateAnswerAfterFreeIsIgnored;
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.Build.RuleGaps.Providers.View,
  Atlas.Tests.DialogSmoke;

const
  cList =
    '{"count":3,"builds":2,"groups":[' +
    '{"code":"W1036","count":2,"last":"2026-12-20T10:15:00Z","delphi":"37.0","example":"Variable ''X''",' +
    '"draft":"Entwurf W1036","sites":[' +
    '{"file":"C:\\P\\A.pas","line":12,"message":"Variable ''X''","snippet":"  X := Y;"},' +
    '{"file":"C:\\P\\B.pas","line":7,"message":"Variable ''Z''","snippet":"  Z := Y;"}]},' +
    '{"code":"E2003","count":1,"example":"Undeklarierter Bezeichner","draft":"Entwurf E2003","sites":[' +
    '{"file":"C:\\P\\C.pas","line":3,"message":"Undeklarierter Bezeichner"}]}]}';
  /// <summary>Nach dem Entfernen der ersten Stelle.</summary>
  cShorter =
    '{"count":2,"builds":2,"groups":[' +
    '{"code":"E2003","count":1,"sites":[{"file":"C:\\P\\C.pas","line":3,"message":"M"}]},' +
    '{"code":"W1036","count":1,"sites":[{"file":"C:\\P\\B.pas","line":7,"message":"Variable ''Z''"}]}]}';
  cEmpty = '{"groups":[]}';

{ TAtlasRuleGapDialogTests }

procedure TAtlasRuleGapDialogTests.Setup;
begin
  FServerRuns := True;
  FState := TAtlasRuleGapState.Done;
  FConfirm := True;
  FReloadOnConfirm := False;
  FRequests := 0;
  FJumpLine := 0;
  FSaved := TSize.Create(0, 0);
  FDialog := TAtlasRuleGapDialog.CreateDialog(nil, Services);
  TAtlasDialogSmoke.Realize(FDialog);
end;

procedure TAtlasRuleGapDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FAnswer := nil;
  FCommand := '';
  FArguments := '';
  FJumpFile := '';
  FCopied := '';
  FCaseText := '';
end;

function TAtlasRuleGapDialogTests.Services: TAtlasRuleGapServices;
begin
  Result := Default(TAtlasRuleGapServices);
  Result.Logic := TAtlasRuleGapView.Create;
  Result.Run :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Inc(FRequests);
      FCommand := ACommand;
      FArguments := AArgumentsJson;
      FAnswer := ADone;
      Result := FServerRuns;
    end;
  Result.State :=
    function: TAtlasRuleGapState
    begin
      Result := FState;
    end;
  Result.Jump :=
    procedure(AFileName: string; ALine: Integer)
    begin
      FJumpFile := AFileName;
      FJumpLine := ALine;
    end;
  Result.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  Result.Size :=
    function: TSize
    begin
      Result := TSize.Create(560, 430);
    end;
  Result.SaveSize :=
    procedure(ASize: TSize)
    begin
      FSaved := ASize;
    end;
  Result.Confirm :=
    function(AQuestion: string): Boolean
    begin
      if FReloadOnConfirm then
      begin
        FDialog.Reload;
      end;
      Result := FConfirm;
    end;
end;

procedure TAtlasRuleGapDialogTests.Answer(const AText: string);
var
  mAnswer: TProc<string>;
begin
  mAnswer := FAnswer;
  mAnswer(AText);
end;

procedure TAtlasRuleGapDialogTests.Load(const AText: string);
begin
  FDialog.Reload;
  Answer(AText);
end;

procedure TAtlasRuleGapDialogTests.AssertNote(AId: TAtlasRuleGapTextId);
begin
  Assert.Contains(FDialog.View.Note.Caption, TAtlasRuleGapStrings.Text(AId));
end;

procedure TAtlasRuleGapDialogTests.BuildsWithWindowAndShowsGroups;
begin
  Load(cList);
  Assert.AreEqual('atlas.server.ruleGaps', FCommand);
  Assert.AreEqual(2, Integer(FDialog.Lists.View.Groups.Items.Count));
  Assert.AreEqual('W1036', FDialog.Lists.View.Groups.Items[0].Caption);
  Assert.AreEqual('2', FDialog.Lists.View.Groups.Items[0].SubItems[0]);
  // Der Server meldet UTC, gezeigt wird die Ortszeit.
  Assert.AreEqual(FormatDateTime('yyyy-mm-dd hh:nn', ISO8601ToDate('2026-12-20T10:15:00Z', False)),
    FDialog.Lists.View.Groups.Items[0].SubItems[1]);
  Assert.IsFalse(FDialog.View.Empty.Visible, 'kein Leertext bei Lücken');
  Assert.Contains(FDialog.View.Note.Caption, TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Summary, [3, 2, 2]));
end;

procedure TAtlasRuleGapDialogTests.FirstGroupAndSiteAreSelected;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  Load(cList);
  Assert.IsTrue(FDialog.Lists.SelectedGroup(mGroup));
  Assert.AreEqual('W1036', mGroup.Code);
  Assert.AreEqual(2, Integer(FDialog.Lists.View.Sites.Items.Count));
  Assert.IsTrue(FDialog.Lists.SelectedSite(mSite));
  Assert.AreEqual(12, mSite.Line);
  FDialog.Lists.SelectGroup(1);
  Assert.AreEqual(1, Integer(FDialog.Lists.View.Sites.Items.Count), 'die Stellen folgen der Gruppe');
end;

procedure TAtlasRuleGapDialogTests.ButtonsWaitForTheAnswer;
begin
  Load(cList);
  Assert.IsTrue(FDialog.View.CaseButton.Enabled and FDialog.View.CopyButton.Enabled and
    FDialog.View.ClearButton.Enabled);
  FDialog.Reload;
  Assert.IsTrue(FDialog.Busy);
  Assert.IsFalse(FDialog.View.CaseButton.Enabled or FDialog.View.CopyButton.Enabled or
    FDialog.View.ClearButton.Enabled, 'gesperrt, solange der Server liest');
  Assert.IsTrue(FDialog.View.CloseButton.Enabled, 'Schließen geht immer');
end;

procedure TAtlasRuleGapDialogTests.EmptyStoreShowsEmptyText;
begin
  Load(cEmpty);
  Assert.IsTrue(FDialog.View.Empty.Visible);
  Assert.AreEqual(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.Empty), string(FDialog.View.Empty.Caption));
  Assert.IsFalse(FDialog.View.CaseButton.Enabled or FDialog.View.CopyButton.Enabled or
    FDialog.View.ClearButton.Enabled, 'nur Schließen');
end;

procedure TAtlasRuleGapDialogTests.MissingServerShowsReason;
begin
  FServerRuns := False;
  FDialog.Reload;
  Assert.IsFalse(FDialog.Busy);
  Assert.IsTrue(FDialog.View.Empty.Visible);
  Assert.AreEqual(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.NoServer), string(FDialog.View.Empty.Caption));
end;

procedure TAtlasRuleGapDialogTests.UnreadableAnswerKeepsTheList;
begin
  Load(cList);
  Load('');
  Assert.AreEqual(2, Integer(FDialog.Lists.View.Groups.Items.Count));
  AssertNote(TAtlasRuleGapTextId.NoAnswer);
end;

procedure TAtlasRuleGapDialogTests.NoteTellsWhenTheBuildWasNotCompared;
begin
  FState := TAtlasRuleGapState.Unchecked;
  Load(cList);
  AssertNote(TAtlasRuleGapTextId.NotCompared);
  FState := TAtlasRuleGapState.Failed;
  Load(cList);
  AssertNote(TAtlasRuleGapTextId.CompareFailed);
  FState := TAtlasRuleGapState.Running;
  Load(cEmpty);
  AssertNote(TAtlasRuleGapTextId.Comparing);
end;

procedure TAtlasRuleGapDialogTests.JumpsToTheSelectedSite;
begin
  FDialog.JumpSelected;
  Assert.AreEqual('', FJumpFile, 'ohne Stelle kein Sprung');
  Load(cList);
  FDialog.Lists.SelectSite(1);
  FDialog.JumpSelected;
  Assert.AreEqual('C:\P\B.pas', FJumpFile);
  Assert.AreEqual(7, FJumpLine);
end;

procedure TAtlasRuleGapDialogTests.RemovesSiteOrWholeCode;
begin
  Load(cList);
  FDialog.RemoveSelected(False);
  Assert.IsTrue(FArguments.Contains('"action":"remove"') and FArguments.Contains('"line":12'), FArguments);
  Answer(cShorter);
  Assert.AreEqual(2, Integer(FDialog.Lists.View.Groups.Items.Count));
  FDialog.RemoveSelected(True);
  Assert.IsTrue(FArguments.Contains('"code":"W1036"'), FArguments);
  Assert.IsFalse(FArguments.Contains('"file"'), 'der ganze Code: ' + FArguments);
  Answer(cEmpty);
  Assert.IsTrue(FDialog.View.Empty.Visible);
end;

procedure TAtlasRuleGapDialogTests.RemovesWholeCodeWithoutSite;
begin
  Load(cList);
  FDialog.Lists.View.Sites.Selected := nil;
  FArguments := '';
  FDialog.RemoveSelected(False);
  Assert.AreEqual('', FArguments, 'keine Stelle gewählt');
  FDialog.RemoveSelected(True);
  Assert.AreEqual('[{"action":"remove","code":"W1036"}]', FArguments);
end;

procedure TAtlasRuleGapDialogTests.SelectionSurvivesReload;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
begin
  Load(cList);
  FDialog.Lists.SelectSite(1);
  Load(cShorter);
  Assert.IsTrue(FDialog.Lists.SelectedGroup(mGroup));
  Assert.AreEqual('W1036', mGroup.Code, 'jetzt in der zweiten Zeile');
  Assert.IsTrue(FDialog.Lists.SelectedSite(mSite));
  Assert.AreEqual('C:\P\B.pas', mSite.FileName);
end;

procedure TAtlasRuleGapDialogTests.ClearAsksFirst;
begin
  Load(cList);
  FArguments := '';
  FConfirm := False;
  FDialog.View.ClearButton.Click;
  Assert.AreEqual('', FArguments, 'Nein löscht nichts');
  FConfirm := True;
  FDialog.View.ClearButton.Click;
  Assert.AreEqual('[{"action":"clear"}]', FArguments);
end;

procedure TAtlasRuleGapDialogTests.ClearWorksAfterFailedList;
begin
  Load('');
  Assert.IsTrue(FDialog.View.ClearButton.Enabled, 'nach einer gescheiterten Liste');
  FConfirm := True;
  FDialog.View.ClearButton.Click;
  Assert.AreEqual('[{"action":"clear"}]', FArguments);
  Answer(cEmpty);
  Assert.IsFalse(FDialog.View.ClearButton.Enabled, 'leer: nichts zu löschen');
end;

procedure TAtlasRuleGapDialogTests.ReloadWaitsForTheOpenRequest;
begin
  Load(cList);
  FDialog.RemoveSelected(False);
  Assert.AreEqual(2, FRequests);
  FDialog.Reload;
  FDialog.Reload;
  Assert.AreEqual(2, FRequests, 'erst die Antwort auf das Entfernen');
  Answer(cShorter);
  Assert.AreEqual(3, FRequests, 'danach einmal neu lesen');
  Assert.IsTrue(FArguments.Contains('"action":"list"'), FArguments);
  Assert.IsTrue(FDialog.Busy);
  Answer(cEmpty);
  Assert.AreEqual(3, FRequests);
  Assert.IsFalse(FDialog.Busy);
  Assert.IsTrue(FDialog.View.Empty.Visible, 'der jüngste Stand');
end;

procedure TAtlasRuleGapDialogTests.ConfirmedClearWaitsForTheOpenRequest;
begin
  Load(cList);
  FReloadOnConfirm := True;
  FDialog.View.ClearButton.Click;
  Assert.IsTrue(FArguments.Contains('"action":"list"'), FArguments);
  Answer(cList);
  Assert.AreEqual('[{"action":"clear"}]', FArguments);
  Answer(cEmpty);
  Assert.IsFalse(FDialog.Busy);
  Assert.IsTrue(FDialog.View.Empty.Visible);
end;

procedure TAtlasRuleGapDialogTests.ServerErrorIsShown;
begin
  Load(cList);
  FDialog.RemoveSelected(False);
  Answer('{"error":"regelluecken.json nicht geschrieben"}');
  Assert.AreEqual('regelluecken.json nicht geschrieben', string(FDialog.View.Note.Caption));
  Assert.AreEqual(2, Integer(FDialog.Lists.View.Groups.Items.Count));
  Assert.IsTrue(FDialog.View.CaseButton.Enabled, 'die Knöpfe gelten wieder');
end;

procedure TAtlasRuleGapDialogTests.CopiesTheDraft;
begin
  Load(cList);
  FDialog.View.CopyButton.Click;
  Assert.AreEqual('Entwurf W1036', FCopied);
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Copied, ['W1036']),
    string(FDialog.View.Note.Caption));
end;

procedure TAtlasRuleGapDialogTests.CaseIsPassedOn;
begin
  FDialog.OnCase :=
    procedure(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase)
    begin
      FCaseText := AGroup.Code + ': ' + ACase.Text;
    end;
  Load(cList);
  FDialog.View.CaseButton.Click;
  Assert.AreEqual('atlas.server.minimalCase', FCommand);
  Assert.IsTrue(FArguments.Contains('"line":11'), 'der Minimalfall zählt ab 0: ' + FArguments);
  Assert.IsTrue(FDialog.Busy);
  Answer('{"text":"unit U;","firesStill":true,"lines":9,"originalLines":120}');
  Assert.IsFalse(FDialog.Busy);
  Assert.AreEqual('W1036: unit U;', FCaseText);
end;

procedure TAtlasRuleGapDialogTests.ReloadDuringCaseKeepsWaiting;
var
  mCaseAnswer: TProc<string>;
begin
  Load(cList);
  FDialog.View.CaseButton.Click;
  mCaseAnswer := FAnswer;
  // Ein Bau endet, während der Fall entsteht: Der Dialog lädt neu und wartet weiter auf den Fall.
  Load(cList);
  Assert.IsTrue(FDialog.Busy);
  Assert.IsFalse(FDialog.View.CaseButton.Enabled);
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseBuilding, ['W1036']),
    string(FDialog.View.Note.Caption));
  mCaseAnswer('');
  Assert.IsFalse(FDialog.Busy);
  Assert.IsTrue(FDialog.View.CaseButton.Enabled);
end;

procedure TAtlasRuleGapDialogTests.MissingCaseShowsReason;
begin
  FDialog.OnCase :=
    procedure(const AGroup: TAtlasRuleGapGroup; const ACase: TAtlasRuleGapCase)
    begin
      FCaseText := ACase.Text;
    end;
  Load(cList);
  FDialog.View.CaseButton.Click;
  Answer('{"text":"unit U;","lines":120,"originalLines":120}');
  AssertNote(TAtlasRuleGapTextId.CaseNone);
  FDialog.View.CaseButton.Click;
  Answer('');
  AssertNote(TAtlasRuleGapTextId.CaseFailed);
  Assert.AreEqual('', FCaseText, 'kein Fall zu zeigen');
end;

procedure TAtlasRuleGapDialogTests.SizeIsRestoredAndSaved;
begin
  FDialog.Close;
  Assert.AreEqual(560, Integer(FSaved.cx));
  Assert.AreEqual(430, Integer(FSaved.cy));
end;

procedure TAtlasRuleGapDialogTests.LateAnswerAfterFreeIsIgnored;
begin
  FDialog.Reload;
  FreeAndNil(FDialog);
  Answer(cList);
  Assert.IsNull(FDialog);
end;

end.
