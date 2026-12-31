unit Atlas.Common.Testing.AffectedTests.Units.Tests;

// Testunits zu Units (#4053): wer bindet die Units direkt oder über uses ein, begrenzt durch die Tiefe; Namen und
// Pfade, unbekannte Namen, Testprogramme zählen nicht.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAffectedUnitsTests = class
  public
    [Test]
    procedure FindsTestUnitsOverAllLevelsWithPath;
    [Test]
    procedure DepthLimitsTheLevels;
    [Test]
    procedure FileNameNamesTheUnit;
    [Test]
    procedure UnknownNamesAreReported;
    [Test]
    procedure TestUnitItselfCountsButNotTheProgram;
    /// <summary>Units aus den uses des Testprogramms, die nicht zum Muster passen, sind keine Testunits.</summary>
    [Test]
    procedure OnlyNamesOfThePatternAreTestUnits;
    /// <summary>Bindet eine Unit ein Testframework ein, ist sie auch ohne passenden Namen eine Testunit.</summary>
    [Test]
    procedure TestFrameworkMakesATestUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Testing.AffectedTests.Types,
  Atlas.Common.Testing.AffectedTests.Units,
  Atlas.Common.Architecture.Contract;

/// <summary>Basis ← Mitte ← Oben, je mit Testunit; Andere mit Testunit; ein Testprogramm bindet Basis.Tests ein.
/// </summary>
function NewGraph: TUsesGraph;
var
  mProgram: TUnitIndex;
begin
  mProgram := UsesUnit('Prog', nil, ['Basis.Tests']);
  mProgram.FileName := 'C:\Projekt\Prog.dpr';
  Result := TUsesGraph.Create([UsesUnit('Basis', nil, nil), UsesUnit('Mitte', nil, ['Basis']),
    UsesUnit('Oben', ['Mitte'], nil), UsesUnit('Andere', nil, nil), UsesUnit('Basis.Tests', nil, ['Basis']),
    UsesUnit('Mitte.Tests', nil, ['Mitte']), UsesUnit('Oben.Tests', nil, ['Oben']),
    UsesUnit('Andere.Tests', ['Andere'], nil), mProgram], TUsesGraphOptions.Default);
end;

function Find(const AUnits: TArray<string>; ADepth: Integer; out AUnknown: TArray<string>): TAffectedResult;
var
  mGraph: TUsesGraph;
begin
  mGraph := NewGraph;
  try
    Result := TAffectedUnits.Determine(mGraph, AUnits, ADepth, TImpactTestScope.FromProgram('{unit}.Tests', ''),
      AUnknown);
  finally
    mGraph.Free;
  end;
end;

function Names(const AResult: TAffectedResult): string;
var
  mTest: TAffectedTest;
begin
  Result := '';
  for mTest in AResult.Tests do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mTest.UnitName;
  end;
end;

{ TAffectedUnitsTests }

procedure TAffectedUnitsTests.FindsTestUnitsOverAllLevelsWithPath;
var
  mResult: TAffectedResult;
  mUnknown: TArray<string>;
begin
  mResult := Find(['basis'], 0, mUnknown);
  Assert.AreEqual('Basis.Tests,Mitte.Tests,Oben.Tests', Names(mResult));
  Assert.AreEqual(0, Integer(Length(mUnknown)));
  Assert.AreEqual('basis', string.Join(',', mResult.Units));
  Assert.AreEqual('Oben.Tests', mResult.Tests[2].Name);
  Assert.AreEqual('Oben.Tests', string.Join(',', mResult.Tests[2].RunNames));
  Assert.AreEqual('', mResult.Tests[2].Fixture, 'die ganze Testunit');
  Assert.AreEqual('Oben.Tests' + cAffectedArrow + 'Oben' + cAffectedArrow + 'Mitte' + cAffectedArrow + 'Basis',
    mResult.Tests[2].Reasons[0].Text);
end;

procedure TAffectedUnitsTests.DepthLimitsTheLevels;
var
  mUnknown: TArray<string>;
begin
  Assert.AreEqual('Basis.Tests', Names(Find(['Basis'], 1, mUnknown)));
  Assert.AreEqual('Basis.Tests,Mitte.Tests', Names(Find(['Basis'], 2, mUnknown)));
  Assert.AreEqual(2, Find(['Basis'], 2, mUnknown).Depth);
end;

procedure TAffectedUnitsTests.FileNameNamesTheUnit;
var
  mUnknown: TArray<string>;
begin
  Assert.AreEqual('Andere.Tests', Names(Find(['c:/projekt/andere.pas'], 0, mUnknown)));
  Assert.AreEqual('Andere.Tests,Basis.Tests', Names(Find(['Andere', 'Basis'], 1, mUnknown)));
end;

procedure TAffectedUnitsTests.UnknownNamesAreReported;
var
  mResult: TAffectedResult;
  mUnknown: TArray<string>;
begin
  mResult := Find(['Fehlt', 'Andere'], 0, mUnknown);
  Assert.AreEqual('Fehlt', string.Join(',', mUnknown));
  Assert.AreEqual('Andere.Tests', Names(mResult));
end;

procedure TAffectedUnitsTests.TestUnitItselfCountsButNotTheProgram;
var
  mResult: TAffectedResult;
  mUnknown: TArray<string>;
begin
  mResult := Find(['Basis.Tests'], 0, mUnknown);
  Assert.AreEqual('Basis.Tests', Names(mResult));
  Assert.AreEqual('Basis.Tests', mResult.Tests[0].Reasons[0].Text);
end;

procedure TAffectedUnitsTests.OnlyNamesOfThePatternAreTestUnits;
var
  mGraph: TUsesGraph;
  mUnknown: TArray<string>;
  mResult: TAffectedResult;
begin
  mGraph := NewGraph;
  try
    mResult := TAffectedUnits.Determine(mGraph, ['Basis'], 1, TImpactTestScope.FromProgram('{unit}.Tests',
      'program Prog;'#10'uses'#10'  Mitte, Basis.Tests;'#10'begin'#10'end.'), mUnknown);
  finally
    mGraph.Free;
  end;
  Assert.AreEqual('Basis.Tests', Names(mResult));
end;

procedure TAffectedUnitsTests.TestFrameworkMakesATestUnit;
var
  mGraph: TUsesGraph;
  mUnknown: TArray<string>;
  mResult: TAffectedResult;
begin
  mGraph := TUsesGraph.Create([UsesUnit('Basis', nil, nil), UsesUnit('PruefeBasis', ['DUnitX.TestFramework'],
    ['Basis']), UsesUnit('Mitte', nil, ['Basis'])], TUsesGraphOptions.Default);
  try
    mResult := TAffectedUnits.Determine(mGraph, ['Basis'], 0, TImpactTestScope.FromProgram('{unit}.Tests', ''),
      mUnknown);
  finally
    mGraph.Free;
  end;
  Assert.AreEqual('PruefeBasis', Names(mResult));
end;

initialization
  TDUnitX.RegisterTestFixture(TAffectedUnitsTests);

end.
