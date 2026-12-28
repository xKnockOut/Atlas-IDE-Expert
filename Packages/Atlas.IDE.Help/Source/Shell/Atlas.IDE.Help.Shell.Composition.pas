/// <summary>Modul Hilfe: meldet „atlas.help“ bei Base an und stellt F1, Fenster „Atlas-Doku“ und Einstellungen
/// bereit.</summary>
/// <remarks>
/// Modul Hilfe (#1886): einzige Unit, die F1 zu Atlas-Elementen beantwortet. Sie meldet in ihrer
/// Initialisierung das Modul „atlas.help“ (Modulschalter help) bei der Registry von Base an und stellt über dessen
/// Scope die Modulklasse (Atlas.IDE.Help.Adapters.Module) als IAtlasHelpProvider und IAtlasKeySource bereit,
/// dazu den Abschnitt „Allgemein“ im Optionsdialog (help.enabled, help.source, help.docBrowser*).
/// Das Fenster „Atlas-Doku“ (#2430) ist der Teil DocBrowser der Feature-Tabelle: Befehle Atlas.DocBrowser und
/// Atlas.DocBrowserHere (Palette, Ansicht › Atlas, Kontextmenü des Editors), Einstellungen, Thema und gespeicherte
/// Dateien gehen über die Modulklasse an den Dienst (Atlas.IDE.Help.DocBrowser.Hosting.Service). Anfragen an den Server
/// laufen über TAtlasIdeHost und erreichen das Modul nur, solange es angemeldet ist (Regel 3); „Doku anlegen“ fügt
/// über IAtlasCodeEdits von Base ein.
/// dazu den Abschnitt „Allgemein“ im Optionsdialog (help.enabled, help.source) und den Abschnitt „Doku“ des Reiters
/// „Atlas“ unter dem Editor (#2654, Atlas.IDE.Help.Shell.Profile).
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
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Problems.AtCaret,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.Shell.Settings,
  Atlas.IDE.Help.Topics.Links,
  Atlas.IDE.Help.Topics.Pages,
  Atlas.IDE.Help.Topics.Texts,
  Atlas.IDE.Help.Shell.SettingsSection,
  Atlas.IDE.Help.DocBrowser.Providers.Protocol,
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
  GDocBrowserStarted: Boolean;

/// <summary>Kennt das Modul eine Seite zu ATopic?</summary>
function HasHelp(ATopic: TAtlasHelpTopic): Boolean;
var
  mTarget: TAtlasHelpTarget;
begin
  Result := TAtlasIdeHelpPages.TargetOf(ATopic, mTarget);
end;

/// <summary>Seite zu ATopic öffnen.</summary>
function ShowHelp(ATopic: TAtlasHelpTopic): Boolean;
begin
  Result := TAtlasIdeHelpPages.Show(ATopic);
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
    Result := TAtlasIdeHelpPages.Show(mTopic);
  end;
end;

/// <summary>Ist die installierte Doku die Quelle der Hilfe (help.source)?</summary>
function LocalSource: Boolean;
begin
  Result := SameText(TAtlasHelpShellSettings.Current.HelpSource, TAtlasHelpShellSettings.cHelpSourceLocal);
end;

/// <summary>Dienste von Base für die Seiten.</summary>
function PageServices: TAtlasHelpPageServices;
begin
  Result.LocalSource := LocalSource;
  Result.Message := TAtlasIdeHost.Messages();
end;

/// <summary>Dienste der Seiten lösen (Regel 3).</summary>
procedure ReleasePages;
begin
  TAtlasIdeHelpPages.Use(Default(TAtlasHelpPageServices));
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
var
  mEdits: IAtlasCodeEdits;
  mEdit: TLspWorkspaceEdit;
  mResult: TAtlasWorkspaceEditResult;
begin
  AError := '';
  mEdits := nil;
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mEdits) or (mEdits = nil) then
  begin
    AError := 'IAtlasCodeEdits';
    Exit(False);
  end;
  mEdit := Default(TLspWorkspaceEdit);
  SetLength(mEdit.Files, 1);
  mEdit.Files[0].FileName := AFileName;
  SetLength(mEdit.Files[0].Edits, 1);
  mEdit.Files[0].Edits[0].StartPos := TLspTextPosition.Create(ALine - 1, 0);
  mEdit.Files[0].Edits[0].EndPos := TLspTextPosition.Create(ALine - 1, 0);
  mEdit.Files[0].Edits[0].NewText := string.Join(#13#10, ALines) + #13#10;
  mResult := mEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.CreateDoc));
  AError := mResult.Error;
  Result := AError = '';
end;

procedure StartDocBrowser;
var
  mServices: TAtlasDocBrowserServices;
begin
  mServices := Default(TAtlasDocBrowserServices);
  mServices.Request := DocBrowserRequest;
  mServices.Protocol := TAtlasDocBrowserProtocol.Create;
  mServices.Caret := DocBrowserCaret;
  mServices.Insert := DocBrowserInsert;
  TAtlasIdeDocBrowser.Install(mServices);
  GDocBrowserStarted := True;
end;

procedure StopDocBrowser;
begin
  GDocBrowserStarted := False;
  TAtlasIdeDocBrowser.Uninstall;
end;

function DocBrowserStarted: Boolean;
begin
  Result := GDocBrowserStarted;
end;

function DocBrowserVisible: Boolean;
begin
  Result := GDocBrowserStarted and TAtlasIdeDocBrowser.Enabled;
end;

procedure ShowDocBrowser;
begin
  TAtlasIdeDocBrowser.ShowWindow;
end;

procedure ShowDocBrowserHere;
begin
  TAtlasIdeDocBrowser.ShowHere;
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
  TAtlasIdeDocBrowser.ApplySettings;
end;

procedure DocBrowserTheme;
begin
  TAtlasIdeDocBrowser.ThemeChanged;
end;

procedure DocBrowserSaved(AFileName: string);
begin
  TAtlasIdeDocBrowser.FileSaved(AFileName);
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
  ReleasePages;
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
  TAtlasIdeHelpPages.Use(PageServices);
  mModule := TAtlasHelpModule.Create(TAtlasHelpStrings.Text(TAtlasHelpTextId.ModuleName),
    HasHelp, ShowHelp, FindingHelp,
    TAtlasHelpStrings.Text(TAtlasHelpTextId.KeyFindingHelp), DocBrowserParts);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasDocBrowserSettings.AddRule);
  GScope.Own(TAtlasHelpShellSettings.AddRule);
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
  TAtlasHelpSettingsSection.ProvideIn(GScope);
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
