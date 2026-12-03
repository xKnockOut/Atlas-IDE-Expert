unit Atlas.IDE.Help.Shell.Composition;

// Modul Hilfe (#1886): einzige Unit, die F1 zu Atlas-Elementen beantwortet. Sie meldet in ihrer
// Initialisierung das Modul „atlas.help“ (Modulschalter help) bei der Registry von Base an und stellt über dessen
// Scope die Modulklasse (Atlas.IDE.Help.Adapters.Module) als IAtlasHelpProvider und IAtlasKeySource bereit,
// dazu den Abschnitt „Allgemein“ im Optionsdialog (help.enabled, help.source).
// Ist das Modul aus, liefert Base die Beiträge nicht mehr; F1 verhält sich dann wie ohne Atlas. Abmelden in der
// Finalisierung, solange Base läuft (Regel 5); passt die Vertragsversion von Base nicht, meldet sich das Modul nicht
// an (Regel 7).

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Problems.AtCaret,
  Atlas.IDE.Base.Platform.Problems.Controller,
  Atlas.IDE.Help.Topics.Links,
  Atlas.IDE.Help.Topics.Pages,
  Atlas.IDE.Help.Topics.Texts,
  Atlas.IDE.Help.Shell.SettingsSection,
  Atlas.IDE.Help.Adapters.Module;

var
  GScope: IAtlasModuleScope;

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
  Result := SameText(TAtlasIdeSettings.Current.HelpSource, TAtlasPluginSettings.cHelpSourceLocal);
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
  mModule := TAtlasHelpModule.Create(HasHelp, ShowHelp, FindingHelp,
    TAtlasHelpStrings.Text(TAtlasHelpTextId.KeyFindingHelp));
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Provide(IAtlasHelpProvider, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  // Ab der Anmeldung, damit sich das Modul auch ausgeschaltet einstellen lässt.
  TAtlasHelpSettingsSection.ProvideIn(GScope);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasHelpModule.cModuleId, HInstance, ReleasePages);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
