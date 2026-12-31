unit Rules.Internals.Builtin.Architecture.Tests;

// Tests für die Architekturregeln forbidden-uses (#183), architecture-role-import
// und architecture-contract-content. Die Rollenmatrix selbst prüft Architecture.Matrix.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TForbiddenUsesRuleTests = class
  public
    [Test]
    procedure ReportsDeniedUnitByUnitName;
    [Test]
    procedure AllowOverridesDeny;
    [Test]
    procedure MatchesLayerByPath;
    [Test]
    procedure SilentWithoutLayers;
    [Test]
    procedure IgnoresInvalidLayers;
  end;

  [TestFixture]
  TRoleImportRuleTests = class
  public
    [Test]
    procedure ReportsForbiddenImportAtUsesEntry;
    [Test]
    procedure AllowsOwnContractAndForeignRoot;
    [Test]
    procedure SilentWithoutPrefixes;
    [Test]
    procedure ApprovedExceptionIsSilent;
    [Test]
    procedure ApprovedExceptionNeverCoversInternals;
    [Test]
    procedure ChecksImplementationUses;
    [Test]
    procedure ChecksHostedFeature;
    [Test]
    procedure ShellMustNotImportHostedRoot;
    [Test]
    procedure PackageContainsIsNoImport;
    [Test]
    procedure TestUnitIsSilent;
    [Test]
    procedure ParsesOptions;
    [Test]
    procedure ChecksDomainPackage;
  end;

  [TestFixture]
  TContractContentRuleTests = class
  public
    [Test]
    procedure ReportsClassInContract;
    [Test]
    procedure AllowsExceptionsAndInterfaces;
    [Test]
    procedure IgnoresImplementationSection;
    [Test]
    procedure IgnoresNonContractUnit;
    [Test]
    procedure IgnoresTestUnitOfContract;
    [Test]
    procedure ForwardDeclarationIsSilent;
    [Test]
    procedure ApprovedTypeIsSilent;
    [Test]
    procedure ChecksRoleAfterThingAndSubContract;
    [Test]
    procedure ChecksContractOfDomainPackage;
    [Test]
    procedure ChecksFoundationOfBasePackage;
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.Architecture,
  Rules.Internals.Builtin.Architecture.Matrix,
  Rules.Internals.Builtin.Architecture.Matrix.Tests,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cLayerConfig =
    '{ "rules": { "forbidden-uses": { "layers": [' +
    '{ "from": "*.Common.*", "deny": ["Vcl.*", "Winapi.*"], "allow": ["Winapi.Windows"] },' +
    '{ "from": "Source/Windows/**", "deny": ["Vcl.*"] } ] } } }';
  cLayerSource =
    'unit App.Common.Model;'#10 +
    'interface'#10 +
    'uses System.Classes, Vcl.Forms, Winapi.Windows;'#10 +
    'implementation'#10 +
    'uses Winapi.Messages;'#10 +
    'end.';

{ TForbiddenUsesRuleTests }

procedure TForbiddenUsesRuleTests.ReportsDeniedUnitByUnitName;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TForbiddenUsesRule.Create, cLayerSource, cLayerConfig, 'Source/App.Common.Model.pas');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(21, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(30, mFindings[0].Range.EndPos.Character);
  Assert.IsTrue(Pos('Vcl.Forms', mFindings[0].Message) > 0);
  Assert.AreEqual(4, mFindings[1].Range.StartPos.Line);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
end;

procedure TForbiddenUsesRuleTests.AllowOverridesDeny;
var
  mFinding: TRuleFinding;
begin
  for mFinding in TRuleAssert.Findings(TForbiddenUsesRule.Create, cLayerSource, cLayerConfig, 'Source/App.Common.Model.pas') do
  begin
    Assert.AreEqual(0, Pos('Winapi.Windows', mFinding.Message));
  end;
end;

procedure TForbiddenUsesRuleTests.MatchesLayerByPath;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TForbiddenUsesRule.Create,
    'unit Fenster;'#10'interface'#10'uses Vcl.Controls, Winapi.Windows;'#10'implementation'#10'end.', cLayerConfig,
    'Source/Windows/Fenster.pas');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(5, mFindings[0].Range.StartPos.Character);
end;

procedure TForbiddenUsesRuleTests.SilentWithoutLayers;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TForbiddenUsesRule.Create, cLayerSource, '',
    'Source/App.Common.Model.pas'))));
end;

procedure TForbiddenUsesRuleTests.IgnoresInvalidLayers;
var
  mLayers: TArray<TArchitectureLayer>;
