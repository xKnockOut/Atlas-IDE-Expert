/// <summary>Modul Hilfe: meldet „atlas.help“ bei Base an und stellt F1, Fenster „Atlas-Doku“ und Einstellungen
/// bereit.</summary>
/// <remarks>
/// Die Unit (#1886) meldet in ihrer Initialisierung das Modul „atlas.help“ (Modulschalter help) bei der Registry von
/// Base an und stellt über dessen Scope die Modulklasse (Atlas.IDE.Help.Adapters.Module) als IAtlasHelpProvider und
/// IAtlasKeySource bereit, dazu den Abschnitt „Allgemein“ im Optionsdialog (help.enabled, help.source,
/// help.docBrowser*) und den Abschnitt „Doku“ des Reiters „Atlas“ unter dem Editor (#2654,
/// Atlas.IDE.Help.Shell.Profile).
/// Das Fenster „Atlas-Doku“ (#2430) ist der Teil DocBrowser der Feature-Tabelle: Befehle Atlas.DocBrowser und
/// Atlas.DocBrowserHere (Palette, Ansicht › Atlas, Kontextmenü des Editors), Einstellungen, Thema und gespeicherte
/// Dateien gehen über die Modulklasse an den Dienst (Atlas.IDE.Help.DocBrowser.Hosting.Service). Anfragen an den Server
/// laufen über TAtlasIdeHost und erreichen das Modul nur, solange es angemeldet ist (Regel 3); „Doku anlegen“ fügt
/// über IAtlasCodeEdits von Base ein (Atlas.IDE.Help.Core.DocInsert).
/// Ist das Modul aus, liefert Base die Beiträge nicht mehr; F1 verhält sich dann wie ohne Atlas. Abmelden in der
/// Finalisierung, solange Base läuft (Regel 5); passt die Vertragsversion von Base nicht, meldet sich das Modul nicht
/// an (Regel 7).</remarks>
unit Atlas.IDE.Help.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.IssueLinks,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Help.Core.ProblemAtCaret,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.Core.DocInsert,
  Atlas.IDE.Help.Topics.Hosting.Settings,
  Atlas.IDE.Help.Topics.Adapters.Pages,
  Atlas.IDE.Help.Shell.Texts,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.IDE.Help.Topics.Hosting.SettingsSection,
  Atlas.IDE.Help.DocBrowser.Hosting.SettingsSection,
  Atlas.IDE.Help.DocBrowser.Providers.Protocol,
  Atlas.IDE.Help.DocBrowser.Providers.Outline,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts,
  Atlas.IDE.Help.DocBrowser.Hosting.Service,
  Atlas.IDE.Help.Shell.Profile,
  Atlas.IDE.Help.Adapters.Module;

const
  /// <summary>Befehle des Fensters „Atlas-Doku“ (#2430).</summary>
  cDocBrowserCommand = 'Atlas.DocBrowser';
  cDocBrowserHereCommand = 'Atlas.DocBrowserHere';
  /// <summary>Wartezeit einer Anfrage; die Seiten sind schnell, der Baum liest alle Units des Projekts.</summary>
  cDocBrowserTimeoutMs = 30000;

var
  GScope: IAtlasModuleScope;
  GModule: TAtlasHelpModule;
  /// <summary>Hilfeseiten; nil, solange das Modul nicht angemeldet ist (Regel 3).</summary>
  GPages: IAtlasHelpProvider;
  /// <summary>Fenster „Atlas-Doku“; nil, solange das Teil nicht läuft (Regel 3).</summary>
  GDocBrowser: TAtlasIdeDocBrowser;

