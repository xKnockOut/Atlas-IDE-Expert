unit Atlas.IDE.Tracker.Issues.ChecklistTestLinks.Tests;

// Akzeptanzkriterien mit Tests verknüpfen (#2644), Teil ohne VCL: Verknüpfen und
// Lösen, Wiedererkennen eines Punkts nach geändertem Wortlaut (sonst verwaist),
// Zustand je Punkt, Entscheidung Abhaken bzw. Marke, Hinweise beim Beenden und
// Speichern der Verknüpfungen als JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasChecklistTestLinksTests = class
  public
    [Test]
    procedure LinkAddsTestOnce;
    [Test]
    procedure LinkIgnoresEmptyNames;
    [Test]
    procedure UnlinkRemovesTestAndEmptyLink;
    [Test]
    procedure MatchesSameWordingIgnoringCaseAndSpaces;
    /// <summary>Groß-/Kleinschreibung zählt auch bei Umlauten nicht, weder im Wortlaut noch im Testnamen.</summary>
    [Test]
    procedure IgnoresCaseOfUmlauts;
    [Test]
    procedure RecognizesChangedWording;
    [Test]
    procedure UnrecognizedWordingIsOrphan;
    [Test]
    procedure AmbiguousWordingIsOrphan;
    [Test]
    procedure RebindTakesNewWording;
    [Test]
    procedure CoverageFromTestStates;
    [Test]
    procedure OffersCheckWhenAllTestsPassed;
    [Test]
    procedure AutoCheckChecksWithoutOffer;
    [Test]
    procedure MarksCheckedItemWithFailedTest;
    [Test]
    procedure EndNoticeNamesItemsWithoutOrFailedTest;
    /// <summary>Eine leere Vorlagenzeile ist kein Punkt ohne Test: Sie lässt sich nicht verknüpfen.</summary>
    [Test]
    procedure EndNoticeSkipsItemsWithoutText;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure JsonToleratesGarbage;
    /// <summary>Jeder verknüpfte Test steht einmal in der Liste für die Abfrage der Zustände.</summary>
    [Test]
    procedure NamesOfListsEveryTestOnce;
    /// <summary>Die Wahl im Fenster „Tests wählen“ ersetzt die Tests des Punkts; leer löst alle.</summary>
    [Test]
    procedure AssignReplacesTheTestsOfAnItem;
    /// <summary>Lösen ohne Test entfernt die ganze Verknüpfung (verwaiste).</summary>
    [Test]
    procedure UnlinkWithoutTestRemovesTheItem;
    /// <summary>Belegt sind nur offene Punkte, deren Tests alle grün sind.</summary>
    [Test]
    procedure CoveredListsOpenItemsWithPassedTests;
    /// <summary>Fällt ein Punkt weg, wandern seine Tests nicht zu einem ähnlichen, der schon daneben stand.</summary>
    [Test]
    procedure RemovedItemLeavesItsNeighbourAlone;
    /// <summary>Wird ein Punkt umformuliert, bleibt er trotz ähnlicher Nachbarn erkannt.</summary>
    [Test]
    procedure RewordedItemIsFoundBesideSimilarOnes;
    /// <summary>Gleicher Wortlaut unter zwei Überschriften: Jeder Punkt hat seine eigenen Tests.</summary>
    [Test]
    procedure SameWordingKeepsItsNumber;
    /// <summary>Kommt ein Punkt gleichen Wortlauts dazu oder fällt einer weg, ist die Verknüpfung nicht mehr
    /// eindeutig.</summary>
    [Test]
    procedure SameWordingWithOtherCountIsOrphan;
    /// <summary>Nummer, Anzahl und ähnliche Nachbarn überstehen das Speichern.</summary>
    [Test]
    procedure JsonKeepsWhatIdentifiesAnItem;
    /// <summary>Ohne Rückfrage abgehakt wird nur ein Punkt, von dessen Tests mindestens einer im letzten Lauf
    /// dabei war.</summary>
    [Test]
    procedure AutoCheckNeedsATestOfTheRun;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.Checklist,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.ChecklistTestLinks;

const
  cTimeout = 'TTestRun.TimeoutFromSettings';
  cHang = 'TTestRun.HangNamesTest';
  cPartial = 'TTestRun.PartialResultKept';

