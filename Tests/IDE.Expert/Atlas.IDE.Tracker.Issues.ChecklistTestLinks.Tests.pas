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
function ItemsOf(const ALines: TArray<string>): TArray<TAtlasChecklistItem>;
begin
  Result := TAtlasTrackerChecklist.Items(string.Join(#10, ALines));
end;

/// <summary>Verknüpfung des Punkts AItemText mit den Tests ATests.</summary>
function LinkOf(const AItemText: string; const ATests: TArray<string>): TAtlasChecklistTestLink;
begin
  Result.ItemText := AItemText;
  Result.Tests := ATests;
end;

/// <summary>Zustand ATest = AState.</summary>
function StateOf(const ATest: string; AState: TAtlasLinkedTestState): TAtlasLinkedTest;
begin
  Result.Name := ATest;
  Result.State := AState;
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
  mLinks := TAtlasChecklistTestLinks.Link(nil, 'Zeitgrenze einstellbar', cTimeout);
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, ' zeitgrenze  EINSTELLBAR ', cHang);
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, 'Zeitgrenze einstellbar', LowerCase(cTimeout));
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
  mLinks := TAtlasChecklistTestLinks.Link(nil, '  ', cTimeout);
  Assert.AreEqual(Integer(0), Integer(Length(mLinks)), 'ohne Punkt');
  mLinks := TAtlasChecklistTestLinks.Link(nil, 'Zeitgrenze', ' ');
  Assert.AreEqual(Integer(0), Integer(Length(mLinks)), 'ohne Test');
end;

procedure TAtlasChecklistTestLinksTests.UnlinkRemovesTestAndEmptyLink;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TArray<TAtlasChecklistTestLink>.Create(LinkOf('eins', TArray<string>.Create(cTimeout, cHang)),
    LinkOf('zwei', TArray<string>.Create(cPartial)));
  mLinks := TAtlasChecklistTestLinks.Unlink(mLinks, 'EINS', cTimeout);
  Assert.AreEqual(Integer(2), Integer(Length(mLinks)));
  Assert.AreEqual(Integer(1), Integer(Length(mLinks[0].Tests)));
  Assert.AreEqual(cHang, mLinks[0].Tests[0]);
  mLinks := TAtlasChecklistTestLinks.Unlink(mLinks, 'zwei', cPartial);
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
  mLinks := TAtlasChecklistTestLinks.Assign(nil, 'eins', TArray<string>.Create('A.T.X', 'A.T.Y'));
  mLinks := TAtlasChecklistTestLinks.Assign(mLinks, 'Eins', TArray<string>.Create('A.T.Z'));
  Assert.AreEqual(Integer(1), Integer(Length(mLinks)));
  Assert.AreEqual('A.T.Z', string.Join('|', mLinks[0].Tests));
  mLinks := TAtlasChecklistTestLinks.Assign(mLinks, 'eins', nil);
  Assert.AreEqual(Integer(0), Integer(Length(mLinks)));
end;

procedure TAtlasChecklistTestLinksTests.UnlinkWithoutTestRemovesTheItem;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Unlink(TArray<TAtlasChecklistTestLink>.Create(
    LinkOf('eins', TArray<string>.Create('A.T.X', 'A.T.Y')), LinkOf('zwei', TArray<string>.Create('A.T.X'))),
    'eins', '');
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

end.
