unit Adapters.Mcp.UnitDependencies.Tests;

// Abhängigkeiten einer Unit aus dem Uses-Graphen für get_unit_dependencies (#64): Richtungen, Hüllen, Zyklen und
// unbekannte Units.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Architecture.UsesService,
  Mcp.Contract.UnitDependencies;

type
  [TestFixture]
  TMcpUnitDependenciesAdapterTests = class
  private
    FGraph: TUsesGraphService;
    FSource: IMcpUnitDependencies;
    /// <summary>Abhängigkeiten von AUnit; der Test scheitert, wenn sie fehlt.</summary>
    function Read(const AUnit: string; ADirection: TMcpUsesDirection; ATransitive: Boolean): TMcpUnitDependencies;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>uses und Nutzer mit dem Abschnitt, in dem der Eintrag steht.</summary>
    [Test]
    procedure NamesSectionOfEachEntry;
    /// <summary>Nur die gefragte Richtung ist gefüllt, Hüllen nur mit Transitive.</summary>
    [Test]
    procedure FillsOnlyWantedLists;
    /// <summary>Ein Zyklus nur über interface-uses ist als solcher markiert und geht zurück zur Unit.</summary>
    [Test]
    procedure MarksInterfaceCycle;
    /// <summary>Unit über ihren Pfad; eine unbekannte liefert False.</summary>
    [Test]
    procedure FindsByPathOnlyKnownUnits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Architecture.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Adapters.Mcp.UnitDependencies;

const
  cBaseFile = 'C:\P\Basis.pas';

/// <summary>Mitte und Oben nutzen einander im interface-Teil, Mitte nutzt Basis im implementation-Teil.</summary>
function FixtureIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText('unit Basis;'#10'interface'#10'implementation'#10'end.', cBaseFile, nil,
    nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText('unit Mitte;'#10'interface'#10'uses'#10'  Oben;'#10'implementation'#10 +
    'uses'#10'  Basis;'#10'end.', 'C:\P\Mitte.pas', nil, nil, True));
  Result.AddUnit(TIndexExtractor.ExtractText('unit Oben;'#10'interface'#10'uses'#10'  Mitte;'#10'implementation'#10 +
    'end.', 'C:\P\Oben.pas', nil, nil, True));
end;

{ TMcpUnitDependenciesAdapterTests }

procedure TMcpUnitDependenciesAdapterTests.Setup;
begin
  FGraph := TUsesGraphService.Create(FixtureIndex, TUsesGraphOptions.Default);
  FSource := TMcpUnitDependenciesAdapter.New(FGraph);
end;

procedure TMcpUnitDependenciesAdapterTests.TearDown;
begin
  FSource := nil;
  FreeAndNil(FGraph);
end;

function TMcpUnitDependenciesAdapterTests.Read(const AUnit: string; ADirection: TMcpUsesDirection;
  ATransitive: Boolean): TMcpUnitDependencies;
var
  mQuery: TMcpUnitDependencyQuery;
begin
  mQuery.UnitName := AUnit;
  mQuery.Direction := ADirection;
  mQuery.Transitive := ATransitive;
  Assert.IsTrue(FSource.TryRead(mQuery, Result), AUnit);
end;

procedure TMcpUnitDependenciesAdapterTests.NamesSectionOfEachEntry;
var
  mFound: TMcpUnitDependencies;
begin
  mFound := Read('Mitte', TMcpUsesDirection.Both, False);
  Assert.AreEqual(2, Integer(Length(mFound.Uses_)));
  Assert.AreEqual('Oben', mFound.Uses_[0].UnitName);
  Assert.IsTrue(mFound.Uses_[0].InInterface, 'Oben steht im interface-Teil');
  Assert.AreEqual('Basis', mFound.Uses_[1].UnitName);
  Assert.IsFalse(mFound.Uses_[1].InInterface, 'Basis steht im implementation-Teil');
  Assert.AreEqual(1, Integer(Length(mFound.UsedBy)));
  Assert.AreEqual('Oben', mFound.UsedBy[0].UnitName);
  Assert.IsTrue(mFound.UsedBy[0].InInterface, 'Oben nutzt Mitte im interface-Teil');
end;

procedure TMcpUnitDependenciesAdapterTests.FillsOnlyWantedLists;
var
  mFound: TMcpUnitDependencies;
begin
  mFound := Read('Oben', TMcpUsesDirection.Uses_, True);
  Assert.AreEqual('Basis,Mitte', string.Join(',', mFound.AllUses));
  Assert.AreEqual(0, Integer(Length(mFound.UsedBy) + Length(mFound.AllUsedBy)));
  mFound := Read('Basis', TMcpUsesDirection.UsedBy, True);
  Assert.AreEqual('Mitte,Oben', string.Join(',', mFound.AllUsedBy));
  Assert.AreEqual(0, Integer(Length(mFound.Uses_) + Length(mFound.AllUses)));
  mFound := Read('Basis', TMcpUsesDirection.Both, False);
  Assert.AreEqual(0, Integer(Length(mFound.AllUses) + Length(mFound.AllUsedBy)));
end;

procedure TMcpUnitDependenciesAdapterTests.MarksInterfaceCycle;
var
  mFound: TMcpUnitDependencies;
begin
  mFound := Read('Mitte', TMcpUsesDirection.Both, False);
  Assert.AreEqual(1, Integer(Length(mFound.Cycles)));
  Assert.AreEqual('Mitte,Oben,Mitte', string.Join(',', mFound.Cycles[0].Path));
  Assert.IsTrue(mFound.Cycles[0].InterfaceOnly);
  mFound := Read('Basis', TMcpUsesDirection.Both, False);
  Assert.AreEqual(0, Integer(Length(mFound.Cycles)));
end;

procedure TMcpUnitDependenciesAdapterTests.FindsByPathOnlyKnownUnits;
var
  mQuery: TMcpUnitDependencyQuery;
  mFound: TMcpUnitDependencies;
begin
  mFound := Read(cBaseFile, TMcpUsesDirection.Both, False);
  Assert.AreEqual('Basis', mFound.UnitName);
  Assert.AreEqual(cBaseFile, mFound.FileName);
  mQuery := Default(TMcpUnitDependencyQuery);
  mQuery.UnitName := 'Vcl.Forms';
  Assert.IsFalse(FSource.TryRead(mQuery, mFound));
  Assert.AreEqual('', mFound.UnitName);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpUnitDependenciesAdapterTests);

end.
