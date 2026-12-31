unit Rules.Internals.Related.Tests;

// Tests des Helfers TRuleRelatedPlaces (#2569): weitere Stellen eines Befunds, Obergrenze und Verhalten eines
// Berichts ohne die Erweiterung IRuleRelatedReport.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleRelatedPlacesTests = class
  public
    [Test]
    procedure PlaceKeepsAllParts;
    /// <summary>Die Engine übernimmt die weiteren Stellen und die Konfidenz begrenzt den Schweregrad wie bei Add.
    /// </summary>
    [Test]
    procedure EngineKeepsPlacesAndConfidence;
    [Test]
    procedure MoreThanFivePlacesAreCut;
    /// <summary>Ein Bericht ohne IRuleRelatedReport meldet den Treffer ohne weitere Stellen.</summary>
    [Test]
    procedure PlainReportGetsFindingWithoutPlaces;
    [Test]
    procedure NoPlacesMeansPlainAdd;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Internals.Related,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Regel, die einen Treffer mit ACount weiteren Stellen und der Konfidenz AConfidence meldet.</summary>
  TPlacesRule = class(TInterfacedObject, IRule)
  strict private
    FCount: Integer;
    FConfidence: TRuleConfidence;
  public
    constructor Create(ACount: Integer; AConfidence: TRuleConfidence);
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>Bericht ohne IRuleRelatedReport; zählt die Aufrufe.</summary>
  TPlainReport = class(TInterfacedObject, IRuleReport)
  public
    Count: Integer;
    LastMessage: string;
    procedure Add(const ARange: TTextRange; const AMessage: string); overload;
    procedure Add(const ARange: TTextRange; const AMessage: string; const AFixes: TArray<TRuleFix>); overload;
    procedure Add(const ARange: TTextRange; const AMessage: string; AConfidence: TRuleConfidence); overload;
    procedure Add(const ARange: TTextRange; const AMessage: string; AConfidence: TRuleConfidence;
      const AFixes: TArray<TRuleFix>); overload;
    procedure AddWithSeverity(const ARange: TTextRange; const AMessage: string; ASeverity: TRuleSeverity;
      const AFixes: TArray<TRuleFix>);
    procedure AddWithDetails(const ARange: TTextRange; const AMessage, ADetails: string;
      AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>);
  end;

function OneRange: TTextRange;
begin
  Result := TTextRange.Create(TTextPosition.Create(1, 2), TTextPosition.Create(1, 5));
end;

{ TPlacesRule }

constructor TPlacesRule.Create(ACount: Integer; AConfidence: TRuleConfidence);
begin
  inherited Create;
  FCount := ACount;
  FConfidence := AConfidence;
end;

function TPlacesRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('places-test', TRuleSeverity.Error, 'Test');
end;

procedure TPlacesRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mPlaces: TArray<TRuleRelated>;
  mIndex: Integer;
begin
  mPlaces := nil;
  for mIndex := 1 to FCount do
  begin
    mPlaces := mPlaces + [TRuleRelatedPlaces.Place('U.pas', OneRange, 'Stelle ' + IntToStr(mIndex))];
  end;
  TRuleRelatedPlaces.Add(AReport, OneRange, 'Treffer', FConfidence, nil, mPlaces);
end;

{ TPlainReport }

procedure TPlainReport.Add(const ARange: TTextRange; const AMessage: string);
begin
  Inc(Count);
  LastMessage := AMessage;
end;

procedure TPlainReport.Add(const ARange: TTextRange; const AMessage: string; const AFixes: TArray<TRuleFix>);
begin
  Add(ARange, AMessage);
end;

procedure TPlainReport.Add(const ARange: TTextRange; const AMessage: string; AConfidence: TRuleConfidence);
begin
  Add(ARange, AMessage);
end;

procedure TPlainReport.Add(const ARange: TTextRange; const AMessage: string; AConfidence: TRuleConfidence;
  const AFixes: TArray<TRuleFix>);
begin
  Add(ARange, AMessage);
end;

procedure TPlainReport.AddWithSeverity(const ARange: TTextRange; const AMessage: string; ASeverity: TRuleSeverity;
  const AFixes: TArray<TRuleFix>);
begin
  Add(ARange, AMessage);
end;

procedure TPlainReport.AddWithDetails(const ARange: TTextRange; const AMessage, ADetails: string;
  AConfidence: TRuleConfidence; const AFixes: TArray<TRuleFix>);
begin
  Add(ARange, AMessage);
end;

{ TRuleRelatedPlacesTests }

procedure TRuleRelatedPlacesTests.PlaceKeepsAllParts;
var
  mPlace: TRuleRelated;
begin
  mPlace := TRuleRelatedPlaces.Place('U.pas', OneRange, 'erste Deklaration');
  Assert.AreEqual('U.pas', mPlace.FileName);
  Assert.AreEqual(1, mPlace.Range.StartPos.Line);
  Assert.AreEqual(5, mPlace.Range.EndPos.Character);
  Assert.AreEqual('erste Deklaration', mPlace.Message);
end;

procedure TRuleRelatedPlacesTests.EngineKeepsPlacesAndConfidence;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TPlacesRule.Create(2, TRuleConfidence.Medium), 'unit U;'#10'interface'#10 +
    'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(2, Integer(Length(mFindings[0].Related)));
  Assert.AreEqual('Stelle 2', mFindings[0].Related[1].Message);
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  // Mittlere Konfidenz begrenzt den Schweregrad Error wie bei IRuleReport.Add.
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  mFindings := nil;
end;

procedure TRuleRelatedPlacesTests.MoreThanFivePlacesAreCut;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TPlacesRule.Create(9, TRuleConfidence.High), 'unit U;'#10'interface'#10 +
    'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(5, Integer(Length(mFindings[0].Related)));
  Assert.AreEqual('Stelle 1', mFindings[0].Related[0].Message);
  mFindings := nil;
end;

procedure TRuleRelatedPlacesTests.PlainReportGetsFindingWithoutPlaces;
var
  mReport: TPlainReport;
  mIntf: IRuleReport;
begin
  mReport := TPlainReport.Create;
  mIntf := mReport;
  TRuleRelatedPlaces.Add(mIntf, OneRange, 'Treffer', TRuleConfidence.High, nil,
    [TRuleRelatedPlaces.Place('U.pas', OneRange, 'x')]);
  Assert.AreEqual(1, Integer(mReport.Count));
  Assert.AreEqual('Treffer', mReport.LastMessage);
end;

procedure TRuleRelatedPlacesTests.NoPlacesMeansPlainAdd;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TPlacesRule.Create(0, TRuleConfidence.High), 'unit U;'#10'interface'#10 +
    'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Related = nil);
  mFindings := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleRelatedPlacesTests);

end.
