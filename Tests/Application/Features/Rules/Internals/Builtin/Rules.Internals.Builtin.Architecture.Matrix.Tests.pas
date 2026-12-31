unit Rules.Internals.Builtin.Architecture.Matrix.Tests;

// Tests der Rollenmatrix: Einordnung einer Unit nach Name, erlaubte Importe und Beschreibung. MatrixCasesFromFile
// prüft gegen Tests/Data/Architecture/role-imports.json, dieselbe Fallliste wie
// Tools/Check-PackageDependencies.ps1 -SelfTest.

interface

uses
  DUnitX.TestFramework,
  Rules.Internals.Builtin.Architecture.Matrix;

type
  [TestFixture]
  TArchitectureMatrixTests = class
  public
    [Test]
    procedure ClassifiesFeatureRoles;
    [Test]
    procedure ClassifiesLongestPrefix;
    [Test]
    procedure ClassifiesHostAndExternal;
    [Test]
    procedure ClassifiesHostedFeature;
    [Test]
    procedure ClassifiesFrameworkFolder;
    [Test]
    procedure PlatformAsHostRoleStaysValid;
    [Test]
    procedure ClassifiesRoleAfterThing;
    [Test]
    procedure ClassifiesNesting;
    [Test]
    procedure FindsCommonCarrier;
    [Test]
    procedure MatrixCasesFromFile;
    [Test]
    procedure DescribesOwnAndForeign;
    [Test]
    procedure DescribesNestedAndHostRoles;
    [Test]
    procedure ClassifiesDomainPackage;
    [Test]
    procedure DescribesDomainPackage;
  end;

const
  // Schlüssel der Optionen eines Fachcode-Packages, auch für die Tests der Regel.
  cDomainKeys = '"prefixes": ["Atlas.Plugin", "Atlas.IDE.Base", "Atlas.IDE.Modul", "Atlas.IDE.Andere"], ' +
    '"domainPackages": ["Atlas.IDE.Base", "Atlas.IDE.Modul", "Atlas.IDE.Andere"], "basePackage": "Atlas.IDE.Base", ' +
    '"frameworks": ["Vcl", "ToolsAPI"]';

/// <summary>Optionen aus cDomainKeys.</summary>
function DomainOptions: TRoleImportOptions;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Rules.Internals.Builtin.Architecture,
  Atlas.Tests.Files;

const
  cPrefixes: array[0..7] of string = ('Atlas.Text', 'Atlas.WinBase', 'Atlas.Common', 'Atlas.Windows', 'Atlas.Linux',
    'Atlas.Core', 'Atlas.UI', 'Atlas.IDE');

function PrefixList: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cPrefixes));
  for mIndex := 0 to High(cPrefixes) do
  begin
    Result[mIndex] := cPrefixes[mIndex];
  end;
end;

function Classify(const AName: string): TArchitectureUnit;
begin
  Result := TArchitectureMatrix.Classify(AName, PrefixList, TArchitectureMatrix.DefaultHostRoles, ['Gamma']);
end;

function DomainOptions: TRoleImportOptions;
begin
  Result := TRoleImportRule.ParseOptions('{ ' + cDomainKeys + ' }');
end;

{ TArchitectureMatrixTests }

procedure TArchitectureMatrixTests.ClassifiesFeatureRoles;
var
  U: TArchitectureUnit;
begin
  U := Classify('Atlas.Common.Logging.Providers.StreamSink');
  Assert.AreEqual('Atlas.Common', U.Artefact);
  Assert.AreEqual('Logging', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(U.Role));
  Assert.AreEqual(Ord(TArchitectureRole.Contract), Ord(Classify('Atlas.Common.Logging.Contract').Role));
  U := Classify('Atlas.Common.Rules.Builtin.Architecture');
  Assert.AreEqual('Rules', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Root), Ord(U.Role));
  Assert.AreEqual(Ord(TArchitectureRole.Internals), Ord(Classify('Atlas.Core.Completion.Internals.Async').Role));
  U := Classify('Atlas.Text.Lines');
  Assert.AreEqual('Lines', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Root), Ord(U.Role));
