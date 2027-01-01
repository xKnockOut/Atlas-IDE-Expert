unit Adapters.Mcp.AffectedTests.Tests;

// Tests für den Host-Adapter zwischen get_affected_tests und dem Host: Mit tests.affected = false, unbekanntem
// Format und ohne Arbeitskopie kommt der Grund statt eines Berichts. Mit units (#4053) die Testunits über den
// Uses-Graphen ohne Versionsverwaltung, auch als fpclist.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract;

type
  [TestFixture]
  TMcpAffectedTestsAdapterTests = class
  private
    FFolder: string;
    function Report(const ASettings: TServerSettings; const AFormat: string; out AError: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffGivesReason;
    [Test]
    procedure UnknownFormatGivesChoice;
    [Test]
    procedure WithoutWorkingCopyGivesReason;
    [Test]
    procedure UnitsNeedNoWorkingCopy;
    [Test]
    procedure UnknownUnitGivesReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Architecture.UsesGraph.Tests,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Semantics.Impact,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.Workspace,
  Adapters.Mcp.AffectedTests,
  Core.AffectedTests,
  Core.VersionControlChanges,
  Atlas.Tests.McpWorkspace,
  Atlas.Tests.TempFolder,
  Shell.Composition.Platform,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Architecture.Contract;

function PlatformAccess: TCoreVcsAccess;
begin
  Result := TShellPlatformAdapters.VcsAccess(nil);
end;

function DefaultImpactOptions(const AUri: string): TImpactOptions;
begin
  Result := TImpactOptions.Default;
end;

{ TMcpAffectedTestsAdapterTests }

procedure TMcpAffectedTestsAdapterTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-McpAffected-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TMcpAffectedTestsAdapterTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

function TMcpAffectedTestsAdapterTests.Report(const ASettings: TServerSettings; const AFormat: string;
  out AError: string): Boolean;
var
  mWorkspace: IMcpWorkspace;
  mTests: IMcpAffectedTests;
  mQuery: TMcpAffectedQuery;
  mText: string;
begin
  mWorkspace := TFakeMcpWorkspace.Create(ASettings);
  mTests := TMcpAffectedTestsAdapter.New(mWorkspace, PlatformAccess, DefaultImpactOptions, nil);
  mQuery := Default(TMcpAffectedQuery);
  mQuery.Root := FFolder;
  mQuery.IncludeUncommitted := True;
  mQuery.Format := AFormat;
  Result := mTests.Report(mQuery, mText, AError);
  Assert.AreEqual('', mText, 'kein Bericht');
end;

procedure TMcpAffectedTestsAdapterTests.OffGivesReason;
var
  mSettings: TServerSettings;
  mError: string;
  mTests: TTestsSettings;
begin
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := False;
  mTests.StoreIn(mSettings);
  Assert.IsFalse(Report(mSettings, '', mError));
  Assert.AreEqual(TCoreAffectedTests.OffMessage, mError);
end;

procedure TMcpAffectedTestsAdapterTests.UnknownFormatGivesChoice;
var
  mSettings: TServerSettings;
  mError: string;
  mTests: TTestsSettings;
begin
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := True;
  mTests.StoreIn(mSettings);
  Assert.IsFalse(Report(mSettings, 'xml', mError));
  Assert.Contains(mError, 'dunitx');
end;

procedure TMcpAffectedTestsAdapterTests.WithoutWorkingCopyGivesReason;
var
  mSettings: TServerSettings;
  mError: string;
  mTests: TTestsSettings;
begin
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := True;
  mTests.StoreIn(mSettings);
  Assert.IsFalse(Report(mSettings, 'json', mError));
  Assert.Contains(mError, 'SVN');
end;

/// <summary>get_affected_tests mit units über einen Uses-Graphen mit Kasse und Kasse.Tests.</summary>
function UnitsReport(const ARoot, AFormat: string; const AUnits: TArray<string>; out AText, AError: string): Boolean;
var
  mSettings: TServerSettings;
  mIndex: ISymbolIndex;
  mGraph: TUsesGraphService;
  mQuery: TMcpAffectedQuery;
  mTests: TTestsSettings;
begin
  mSettings := TServerSettings.Default;
  mTests := TTestsSettings.From(mSettings);
  mTests.Affected := True;
  mTests.StoreIn(mSettings);
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(UsesUnit('Kasse', nil, nil));
  mIndex.AddUnit(UsesUnit('Kasse.Tests', nil, ['Kasse']));
  mGraph := TUsesGraphService.Create(mIndex, TUsesGraphOptions.Default);
  try
    mQuery := Default(TMcpAffectedQuery);
    mQuery.Root := ARoot;
    mQuery.Units := AUnits;
    mQuery.Format := AFormat;
    Result := TMcpAffectedTestsAdapter.New(TFakeMcpWorkspace.Create(mSettings), PlatformAccess, DefaultImpactOptions,
      mGraph).Report(mQuery, AText, AError);
  finally
    mGraph.Free;
  end;
end;

procedure TMcpAffectedTestsAdapterTests.UnitsNeedNoWorkingCopy;
var
  mText, mError: string;
begin
  Assert.IsTrue(UnitsReport(FFolder, 'fpclist', ['Kasse'], mText, mError), mError);
  Assert.Contains(mText, sLineBreak + 'Kasse.Tests' + sLineBreak);
  Assert.IsTrue(UnitsReport(FFolder, 'dunitx', ['Kasse'], mText, mError), mError);
  Assert.AreEqual('--run:Kasse.Tests', mText);
end;

procedure TMcpAffectedTestsAdapterTests.UnknownUnitGivesReason;
var
  mText, mError: string;
begin
  Assert.IsFalse(UnitsReport(FFolder, 'text', ['Fehlt'], mText, mError));
  Assert.Contains(mError, 'Fehlt');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpAffectedTestsAdapterTests);

end.
