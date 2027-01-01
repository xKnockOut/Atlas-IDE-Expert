/// <summary>Tests von Core.AffectedTests.</summary>
unit Core.AffectedTests.Tests;

// Tests für die Host-Rolle der betroffenen Tests (#1353): Testprogramme unter den Projektdateien, Testunits aus
// Muster und uses, Abschalten über tests.affected. Die Zuordnung und Verfolgung testet
// Atlas.Common.Testing.AffectedTests.Tests, das Holen des Unterschieds Core.VersionControlChanges.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreAffectedTestsTests = class
  public
    [Test]
    procedure TestProgramsAreDUnitXMainFiles;
    [Test]
    procedure TestScopeJoinsAllPrograms;
    [Test]
    procedure SwitchedOffRaises;
    /// <summary>#1775: Tests beim Speichern zählen nur die gespeicherten Dateien.</summary>
    [Test]
    procedure OnlyFilesKeepsTheSavedOnes;
    /// <summary>Gesucht ist ein Test mit demselben Namen, aus der gesuchten Fixture oder zum gesuchten Testfall, ohne
    /// Rücksicht auf Groß-/Kleinschreibung; ein gemeinsamer Anfang genügt nicht.</summary>
    [Test]
    [TestCase('Gleich', 'U.F.M,u.f.m,True')]
    [TestCase('Fixture', 'U.F.M,U.F,True')]
    [TestCase('Testfall', 'U.F.M,U.F.M.Null,True')]
    [TestCase('GleicherAnfang', 'U.F.Mehr,U.F.M,False')]
    [TestCase('Anderer', 'U.F.M,U.G.M,False')]
    procedure IsWantedMatchesTestFixtureAndCase(const ATest, AWanted: string; AExpected: Boolean);
    /// <summary>#1775: SinceCommit vergleicht ohne eigene Basis mit HEAD; eine eigene Basis gilt weiter.</summary>
    [Test]
    procedure SinceCommitComparesWithHead;
    /// <summary>#4053: Testunits zu Units über den Uses-Graphen, Pfade relativ zum Arbeitsordner.</summary>
    [Test]
    procedure UnitsFollowTheUsesGraph;
    [Test]
    procedure UnknownUnitsGiveReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Testing.AffectedTests.Types,
  Core.AffectedTests,
  Core.VersionControlChanges,
  Atlas.Common.Semantics.References,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Architecture.Contract;

const
  cTestProgram =
    'program Tests;'#10 +
    'uses'#10 +
    '  DUnitX.TestFramework,'#10 +
    '  Kasse.Tests in ''Kasse.Tests.pas'';'#10 +
    'begin'#10 +
    'end.';
  cOtherTestProgram =
    'program Mehr;'#10 +
    'uses'#10 +
    '  DUnitX.TestFramework,'#10 +
    '  Pruefung.Spezial in ''Pruefung.Spezial.pas'';'#10 +
    'begin'#10 +
    'end.';
  cApplication =
    'program App;'#10 +
    'uses'#10 +
    '  Vcl.Forms;'#10 +
    'begin'#10 +
    'end.';

function ReadText: TReferenceReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      if SameText(ExtractFileName(AFileName), 'Tests.dpr') then
      begin
        AText := cTestProgram;
      end
      else if SameText(ExtractFileName(AFileName), 'Mehr.dpr') then
      begin
        AText := cOtherTestProgram;
      end
      else if SameText(ExtractFileName(AFileName), 'App.dpr') then
      begin
        AText := cApplication;
      end
      else
      begin
        AText := '';
      end;
      Result := AText <> '';
    end;
end;

{ TCoreAffectedTestsTests }

procedure TCoreAffectedTestsTests.TestProgramsAreDUnitXMainFiles;
var
  mPrograms: TArray<string>;
begin
  mPrograms := TCoreAffectedTests.TestPrograms(TArray<string>.Create('C:\P\App.dpr', 'C:\P\Tests.dpr',
    'C:\P\Kasse.pas', 'C:\P\Fehlt.dpr'), ReadText());
  Assert.AreEqual(1, Integer(Length(mPrograms)));
  Assert.AreEqual('C:\P\Tests.dpr', mPrograms[0]);
end;

procedure TCoreAffectedTestsTests.TestScopeJoinsAllPrograms;
var
  mScope: TImpactTestScope;
begin
  mScope := TCoreAffectedTests.TestScope('{unit}.Tests', TArray<string>.Create('C:\P\Tests.dpr', 'C:\P\Mehr.dpr'),
    ReadText());
  Assert.IsTrue(mScope.Contains('Kasse.Tests'));
  // Nicht nach dem Muster benannt, aber im zweiten Testprogramm eingebunden.
  Assert.IsTrue(mScope.Contains('Pruefung.Spezial'));
  Assert.IsFalse(mScope.Contains('Kasse'));
end;