begin
  mLayers := TForbiddenUsesRule.ParseLayers('{ "layers": [ { "deny": ["X"] }, { "from": "A", "deny": [] }, ' +
    '{ "from": "B", "deny": ["Y", 3] } ] }');
  Assert.AreEqual(1, Integer(Length(mLayers)));
  Assert.AreEqual('B', mLayers[0].From);
  Assert.AreEqual(1, Integer(Length(mLayers[0].Deny)));
  Assert.AreEqual(0, Integer(Length(TForbiddenUsesRule.ParseLayers('kein json'))));
end;

const
  cRoleConfig = '{ "rules": { "architecture-role-import": { "severity": "warning", "prefixes": ["Atlas.Common"] } } }';
  cRoleSource =
    'unit Atlas.Common.Logging.Contract;'#10 +
    'interface'#10 +
    'uses System.SysUtils, Atlas.Common.Logging.Providers.Logger;'#10 +
    'implementation'#10 +
    'end.';

{ TRoleImportRuleTests }

procedure TRoleImportRuleTests.ReportsForbiddenImportAtUsesEntry;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create, cRoleSource, cRoleConfig,
    'Source/Atlas.Common.Logging.Contract.pas');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(22, mFindings[0].Range.StartPos.Character);
  Assert.IsTrue(Pos('eigene Providers aus Contract', mFindings[0].Message) > 0, mFindings[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
end;

procedure TRoleImportRuleTests.AllowsOwnContractAndForeignRoot;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.Common.Logging.Providers.Logger;'#10'interface'#10 +
    'uses Atlas.Common.Logging.Contract, Atlas.Common.Index.Files, Atlas.Common.Index.Contract;'#10 +
    'implementation'#10'end.', cRoleConfig, 'Source/x.pas'))));
end;

procedure TRoleImportRuleTests.SilentWithoutPrefixes;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create, cRoleSource,
    '{ "rules": { "architecture-role-import": "warning" } }', 'Source/x.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create, cRoleSource, '', 'Source/x.pas'))),
    'experimentell: ohne Konfiguration aus');
end;

procedure TRoleImportRuleTests.ApprovedExceptionIsSilent;
const
  cConfig = '{ "rules": { "architecture-role-import": { "severity": "warning", "prefixes": ["Atlas.Common"], ' +
    '"allow": ["Atlas.Common.Rules.Contract -> Atlas.Common.Pascal.SyntaxTree"] } } }';
  cSource = 'unit Atlas.Common.Rules.Contract;'#10'interface'#10'uses Atlas.Common.Pascal.SyntaxTree;'#10 +
    'implementation'#10'end.';
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create, cSource, cConfig, 'Source/x.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create, cSource, cRoleConfig,
    'Source/x.pas'))));
  Assert.IsTrue(TRoleImportRule.Approved(['Atlas.IDE.* -> Atlas.Core.*'], 'Atlas.IDE.Undo.Changes',
    'Atlas.Core.Undo.Providers.FileStore'));
  Assert.IsFalse(TRoleImportRule.Approved(['Atlas.IDE.* -> Atlas.Core.*'], 'Atlas.UI.Undo.Changes',
    'Atlas.Core.Undo.Providers.FileStore'));
  Assert.IsFalse(TRoleImportRule.Approved(['ohne Pfeil'], 'A', 'B'));
end;

procedure TRoleImportRuleTests.ApprovedExceptionNeverCoversInternals;
const
  cConfig = '{ "rules": { "architecture-role-import": { "severity": "warning", ' +
    '"prefixes": ["Atlas.Core", "Atlas.IDE"], "allow": ["Atlas.IDE.Alpha.Composition -> Atlas.Core.*"] } } }';
  cSource = 'unit Atlas.IDE.Alpha.Composition;'#10'interface'#10 +
    'uses Atlas.Core.Beta.Providers.Store, Atlas.Core.Beta.Internals.Cache, ' +
    'Atlas.Core.Beta.Providers.Cache.Internals.X;'#10 +
    'implementation'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Der Platzhalter trifft alle drei; frei wird nur der Provider.
  Assert.IsTrue(TRoleImportRule.Approved(['Atlas.IDE.Alpha.Composition -> Atlas.Core.*'],
    'Atlas.IDE.Alpha.Composition', 'Atlas.Core.Beta.Internals.Cache'));
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create, cSource, cConfig, 'Source/x.pas');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('Atlas.Core.Beta.Internals.Cache', mFindings[0].Message) > 0);
  Assert.IsTrue(Pos('Atlas.Core.Beta.Providers.Cache.Internals.X', mFindings[1].Message) > 0);
