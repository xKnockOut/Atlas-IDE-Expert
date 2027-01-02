unit Atlas.Vcl.Problems.SummaryBar.Tests;

// Leiste mit den Befundzahlen der Unit (#2571): Zahlen der Arten fehlen bei null, die des Servers erst, wenn sie
// bekannt und nicht null sind, „Alle behebbaren beheben“ nur mit angebotener Sammelkorrektur und behebbaren Befunden,
// ✕ immer; Klicks nur auf Zahlen und Knöpfe; der Tooltip trägt den ganzen Text.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Vcl.Problems.SummaryBar;

type
  [TestFixture]
  TAtlasSummaryBarTests = class
  private
    FForm: TForm;
    FBar: TAtlasSummaryBar;
    FClicked: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ZeroKindsAreLeftOut;
    [Test]
    procedure OnlyHintsHaveNoSeparators;
    [Test]
    procedure ServerNumbersFollowTheDash;
    [Test]
    procedure WithoutBaselineOnlyFixableIsNamed;
    [Test]
    procedure UnknownFactsNameNothing;
    [Test]
    procedure OneFindingUsesTheSingularText;
    [Test]
    procedure KindsMapToTheFindingKinds;
    [Test]
    procedure FixAllNeedsTheOfferAndFixableFindings;
    [Test]
    procedure CloseIsAlwaysThere;
    [Test]
    procedure PartsStandInOrderAndInsideTheBar;
    [Test]
    procedure ClicksReachNumbersAndButtonsOnly;
    /// <summary>Schmale Leiste: Ein nicht mehr gezeichneter Text unter den Knöpfen fängt deren Klick nicht ab
    /// (#4611).</summary>
    [Test]
    procedure HiddenNumbersDoNotCoverTheButtons;
    [Test]
    procedure TooltipCarriesTheWholeText;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Lsp.UnitSummary,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.InlineHints,
  Atlas.Plugin.Problems.UnitSummary;

function ViewOf(AErrors, AWarnings, AHints: Integer; const AFacts: TAtlasUnitFacts;
  AFixOffered: Boolean): TAtlasUnitSummaryView;
var
  mCounts: TAtlasProblemCounts;
begin
  mCounts := Default(TAtlasProblemCounts);
  mCounts.Errors := AErrors;
  mCounts.Warnings := AWarnings;
  mCounts.Hints := AHints;
  Result := TAtlasUnitSummaryView.Create(mCounts, AFacts);
  Result.FixOffered := AFixOffered;
end;

function Kinds(const ASegments: TArray<TAtlasSummarySegment>): string;
var
  mSegment: TAtlasSummarySegment;
begin
  Result := '';
  for mSegment in ASegments do
  begin
    case mSegment.Kind of
      TAtlasSummaryKind.Count:
        Result := Result + 'C';
      TAtlasSummaryKind.Dot:
        Result := Result + '.';
      TAtlasSummaryKind.Dash:
        Result := Result + '-';
    else
      Result := Result + 'I';
    end;
  end;
end;

function Middle(const ARect: TRect): TPoint;
begin
  Result := TPoint.Create((ARect.Left + ARect.Right) div 2, (ARect.Top + ARect.Bottom) div 2);
end;

{ TAtlasSummaryBarTests }

procedure TAtlasSummaryBarTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 1400;
  FForm.Height := 200;
  FBar := TAtlasSummaryBar.Create(FForm);
  FBar.Parent := FForm;
  FBar.Align := alTop;
  FBar.HandleNeeded;
  FClicked := '';
end;

procedure TAtlasSummaryBarTests.TearDown;
begin
  FClicked := '';
  // Die Methodenreferenz des Tests loslassen; die Leiste selbst gehört dem Formular.
  FBar.OnPart := nil;
  FBar := nil;
  FreeAndNil(FForm);
end;

procedure TAtlasSummaryBarTests.ZeroKindsAreLeftOut;
var
  mSegments: TArray<TAtlasSummarySegment>;