end;

procedure TArchitectureMatrixTests.ClassifiesLongestPrefix;
var
  U: TArchitectureUnit;
begin
  U := TArchitectureMatrix.Classify('Atlas.Core.Lsp.Session', ['Atlas', 'Atlas.Core'], nil, nil);
  Assert.AreEqual('Atlas.Core', U.Artefact);
  Assert.AreEqual('Lsp', U.Feature);
  // Präfix nur an Segmentgrenzen: Atlas.Common ist nicht Atlas.Co + mmon.
  U := TArchitectureMatrix.Classify('Atlas.Common.Lsp.Hover', ['Atlas.Co'], nil, nil);
  Assert.IsFalse(U.Known);
end;

procedure TArchitectureMatrixTests.ClassifiesHostedFeature;
var
  U: TArchitectureUnit;
begin
  // Hosted-Feature der Anwendung: kein Präfix, das erste Segment ist das Feature (docs/Architektur.md, „Fachcode des
  // Servers als Hosted-Features“).
  U := Classify('Gamma.Providers.Cache.Contract');
  Assert.IsTrue(U.Hosted);
  Assert.AreEqual('', U.Artefact);
  Assert.AreEqual('Gamma', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(U.Role));
  Assert.IsTrue(U.IsContract, 'Sub-Contract');
  Assert.AreEqual(Ord(TArchitectureRole.Root), Ord(Classify('Gamma.Session').Role));
  Assert.IsFalse(Classify('Gamma').Known, 'ohne Punkt keine Unit eines Features');
  Assert.IsFalse(Classify('Shell.Composition').Hosted);
  Assert.IsFalse(Classify('Atlas.Common.Logging.Contract').Hosted);
end;

procedure TArchitectureMatrixTests.ClassifiesHostAndExternal;
var
  U: TArchitectureUnit;
begin
  U := Classify('Shell.Composition');
  Assert.AreEqual(Ord(TArchitectureRole.Host), Ord(U.Role));
  Assert.AreEqual('Shell', U.Feature);
  Assert.IsFalse(Classify('System.SysUtils').Known);
  Assert.IsFalse(Classify('Vcl.Forms').Known);
  Assert.IsFalse(Classify('Setup.Core.Plan').Known);
  Assert.IsFalse(Classify('Shell').Known, 'ohne Punkt keine Host-Unit');
end;

procedure TArchitectureMatrixTests.ClassifiesRoleAfterThing;
var
  U: TArchitectureUnit;
begin
  U := Classify('Atlas.Common.Testing.AffectedTests.Contract');
  Assert.AreEqual('Testing', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Contract), Ord(U.Role));
  Assert.IsTrue(U.IsContract);
  U := Classify('Atlas.UI.Tracker.IssueFrame.Contract');
  Assert.AreEqual('Tracker', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Contract), Ord(U.Role));
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(Classify('Atlas.Common.Lsp.Group.Providers.Store').Role));
  Assert.IsFalse(Classify('Atlas.Common.Lsp.Group.Providers.Store').IsContract);
  U := Classify('Atlas.WinBase.Files.Internals.Handles');
  Assert.AreEqual('Atlas.WinBase', U.Artefact, 'Atlas.WinBase hat eigene Rollen');
  Assert.AreEqual(Ord(TArchitectureRole.Internals), Ord(U.Role));
  Assert.AreEqual('Atlas.Linux', Classify('Atlas.Linux.Console.Adapters.Stream').Artefact);
end;

procedure TArchitectureMatrixTests.ClassifiesNesting;
var
  U: TArchitectureUnit;