end;

procedure TRoleImportRuleTests.ChecksImplementationUses;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.Common.Lsp.Hover;'#10'interface'#10'implementation'#10 +
    'uses Atlas.Common.Index.Internals.Table;'#10'end.', cRoleConfig, 'Source/x.pas');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  Assert.IsTrue(Pos('fremde Internals aus Root', mFindings[0].Message) > 0, mFindings[0].Message);
end;

procedure TRoleImportRuleTests.ChecksHostedFeature;
const
  cConfig = '{ "rules": { "architecture-role-import": { "severity": "warning", ' +
    '"prefixes": ["Atlas.Common"], "hostedFeatures": ["Gamma", "Delta"] } } }';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Nach außen nur Foundation und Framework-Features; nie Host-Core oder ein anderes Hosted-Feature.
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Gamma.Session;'#10'interface'#10 +
    'uses Foundation.Values, Atlas.Common.Logging.Contract, Gamma.Internals.Table, Core.Workspace, ' +
    'Delta.Contract;'#10'implementation'#10'end.', cConfig, 'Source/x.pas');
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('Core.Workspace', mFindings[0].Message) > 0, mFindings[0].Message);
  Assert.IsTrue(Pos('Delta.Contract', mFindings[1].Message) > 0, mFindings[1].Message);
  // Host-Core sieht kein Hosted-Feature, die Shell schon.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Core.Workspace;'#10'interface'#10'uses Gamma.Contract;'#10'implementation'#10'end.', cConfig,
    'Source/x.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Shell.Composition;'#10'interface'#10'uses Gamma.Providers.Store;'#10'implementation'#10'end.', cConfig,
    'Source/x.pas'))));
end;

procedure TRoleImportRuleTests.ShellMustNotImportHostedRoot;
const
  cConfig = '{ "rules": { "architecture-role-import": { "severity": "warning", ' +
    '"prefixes": ["Atlas.Common"], "hostedFeatures": ["Gamma"] } } }';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Den Root eines Hosted-Features erzeugen nur Host-Adapters.
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Shell.Composition;'#10'interface'#10'uses Gamma.Session;'#10'implementation'#10'end.', cConfig,
    'Source/x.pas');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('fremde Root aus Host-Shell', mFindings[0].Message) > 0, mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Adapters.Sessions;'#10'interface'#10'uses Gamma.Session;'#10'implementation'#10'end.', cConfig,
    'Source/x.pas'))));
end;

procedure TRoleImportRuleTests.PackageContainsIsNoImport;
begin
  // contains nimmt Units ins Package auf (#1109); dieselbe Unit im uses eines Programms wäre ein Import.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'package Atlas.Common.Lsp;'#10'requires rtl;'#10'contains'#10 +
    '  Atlas.Common.Index.Internals.Table in ''Table.pas'';'#10'end.', cRoleConfig, 'Atlas.Common.Lsp.dpk'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'program Atlas.Common.Lsp;'#10'uses'#10'  Atlas.Common.Index.Internals.Table in ''Table.pas'';'#10 +
    'begin'#10'end.', cRoleConfig, 'Atlas.Common.Lsp.dpr'))));
end;

procedure TRoleImportRuleTests.TestUnitIsSilent;
begin
  // Die Testunit trägt den Namen der getesteten Contract-Unit, gehört aber zu keiner Rolle.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.Common.Logging.Contract.Tests;'#10'interface'#10'uses DUnitX.TestFramework;'#10 +
    'implementation'#10'uses Atlas.Common.Logging.Providers.Logger;'#10'end.', cRoleConfig, 'Tests/x.pas'))));
end;

procedure TRoleImportRuleTests.ParsesOptions;
var
  mOptions: TRoleImportOptions;
begin
  mOptions := TRoleImportRule.ParseOptions('{ "prefixes": ["A"], "allow": ["x -> y"], "other": 1 }');
  Assert.AreEqual(1, Integer(Length(mOptions.Prefixes)));
  Assert.AreEqual(1, Integer(Length(mOptions.Allow)));
  Assert.AreEqual(4, Integer(Length(mOptions.HostRoles)), 'Vorgabe der Host-Rollen');
  Assert.AreEqual(0, Integer(Length(mOptions.HostedFeatures)), 'ohne Hosted-Features');
  mOptions := TRoleImportRule.ParseOptions('{ "hostRoles": ["App"], "hostedFeatures": ["Gamma", "Delta"] }');
  Assert.AreEqual(1, Integer(Length(mOptions.HostRoles)));
  Assert.AreEqual(2, Integer(Length(mOptions.HostedFeatures)));
  Assert.AreEqual(0, Integer(Length(TRoleImportRule.ParseOptions('kein json').Prefixes)));
  mOptions := DomainOptions;
  Assert.AreEqual(3, Integer(Length(mOptions.DomainPackages)));
  Assert.AreEqual('Atlas.IDE.Base', mOptions.BasePackage);
  Assert.AreEqual(2, Integer(Length(mOptions.Frameworks)));
