/// <summary>Tests der Marken hinter den Punkten einer Checkliste: Test mit Stand, „kein Test“ und ihr Ziel.</summary>
/// <remarks>Die Marken stehen am Ende des Punkts, auch wenn Unterpunkte oder ein Absatz folgen.</remarks>
unit Atlas.IDE.Tracker.Issues.ChecklistTestChips.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  /// <summary>Tests von TAtlasChecklistTestChips.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasChecklistTestChipsTests = class
  private const
    cChecklist = 'Vorweg' + #10#10 + '- [ ] Erster' + #10 + '  - Unterpunkt' + #10 + '- [x] Zweiter **fett**' + #10 +
      '- [ ] Dritter' + #10#10 + 'Danach';
  private
    /// <summary>Zeilen der Beschreibung AMarkdown mit Marken: Links in „[…]“, fette mit „!“ davor.</summary>
    class function Shown(const AMarkdown: string; const AReport: TAtlasChecklistTestsReport): string; static;
    /// <summary>Auswertung der Beschreibung AMarkdown mit den Verknüpfungen ALinks und den Zuständen AStates.
    /// </summary>
    class function ReportOf(const AMarkdown: string; const ALinks: TArray<TAtlasChecklistTestLink>;
      const AStates: TArray<TAtlasLinkedTest>): TAtlasChecklistTestsReport; static;
    /// <summary>Zustand AState des Tests AName.</summary>
    class function Linked(const AName: string; AState: TAtlasLinkedTestState): TAtlasLinkedTest; static;
  public
    /// <summary>Ohne Verknüpfung bleibt die Beschreibung, wie sie ist.</summary>
    [Test]
    procedure WithoutLinksNothingChanges;
    /// <summary>Die Marke nennt Fixture und Methode mit dem Stand; andere Punkte sagen „kein Test“.</summary>
    [Test]
    procedure ChipsStandBehindTheItem;
    /// <summary>Eine leere Vorlagenzeile bekommt keine Marke: An ihr hielte keine Verknüpfung.</summary>
    [Test]
    procedure ItemWithoutTextHasNoChip;
    /// <summary>Rote Tests stehen fett, damit sie auffallen.</summary>
    [Test]
    procedure FailedIsBold;
    /// <summary>Mehrere Tests eines Punkts stehen nebeneinander.</summary>
    [Test]
    procedure SeveralTestsPerItem;
    /// <summary>Aus dem Ziel einer Marke werden wieder Punkt und Test.</summary>
    [Test]
    procedure TargetRoundTrip;
    /// <summary>Andere Ziele sind keine Marken.</summary>
    [Test]
    procedure OtherTargetsAreNoMarks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Checklist,
  Atlas.IDE.Tracker.Issues.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.ChecklistTestChips,
  Atlas.IDE.Tracker.Issues.Contract.Markdown,
  Atlas.IDE.Tracker.Issues.Markdown;

/// <summary>Der erste Punkt mit dem Wortlaut AItemText.</summary>
function RefOf(const AItemText: string): TAtlasChecklistItemRef;
begin
  Result := TAtlasChecklistItemRef.Create(AItemText, 0);
end;

class function TAtlasChecklistTestChipsTests.Linked(const AName: string; AState: TAtlasLinkedTestState):
  TAtlasLinkedTest;
begin
  Result.Name := AName;
  Result.State := AState;
  Result.Ran := False;
end;

class function TAtlasChecklistTestChipsTests.ReportOf(const AMarkdown: string;
  const ALinks: TArray<TAtlasChecklistTestLink>; const AStates: TArray<TAtlasLinkedTest>):
  TAtlasChecklistTestsReport;
begin
  Result := TAtlasChecklistTestLinks.Evaluate(TAtlasTrackerChecklist.Items(AMarkdown), ALinks, AStates, False);
end;

class function TAtlasChecklistTestChipsTests.Shown(const AMarkdown: string;
  const AReport: TAtlasChecklistTestsReport): string;
var
  mSegment: TAtlasMarkdownSegment;
  mSection: TAtlasDocSection;
  mRun: TAtlasDocRun;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mSegment in TAtlasChecklistTestChips.WithMarks(TAtlasTrackerMarkdown.Segments(AMarkdown,
    TAtlasMarkdownTasks.Clickable), AReport, 'kein Test') do
  begin
    for mSection in mSegment.Doc.Sections do
    begin
      for mRun in mSection.Runs do
      begin
        case mRun.Kind of
          TAtlasDocRunKind.Bullet, TAtlasDocRunKind.Paragraph:
            mParts := mParts + ['|'];
          TAtlasDocRunKind.Link:
            mParts := mParts + ['[' + Copy('!', 1, Ord(mRun.Bold)) + mRun.Text + ']'];
        else
          // Übrige Läufe sind Text.
          mParts := mParts + [mRun.Text];
        end;
      end;
    end;
  end;
  Result := string.Join('', mParts);