begin
  U := Classify('Atlas.Common.Server.Providers.Cache.Internals.Store');
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(U.Role));
  Assert.AreEqual(2, Integer(Length(U.Positions)));
  Assert.AreEqual(1, U.Positions[0]);
  Assert.AreEqual(3, U.Positions[1]);
  Assert.AreEqual(Ord(TArchitectureRole.Internals), Ord(U.Roles[1]));
  U := Classify('Atlas.Common.Server.Providers.Cache.Contract');
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(U.Role));
  Assert.IsTrue(U.IsContract, 'Sub-Contract');
  // Keine Wiederholung: Providers.Cache.Providers.Store ist Providers.Cache.Store.
  Assert.AreEqual(1, Integer(Length(Classify('Atlas.Common.Server.Providers.Cache.Providers.Store').Positions)));
  // Zwei Rollenbezeichner hintereinander: Träger ist Feature.Composition.
  U := Classify('Atlas.IDE.Tracker.Composition.Adapters');
  Assert.AreEqual(Ord(TArchitectureRole.Composition), Ord(U.Role));
  Assert.AreEqual(2, U.Positions[1]);
end;

procedure TArchitectureMatrixTests.FindsCommonCarrier;
var
  mCache: TArchitectureUnit;
begin
  mCache := Classify('Atlas.Common.Server.Providers.Cache');
  Assert.AreEqual(3, TArchitectureMatrix.CarrierLength(mCache, Classify('Atlas.Common.Server.Providers.Cache.Store')));
  Assert.AreEqual(3, TArchitectureMatrix.CarrierLength(Classify('Atlas.Common.Server.Providers.Cache.Contract'),
    Classify('Atlas.Common.Server.Providers.Cache.Internals.Store')));
  Assert.AreEqual(1, TArchitectureMatrix.CarrierLength(mCache, mCache), 'ein Name ist nicht sein eigener Träger');
  Assert.AreEqual(1, TArchitectureMatrix.CarrierLength(Classify('Atlas.Common.Server.Providers.User'),
    Classify('Atlas.Common.Server.Providers.Cache.Internals.Store')));
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(TArchitectureMatrix.SourceRights(
    Classify('Atlas.Common.Server.Providers.Cache.Internals.Store'), 1)), 'Struktur erbt die Rechte des Trägers');
  Assert.AreEqual(Ord(TArchitectureRole.Contract), Ord(TArchitectureMatrix.SourceRights(
    Classify('Atlas.Common.Server.Providers.Cache.Contract'), 1)), 'Sub-Contract nur mit Contract-Rechten');
  Assert.AreEqual(Ord(TArchitectureViewKind.SubContract), Ord(TArchitectureMatrix.TargetView(
    Classify('Atlas.Common.Server.Providers.Cache.Contract'), 1).Kind));
end;

procedure TArchitectureMatrixTests.ClassifiesFrameworkFolder;
var
  U: TArchitectureUnit;
begin
  // Sammelordner der Anwendung und eines Fachcode-Packages; Platform ist der frühere Name.
  U := TArchitectureMatrix.Classify('Framework.Server.Providers.Pipe', DomainOptions);
  Assert.IsTrue(U.InHost);
  Assert.IsTrue(U.InsideHost);
  Assert.IsFalse(U.Hosted);
  Assert.AreEqual('Framework', U.Artefact);
  Assert.AreEqual('Server', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Providers), Ord(U.Role));
  U := TArchitectureMatrix.Classify('Atlas.IDE.Modul.Platform.Cache.Store', DomainOptions);
  Assert.IsTrue(U.InHost);
  Assert.AreEqual('Atlas.IDE.Modul', U.Package);
  Assert.AreEqual('Cache', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Root), Ord(U.Role));
  // Dasselbe Wort im Namen eines Framework-Packages ist ein gewöhnliches Feature.
  U := TArchitectureMatrix.Classify('Atlas.Plugin.Framework.Contract', DomainOptions);
  Assert.IsFalse(U.InHost);
  Assert.IsFalse(U.InsideHost);
  Assert.AreEqual('Framework', U.Feature);
end;

procedure TArchitectureMatrixTests.PlatformAsHostRoleStaysValid;
var
  mOptions: TRoleImportOptions;