/// <summary>Punkte einer Checkliste aus den Zeilen ALines.</summary>
function ItemsOf(const ALines: array of string): TArray<TAtlasChecklistItem>;
begin
  Result := TAtlasTrackerChecklist.Items(string.Join(#10, ALines));
end;

/// <summary>Verknüpfung des Punkts AItemText mit den Tests ATests.</summary>
function LinkOf(const AItemText: string; const ATests: TArray<string>): TAtlasChecklistTestLink;
begin
  Result := Default(TAtlasChecklistTestLink);
  Result.ItemText := AItemText;
  Result.Tests := ATests;
end;

/// <summary>Zustand ATest = AState; der Test lief im letzten Lauf mit.</summary>
function StateOf(const ATest: string; AState: TAtlasLinkedTestState): TAtlasLinkedTest;
begin
  Result.Name := ATest;
  Result.State := AState;
  Result.Ran := True;
end;

/// <summary>Der erste Punkt mit dem Wortlaut AItemText.</summary>
function RefOf(const AItemText: string): TAtlasChecklistItemRef;
begin
  Result := TAtlasChecklistItemRef.Create(AItemText, 0);
end;

/// <summary>Der zweite Punkt „Tests laufen“.</summary>
function SecondRef: TAtlasChecklistItemRef;
begin
  Result := TAtlasChecklistItemRef.Create('Tests laufen', 1);
end;

/// <summary>Tests je Punkt aus AItems nach dem Wiedererkennen von ALinks, Punkte mit „;“ getrennt, danach die
/// verwaisten Verknüpfungen hinter „|“.</summary>
function BoundText(const AItems: TArray<TAtlasChecklistItem>; const ALinks: TArray<TAtlasChecklistTestLink>): string;
var
  mReport: TAtlasChecklistTestsReport;
  mParts: TArray<string>;
  mIndex: Integer;
begin
  mReport := TAtlasChecklistTestLinks.Evaluate(AItems, ALinks, nil, False);
  mParts := nil;
  SetLength(mParts, Length(mReport.Items));
  for mIndex := 0 to High(mParts) do
  begin
    if Length(mReport.Items[mIndex].Tests) > 0 then
    begin
      mParts[mIndex] := mReport.Items[mIndex].Tests[0].Name;
    end;
  end;
  Result := string.Join(';', mParts) + '|' + Integer(Length(mReport.Orphans)).ToString;
end;

/// <summary>Bericht für die übliche Checkliste: Zeitgrenze (abgehakt), hängender Test, Teilergebnis.</summary>
function SampleReport(AFirstState, ASecondState: TAtlasLinkedTestState;
  AAutoCheck: Boolean): TAtlasChecklistTestsReport;
begin
  Result := TAtlasChecklistTestLinks.Evaluate(
    ItemsOf(TArray<string>.Create('- [x] Zeitgrenze einstellbar', '- [ ] hängender Test wird benannt',
    '- [ ] Teilergebnis bleibt erhalten')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('Zeitgrenze einstellbar', TArray<string>.Create(cTimeout)),
    LinkOf('hängender Test wird benannt', TArray<string>.Create(cHang, cPartial))),
    TArray<TAtlasLinkedTest>.Create(StateOf(cTimeout, AFirstState), StateOf(cHang, ASecondState),
    StateOf(cPartial, TAtlasLinkedTestState.Passed)), AAutoCheck);
end;

{ TAtlasChecklistTestLinksTests }

procedure TAtlasChecklistTestLinksTests.LinkAddsTestOnce;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Link(nil, RefOf('Zeitgrenze einstellbar'), cTimeout);
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, RefOf(' zeitgrenze  EINSTELLBAR '), cHang);
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, RefOf('Zeitgrenze einstellbar'), LowerCase(cTimeout));
  Assert.AreEqual(Integer(1), Integer(Length(mLinks)), 'gleicher Punkt, eine Verknüpfung');
  Assert.AreEqual('Zeitgrenze einstellbar', mLinks[0].ItemText);
  Assert.AreEqual(Integer(2), Integer(Length(mLinks[0].Tests)), 'gleicher Test nur einmal');
  Assert.AreEqual(cTimeout, mLinks[0].Tests[0]);
  Assert.AreEqual(cHang, mLinks[0].Tests[1]);
