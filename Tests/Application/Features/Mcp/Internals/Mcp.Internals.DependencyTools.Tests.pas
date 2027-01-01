unit Mcp.Internals.DependencyTools.Tests;

// Tests des MCP-Werkzeugs get_unit_dependencies (#64): Richtungen, transitive
// Hüllen, Zyklen mit Pfad, JSON und unbekannte Units.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpDependencyToolsTests = class
  public
    [Test]
    procedure UnitDependenciesWithCycle;
    [Test]
    procedure UnitDependenciesDirectionsAndJson;
    [Test]
    procedure UnknownUnitAndDirections;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Architecture.UsesService,
  Adapters.Mcp.UnitDependencies,
  Mcp.Contract.UnitDependencies,
  Mcp.Internals.DependencyTools;

const
  cRoot = 'C:\P';
  cAppFile = 'C:\P\App.dpr';
  cMainFile = 'C:\P\Haupt.pas';
  cOrphanFile = 'C:\P\Waise.pas';

/// <summary>App nutzt Haupt und Waise; Haupt nutzt Waise, Waise nutzt Haupt im implementation-Teil (Zyklus).</summary>
function FixtureIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText('program App;'#10'uses'#10'  Haupt, Waise;'#10'begin'#10'end.', cAppFile,
    nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText('unit Haupt;'#10'interface'#10'uses'#10'  Waise;'#10'implementation'#10 +
    'end.', cMainFile, nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText('unit Waise;'#10'interface'#10'implementation'#10'uses'#10'  Haupt;'#10 +
    'end.', cOrphanFile, nil, nil, True));
end;

/// <summary>Uses-Graph über den Index der Fixture.</summary>
function GraphOf(const AIndex: ISymbolIndex): TUsesGraphService;
begin
  Result := TUsesGraphService.Create(AIndex, TUsesGraphOptions.Default);
end;

/// <summary>Bericht zu AUnit aus AGraph.</summary>
function ReportOf(AGraph: TUsesGraphService; const AUnit: string; ADirection: TMcpUsesDirection;
  ATransitive, AJson: Boolean): string;
var
  mQuery: TMcpUnitDependencyQuery;
begin
  mQuery.UnitName := AUnit;
  mQuery.Direction := ADirection;
  mQuery.Transitive := ATransitive;
  Result := TMcpDependencyTools.UnitDependencies(TMcpUnitDependenciesAdapter.New(AGraph), mQuery, cRoot, AJson);
end;

{ TMcpDependencyToolsTests }

procedure TMcpDependencyToolsTests.UnitDependenciesWithCycle;
var
  mIndex: ISymbolIndex;
  mGraph: TUsesGraphService;
begin
  mIndex := FixtureIndex;
  mGraph := GraphOf(mIndex);
  try
    Assert.AreEqual(
      '# Waise'#13#10 +
      'Datei: Waise.pas'#13#10 +
      #13#10 +
      '## Verwendet (1)'#13#10 +
      '- Haupt (implementation)'#13#10 +
      #13#10 +
      '## Verwendet von (2)'#13#10 +
      '- App (implementation)'#13#10 +
      '- Haupt (interface)'#13#10 +
      #13#10 +
      '## Zyklen'#13#10 +
      '- Waise → Haupt → Waise (über implementation-uses)',
      StringReplace(ReportOf(mGraph, 'Waise', TMcpUsesDirection.Both, False, False),
      sLineBreak, #13#10, [rfReplaceAll]));
  finally
    mGraph.Free;
  end;
end;

procedure TMcpDependencyToolsTests.UnitDependenciesDirectionsAndJson;
var
  mIndex: ISymbolIndex;
  mGraph: TUsesGraphService;
  mText: string;
  mJson: TJSONValue;
begin
  mIndex := FixtureIndex;
  mGraph := GraphOf(mIndex);
  try
    mText := ReportOf(mGraph, 'Haupt', TMcpUsesDirection.UsedBy, True, False);
    Assert.IsTrue(Pos('## Verwendet von (2)', mText) > 0, mText);
    Assert.IsFalse(Pos('## Verwendet (', mText) > 0, mText);
    Assert.IsTrue(Pos('## Alle Nutzer, transitiv (2)', mText) > 0, mText);
    // Pfad statt Name, als JSON.
    mJson := TJSONObject.ParseJSONValue(ReportOf(mGraph, cMainFile, TMcpUsesDirection.Uses_, True, True));
    try
      Assert.AreEqual('Haupt', (mJson as TJSONObject).GetValue<string>('unit'));
      Assert.AreEqual('Waise', (mJson as TJSONObject).GetValue<TJSONArray>('uses').Items[0].GetValue<string>('unit'));
      Assert.AreEqual('interface', (mJson as TJSONObject).GetValue<TJSONArray>('uses').Items[0].GetValue<string>(
        'section'));
      Assert.AreEqual(1, (mJson as TJSONObject).GetValue<TJSONArray>('transitiveUses').Count);
      Assert.AreEqual(3, (mJson as TJSONObject).GetValue<TJSONArray>('cycles').Items[0].GetValue<TJSONArray>(
        'path').Count);
      Assert.IsFalse((mJson as TJSONObject).GetValue<TJSONArray>('cycles').Items[0].GetValue<Boolean>(
        'interfaceOnly'));
    finally
      mJson.Free;
    end;
  finally
    mGraph.Free;
  end;
end;

procedure TMcpDependencyToolsTests.UnknownUnitAndDirections;
var
  mIndex: ISymbolIndex;
  mGraph: TUsesGraphService;
  mDirection: TMcpUsesDirection;
begin
  mIndex := FixtureIndex;
  mGraph := GraphOf(mIndex);
  try
    Assert.IsTrue(Pos('Unit Vcl.Forms steht nicht im Uses-Graphen', ReportOf(mGraph, 'Vcl.Forms',
      TMcpUsesDirection.Both, False, False)) > 0);
    Assert.IsTrue(TMcpDependencyTools.ParseDirection('', mDirection));
    Assert.AreEqual<TMcpUsesDirection>(TMcpUsesDirection.Both, mDirection);
    Assert.IsTrue(TMcpDependencyTools.ParseDirection('usedBy', mDirection));
    Assert.AreEqual<TMcpUsesDirection>(TMcpUsesDirection.UsedBy, mDirection);
    Assert.IsTrue(TMcpDependencyTools.ParseDirection('uses', mDirection));
    Assert.AreEqual<TMcpUsesDirection>(TMcpUsesDirection.Uses_, mDirection);
    Assert.IsFalse(TMcpDependencyTools.ParseDirection('rauf', mDirection));
  finally
    mGraph.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpDependencyToolsTests);

end.