begin
  // Bestehende Konfigurationen nennen Platform noch als Host-Rolle; eingeordnet wird es als Framework-Feature.
  mOptions := TRoleImportRule.ParseOptions(
    '{ "prefixes": ["X"], "hostRoles": ["Foundation", "Core", "Shell", "Adapters", "Platform"] }');
  Assert.IsTrue(TArchitectureMatrix.Classify('Framework.Server.Pipe', mOptions).InHost);
  Assert.IsTrue(TArchitectureMatrix.Allowed(TArchitectureMatrix.Classify('Core.Run', mOptions),
    TArchitectureMatrix.Classify('Framework.Server.Pipe', mOptions)));
  Assert.IsFalse(TArchitectureMatrix.Allowed(TArchitectureMatrix.Classify('Framework.Server.Pipe', mOptions),
    TArchitectureMatrix.Classify('Core.Run', mOptions)));
end;

procedure TArchitectureMatrixTests.MatrixCasesFromFile;
var
  mFileName, mText: string;
  mRoot: TJSONValue;
  mData: TJSONObject;
  mItem: TJSONValue;
  mCase_: TJSONObject;
  mOptions: TRoleImportOptions;
  mSource, mTarget: TArchitectureUnit;
  mCount: Integer;
begin
  mFileName := TTestData.Path(TPath.Combine('Data', TPath.Combine('Architecture', 'role-imports.json')));
  Assert.AreNotEqual('', mFileName, 'Tests\Data\Architecture\role-imports.json nicht gefunden');
  mText := TFile.ReadAllText(mFileName, TEncoding.UTF8);
  // Dieselben Schlüssel wie die Optionen der Regel in atlas.json.
  mOptions := TRoleImportRule.ParseOptions(mText);
  mRoot := TJSONObject.ParseJSONValue(mText);
  try
    Assert.IsTrue(mRoot is TJSONObject);
    mData := TJSONObject(mRoot);
    mCount := 0;
    for mItem in mData.GetValue<TJSONArray>('cases') do
    begin
      mCase_ := mItem as TJSONObject;
      mSource := TArchitectureMatrix.Classify(mCase_.GetValue<string>('from'), mOptions);
      mTarget := TArchitectureMatrix.Classify(mCase_.GetValue<string>('to'), mOptions);
      Assert.AreEqual(mCase_.GetValue<Boolean>('allowed'), TArchitectureMatrix.Allowed(mSource, mTarget),
        mCase_.GetValue<string>('from') + ' -> ' + mCase_.GetValue<string>('to'));
      Inc(mCount);
    end;
    Assert.IsTrue(mCount > 740, 'Fallliste unvollständig');
  finally
    mRoot.Free;
  end;
end;

procedure TArchitectureMatrixTests.DescribesOwnAndForeign;
begin
  Assert.AreEqual('fremde Providers aus Root', TArchitectureMatrix.Describe(Classify('Atlas.IDE.Undo.Changes'),
    Classify('Atlas.Core.Undo.Providers.FileStore')));
  Assert.AreEqual('eigene Providers aus Contract', TArchitectureMatrix.Describe(
    Classify('Atlas.Common.Logging.Contract'), Classify('Atlas.Common.Logging.Providers.Logger')));
end;

procedure TArchitectureMatrixTests.DescribesNestedAndHostRoles;
begin
  Assert.AreEqual('eigene Sub-Contract aus Root', TArchitectureMatrix.Describe(Classify('Atlas.Common.Server.Sache'),
    Classify('Atlas.Common.Server.Providers.Cache.Contract')));
  Assert.AreEqual('eigene Internals einer Struktur aus Providers', TArchitectureMatrix.Describe(
    Classify('Atlas.Common.Server.Providers.User'), Classify('Atlas.Common.Server.Providers.Cache.Internals.X')));
  Assert.AreEqual('eigene verschachtelte Composition aus Root', TArchitectureMatrix.Describe(
    Classify('Atlas.IDE.Tracker.Sache'), Classify('Atlas.IDE.Tracker.Composition.Adapters')));
  Assert.AreEqual('eigene Adapters aus Root', TArchitectureMatrix.Describe(Classify('Atlas.IDE.Tracker.Composition'),
    Classify('Atlas.IDE.Tracker.Composition.Adapters')), 'innen relativ zum Träger Composition');
  Assert.AreEqual('fremde Providers aus Host-Core', TArchitectureMatrix.Describe(Classify('Core.Settings'),
    Classify('Atlas.Common.Logging.Providers.Logger')));
  Assert.AreEqual('fremde Host-Shell aus Host-Core', TArchitectureMatrix.Describe(Classify('Core.Settings'),
    Classify('Shell.Main')));