end;

procedure TAtlasChecklistTestLinksTests.LinkIgnoresEmptyNames;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Link(nil, RefOf('  '), cTimeout);
  Assert.AreEqual(Integer(0), Integer(Length(mLinks)), 'ohne Punkt');
  mLinks := TAtlasChecklistTestLinks.Link(nil, RefOf('Zeitgrenze'), ' ');
  Assert.AreEqual(Integer(0), Integer(Length(mLinks)), 'ohne Test');
end;

procedure TAtlasChecklistTestLinksTests.UnlinkRemovesTestAndEmptyLink;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TArray<TAtlasChecklistTestLink>.Create(LinkOf('eins', TArray<string>.Create(cTimeout, cHang)),
    LinkOf('zwei', TArray<string>.Create(cPartial)));
  mLinks := TAtlasChecklistTestLinks.Unlink(mLinks, RefOf('EINS'), cTimeout);
  Assert.AreEqual(Integer(2), Integer(Length(mLinks)));
  Assert.AreEqual(Integer(1), Integer(Length(mLinks[0].Tests)));
  Assert.AreEqual(cHang, mLinks[0].Tests[0]);
  mLinks := TAtlasChecklistTestLinks.Unlink(mLinks, RefOf('zwei'), cPartial);
  Assert.AreEqual(Integer(1), Integer(Length(mLinks)), 'Punkt ohne Tests fällt weg');
  Assert.AreEqual('eins', mLinks[0].ItemText);
end;

procedure TAtlasChecklistTestLinksTests.MatchesSameWordingIgnoringCaseAndSpaces;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := TAtlasChecklistTestLinks.Evaluate(ItemsOf(TArray<string>.Create('- [ ] Zeitgrenze   einstellbar')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('zeitgrenze einstellbar', TArray<string>.Create(cTimeout))),
    nil, False);
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Items)));
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Items[0].Tests)));
  Assert.AreEqual(cTimeout, mReport.Items[0].Tests[0].Name);
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Orphans)));
end;

procedure TAtlasChecklistTestLinksTests.IgnoresCaseOfUmlauts;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TArray<TAtlasChecklistTestLink>.Create(LinkOf('Übersicht zeigen', TArray<string>.Create('TTest.Öffnen')),
    LinkOf('Öffnen', TArray<string>.Create(cTimeout)));
  Assert.AreEqual('TTest.Öffnen;' + cTimeout + '|0',
    BoundText(ItemsOf(['- [ ] übersicht zeigen', '- [ ] öffnen']), mLinks));
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, RefOf('übersicht zeigen'), 'TTest.öffnen');
  Assert.AreEqual(Integer(2), Integer(Length(mLinks)), 'gleicher Punkt');
  Assert.AreEqual(Integer(1), Integer(Length(mLinks[0].Tests)), 'gleicher Test');
  Assert.IsTrue(TAtlasChecklistTestLinks.Evaluate(ItemsOf(['- [ ] Übersicht zeigen']), mLinks,
    TArray<TAtlasLinkedTest>.Create(StateOf('TTest.öffnen', TAtlasLinkedTestState.Passed)), False).Items[0].Coverage =
    TAtlasChecklistCoverage.Passed, 'Stand trotz anderer Schreibweise');
end;

procedure TAtlasChecklistTestLinksTests.RecognizesChangedWording;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := TAtlasChecklistTestLinks.Evaluate(
    ItemsOf(TArray<string>.Create('- [ ] Zeitgrenze pro Projekt einstellbar', '- [ ] Teilergebnis bleibt erhalten')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('Zeitgrenze einstellbar', TArray<string>.Create(cTimeout))),
    nil, False);
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Items[0].Tests)), 'Punkt wiedererkannt');
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Items[1].Tests)));
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Orphans)));
end;

procedure TAtlasChecklistTestLinksTests.UnrecognizedWordingIsOrphan;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := TAtlasChecklistTestLinks.Evaluate(ItemsOf(TArray<string>.Create('- [ ] Teilergebnis bleibt erhalten')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('Zeitgrenze einstellbar', TArray<string>.Create(cTimeout))),
    nil, False);
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Items[0].Tests)));
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Orphans)), 'verwaist');
  Assert.AreEqual('Zeitgrenze einstellbar', mReport.Orphans[0].ItemText);
