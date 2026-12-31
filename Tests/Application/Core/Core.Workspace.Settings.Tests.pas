unit Core.Workspace.Settings.Tests;

// Wirksame Einstellungen ohne Arbeitsbereich: globale Ebene und Editor-Ebene ergeben die Einstellungen,
// unveränderter globaler Text meldet keine Änderung, Hervorhebungen und Zeichenketten fallen auf die Vorgaben.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Registry,
  Core.Workspace.Settings;

type
  [TestFixture]
  TCoreWorkspaceSettingsTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FAskedUri: string;
    function LanguageLevel(const AUri: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich gelten global und Editor; beide Ebenen zählen.</summary>
    [Test]
    procedure LooseSettingsFromGlobalAndEditor;
    /// <summary>Gleicher globaler Text meldet False, neuer True; der Text bleibt abrufbar.</summary>
    [Test]
    procedure GlobalChangeIsReported;
    /// <summary>Ohne Arbeitsbereich: keine Einstellungen und kein Ordner der Konfiguration, Hervorhebung nach Vorgabe,
    /// Sprachstand zur Datei gefragt.</summary>
    [Test]
    procedure DefaultsWithoutWorkspace;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Severity.Contract;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TCoreWorkspaceSettingsTests }

function TCoreWorkspaceSettingsTests.LanguageLevel(const AUri: string): string;
begin
  FAskedUri := AUri;
  Result := '';
end;

procedure TCoreWorkspaceSettingsTests.Setup;
var
  mServices: TCoreWorkspaceRegistryServices;
begin
  mServices := Default(TCoreWorkspaceRegistryServices);
  mServices.Logger := TLogger.Create;
  mServices.SelectedProject := NoSelection;
  mServices.ActiveProject := NoActive;
  mServices.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mServices);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, LanguageLevel);
  FAskedUri := '';
end;

procedure TCoreWorkspaceSettingsTests.TearDown;
begin
  FSettings.Free;
  FSettings := nil;
  FRegistry.Free;
  FRegistry := nil;
  FAskedUri := '';
end;

procedure TCoreWorkspaceSettingsTests.LooseSettingsFromGlobalAndEditor;
var
  mSettings: TServerSettings;
begin
  Assert.IsTrue(FSettings.SetGlobalSettings('{"rules": {"no-with": "off"}}'));
  FSettings.SetEditorSettings('{"rules": {"magic-number": "error"}}');
  Assert.AreEqual('{"rules": {"magic-number": "error"}}', FSettings.EditorSettings);
  mSettings := FSettings.SettingsFor('file:///x/a.pas');
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(mSettings.RuleSeverity('no-with', TRuleSeverity.Warning)), 'global');
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mSettings.RuleSeverity('magic-number', TRuleSeverity.Warning)),
    'Editor');
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(FSettings.Loose.RuleSeverity('magic-number', TRuleSeverity.Warning)));
end;

procedure TCoreWorkspaceSettingsTests.GlobalChangeIsReported;
begin
  Assert.IsTrue(FSettings.SetGlobalSettings('{"rules": {"no-with": "off"}}'));
  Assert.IsFalse(FSettings.SetGlobalSettings('{"rules": {"no-with": "off"}}'));
  Assert.AreEqual('{"rules": {"no-with": "off"}}', FSettings.GlobalSettings);
end;

procedure TCoreWorkspaceSettingsTests.DefaultsWithoutWorkspace;
var
  mSettings: TServerSettings;
  mMultiline: Boolean;
  mRoot: string;
begin
  Assert.IsFalse(FSettings.WorkspaceSettingsOf('file:///x/a.pas', mSettings));
  FSettings.SetGlobalSettings('{"rules": {"magic-number": "off"}}');
  mSettings := FSettings.ProjectSettingsOf('/x/a.pas', mRoot);
  Assert.AreEqual('', mRoot);
  Assert.AreEqual(Ord(TRuleSeverity.Off), Ord(mSettings.RuleSeverity('magic-number', TRuleSeverity.Warning)),
    'global und Editor gelten auch ohne Arbeitsbereich');
  FSettings.StringLiteral('file:///x/a.pas', mMultiline);
  Assert.AreEqual('file:///x/a.pas', FAskedUri);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspaceSettingsTests);

end.