begin
  mSegments := TAtlasSummaryBar.SegmentsOf(ViewOf(2, 0, 12, TAtlasUnitFacts.Create(0, 0), False));
  Assert.AreEqual('C.C', Kinds(mSegments), 'Fehler und Hinweise, keine Warnungen');
  Assert.AreEqual(Ord(TAtlasSummaryPart.Errors), Ord(mSegments[0].Part));
  Assert.AreEqual(Ord(TAtlasSummaryPart.Hints), Ord(mSegments[2].Part));
  Assert.IsTrue(mSegments[0].Text.Contains('2'));
  Assert.IsTrue(mSegments[2].Text.Contains('12'));
end;

procedure TAtlasSummaryBarTests.OnlyHintsHaveNoSeparators;
begin
  Assert.AreEqual('C', Kinds(TAtlasSummaryBar.SegmentsOf(ViewOf(0, 0, 3, Default(TAtlasUnitFacts), False))),
    'nur Hinweise: weder Punkt noch Strich');
end;

procedure TAtlasSummaryBarTests.ServerNumbersFollowTheDash;
var
  mSegments: TArray<TAtlasSummarySegment>;
begin
  mSegments := TAtlasSummaryBar.SegmentsOf(ViewOf(2, 7, 12, TAtlasUnitFacts.Create(9, 31), True));
  Assert.AreEqual('C.C.C-I.I', Kinds(mSegments), '2 · 7 · 12 – 9 · 31');
  Assert.IsTrue(mSegments[6].Text.Contains('9'), 'behebbar');
  Assert.IsTrue(mSegments[8].Text.Contains('31'), 'Baseline');
end;

procedure TAtlasSummaryBarTests.WithoutBaselineOnlyFixableIsNamed;
begin
  Assert.AreEqual('C.C-I',
    Kinds(TAtlasSummaryBar.SegmentsOf(ViewOf(2, 7, 0, TAtlasUnitFacts.Create(9, 0), True))),
    'ohne Baseline nur die behebbaren');
  Assert.AreEqual('C-I',
    Kinds(TAtlasSummaryBar.SegmentsOf(ViewOf(2, 0, 0, TAtlasUnitFacts.Create(0, 4), True))),
    'ohne behebbare nur die Baseline');
  Assert.AreEqual('C', Kinds(TAtlasSummaryBar.SegmentsOf(ViewOf(2, 0, 0, TAtlasUnitFacts.Create(0, 0), True))));
end;

procedure TAtlasSummaryBarTests.UnknownFactsNameNothing;
begin
  Assert.AreEqual('C.C', Kinds(TAtlasSummaryBar.SegmentsOf(ViewOf(2, 7, 0, Default(TAtlasUnitFacts), True))),
    'solange der Server nichts geliefert hat, nur die Zahlen der Arten');
end;

procedure TAtlasSummaryBarTests.OneFindingUsesTheSingularText;
begin
  Assert.AreNotEqual(TAtlasSummaryBar.Caption(ViewOf(0, 1, 0, Default(TAtlasUnitFacts), False)),
    TAtlasSummaryBar.Caption(ViewOf(0, 2, 0, Default(TAtlasUnitFacts), False)).Replace('2', '1'),
    'eine Warnung, nicht „1 Warnungen“');
end;

procedure TAtlasSummaryBarTests.KindsMapToTheFindingKinds;
begin
  Assert.AreEqual(Ord(TAtlasFindingKind.Error), Ord(TAtlasSummaryBar.KindOf(TAtlasSummaryPart.Errors)));
  Assert.AreEqual(Ord(TAtlasFindingKind.Warning), Ord(TAtlasSummaryBar.KindOf(TAtlasSummaryPart.Warnings)));
  Assert.AreEqual(Ord(TAtlasFindingKind.Info), Ord(TAtlasSummaryBar.KindOf(TAtlasSummaryPart.Hints)));
end;

procedure TAtlasSummaryBarTests.FixAllNeedsTheOfferAndFixableFindings;
begin
  FBar.SetView(ViewOf(2, 7, 12, TAtlasUnitFacts.Create(9, 31), True));
  Assert.IsFalse(FBar.PartRect(TAtlasSummaryPart.FixAll).IsEmpty, 'angeboten und behebbar');
  FBar.SetView(ViewOf(2, 7, 12, TAtlasUnitFacts.Create(9, 31), False));
  Assert.IsTrue(FBar.PartRect(TAtlasSummaryPart.FixAll).IsEmpty, 'Sammelkorrektur nicht angeboten');
  FBar.SetView(ViewOf(2, 7, 12, TAtlasUnitFacts.Create(0, 31), True));
  Assert.IsTrue(FBar.PartRect(TAtlasSummaryPart.FixAll).IsEmpty, 'nichts behebbar');
  FBar.SetView(ViewOf(2, 7, 12, Default(TAtlasUnitFacts), True));
  Assert.IsTrue(FBar.PartRect(TAtlasSummaryPart.FixAll).IsEmpty, 'der Server hat noch nichts geliefert');