end;

procedure TAtlasChecklistTestChipsTests.WithoutLinksNothingChanges;
begin
  Assert.AreEqual('Vorweg||Erster|Unterpunkt|Zweiter fett|Dritter|Danach', Shown(cChecklist,
    ReportOf(cChecklist, nil, nil)));
end;

procedure TAtlasChecklistTestChipsTests.ChipsStandBehindTheItem;
begin
  Assert.AreEqual('Vorweg||Erster [TLadenTests.Ohne ✓]|Unterpunkt|Zweiter fett [kein Test]|Dritter [kein Test]|Danach',
    Shown(cChecklist, ReportOf(cChecklist, TAtlasChecklistTestLinks.Link(nil, RefOf('Erster'),
    'Laden.Tests.TLadenTests.Ohne'), TArray<TAtlasLinkedTest>.Create(Linked('Laden.Tests.TLadenTests.Ohne',
    TAtlasLinkedTestState.Passed)))));
end;

procedure TAtlasChecklistTestChipsTests.ItemWithoutTextHasNoChip;
const
  cTemplate = '- [x] Erster' + #10 + '- [ ]' + #10 + '- [ ] Dritter';
begin
  Assert.AreEqual('|Erster [TLadenTests.Ohne ○]||Dritter [kein Test]', Shown(cTemplate, ReportOf(cTemplate,
    TAtlasChecklistTestLinks.Link(nil, RefOf('Erster'), 'Laden.Tests.TLadenTests.Ohne'), nil)));
end;

procedure TAtlasChecklistTestChipsTests.FailedIsBold;
begin
  Assert.IsTrue(Shown(cChecklist, ReportOf(cChecklist, TAtlasChecklistTestLinks.Link(nil, RefOf('Dritter'),
    'Laden.Tests.TLadenTests.Mit'), TArray<TAtlasLinkedTest>.Create(Linked('Laden.Tests.TLadenTests.Mit',
    TAtlasLinkedTestState.Failed)))).Contains('Dritter [!TLadenTests.Mit ✖]|'));
end;

procedure TAtlasChecklistTestChipsTests.SeveralTestsPerItem;
var
  mLinks: TArray<TAtlasChecklistTestLink>;
begin
  mLinks := TAtlasChecklistTestLinks.Link(nil, RefOf('Dritter'), 'Laden.Tests.TLadenTests.Mit');
  mLinks := TAtlasChecklistTestLinks.Link(mLinks, RefOf('Dritter'), 'Laden.Tests.TLadenTests.Ohne');
  Assert.IsTrue(Shown(cChecklist, ReportOf(cChecklist, mLinks, nil)).Contains(
    'Dritter [TLadenTests.Mit ○] [TLadenTests.Ohne ○]|'));
end;

procedure TAtlasChecklistTestChipsTests.TargetRoundTrip;
var
  mMark: TAtlasChecklistTestMark;
begin
  Assert.IsTrue(TAtlasChecklistTestChips.MarkOf(TAtlasChecklistTestChips.TargetOf(12, 'A.TB.C'), mMark));
  Assert.AreEqual(12, mMark.Item);
  Assert.AreEqual('A.TB.C', mMark.Test);
  Assert.IsTrue(TAtlasChecklistTestChips.MarkOf(TAtlasChecklistTestChips.TargetOf(0, ''), mMark));
  Assert.AreEqual(0, mMark.Item);
  Assert.AreEqual('', mMark.Test);
end;

procedure TAtlasChecklistTestChipsTests.OtherTargetsAreNoMarks;
var
  mMark: TAtlasChecklistTestMark;
begin
  Assert.IsFalse(TAtlasChecklistTestChips.MarkOf('atlas-task:3', mMark));
  Assert.IsFalse(TAtlasChecklistTestChips.MarkOf('https://example.org', mMark));
  Assert.IsFalse(TAtlasChecklistTestChips.MarkOf('atlas-test:x:A.B', mMark));
  Assert.IsFalse(TAtlasChecklistTestChips.MarkOf('atlas-test:', mMark));
  Assert.IsFalse(TAtlasChecklistTestChips.MarkOf('atlas-test:-1:A.B', mMark));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasChecklistTestChipsTests);

end.
