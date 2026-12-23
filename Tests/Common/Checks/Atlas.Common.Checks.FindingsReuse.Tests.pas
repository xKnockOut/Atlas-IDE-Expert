unit Atlas.Common.Checks.FindingsReuse.Tests;

// Tests für die Entscheidung über Treffer im Befund-Cache (#3957, Teil 4): Stufe nach Schlüssel, Projekt und
// Deklarationen, Schutz vor verschobenen Stellen in anderen Units, Aufteilung der Befunde nach der Reichweite ihrer
// Regel, Dateien mit Unterdrückungen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFindingsReuseTests = class
  public
    [Test]
    procedure SameStateIsComplete;
    [Test]
    procedure OtherKeyMisses;
    [Test]
    procedure ChangedBodiesKeepDeclarationRules;
    [Test]
    procedure ChangedDeclarationsRecheckProjectRules;
    /// <summary>Ein Befund, der auf eine Stelle in einer anderen Unit zeigt, gilt nicht weiter, wenn sich dort Rümpfe
    /// geändert haben.</summary>
    [Test]
    [TestCase('Weitere Stelle', 'declaration-rule,related,UnitOnly')]
    [TestCase('Weg', 'declaration-rule,path,UnitOnly')]
    [TestCase('Korrektur', 'declaration-rule,fix,UnitOnly')]
    [TestCase('Weitere Datei', 'declaration-rule,other,UnitOnly')]
    [TestCase('Formular', 'declaration-rule,form,BodiesOnly')]
    [TestCase('Rümpfe-Regel', 'body-rule,related,BodiesOnly')]
    [TestCase('Unit-lokal', 'hull-rule,related,BodiesOnly')]
    [TestCase('Eigene Datei', 'declaration-rule,own,BodiesOnly')]
    procedure PlacesInOtherUnitsRecheck(const ARuleId, APlace, AHit: string);
    [Test]
    procedure PartsFollowReach;
    [Test]
    procedure WithoutReachEverythingRechecks;
    [Test]
    procedure SuppressionsNeedWholeCheck;
    [Test]
    procedure SameRecheckedIgnoresOrder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.FindingsCache,
  Atlas.Common.Checks.FindingsReuse;

const
  cHull = 'hull-rule';
  cDeclaration = 'declaration-rule';
  cBody = 'body-rule';
  cOwn = 'C:\P\Eigene.pas';
  cOther = 'C:\P\Andere.pas';

/// <summary>Reichweite der drei Testregeln.</summary>
function Reach: TRuleReachOf;
begin
  Result :=
    function(const ARuleId: string): TRuleReach
    begin
      Result := TRuleReach.Hull;
      if ARuleId = cDeclaration then
      begin
        Result := TRuleReach.Declarations;
      end
      else if ARuleId = cBody then
      begin
        Result := TRuleReach.Bodies;
      end;
    end;
end;

/// <summary>Stand mit Schlüssel, Projekt und Deklarationen.</summary>
function State(const AKey, AProject, ADeclarations: string): TFindingsCacheState;
begin
  Result.Key := AKey;
  Result.Project := AProject;
  Result.Declarations := ADeclarations;
end;

function Finding(const ARuleId: string): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Message := ARuleId;
end;

/// <summary>Eintrag zum Stand k, p, d mit AFindings.</summary>
function Entry(const AFindings: TArray<TRuleFinding>): TFindingsCacheEntry;
begin
  Result := Default(TFindingsCacheEntry);
  Result.State := State('k', 'p', 'd');
  Result.Findings := AFindings;
end;

/// <summary>Stufe von AEntry für cOwn zum Stand ANow als Name.</summary>
function HitName(const AEntry: TFindingsCacheEntry; const ANow: TFindingsCacheState): string;
const
  cNames: array[TFindingsCacheHit] of string = ('None', 'UnitOnly', 'BodiesOnly', 'Complete');
begin
  Result := cNames[TFindingsReuse.HitOf(cOwn, AEntry, ANow, Reach())];
end;

/// <summary>Kennungen der Regeln in AFindings mit Komma.</summary>
function Ids(const AFindings: TArray<TRuleFinding>): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in AFindings do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mFinding.RuleId;
  end;
end;

/// <summary>AFinding mit einer Stelle der Art APlace außerhalb der geprüften Datei.</summary>
function WithPlace(const AFinding: TRuleFinding; const APlace: string): TRuleFinding;
var
  mFix: TRuleFix;
begin
  Result := AFinding;
  mFix := Default(TRuleFix);
  if (APlace = 'related') or (APlace = 'own') then
  begin
    SetLength(Result.Related, 1);
    Result.Related[0] := Default(TRuleRelated);
    Result.Related[0].FileName := cOther;
    if APlace = 'own' then
    begin
      Result.Related[0].FileName := cOwn;
    end;
  end
  else if APlace = 'path' then
  begin
    SetLength(Result.Path, 1);
    Result.Path[0] := Default(TRuleStep);
    Result.Path[0].FileName := cOther;
  end
  else if APlace = 'form' then
  begin
    mFix.FileName := 'C:\P\Andere.dfm';
  end
  else if APlace = 'other' then
  begin
    SetLength(mFix.OtherFiles, 1);
    mFix.OtherFiles[0].FileName := cOther;
  end
  else
  begin
    mFix.FileName := cOther;
  end;
  Result.Fixes := [mFix];