procedure TCoreAffectedTestsTests.SwitchedOffRaises;
var
  mSettings: TServerSettings;
  mQuery: TCoreAffectedQuery;
  mRequest: TAffectedRequest;
  mMessage: string;
  mTests: TTestsSettings;
begin
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := False;
  mTests.StoreIn(mSettings);
  mQuery := Default(TCoreAffectedQuery);
  mRequest := Default(TAffectedRequest);
  mMessage := '';
  try
    // Vor jedem Aufruf von git oder svn: Prozess, Index und Resolver bleiben unbenutzt.
    TCoreAffectedTests.Run(Default(TCoreVcsAccess), mSettings, mQuery,
      TCoreAffectedSources.New(nil, nil, ReadText(), nil), mRequest, nil);
  except
    on E: EAffectedTestsOff do
      mMessage := E.Message;
  end;
  Assert.AreEqual(TCoreAffectedTests.OffMessage, mMessage);
end;

function Input(const AFileName: string): TAffectedInput;
begin
  Result := Default(TAffectedInput);
  Result.FileName := AFileName;
end;

procedure TCoreAffectedTestsTests.IsWantedMatchesTestFixtureAndCase(const ATest, AWanted: string;
  AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TCoreAffectedTests.IsWanted(ATest, ['X.Y', AWanted]));
end;

procedure TCoreAffectedTestsTests.OnlyFilesKeepsTheSavedOnes;
var
  mInputs, mKept: TArray<TAffectedInput>;
begin
  mInputs := [Input('C:\Src\Kasse.pas'), Input('C:\Src\Lager.pas'), Input('C:\Src\Kasse.dfm')];
  mKept := TCoreAffectedTests.OnlyFiles(mInputs, ['c:/src/kasse.pas', 'C:\Src\Kasse.dfm']);
  Assert.AreEqual(2, Integer(Length(mKept)));
  Assert.AreEqual('C:\Src\Kasse.pas', mKept[0].FileName);
  Assert.AreEqual('C:\Src\Kasse.dfm', mKept[1].FileName);
  Assert.AreEqual(3, Integer(Length(TCoreAffectedTests.OnlyFiles(mInputs, nil))), 'ohne Dateien alle');
  Assert.AreEqual(0, Integer(Length(TCoreAffectedTests.OnlyFiles(mInputs, ['C:\Src\Neu.pas']))),
    'ungeändert: nichts');
  mInputs := nil;
  mKept := nil;
end;

procedure TCoreAffectedTestsTests.SinceCommitComparesWithHead;
var
  mQuery: TCoreAffectedQuery;
begin
  mQuery := Default(TCoreAffectedQuery);
  Assert.AreEqual('main', TCoreAffectedTests.RefOf(mQuery), 'Vorgabe: Merge-Base mit main');
  mQuery.SinceCommit := True;
  Assert.AreEqual('HEAD', TCoreAffectedTests.RefOf(mQuery));
  mQuery.Base := 'develop';
  Assert.AreEqual('develop', TCoreAffectedTests.RefOf(mQuery), 'eigene Basis gilt');
end;

/// <summary>Uses-Graph mit Kasse, Kasse.Tests und Lager.</summary>
function NewUsesGraph: TUsesGraphService;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UsesUnit('Kasse', nil, nil));
  mIndex.AddUnit(UsesUnit('Kasse.Tests', nil, ['Kasse']));
  mIndex.AddUnit(UsesUnit('Lager', nil, nil));
  Result := TUsesGraphService.Create(mIndex, TUsesGraphOptions.Default);
end;

procedure TCoreAffectedTestsTests.UnitsFollowTheUsesGraph;
var
  mGraph: TUsesGraphService;
  mFound: TAffectedResult;
  mError: string;
begin
  mGraph := NewUsesGraph;
  try
    Assert.IsTrue(TCoreAffectedTests.ForUnits(mGraph, ['Kasse.pas', 'Lager'], 0, 'C:\Projekt',
      TImpactTestScope.FromProgram('{unit}.Tests', ''), mFound, mError), mError);
  finally
    mGraph.Free;
  end;
  Assert.AreEqual(1, Integer(Length(mFound.Tests)));
  Assert.AreEqual('Kasse.Tests', mFound.Tests[0].Name);
  Assert.AreEqual('Kasse.pas,Lager', string.Join(',', mFound.Units));
end;

procedure TCoreAffectedTestsTests.UnknownUnitsGiveReason;
var
  mGraph: TUsesGraphService;
  mFound: TAffectedResult;
  mError: string;
begin
  mGraph := NewUsesGraph;
  try
    Assert.IsFalse(TCoreAffectedTests.ForUnits(mGraph, ['Fehlt', 'Kasse', 'Weg'], 1, 'C:\Projekt',
      TImpactTestScope.FromProgram('{unit}.Tests', ''), mFound, mError));
  finally
    mGraph.Free;
  end;
  Assert.Contains(mError, 'Fehlt, Weg');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreAffectedTestsTests);

end.