end;

procedure TAtlasChecklistTestLinksTests.AmbiguousWordingIsOrphan;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := TAtlasChecklistTestLinks.Evaluate(
    ItemsOf(TArray<string>.Create('- [ ] Zeitgrenze für Lauf einstellbar', '- [ ] Zeitgrenze für Test einstellbar')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('Zeitgrenze einstellbar', TArray<string>.Create(cTimeout))),
    nil, False);
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Items[0].Tests)));
  Assert.AreEqual(Integer(0), Integer(Length(mReport.Items[1].Tests)));
  Assert.AreEqual(Integer(1), Integer(Length(mReport.Orphans)), 'nicht eindeutig');
end;

procedure TAtlasChecklistTestLinksTests.RebindTakesNewWording;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Rebind(
    ItemsOf(TArray<string>.Create('- [ ] Zeitgrenze pro Projekt einstellbar')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('Zeitgrenze einstellbar', TArray<string>.Create(cTimeout)),
    LinkOf('ganz anderes', TArray<string>.Create(cHang))));
  Assert.AreEqual(Integer(2), Integer(Length(mLinks)), 'Verwaiste bleiben gespeichert');
  Assert.AreEqual('Zeitgrenze pro Projekt einstellbar', mLinks[0].ItemText);
  Assert.AreEqual(cTimeout, mLinks[0].Tests[0]);
  Assert.AreEqual('ganz anderes', mLinks[1].ItemText);
end;

procedure TAtlasChecklistTestLinksTests.CoverageFromTestStates;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := SampleReport(TAtlasLinkedTestState.Passed, TAtlasLinkedTestState.Failed, False);
  Assert.IsTrue(mReport.Items[0].Coverage = TAtlasChecklistCoverage.Passed, 'grün');
  Assert.IsTrue(mReport.Items[1].Coverage = TAtlasChecklistCoverage.Failed, 'ein Test rot');
  Assert.IsTrue(mReport.Items[2].Coverage = TAtlasChecklistCoverage.NoTest, 'kein Test');
  Assert.IsTrue(mReport.Items[1].Tests[1].State = TAtlasLinkedTestState.Passed, 'Zustand je Test');
  mReport := SampleReport(TAtlasLinkedTestState.Passed, TAtlasLinkedTestState.NotRun, False);
  Assert.IsTrue(mReport.Items[1].Coverage = TAtlasChecklistCoverage.NotRun, 'nicht gelaufen');
  mReport := TAtlasChecklistTestLinks.Evaluate(ItemsOf(TArray<string>.Create('- [ ] eins')),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('eins', TArray<string>.Create(cTimeout))), nil, False);
  Assert.IsTrue(mReport.Items[0].Tests[0].State = TAtlasLinkedTestState.NotRun, 'unbekannter Test');
end;

procedure TAtlasChecklistTestLinksTests.OffersCheckWhenAllTestsPassed;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := SampleReport(TAtlasLinkedTestState.Passed, TAtlasLinkedTestState.Passed, False);
  Assert.IsTrue(mReport.Items[0].Action = TAtlasChecklistTestAction.None, 'schon abgehakt');
  Assert.IsTrue(mReport.Items[1].Action = TAtlasChecklistTestAction.OfferCheck, 'alle grün');
  Assert.IsTrue(mReport.Items[2].Action = TAtlasChecklistTestAction.None, 'ohne Test nie');
  Assert.AreEqual(Integer(1), mReport.CountOf(TAtlasChecklistTestAction.OfferCheck));
  mReport := SampleReport(TAtlasLinkedTestState.Passed, TAtlasLinkedTestState.NotRun, False);
  Assert.IsTrue(mReport.Items[1].Action = TAtlasChecklistTestAction.None, 'nicht alle gelaufen');
end;

procedure TAtlasChecklistTestLinksTests.AutoCheckChecksWithoutOffer;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := SampleReport(TAtlasLinkedTestState.Passed, TAtlasLinkedTestState.Passed, True);
  Assert.IsTrue(mReport.Items[1].Action = TAtlasChecklistTestAction.Check);
  Assert.AreEqual(Integer(0), mReport.CountOf(TAtlasChecklistTestAction.OfferCheck));