end;

procedure TAtlasSummaryBarTests.CloseIsAlwaysThere;
begin
  FBar.SetView(ViewOf(0, 0, 1, Default(TAtlasUnitFacts), False));
  Assert.IsFalse(FBar.PartRect(TAtlasSummaryPart.Close).IsEmpty);
  Assert.IsTrue(FBar.PartRect(TAtlasSummaryPart.Close).Right <= FBar.ClientWidth, 'in der Leiste');
end;

procedure TAtlasSummaryBarTests.PartsStandInOrderAndInsideTheBar;
var
  mPart: TAtlasSummaryPart;
begin
  FBar.SetView(ViewOf(2, 7, 12, TAtlasUnitFacts.Create(9, 31), True));
  for mPart := Low(TAtlasSummaryPart) to Pred(High(TAtlasSummaryPart)) do
  begin
    Assert.IsFalse(FBar.PartRect(mPart).IsEmpty, IntToStr(Ord(mPart)));
    Assert.IsTrue(FBar.PartRect(mPart).Right <= FBar.PartRect(Succ(mPart)).Left, 'Reihenfolge ' + IntToStr(Ord(mPart)));
  end;
  Assert.IsTrue(FBar.PartRect(TAtlasSummaryPart.Close).Right <= FBar.ClientWidth, 'in der Leiste');
end;

procedure TAtlasSummaryBarTests.ClicksReachNumbersAndButtonsOnly;
var
  mPoint: TPoint;
  mPart: TAtlasSummaryPart;
begin
  FBar.SetView(ViewOf(2, 0, 12, TAtlasUnitFacts.Create(9, 31), True));
  FBar.OnPart :=
    procedure(APart: TAtlasSummaryPart)
    begin
      FClicked := FClicked + IntToStr(Ord(APart));
    end;
  for mPart := Low(TAtlasSummaryPart) to High(TAtlasSummaryPart) do
  begin
    if not FBar.PartRect(mPart).IsEmpty then
    begin
      mPoint := Middle(FBar.PartRect(mPart));
      FBar.ClickAt(mPoint.X, mPoint.Y);
    end;
  end;
  FBar.ClickAt(FBar.PartRect(TAtlasSummaryPart.Hints).Right + 1, 2);
  Assert.AreEqual('0234', FClicked, 'Fehler, Hinweise, Alle beheben, ✕; Warnungen gibt es nicht; Text ist kein Knopf');
end;

procedure TAtlasSummaryBarTests.TooltipCarriesTheWholeText;
var
  mView: TAtlasUnitSummaryView;
begin
  mView := ViewOf(2, 7, 12, TAtlasUnitFacts.Create(9, 31), True);
  FBar.SetView(mView);
  Assert.AreEqual(TAtlasSummaryBar.Caption(mView), FBar.Hint);
  Assert.IsTrue(FBar.Hint.Contains('31'), 'Baseline');
  Assert.IsTrue(FBar.Hint.Contains('9'), 'behebbar');
end;

procedure TAtlasSummaryBarTests.HiddenNumbersDoNotCoverTheButtons;
var
  mPoint: TPoint;
begin
  FForm.Width := 260;
  FBar.SetView(ViewOf(2, 7, 12, TAtlasUnitFacts.Create(9, 31), True));
  FBar.OnPart :=
    procedure(APart: TAtlasSummaryPart)
    begin
      FClicked := FClicked + IntToStr(Ord(APart));
    end;
  mPoint := Middle(FBar.PartRect(TAtlasSummaryPart.FixAll));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  mPoint := Middle(FBar.PartRect(TAtlasSummaryPart.Close));
  FBar.ClickAt(mPoint.X, mPoint.Y);
  Assert.AreEqual('34', FClicked, 'Alle beheben, ✕');
end;

end.
