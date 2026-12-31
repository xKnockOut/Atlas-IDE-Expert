/// <summary>Tests des Ablaufs der verknüpften Tests einer Checkliste, mit einem gefälschten Modul Tests.</summary>
/// <remarks>Die Fälschung TFakeCatalog erfüllt den Vertrag IAtlasTestCatalog; Speicher, Fenster und Abhaken sind
/// Listen der Testklasse.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  /// <summary>Tests von TAtlasChecklistTestFlow.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasChecklistTestFlowTests = class
  private
    FFlow: TAtlasChecklistTestFlow;
    FOptions: TAtlasChecklistTestOptions;
    FCatalog: IAtlasTestCatalog;
    FPicked: TArray<string>;
    FAtCursor: string;
    /// <summary>Test, der im letzten Lauf dabei war.</summary>
    FRan: string;
    FHasIssue: Boolean;
    FDescription: string;
    FLinks: TArray<TAtlasChecklistTestLink>;
    FSaves: Integer;
    FShown: TAtlasChecklistTestsShown;
    FShows: Integer;
    FChecked: TArray<string>;
    /// <summary>Die Checkliste schreibt gerade selbst und lehnt das Abhaken ab.</summary>
    FBusy: Boolean;
    /// <summary>So oft kam das Abhaken an, auch abgelehnt.</summary>
    FChecks: Integer;
    FNotice: string;
    FCalls: string;
    FLanguage: TAtlasLanguage;
    /// <summary>Merkt die abgehakten Punkte AItems.</summary>
    procedure Remember(const AItems: TArray<TAtlasChecklistItem>);
    /// <summary>Verbindungen auf die Felder dieser Klasse.</summary>
    function Hooks: TAtlasChecklistTestHooks;
    /// <summary>Speicher, Fenster und Abhaken in AHooks.</summary>
    procedure AddOutputs(var AHooks: TAtlasChecklistTestHooks);
    /// <summary>Verknüpft den Punkt AItem mit ATest.</summary>
    procedure Link(const AItem, ATest: string);
    /// <summary>Wunsch AWish aus dem Fenster zum ersten Punkt AItem und zum Test ATest.</summary>
    procedure Send(AWish: TAtlasChecklistTestWish; const AItem, ATest: string);
  public
    /// <summary>Ein Issue mit drei Punkten, Modul Tests vorhanden, Einstellung an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Ablauf und Listen frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Modul Tests und mit ausgeschalteter Einstellung sind die Marken nicht verfügbar.</summary>
    [Test]
    procedure WithoutModuleOrSettingNothingIsAvailable;
    /// <summary>Die Zustände kommen aus dem Vertrag des Moduls Tests.</summary>
    [Test]
    procedure RefreshShowsStatesOfTheModule;
    /// <summary>Ein geänderter Wortlaut wird nachgeführt, ein unveränderter nicht neu gespeichert.</summary>
    [Test]
    procedure RenamedItemKeepsItsTests;
    /// <summary>Beim Laden hakt auch autoCheck nichts ab.</summary>
    [Test]
    procedure LoadingNeverChecks;
    /// <summary>Am Ende eines Laufs hakt autoCheck die belegten Punkte ab.</summary>
    [Test]
    procedure FinishedRunChecksOnlyWithAutoCheck;
    /// <summary>Ein Lauf ohne die Tests des Punkts hakt ihn nicht ab: Wer das Häkchen selbst entfernt hat, behält
    /// recht.</summary>
    [Test]
    procedure RunWithoutTheTestsOfTheItemChecksNothing;
    /// <summary>Beim ersten Zeigen merkt sich die Verknüpfung, woran ihr Punkt zu erkennen ist.</summary>
    [Test]
    procedure ShowingStoresWhatIdentifiesTheItem;
    /// <summary>Schreibt die Checkliste am Ende des Laufs gerade selbst, folgt das Abhaken nach dem Schreiben, genau
    /// einmal (A12-10).</summary>
    [Test]
    procedure RefusedCheckFollowsTheWrite;
    /// <summary>Ein frisch gezeigtes Issue, der nächste Lauf und das nächste Schreiben beenden das Warten: Ein späteres
    /// Schreiben hakt nichts ab, was dazu nicht gehört.</summary>
    [Test]
    procedure RefusedCheckIsForgotten;
    /// <summary>Nachgeholt wird nur, was abgelehnt wurde: Nimmt der Benutzer mit dem laufenden Schreiben ein Häkchen
    /// weg, bleibt es weg.</summary>
    [Test]
    procedure RetryKeepsWhatTheUserUnchecked;
    /// <summary>Scheitert das Schreiben am gezeigten Issue, verfällt das Abhaken.</summary>
    [Test]
    procedure FailedWriteForgetsTheRefusedCheck;
    /// <summary>„Abhaken“ in der Zeile hakt alle belegten Punkte ab.</summary>
    [Test]
    procedure CheckCoveredChecksPassedItems;
    /// <summary>Die Wahl im Fenster „Tests wählen“ ersetzt die Tests des Punkts; Abbruch ändert nichts.</summary>
    [Test]
    procedure PickStoresTheChoice;
    /// <summary>„Test am Cursor“ verknüpft; ohne Testmethode kommt ein Hinweis.</summary>
    [Test]
    procedure AtCursorLinksOrExplains;
    /// <summary>Lösen entfernt den Test und zeigt den neuen Stand.</summary>
    [Test]
    procedure UnlinkRemovesAndShows;
    /// <summary>Sprung und Lauf gehen an das Modul Tests; scheitern sie, steht der Grund im Fenster.</summary>
    [Test]
    procedure GoToAndRunReportProblems;
    /// <summary>Die Hinweise beim Beenden nennen Punkte erst, wenn das Issue Tests hat.</summary>
    [Test]
    procedure EndNotesNeedALink;
    /// <summary>Viele Punkte: die ersten drei beim Namen, der Rest als Zahl.</summary>
    [Test]
    procedure EndNotesNameTheFirstThree;
    /// <summary>Nach Stop kommt nichts mehr an.</summary>
    [Test]
    procedure StopSilencesEverything;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  cChecklist = '- [ ] Zeitgrenze einstellbar' + #10 + '- [x] Test wird benannt' + #10 + '- [ ] Ergebnis bleibt';
  cPassed = 'Lauf.Tests.TLauf.Zeitgrenze';
  cFailed = 'Lauf.Tests.TLauf.Benannt';