end;

procedure TAtlasChecklistTestLinksTests.MarksCheckedItemWithFailedTest;
var
  mReport: TAtlasChecklistTestsReport;
begin
  mReport := SampleReport(TAtlasLinkedTestState.Failed, TAtlasLinkedTestState.Failed, True);
  Assert.IsTrue(mReport.Items[0].Action = TAtlasChecklistTestAction.MarkFailed, 'abgehakt, Test rot');
  Assert.IsTrue(mReport.Items[0].Item.Checked, 'bleibt abgehakt');
  Assert.IsTrue(mReport.Items[1].Action = TAtlasChecklistTestAction.None, 'offen und rot');
end;

procedure TAtlasChecklistTestLinksTests.EndNoticeNamesItemsWithoutOrFailedTest;
var
  mNotice: TAtlasChecklistEndNotice;
begin
  mNotice := TAtlasChecklistTestLinks.EndNotice(SampleReport(TAtlasLinkedTestState.Passed,
    TAtlasLinkedTestState.Failed, False));
  Assert.IsTrue(mNotice.Any);
  Assert.AreEqual(Integer(1), Integer(Length(mNotice.WithoutTest)));
  Assert.AreEqual('Teilergebnis bleibt erhalten', mNotice.WithoutTest[0]);
  Assert.AreEqual(Integer(1), Integer(Length(mNotice.WithFailedTest)));
  Assert.AreEqual('hängender Test wird benannt', mNotice.WithFailedTest[0]);
  mNotice := TAtlasChecklistTestLinks.EndNotice(Default(TAtlasChecklistTestsReport));
  Assert.IsFalse(mNotice.Any, 'ohne Checkliste kein Hinweis');
end;

procedure TAtlasChecklistTestLinksTests.EndNoticeSkipsItemsWithoutText;
begin
  Assert.AreEqual('', string.Join(',', TAtlasChecklistTestLinks.EndNotice(TAtlasChecklistTestLinks.Evaluate(
    ItemsOf(['- [x] a', '- [ ]', '- [ ]   ']), TArray<TAtlasChecklistTestLink>.Create(LinkOf('a',
    TArray<string>.Create(cTimeout))), nil, False)).WithoutTest));
end;

procedure TAtlasChecklistTestLinksTests.JsonRoundTrip;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
  mEntry: TJSONObject;
begin
  mEntry := TJSONObject.Create;
  try
    TAtlasChecklistTestLinks.WriteJson(mEntry, TArray<TAtlasChecklistTestLink>.Create(
      LinkOf('Zeitgrenze "einstellbar"', TArray<string>.Create(cTimeout, cHang)),
      LinkOf('zwei', TArray<string>.Create(cPartial))));
    mLinks := TAtlasChecklistTestLinks.ReadJson(mEntry);
  finally
    mEntry.Free;
  end;
  Assert.AreEqual(Integer(2), Integer(Length(mLinks)));
  Assert.AreEqual('Zeitgrenze "einstellbar"', mLinks[0].ItemText);
  Assert.AreEqual(Integer(2), Integer(Length(mLinks[0].Tests)));
  Assert.AreEqual(cHang, mLinks[0].Tests[1]);
  Assert.AreEqual(cPartial, mLinks[1].Tests[0]);
end;

procedure TAtlasChecklistTestLinksTests.JsonToleratesGarbage;
var
  mEntry: TJSONObject;
begin
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasChecklistTestLinks.ReadJson(nil))));
  mEntry := TJsonRead.ParseObject('{"links":7}');
  try
    Assert.AreEqual(Integer(0), Integer(Length(TAtlasChecklistTestLinks.ReadJson(mEntry))));
  finally
    mEntry.Free;
  end;
  mEntry := TJsonRead.ParseObject(
    '{"links":[{"item":"eins","tests":["a"]},{"item":"","tests":["b"]},{"item":"zwei","tests":[]},7]}');
  try
    Assert.AreEqual(Integer(1), Integer(Length(TAtlasChecklistTestLinks.ReadJson(mEntry))),
      'leere Punkte und Punkte ohne Tests entfallen');
  finally
    mEntry.Free;
  end;