end;

procedure TArchitectureMatrixTests.ClassifiesDomainPackage;
var
  U: TArchitectureUnit;
begin
  // Host-Rolle im Fachcode-Package (docs/Architektur.md, „Importregeln“).
  U := TArchitectureMatrix.Classify('Atlas.IDE.Modul.Shell.Composition', DomainOptions);
  Assert.AreEqual(Ord(TArchitectureRole.Host), Ord(U.Role));
  Assert.AreEqual('Shell', U.Feature);
  Assert.AreEqual('Atlas.IDE.Modul', U.Package);
  Assert.AreEqual('Atlas.IDE.Base', U.BasePackage);
  Assert.IsFalse(U.Hosted);
  // Hosted-Feature des Packages, Rolle wie bei jedem Feature.
  U := TArchitectureMatrix.Classify('Atlas.IDE.Modul.Topics.Hosting.Pages', DomainOptions);
  Assert.IsTrue(U.Hosted);
  Assert.AreEqual('Atlas.IDE.Modul', U.Artefact);
  Assert.AreEqual('Topics', U.Feature);
  Assert.AreEqual(Ord(TArchitectureRole.Hosting), Ord(U.Role));
  // Feature eines Framework-Packages und Framework des Hosts.
  U := TArchitectureMatrix.Classify('Atlas.Plugin.Files.Watcher', DomainOptions);
  Assert.AreEqual('', U.Package);
  Assert.IsFalse(U.Hosted);
  U := TArchitectureMatrix.Classify('ToolsAPI.Editor', DomainOptions);
  Assert.IsTrue(U.Framework);
  Assert.IsFalse(U.Known);
  Assert.IsFalse(TArchitectureMatrix.Classify('VclTee.Chart', DomainOptions).Framework);
end;

procedure TArchitectureMatrixTests.DescribesDomainPackage;
var
  mSource: TArchitectureUnit;

  function DescribeTarget(const ATarget: string): string;
  begin
    Result := TArchitectureMatrix.Describe(mSource, TArchitectureMatrix.Classify(ATarget, DomainOptions));
  end;

begin
  mSource := TArchitectureMatrix.Classify('Atlas.IDE.Modul.Topics.Links', DomainOptions);
  Assert.AreEqual('Framework aus Root; nur Hosting, Host-Rollen und Framework-Packages binden es ein', DescribeTarget('Vcl.Forms'));
  Assert.AreEqual('Fachcode-Package Atlas.IDE.Andere aus Root', DescribeTarget('Atlas.IDE.Andere.Topics.Contract'));
  Assert.AreEqual('fremdes Hosted-Feature Atlas.IDE.Base.Settings aus Root',
    DescribeTarget('Atlas.IDE.Base.Settings.Contract'));
  Assert.AreEqual('fremdes Hosted-Feature Atlas.IDE.Modul.Pages aus Root', DescribeTarget('Atlas.IDE.Modul.Pages.Contract'));
  Assert.AreEqual('fremde Host-Core aus Root', DescribeTarget('Atlas.IDE.Base.Core.Probe'));
  mSource := TArchitectureMatrix.Classify('Atlas.IDE.Modul.Core.Run', DomainOptions);
  Assert.AreEqual('fremde Host-Shell aus Host-Core', DescribeTarget('Atlas.IDE.Base.Shell.Register'));
  mSource := TArchitectureMatrix.Classify('Atlas.Plugin.Files.Watcher', DomainOptions);
  Assert.AreEqual('Fachcode-Package Atlas.IDE.Base aus Root', DescribeTarget('Atlas.IDE.Base.Foundation.Probe'));
end;

initialization
  TDUnitX.RegisterTestFixture(TArchitectureMatrixTests);

end.