type
  /// <summary>Gefälschtes Modul Tests: „Zeitgrenze“ ist grün, „Benannt“ rot, alles andere nicht gelaufen.</summary>
  TFakeCatalog = class(TInterfacedObject, IAtlasTestCatalog)
  private
    FTests: TAtlasChecklistTestFlowTests;
  public
    /// <summary>Fälschung, die Aufrufe in ATests notiert.</summary>
    constructor Create(ATests: TAtlasChecklistTestFlowTests);
    /// <inheritdoc/>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <inheritdoc/>
    function RanLast(const ANames: TArray<string>): TArray<Boolean>;
    /// <inheritdoc/>
    function BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
    /// <inheritdoc/>
    function MethodsOf(const ANames: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function AllMethods: TArray<string>;
    /// <inheritdoc/>
    function TryAllMethods(out ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AtCursor(out AFullName: string): Boolean;
    /// <inheritdoc/>
    function Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function GoToTest(const AFullName: string): Boolean;
    /// <inheritdoc/>
    function RunTest(const AFullName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function RunTests(const AFileName: string; const ANames: TArray<string>; out AReason: string): Boolean;
  end;

{ TFakeCatalog }

constructor TFakeCatalog.Create(ATests: TAtlasChecklistTestFlowTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakeCatalog.BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
begin
  // Verknüpfungen fragen nicht nach dem Alter der Ergebnisse.
  Result := nil;
end;

function TFakeCatalog.MethodsOf(const ANames: TArray<string>): TArray<string>;
begin
  Result := ANames;
end;

function TFakeCatalog.AllMethods: TArray<string>;
begin
  Result := nil;
end;

function TFakeCatalog.TryAllMethods(out ANames: TArray<string>): Boolean;
begin
  ANames := AllMethods;
  Result := True;
end;

function TFakeCatalog.StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := TAtlasNamedTestState.NotRun;
    if ANames[mIndex] = cPassed then
    begin
      Result[mIndex] := TAtlasNamedTestState.Passed;
    end
    else if ANames[mIndex] = cFailed then
    begin
      Result[mIndex] := TAtlasNamedTestState.Failed;
    end;
  end;
end;

function TFakeCatalog.RanLast(const ANames: TArray<string>): TArray<Boolean>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result[mIndex] := ANames[mIndex] = FTests.FRan;
  end;
end;

function TFakeCatalog.AtCursor(out AFullName: string): Boolean;
begin
  AFullName := FTests.FAtCursor;
  Result := AFullName <> '';
end;

function TFakeCatalog.Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
begin
  FTests.FCalls := FTests.FCalls + 'pick ' + ACaption + ' (' + string.Join(',', ANames) + ');';
  Result := Length(FTests.FPicked) > 0;
  if Result then
  begin
    ANames := FTests.FPicked;
  end;
end;

function TFakeCatalog.GoToTest(const AFullName: string): Boolean;
begin
  FTests.FCalls := FTests.FCalls + 'goto ' + AFullName + ';';
  Result := AFullName = cPassed;
end;

function TFakeCatalog.RunTest(const AFullName: string; out AReason: string): Boolean;
begin
  FTests.FCalls := FTests.FCalls + 'run ' + AFullName + ';';
  Result := AFullName = cPassed;
  AReason := '';
  if AFullName = cFailed then
  begin
    AReason := 'Läuft schon.';
  end;
end;

function TFakeCatalog.RunTests(const AFileName: string; const ANames: TArray<string>;
  out AReason: string): Boolean;
begin
  // Verknüpfungen führen nur einzelne Tests aus.
  AReason := '';
  Result := False;
end;

{ TAtlasChecklistTestFlowTests }

procedure TAtlasChecklistTestFlowTests.Remember(const AItems: TArray<TAtlasChecklistItem>);
var
  mItem: TAtlasChecklistItem;
begin
  for mItem in AItems do
  begin
    FChecked := FChecked + [mItem.Text];
  end;
end;

function TAtlasChecklistTestFlowTests.Hooks: TAtlasChecklistTestHooks;
begin
  Result := Default(TAtlasChecklistTestHooks);
  Result.Options :=
    function: TAtlasChecklistTestOptions
    begin
      Result := FOptions;
    end;
  Result.Catalog :=
    function: IAtlasTestCatalog
    begin
      Result := FCatalog;
    end;
  Result.Issue :=
    function(out AIssue: TAtlasChecklistTestIssue): Boolean
    begin
      AIssue := Default(TAtlasChecklistTestIssue);
      AIssue.Key := '#812';
      AIssue.Description := FDescription;
      Result := FHasIssue;
    end;
  AddOutputs(Result);
end;

procedure TAtlasChecklistTestFlowTests.AddOutputs(var AHooks: TAtlasChecklistTestHooks);
begin
  AHooks.Links :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): TArray<TAtlasChecklistTestLink>
    begin
      Result := FLinks;
    end;
  AHooks.Save :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string; ALinks: TArray<TAtlasChecklistTestLink>)
    begin
      FLinks := ALinks;
      Inc(FSaves);
    end;
  AHooks.Show :=
    procedure(AShown: TAtlasChecklistTestsShown)
    begin
      FShown := AShown;
      Inc(FShows);
    end;
  AHooks.Check :=
    function(AItems: TArray<TAtlasChecklistItem>): Boolean
    begin
      Inc(FChecks);
      Result := not FBusy;
      if Result then
      begin
        Remember(AItems);
      end;
    end;
  AHooks.Notice :=
    procedure(AText: string)
    begin
      FNotice := AText;
    end;
end;

procedure TAtlasChecklistTestFlowTests.Link(const AItem, ATest: string);
begin
  FLinks := TAtlasChecklistTestLinks.Link(FLinks, TAtlasChecklistItemRef.Create(AItem, 0), ATest);
end;

procedure TAtlasChecklistTestFlowTests.Send(AWish: TAtlasChecklistTestWish; const AItem, ATest: string);
begin
  FFlow.Handle(TAtlasChecklistTestRequest.Create(AWish, TAtlasChecklistItemRef.Create(AItem, 0), ATest));
end;

procedure TAtlasChecklistTestFlowTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FOptions.Enabled := True;
  FOptions.AutoCheck := False;
  FCatalog := TFakeCatalog.Create(Self);
  FRan := cPassed;
  FHasIssue := True;
  FDescription := cChecklist;
  FSaves := 0;
  FShows := 0;
  FBusy := False;
  FChecks := 0;
  FFlow := TAtlasChecklistTestFlow.Create(Hooks);
end;

procedure TAtlasChecklistTestFlowTests.TearDown;
begin
  FreeAndNil(FFlow);
  FCatalog := nil;
  FPicked := nil;
  FLinks := nil;
  FChecked := nil;
  FShown := Default(TAtlasChecklistTestsShown);
  FAtCursor := '';
  FRan := '';
  FDescription := '';
  FNotice := '';
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasChecklistTestFlowTests.WithoutModuleOrSettingNothingIsAvailable;
begin
  Link('Zeitgrenze einstellbar', cPassed);
  FFlow.Refresh;
  Assert.IsTrue(FShown.Available);
  FCatalog := nil;
  FFlow.Refresh;
  Assert.IsFalse(FShown.Available);
  Assert.AreEqual(0, Integer(Length(FShown.Report.Items)));
  FCatalog := TFakeCatalog.Create(Self);
  FOptions.Enabled := False;
  FFlow.Refresh;
  Assert.IsFalse(FShown.Available);
  FHasIssue := False;
  FFlow.Refresh;
  Assert.AreEqual(3, FShows, 'ohne Issue wird nichts gezeigt');
end;

procedure TAtlasChecklistTestFlowTests.RefreshShowsStatesOfTheModule;
begin
  Link('Zeitgrenze einstellbar', cPassed);
  Link('Test wird benannt', cFailed);
  Link('Ergebnis bleibt', 'Lauf.Tests.TLauf.Bleibt');
  FFlow.Refresh;
  Assert.IsTrue(FShown.Report.Items[0].Action = TAtlasChecklistTestAction.OfferCheck);
  Assert.IsTrue(FShown.Report.Items[1].Action = TAtlasChecklistTestAction.MarkFailed);
  Assert.IsTrue(FShown.Report.Items[2].Tests[0].State = TAtlasLinkedTestState.NotRun);
end;

procedure TAtlasChecklistTestFlowTests.RenamedItemKeepsItsTests;
begin
  Link('Zeitgrenze ist einstellbar', cPassed);
  Link('Ganz anderer Punkt', cPassed);
  FFlow.Refresh;
  Assert.AreEqual('Zeitgrenze einstellbar', FLinks[0].ItemText);
  Assert.AreEqual(1, FSaves);
  Assert.AreEqual('Ganz anderer Punkt', FShown.Report.Orphans[0].ItemText);
  FFlow.Refresh;
  Assert.AreEqual(1, FSaves, 'unverändert: nicht noch einmal speichern');
end;

procedure TAtlasChecklistTestFlowTests.LoadingNeverChecks;
begin
  FOptions.AutoCheck := True;
  Link('Zeitgrenze einstellbar', cPassed);
  FFlow.Refresh;
  Assert.AreEqual(0, Integer(Length(FChecked)));
  Assert.AreEqual(1, FShown.Report.CountOf(TAtlasChecklistTestAction.OfferCheck));
end;

procedure TAtlasChecklistTestFlowTests.FinishedRunChecksOnlyWithAutoCheck;
begin
  Link('Zeitgrenze einstellbar', cPassed);
  FFlow.TestsFinished;
  Assert.AreEqual(0, Integer(Length(FChecked)), 'ohne autoCheck nur anbieten');
  Assert.AreEqual(1, FShows);
  FOptions.AutoCheck := True;
  FFlow.TestsFinished;
  Assert.AreEqual('Zeitgrenze einstellbar', string.Join('|', FChecked));
end;

procedure TAtlasChecklistTestFlowTests.RunWithoutTheTestsOfTheItemChecksNothing;
begin
  FOptions.AutoCheck := True;
  FRan := cFailed;
  Link('Zeitgrenze einstellbar', cPassed);
  FFlow.TestsFinished;
  Assert.AreEqual(0, Integer(Length(FChecked)));
  Assert.AreEqual(1, FShown.Report.CountOf(TAtlasChecklistTestAction.OfferCheck), 'anbieten bleibt');
end;

procedure TAtlasChecklistTestFlowTests.ShowingStoresWhatIdentifiesTheItem;
begin
  FDescription := '- [ ] README.md ergänzt' + #10 + '- [ ] README_DE.md ergänzt';
  Link('README.md ergänzt', cPassed);
  FFlow.Refresh;
  FFlow.Refresh;
  Assert.AreEqual(1, FSaves, 'einmal speichern genügt');
  FDescription := '- [ ] README_DE.md ergänzt';
  FFlow.Refresh;
  Assert.AreEqual(0, Integer(Length(FShown.Report.Items[0].Tests)), 'der Nachbar erbt nichts');
  Assert.AreEqual(1, Integer(Length(FShown.Report.Orphans)));
end;

procedure TAtlasChecklistTestFlowTests.RefusedCheckFollowsTheWrite;
begin
  FOptions.AutoCheck := True;
  Link('Zeitgrenze einstellbar', cPassed);
  FBusy := True;
  FFlow.TestsFinished;
  Assert.AreEqual(1, FChecks);
  Assert.AreEqual(0, Integer(Length(FChecked)), 'abgelehnt');
  FBusy := False;
  FFlow.WriteEnded(True);
  Assert.AreEqual('Zeitgrenze einstellbar', string.Join('|', FChecked), 'nachgeholt');
  Assert.AreEqual(2, FShows, 'die Marken gehören zur neuen Beschreibung');
  FFlow.WriteEnded(True);
  Assert.AreEqual(2, FChecks, 'nur einmal');
  Assert.AreEqual(3, FShows);
end;

procedure TAtlasChecklistTestFlowTests.RefusedCheckIsForgotten;
begin
  FOptions.AutoCheck := True;
  Link('Zeitgrenze einstellbar', cPassed);
  FBusy := True;
  FFlow.TestsFinished;
  FBusy := False;
  FFlow.Shown;
  FFlow.WriteEnded(True);
  Assert.AreEqual(1, FChecks, 'frisch gezeigt');
  FBusy := True;
  FFlow.TestsFinished;
  FBusy := False;
  FRan := cFailed;
  FFlow.TestsFinished;
  FRan := cPassed;
  FFlow.WriteEnded(True);
  Assert.AreEqual(2, FChecks, 'der letzte Lauf hatte nichts abzuhaken');
  FBusy := True;
  FFlow.TestsFinished;
  FBusy := False;
  FOptions.AutoCheck := False;
  FFlow.WriteEnded(True);
  FOptions.AutoCheck := True;
  FFlow.WriteEnded(True);
  Assert.AreEqual(3, FChecks, 'beim nächsten Schreiben war autoCheck aus');
end;

procedure TAtlasChecklistTestFlowTests.RetryKeepsWhatTheUserUnchecked;
begin
  FOptions.AutoCheck := True;
  FDescription := '- [x] Zeitgrenze einstellbar' + #10 + '- [ ] Ergebnis bleibt';
  Link('Zeitgrenze einstellbar', cPassed);
  Link('Ergebnis bleibt', cPassed);
  FBusy := True;
  FFlow.TestsFinished;
  FBusy := False;
  FDescription := '- [ ] Zeitgrenze einstellbar' + #10 + '- [ ] Ergebnis bleibt';
  FFlow.WriteEnded(True);
  Assert.AreEqual('Ergebnis bleibt', string.Join('|', FChecked), 'nur der abgelehnte Punkt');
  FChecked := nil;
  FDescription := '- [x] Zeitgrenze einstellbar';
  FBusy := True;
  FFlow.TestsFinished;
  FBusy := False;
  FDescription := '- [ ] Zeitgrenze einstellbar';
  FFlow.WriteEnded(True);
  Assert.AreEqual('', string.Join('|', FChecked), 'nichts wurde abgelehnt');
end;

procedure TAtlasChecklistTestFlowTests.FailedWriteForgetsTheRefusedCheck;
begin
  FOptions.AutoCheck := True;
  Link('Zeitgrenze einstellbar', cPassed);
  FBusy := True;
  FFlow.TestsFinished;
  FBusy := False;
  FFlow.WriteEnded(False);
  Assert.AreEqual(1, FChecks, 'nach dem Fehler nichts nachholen');
  Assert.AreEqual(1, FShows, 'die Beschreibung ist dieselbe');
  FFlow.WriteEnded(True);
  Assert.AreEqual(1, FChecks, 'auch nicht beim nächsten Schreiben');
end;

procedure TAtlasChecklistTestFlowTests.CheckCoveredChecksPassedItems;
begin
  Link('Zeitgrenze einstellbar', cPassed);
  Link('Ergebnis bleibt', cPassed);
  Send(TAtlasChecklistTestWish.CheckCovered, '', '');
  Assert.AreEqual('Zeitgrenze einstellbar|Ergebnis bleibt', string.Join('|', FChecked));
end;

procedure TAtlasChecklistTestFlowTests.PickStoresTheChoice;
begin
  Link('Ergebnis bleibt', cFailed);
  Send(TAtlasChecklistTestWish.Pick, 'Ergebnis bleibt', '');
  Assert.AreEqual('pick Ergebnis bleibt (' + cFailed + ');', FCalls);
  Assert.AreEqual(0, FSaves, 'Abbruch');
  FPicked := TArray<string>.Create(cPassed);
  Send(TAtlasChecklistTestWish.Pick, 'Ergebnis bleibt', '');
  Assert.AreEqual(cPassed, string.Join('|', FLinks[0].Tests));
  Assert.AreEqual(1, FShown.Report.CountOf(TAtlasChecklistTestAction.OfferCheck), 'der neue Stand ist zu sehen');
end;

procedure TAtlasChecklistTestFlowTests.AtCursorLinksOrExplains;
begin
  Send(TAtlasChecklistTestWish.AtCursor, 'Ergebnis bleibt', '');
  Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.ChecklistTestNoneAtCursor), FNotice);
  Assert.AreEqual(0, FSaves);
  FAtCursor := cFailed;
  Send(TAtlasChecklistTestWish.AtCursor, 'Ergebnis bleibt', '');
  Assert.AreEqual(cFailed, FShown.Report.Items[2].Tests[0].Name);