end;

procedure TAtlasChecklistTestLinksTests.NamesOfListsEveryTestOnce;
begin
  Assert.AreEqual('A.T.X|A.T.Y', string.Join('|', TAtlasChecklistTestLinks.NamesOf(
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('eins', TArray<string>.Create('A.T.X', 'A.T.Y')),
    LinkOf('zwei', TArray<string>.Create('a.t.x'))))));
end;

procedure TAtlasChecklistTestLinksTests.AssignReplacesTheTestsOfAnItem;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Assign(nil, RefOf('eins'), TArray<string>.Create('A.T.X', 'A.T.Y'));
  mLinks := TAtlasChecklistTestLinks.Assign(mLinks, RefOf('Eins'), TArray<string>.Create('A.T.Z'));
  Assert.AreEqual(Integer(1), Integer(Length(mLinks)));
  Assert.AreEqual('A.T.Z', string.Join('|', mLinks[0].Tests));
  mLinks := TAtlasChecklistTestLinks.Assign(mLinks, RefOf('eins'), nil);
  Assert.AreEqual(Integer(0), Integer(Length(mLinks)));
end;

procedure TAtlasChecklistTestLinksTests.UnlinkWithoutTestRemovesTheItem;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Unlink(TArray<TAtlasChecklistTestLink>.Create(
    LinkOf('eins', TArray<string>.Create('A.T.X', 'A.T.Y')), LinkOf('zwei', TArray<string>.Create('A.T.X'))),
    RefOf('eins'), '');
  Assert.AreEqual(Integer(1), Integer(Length(mLinks)));
  Assert.AreEqual('zwei', mLinks[0].ItemText);
end;

procedure TAtlasChecklistTestLinksTests.CoveredListsOpenItemsWithPassedTests;
var
  mCovered: TArray<TAtlasChecklistItem>;
  mStates: TArray<TAtlasLinkedTest>;
begin
  SetLength(mStates, 2);
  mStates[0].Name := 'A.T.X';
  mStates[0].State := TAtlasLinkedTestState.Passed;
  mStates[1].Name := 'A.T.Y';
  mStates[1].State := TAtlasLinkedTestState.Failed;
  mCovered := TAtlasChecklistTestLinks.Covered(TAtlasChecklistTestLinks.Evaluate(
    TAtlasTrackerChecklist.Items('- [ ] eins'#10'- [x] zwei'#10'- [ ] drei'#10'- [ ] vier'),
    TArray<TAtlasChecklistTestLink>.Create(LinkOf('eins', TArray<string>.Create('A.T.X')),
    LinkOf('zwei', TArray<string>.Create('A.T.X')), LinkOf('drei', TArray<string>.Create('A.T.X', 'A.T.Y'))),
    mStates, True));
  Assert.AreEqual(Integer(1), Integer(Length(mCovered)));
  Assert.AreEqual('eins', mCovered[0].Text);
end;

procedure TAtlasChecklistTestLinksTests.RemovedItemLeavesItsNeighbourAlone;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Rebind(ItemsOf(['- [ ] README.md ergänzt', '- [ ] README_DE.md ergänzt']),
    TAtlasChecklistTestLinks.Link(nil, RefOf('README.md ergänzt'), 'A.T.X'));
  Assert.AreEqual(';|1', BoundText(ItemsOf(['- [ ] README_DE.md ergänzt', '- [ ] Ganz anderes']), mLinks));
end;

procedure TAtlasChecklistTestLinksTests.RewordedItemIsFoundBesideSimilarOnes;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Rebind(ItemsOf(['- [ ] README.md ergänzt', '- [ ] README_DE.md ergänzt']),
    TAtlasChecklistTestLinks.Link(nil, RefOf('README.md ergänzt'), 'A.T.X'));
  Assert.AreEqual('A.T.X;|0', BoundText(ItemsOf(['- [ ] README.md ist ergänzt', '- [ ] README_DE.md ergänzt']),
    mLinks));
end;

procedure TAtlasChecklistTestLinksTests.SameWordingKeepsItsNumber;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
  mItems: TArray<TAtlasChecklistItem>;
begin
  mItems := ItemsOf(['# Server', '- [ ] Tests laufen', '# Plugin', '- [ ] tests  laufen']);
  mLinks := TAtlasChecklistTestLinks.Link(nil, SecondRef, 'A.T.Zwei');
  Assert.AreEqual(';A.T.Zwei|0', BoundText(mItems, mLinks), 'nur der zweite');
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, RefOf('Tests laufen'), 'A.T.Eins');
  mLinks := TAtlasChecklistTestLinks.Rebind(mItems, mLinks);
  Assert.AreEqual('A.T.Eins;A.T.Zwei|0', BoundText(mItems, mLinks));
  Assert.AreEqual('A.T.Zwei', string.Join('|', TAtlasChecklistTestLinks.TestsOf(mLinks,
    SecondRef)));
  mLinks := TAtlasChecklistTestLinks.Unlink(mLinks, SecondRef, '');
  Assert.AreEqual('A.T.Eins;|0', BoundText(mItems, mLinks), 'der erste bleibt verknüpft');