end;

procedure TRoleImportRuleTests.ChecksDomainPackage;
const
  cConfig = '{ "rules": { "architecture-role-import": { "severity": "warning", ' + cDomainKeys + ' } } }';
var
  mFindings: TArray<TRuleFinding>;
begin
  // Feature eines Moduls: von Base nur Foundation, kein anderes Feature, kein Framework außerhalb von Hosting.
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.IDE.Modul.Topics.Links;'#10'interface'#10 +
    'uses Vcl.Forms, Atlas.IDE.Base.Foundation.Probe, Atlas.IDE.Base.Core.Probe, Atlas.IDE.Base.Settings.Contract, ' +
    'Atlas.IDE.Modul.Pages.Contract, Atlas.IDE.Modul.Topics.Contract, Atlas.Plugin.Files.Watcher;'#10 +
    'implementation'#10'end.', cConfig, 'Source/x.pas');
  Assert.AreEqual(4, Integer(Length(mFindings)));
  Assert.IsTrue(Pos('Vcl.Forms', mFindings[0].Message) > 0, mFindings[0].Message);
  Assert.IsTrue(Pos('Atlas.IDE.Base.Core.Probe', mFindings[1].Message) > 0, mFindings[1].Message);
  Assert.IsTrue(Pos('Atlas.IDE.Base.Settings.Contract', mFindings[2].Message) > 0, mFindings[2].Message);
  Assert.IsTrue(Pos('Atlas.IDE.Modul.Pages.Contract', mFindings[3].Message) > 0, mFindings[3].Message);
  // Hosting kapselt das Framework; die Shell des Moduls sieht Host-Rollen von Base und die eigenen Features,
  // aber kein Feature von Base.
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.IDE.Modul.Topics.Hosting.Pages;'#10'interface'#10'uses Vcl.Forms, ToolsAPI, ' +
    'Atlas.IDE.Modul.Topics.Contract;'#10'implementation'#10'end.', cConfig, 'Source/x.pas'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.IDE.Modul.Shell.Composition;'#10'interface'#10'uses Atlas.IDE.Base.Core.Probe, ' +
    'Atlas.IDE.Modul.Topics.Providers.Store;'#10'implementation'#10'end.', cConfig, 'Source/x.pas'))));
  mFindings := TRuleAssert.Findings(TRoleImportRule.Create,
    'unit Atlas.IDE.Modul.Shell.Composition;'#10'interface'#10'uses Atlas.IDE.Base.Settings.Hosting.Texts;'#10 +
    'implementation'#10'end.', cConfig, 'Source/x.pas');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'fremdes Hosted-Feature Atlas.IDE.Base.Settings aus Host-Shell');
end;

{ TContractContentRuleTests }

const
  cContractConfig =
    '{ "rules": { "architecture-contract-content": { "severity": "warning", "prefixes": ["App"] } } }';

function ContractFindings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TContractContentRule.Create, ASource, AConfig, 'Source/x.pas');
end;

function ContractFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := ContractFindings(ASource, cContractConfig);
end;

{ TContractContentRuleTests }