end;

procedure TAtlasChecklistTestFlowTests.UnlinkRemovesAndShows;
begin
  Link('Ergebnis bleibt', cFailed);
  Link('Weg aus der Beschreibung', cPassed);
  Send(TAtlasChecklistTestWish.Unlink, 'Ergebnis bleibt', cFailed);
  Assert.AreEqual(0, Integer(Length(FShown.Report.Items[2].Tests)));
  Send(TAtlasChecklistTestWish.Unlink, 'Weg aus der Beschreibung', '');
  Assert.AreEqual(0, Integer(Length(FShown.Report.Orphans)));
  Assert.AreEqual(0, Integer(Length(FLinks)));
end;

procedure TAtlasChecklistTestFlowTests.GoToAndRunReportProblems;
begin
  Send(TAtlasChecklistTestWish.GoToTest, '', cPassed);
  Send(TAtlasChecklistTestWish.RunTest, '', cPassed);
  Assert.AreEqual('goto ' + cPassed + ';run ' + cPassed + ';', FCalls);
  Assert.AreEqual('', FNotice);
  Send(TAtlasChecklistTestWish.GoToTest, '', 'A.T.Weg');
  Assert.AreEqual(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.ChecklistTestGone, ['A.T.Weg']), FNotice);
  Send(TAtlasChecklistTestWish.RunTest, '', cFailed);
  Assert.AreEqual('Läuft schon.', FNotice);
  Send(TAtlasChecklistTestWish.RunTest, '', 'A.T.Weg');
  Assert.AreEqual(TAtlasIssueMessages.Text(TAtlasIssueMessageId.ChecklistTestNotStarted), FNotice);