/// <summary>Kennt das Modul eine Seite zu ATopic?</summary>
function HasHelp(ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := (GPages <> nil) and GPages.HasHelp(ATopic);
end;

/// <summary>Seite zu ATopic öffnen.</summary>
function ShowHelp(ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := (GPages <> nil) and GPages.ShowHelp(ATopic);
end;

/// <summary>F1 im Editor: Regelseite des Atlas-Befunds an der Einfügemarke; False = Taste an die IDE.</summary>
function FindingHelp: Boolean;
var
  mRule: string;
  mTopic: TAtlasHelpTopic;
  mEditor: IAtlasActiveEditor;
begin
  Result := False;
  mEditor := TAtlasIdeHost.ActiveEditor;
  if (mEditor <> nil) and TAtlasProblemAtCaret.Rule(mEditor, TAtlasProblemsController.Current, mRule) then
  begin
    mTopic.Kind := TAtlasHelpKind.Rule;
    mTopic.Id := mRule;
    Result := ShowHelp(mTopic);
  end;
end;

/// <summary>Ist die installierte Doku die Quelle der Hilfe (help.source)?</summary>
function LocalSource: Boolean;
begin
  Result := SameText(TAtlasHelpSettings.Current.HelpSource, TAtlasHelpSettings.cHelpSourceLocal);
end;

/// <summary>Ordner des Plugins (Package Base, nicht dieses Modul).</summary>
function InstallFolder: string;
begin
  Result := TAtlasIdeHost.InstallFolder;
end;

/// <summary>Dienste von Base für die Seiten.</summary>
function PageServices: TAtlasHelpPageServices;
begin
  Result.LocalSource := LocalSource;
  Result.InstallFolder := InstallFolder;
  Result.Message := TAtlasIdeHost.Messages();
end;

{ Atlas-Doku (#2430) }

function NotCancelled: Boolean;
begin
  Result := False;
end;

/// <summary>Anfrage an den Server (startet ihn bei Bedarf); die Antwort nur, solange das Modul angemeldet ist.
/// </summary>
function DocBrowserRequest(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunRequestAsync(GScope, TAtlasFeature.DocBrowser,
    TAtlasServerRequest.Create(AMethod, AParamsJson, cDocBrowserTimeoutMs, NotCancelled), ADone);
end;

function DocBrowserCaret: TAtlasActiveEditorPos;
var
  mEditor: IAtlasActiveEditor;
begin
  mEditor := TAtlasIdeHost.ActiveEditor;
  if mEditor = nil then
  begin
    Exit(TAtlasActiveEditorPos.None);
  end;
  Result := mEditor.Caret;
end;

/// <summary>„Doku anlegen“: ALines vor Zeile ALine (1-basiert) einfügen, über die Änderungen am Code von Base.
/// </summary>
function DocBrowserInsert(const AFileName: string; ALine: Integer; const ALines: TArray<string>;
  out AError: string): Boolean;
begin
  Result := TAtlasHelpDocInsert.Insert(AFileName, ALine, ALines,
    TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.CreateDoc), AError);
end;

/// <summary>Beschriftung für Units ohne Ordner in der Ordneransicht.</summary>
function NoFolderText: string;
begin
  Result := TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoFolder);
end;

procedure StartDocBrowser;
var
  mServices: TAtlasDocBrowserServices;
begin
  // Ein zweiter Start ersetzt den ersten, statt das Fenster doppelt anzumelden.
  FreeAndNil(GDocBrowser);
  mServices := Default(TAtlasDocBrowserServices);
  mServices.Request := DocBrowserRequest;
  mServices.Protocol := TAtlasDocBrowserProtocol.Create;
  mServices.Outline := TAtlasDocOutline.Create(NoFolderText);
  mServices.Caret := DocBrowserCaret;
  mServices.Insert := DocBrowserInsert;
  mServices.IssueUrl := TAtlasIssueLinks.Resolver();
  GDocBrowser := TAtlasIdeDocBrowser.Create(mServices);
end;

procedure StopDocBrowser;
begin
  FreeAndNil(GDocBrowser);
end;

function DocBrowserStarted: Boolean;
begin
  Result := GDocBrowser <> nil;
end;

function DocBrowserVisible: Boolean;
begin
  Result := (GDocBrowser <> nil) and TAtlasIdeDocBrowser.Enabled;
end;

procedure ShowDocBrowser;
begin
  if GDocBrowser <> nil then
  begin
    GDocBrowser.ShowWindow;
  end;
end;

procedure ShowDocBrowserHere;
begin
  if GDocBrowser <> nil then
  begin
    GDocBrowser.ShowHere;
  end;
end;

function DocBrowserCommand(const AId: string; ACaption: TAtlasDocBrowserTextId; const ARun: TProc): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasDocBrowserStrings.Text(ACaption);
  Result.Description := TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.CommandDescription);
  Result.Run := TAtlasGuard.Wrap(TAtlasFeature.DocBrowser, ARun);
  Result.Visible := DocBrowserVisible;
end;

function DocBrowserCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [DocBrowserCommand(cDocBrowserCommand, TAtlasDocBrowserTextId.CommandShow, ShowDocBrowser),
    DocBrowserCommand(cDocBrowserHereCommand, TAtlasDocBrowserTextId.CommandShowHere, ShowDocBrowserHere)];
end;

function DocBrowserMenuEntries: TArray<TAtlasMenuEntry>;
var
  mView, mContext: TAtlasMenuEntry;
begin
  mView := Default(TAtlasMenuEntry);
  mView.CommandId := cDocBrowserCommand;
  mView.Place := TAtlasMenuPlace.ViewMenu;
  mView.Caption := TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.ViewMenu);
  mContext := Default(TAtlasMenuEntry);
  mContext.CommandId := cDocBrowserHereCommand;
  mContext.Place := TAtlasMenuPlace.EditorContext;
  Result := [mView, mContext];
end;

procedure DocBrowserSettings;
begin
  if GDocBrowser <> nil then
  begin
    GDocBrowser.ApplySettings;
  end;
end;

procedure DocBrowserTheme;
begin
  if GDocBrowser <> nil then
  begin
    GDocBrowser.ThemeChanged;
  end;
end;

procedure DocBrowserSaved(AFileName: string);
begin
  if GDocBrowser <> nil then
  begin
    GDocBrowser.FileSaved(AFileName);
  end;
end;

function DocBrowserParts: TAtlasHelpModuleParts;
begin
  Result := Default(TAtlasHelpModuleParts);
  Result.Commands := DocBrowserCommands;
  Result.MenuEntries := DocBrowserMenuEntries;
  Result.ApplySettings := DocBrowserSettings;
  Result.ThemeChanged := DocBrowserTheme;
  Result.FileSaved := DocBrowserSaved;
end;

/// <summary>Nach dem Abmelden erreicht nichts mehr das Modul (Regel 3): Seiten und Teile der Modulklasse lösen.
/// </summary>
procedure ReleaseModule;
begin
  GPages := nil;
  if GModule <> nil then
  begin
    GModule.ReleaseParts;
    GModule := nil;
  end;
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasHelpModule;
  mRef: IInterface;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasHelpModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  GPages := TAtlasHelpPages.Create(PageServices);
  mModule := TAtlasHelpModule.Create(TAtlasHelpStrings.Text(TAtlasHelpTextId.ModuleName),
    HasHelp, ShowHelp, FindingHelp,
    TAtlasHelpStrings.Text(TAtlasHelpTextId.KeyFindingHelp), DocBrowserParts);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasDocBrowserSettings.AddRule);
  GScope.Own(TAtlasHelpSettings.AddRule);
  GScope.Provide(IAtlasHelpProvider, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  // Fenster „Atlas-Doku“ (#2430): nur Verweise und Lesen, auch im abgesicherten Start.
  GScope.Provide(IAtlasFeaturePart, TAtlasFeaturePart.AtLevel('DocBrowser', TAtlasSafeLevel.Safe, DocBrowserStarted,
    StartDocBrowser, StopDocBrowser));
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  GScope.Provide(IAtlasFollowsSaves, mRef);
  GModule := mModule;
  // Ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.
  // Reihenfolge auf der Seite „Allgemein“: Modulschalter und Quelle, darunter das Fenster „Atlas-Doku“.
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasHelpSettingsSection);
  TAtlasSettingsSectionAdapter.ProvideIn(GScope, TAtlasDocBrowserSettingsSection);
  // Abschnitt „Doku“ des Reiters „Atlas“ unter dem Editor (#2654).
  ProvideUnitProfileSection(GScope);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasHelpModule.cModuleId, HInstance, ReleaseModule);
end;

initialization
  TAtlasModuleHost.Load(TAtlasHelpModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasHelpModule.cModuleId, HInstance, UnregisterModule);

end.