procedure TContractContentRuleTests.ReportsClassInContract;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := ContractFindings('unit App.Orders.Contract;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(12, mFindings[0].Range.EndPos.Character);
  Assert.IsTrue(Pos('TOrderList', mFindings[0].Message) > 0);
end;

procedure TContractContentRuleTests.AllowsExceptionsAndInterfaces;
begin
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Contract;'#10'interface'#10 +
    'uses System.SysUtils;'#10'type'#10 +
    '  EOrder = class(Exception);'#10 +
    '  EOrderMissing = class(EOrder);'#10 +
    '  IOrderList = interface'#10'  end;'#10 +
    '  TOrder = record'#10'    function Total: Integer;'#10'  end;'#10 +
    '  TOrderKind = (Sale, Refund);'#10 +
    '  TOrderClass = class of TObject;'#10 +
    'implementation'#10'function TOrder.Total: Integer; begin Result := 0; end;'#10'end.'))));
end;

procedure TContractContentRuleTests.IgnoresImplementationSection;
begin
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Contract;'#10'interface'#10 +
    'implementation'#10'type'#10'  THidden = class'#10'  end;'#10'end.'))));
end;

procedure TContractContentRuleTests.IgnoresNonContractUnit;
begin
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Store;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.'))));
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit Other.Orders.Contract;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.'))), 'ohne passendes Präfix');
end;

procedure TContractContentRuleTests.IgnoresTestUnitOfContract;
begin
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Contract.Tests;'#10'interface'#10 +
    'uses DUnitX.TestFramework;'#10'type'#10'  [TestFixture]'#10'  TOrderTests = class'#10'  end;'#10 +
    'implementation'#10'end.'))));
end;

procedure TContractContentRuleTests.ForwardDeclarationIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Contract;'#10'interface'#10'type'#10 +
    '  TOrder = class;'#10'  IOrders = interface'#10'    function First: TOrder;'#10'  end;'#10 +
    'implementation'#10'end.'))));
end;

procedure TContractContentRuleTests.ApprovedTypeIsSilent;
const
  cConfig = '{ "rules": { "architecture-contract-content": { "severity": "warning", "prefixes": ["App"], ' +
    '"allow": ["App.Orders.Contract.TOrder*"] } } }';
begin
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Contract;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cConfig))));
end;

procedure TContractContentRuleTests.ChecksRoleAfterThingAndSubContract;
begin
  Assert.AreEqual(1, Integer(Length(ContractFindings('unit App.Orders.Lines.Contract;'#10'interface'#10'type'#10 +
    '  TLineList = class'#10'  end;'#10'implementation'#10'end.'))), 'Rolle an dritter Stelle');
  Assert.AreEqual(1, Integer(Length(ContractFindings('unit App.Orders.Providers.Cache.Contract;'#10'interface'#10 +
    'type'#10'  TCacheList = class'#10'  end;'#10'implementation'#10'end.'))), 'Sub-Contract');
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Orders.Contract.Internals.Lists;'#10'interface'#10 +
    'type'#10'  TOrderList = class'#10'  end;'#10'implementation'#10'end.'))), 'Internals einer Struktur');
end;

procedure TContractContentRuleTests.ChecksContractOfDomainPackage;
const
  cConfig = '{ "rules": { "architecture-contract-content": { "severity": "warning", "prefixes": ["App.Modul"], ' +
    '"domainPackages": ["App.Modul"] } } }';
begin
  Assert.AreEqual(1, Integer(Length(ContractFindings('unit App.Modul.Orders.Contract;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cConfig))), 'Contract eines Hosted-Features');
  Assert.AreEqual(1, Integer(Length(ContractFindings('unit App.Modul.Foundation.Orders;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cConfig))), 'Foundation ist vertragsförmig');
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Modul.Core.Orders;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cConfig))), 'Host-Rolle Core, kein Contract');
end;

procedure TContractContentRuleTests.ChecksFoundationOfBasePackage;
const
  // Die Foundation von Base ist vertragsförmig wie die eines Moduls.
  cConfig = '{ "rules": { "architecture-contract-content": { "severity": "warning", ' +
    '"prefixes": ["App.Base", "App.Modul"], "domainPackages": ["App.Base", "App.Modul"], ' +
    '"basePackage": "App.Base" } } }';
  cHost = '{ "rules": { "architecture-contract-content": { "severity": "warning", "prefixes": ["App"], ' +
    '"hostRoles": ["Foundation", "Core"] } } }';
begin
  Assert.AreEqual(1, Integer(Length(ContractFindings('unit App.Base.Foundation.Orders;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cConfig))), 'Foundation von Base');
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Base.Core.Orders;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cConfig))), 'Core von Base');
  Assert.AreEqual(0, Integer(Length(ContractFindings('unit App.Base.Foundation.Orders;'#10'interface'#10'type'#10 +
    '  EOrder = class(Exception);'#10'  IOrders = interface'#10'  end;'#10'implementation'#10'end.', cConfig))),
    'Ausnahmen und Interfaces');
  Assert.AreEqual(1, Integer(Length(ContractFindings('unit Foundation.Orders;'#10'interface'#10'type'#10 +
    '  TOrderList = class'#10'  end;'#10'implementation'#10'end.', cHost))), 'Foundation der Anwendung');
end;

initialization
  TDUnitX.RegisterTestFixture(TForbiddenUsesRuleTests);
  TDUnitX.RegisterTestFixture(TRoleImportRuleTests);
  TDUnitX.RegisterTestFixture(TContractContentRuleTests);

end.