end;

{ TFindingsReuseTests }

procedure TFindingsReuseTests.SameStateIsComplete;
begin
  Assert.AreEqual('Complete', HitName(Entry(nil), State('k', 'p', 'd')));
end;

procedure TFindingsReuseTests.OtherKeyMisses;
begin
  Assert.AreEqual('None', HitName(Entry(nil), State('x', 'p', 'd')));
end;

procedure TFindingsReuseTests.ChangedBodiesKeepDeclarationRules;
begin
  Assert.AreEqual('BodiesOnly', HitName(Entry([Finding(cDeclaration)]),
    State('k', 'x', 'd')));
  Assert.IsFalse(TFindingsReuse.Rechecks(TFindingsCacheHit.BodiesOnly, TRuleReach.Hull));
  Assert.IsFalse(TFindingsReuse.Rechecks(TFindingsCacheHit.BodiesOnly, TRuleReach.Declarations));
  Assert.IsTrue(TFindingsReuse.Rechecks(TFindingsCacheHit.BodiesOnly, TRuleReach.Bodies));
end;

procedure TFindingsReuseTests.ChangedDeclarationsRecheckProjectRules;
begin
  Assert.AreEqual('UnitOnly', HitName(Entry(nil), State('k', 'x', 'x')));
  Assert.IsFalse(TFindingsReuse.Rechecks(TFindingsCacheHit.UnitOnly, TRuleReach.Hull));
  Assert.IsTrue(TFindingsReuse.Rechecks(TFindingsCacheHit.UnitOnly, TRuleReach.Declarations));
  Assert.IsTrue(TFindingsReuse.Rechecks(TFindingsCacheHit.UnitOnly, TRuleReach.Bodies));
end;

procedure TFindingsReuseTests.PlacesInOtherUnitsRecheck(const ARuleId, APlace, AHit: string);
var
  mEntry: TFindingsCacheEntry;
begin
  mEntry := Entry([WithPlace(Finding(ARuleId), APlace)]);
  Assert.AreEqual(AHit, HitName(mEntry, State('k', 'x', 'd')));
  Assert.AreEqual('Complete', HitName(mEntry, State('k', 'p', 'd')),
    'ohne Änderung im Projekt');
end;

procedure TFindingsReuseTests.PartsFollowReach;
var
  mAll: TArray<TRuleFinding>;
begin
  mAll := [Finding(cHull), Finding(cDeclaration), Finding(cBody)];
  Assert.AreEqual(cBody, Ids(TFindingsReuse.PartOf(mAll, TFindingsCacheHit.BodiesOnly, True, Reach())));
  Assert.AreEqual(cHull + ',' + cDeclaration, Ids(TFindingsReuse.PartOf(mAll, TFindingsCacheHit.BodiesOnly, False,
    Reach())));
  Assert.AreEqual(cDeclaration + ',' + cBody, Ids(TFindingsReuse.PartOf(mAll, TFindingsCacheHit.UnitOnly, True,
    Reach())));
  Assert.AreEqual(cHull, Ids(TFindingsReuse.PartOf(mAll, TFindingsCacheHit.UnitOnly, False, Reach())));
end;

procedure TFindingsReuseTests.WithoutReachEverythingRechecks;
begin
  Assert.AreEqual(cHull, Ids(TFindingsReuse.PartOf([Finding(cHull)], TFindingsCacheHit.BodiesOnly, True, nil)));
end;

procedure TFindingsReuseTests.SuppressionsNeedWholeCheck;
begin
  Assert.IsTrue(TFindingsReuse.RechecksAlone('begin'#13#10'end;'));
  Assert.IsFalse(TFindingsReuse.RechecksAlone('X; // lsp-ignore: empty-except'));
  Assert.IsFalse(TFindingsReuse.RechecksAlone('// /ignore empty-except'));
end;

procedure TFindingsReuseTests.SameRecheckedIgnoresOrder;
var
  mFirst, mSecond: TRuleFinding;
begin
  mFirst := Finding(cBody);
  mSecond := Finding(cBody);
  mSecond.Range.StartPos.Line := 7;
  Assert.IsTrue(TFindingsReuse.SameRechecked([Finding(cHull), mFirst, mSecond], [mSecond, mFirst],
    TFindingsCacheHit.BodiesOnly, Reach()), 'Reihenfolge egal, hull-rule rechnet nicht neu');
  Assert.IsFalse(TFindingsReuse.SameRechecked([mFirst, mSecond], [mFirst], TFindingsCacheHit.BodiesOnly, Reach()));
end;

initialization
  TDUnitX.RegisterTestFixture(TFindingsReuseTests);

end.