end;

procedure TAtlasChecklistTestLinksTests.SameWordingWithOtherCountIsOrphan;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Rebind(ItemsOf(['- [ ] Tests laufen']),
    TAtlasChecklistTestLinks.Link(nil, RefOf('Tests laufen'), 'A.T.X'));
  Assert.AreEqual('A.T.X|0', BoundText(ItemsOf(['- [x] Tests laufen']), mLinks));
  Assert.AreEqual(';|1', BoundText(ItemsOf(['- [ ] Tests laufen', '- [ ] Tests laufen']), mLinks), 'einer mehr');
  mLinks := TAtlasChecklistTestLinks.Rebind(ItemsOf(['- [ ] Tests laufen', '- [ ] Tests laufen']),
    TAtlasChecklistTestLinks.Link(nil, RefOf('Tests laufen'), 'A.T.X'));
  Assert.AreEqual('|1', BoundText(ItemsOf(['- [ ] Tests laufen']), mLinks), 'einer weniger');
end;

procedure TAtlasChecklistTestLinksTests.JsonKeepsWhatIdentifiesAnItem;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
  mEntry: TJSONObject;
begin
  mLinks := TAtlasChecklistTestLinks.Rebind(ItemsOf(['- [ ] Tests laufen', '- [ ] Tests laufen',
    '- [ ] Alle Tests laufen']), TAtlasChecklistTestLinks.Link(nil, SecondRef,
    'A.T.X'));
  mEntry := TJSONObject.Create;
  try
    TAtlasChecklistTestLinks.WriteJson(mEntry, mLinks);
    mLinks := TAtlasChecklistTestLinks.ReadJson(mEntry);
  finally
    mEntry.Free;
  end;
  Assert.AreEqual(1, mLinks[0].Number);
  Assert.AreEqual(2, mLinks[0].Same);
  Assert.AreEqual('Alle Tests laufen', string.Join('|', mLinks[0].Similar));
end;

procedure TAtlasChecklistTestLinksTests.AutoCheckNeedsATestOfTheRun;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
  mStates: TArray<TAtlasLinkedTest>;
  mReport: TAtlasChecklistTestsReport;
begin
  mLinks := TArray<TAtlasChecklistTestLink>.Create(LinkOf('eins', TArray<string>.Create(cTimeout, cHang)),
    LinkOf('zwei', TArray<string>.Create(cPartial)));
  mStates := TArray<TAtlasLinkedTest>.Create(StateOf(cTimeout, TAtlasLinkedTestState.Passed),
    StateOf(cHang, TAtlasLinkedTestState.Passed), StateOf(cPartial, TAtlasLinkedTestState.Passed));
  mStates[0].Ran := False;
  mStates[2].Ran := False;
  mReport := TAtlasChecklistTestLinks.Evaluate(ItemsOf(['- [ ] eins', '- [ ] zwei']), mLinks, mStates, True);
  Assert.AreEqual(1, Integer(Length(TAtlasChecklistTestLinks.ToCheck(mReport))));
  Assert.AreEqual('eins', TAtlasChecklistTestLinks.ToCheck(mReport)[0].Text);
  Assert.AreEqual(2, Integer(Length(TAtlasChecklistTestLinks.Covered(mReport))), 'anbieten lässt sich beides');
end;

end.