end;

procedure TAtlasChecklistTestFlowTests.EndNotesNeedALink;
var
  mIssue: TAtlasChecklistTestIssue;
begin
  mIssue := Default(TAtlasChecklistTestIssue);
  mIssue.Key := '#812';
  mIssue.Description := cChecklist;
  Assert.AreEqual('', string.Join('|', FFlow.EndNotes(mIssue)));
  Link('Ganz anderer Punkt', cPassed);
  Assert.AreEqual('', string.Join('|', FFlow.EndNotes(mIssue)), 'nur eine verwaiste Verknüpfung');
  Link('Test wird benannt', cFailed);
  Assert.AreEqual('Punkte mit rotem Test: „Test wird benannt“|' +
    'Punkte ohne Test: „Zeitgrenze einstellbar“, „Ergebnis bleibt“', string.Join('|', FFlow.EndNotes(mIssue)));
  FCatalog := nil;
  Assert.AreEqual('', string.Join('|', FFlow.EndNotes(mIssue)), 'ohne Modul Tests kein Hinweis');
end;

procedure TAtlasChecklistTestFlowTests.EndNotesNameTheFirstThree;
var
  mIssue: TAtlasChecklistTestIssue;
begin
  mIssue := Default(TAtlasChecklistTestIssue);
  mIssue.Key := '#812';
  mIssue.Description := '- [ ] a' + #10 + '- [ ] b' + #10 + '- [ ] c' + #10 + '- [ ] d' + #10 + '- [ ] e' + #10 +
    '- [ ] f';
  Link('f', cPassed);
  Assert.AreEqual('Punkte ohne Test: „a“, „b“, „c“ und 2 weitere', string.Join('|', FFlow.EndNotes(mIssue)));
end;

procedure TAtlasChecklistTestFlowTests.StopSilencesEverything;
begin
  Link('Zeitgrenze einstellbar', cPassed);
  FFlow.Stop;
  FOptions.AutoCheck := True;
  FFlow.Refresh;
  FFlow.TestsFinished;
  Send(TAtlasChecklistTestWish.RunTest, '', cPassed);
  Assert.AreEqual(0, FShows);
  Assert.AreEqual(0, Integer(Length(FChecked)));
  Assert.AreEqual('', FCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChecklistTestFlowTests);

end.
