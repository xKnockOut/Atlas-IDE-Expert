/// <summary>Teil der Kompositionswurzel für Befehle, Menüs, Palette und Tasten von Base (#3093).</summary>
/// <remarks>
/// Befehle, Menüs, Palette und Tasten von Base (#3093): reicht dem Feature Commands die Dienste anderer Bereiche
/// herein (TAtlasCommandsServices: Registry, Meldungsansicht, Palette, Fläche für Popups, Projekteinstellungen) und
/// meldet die Tastenbelegung für andere Features und Module als IAtlasKeyBindings in der Registry an. Für F1 in
/// Atlas-Fenstern (ElementHelp) legt sie TAtlasIdeHelp mit den laufenden Hilfe-Anbietern an und meldet IAtlasHelpKeys
/// an.
/// Atlas.IDE.Base.Shell.Composition.BaseContracts ruft InstallCommandsServices ab der Unit-Initialisierung und
/// RevokeCommandsServices beim Abbau.</remarks>
unit Atlas.IDE.Base.Shell.Composition.Commands;

interface

uses
  Atlas.IDE.Base.ElementHelp.Hosting.Keys;

/// <summary>Dienste setzen und IAtlasKeyBindings und IAtlasHelpKeys anmelden; mehrfacher Aufruf schadet nicht.
/// </summary>
procedure InstallCommandsServices;
/// <summary>Anmeldung zurücknehmen und die Dienste leeren.</summary>
procedure RevokeCommandsServices;
/// <summary>F1 in Atlas-Fenstern; nil vor InstallCommandsServices und nach RevokeCommandsServices.</summary>
function ElementHelp: TAtlasIdeHelp;

implementation

uses
  System.Types,
  System.SysUtils,
  System.Classes,
  ToolsAPI,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Commands.Usage,
  Atlas.Plugin.Projects.Contract,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Help,
  Atlas.IDE.Base.Foundation.HelpKeys,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.IDE.Base.Foundation.ModuleContributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Projects.Context,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.IDE.Base.Commands.Hosting.KeyMap,
  Atlas.IDE.Base.Commands.Hosting.Services,
  Atlas.IDE.Base.Adapters.KeyBindings,
  Atlas.IDE.Base.Adapters.HelpKeys,
  Atlas.IDE.Base.Shell.Composition.Tools;

var
  /// <summary>F1 in Atlas-Fenstern bis RevokeCommandsServices.</summary>
  GHelp: TAtlasIdeHelp;
  /// <summary>Anmeldung von IAtlasKeyBindings bis RevokeCommandsServices.</summary>
  GKeyBindings: IAtlasRegistration;
  /// <summary>Anmeldung von IAtlasHelpKeys bis RevokeCommandsServices.</summary>
  GHelpKeys: IAtlasRegistration;

/// <summary>Beiträge der Module, wie Shell.Composition.BaseContracts sie ab dem Start anmeldet; nil ohne
/// Registry.</summary>
function ModuleContributions: IAtlasModuleContributions;
var
  mRegistry: IAtlasModuleRegistry;
  mItem: IInterface;
begin
  Result := nil;
  mRegistry := AtlasModuleRegistry;
  if mRegistry = nil then
  begin
    Exit;
  end;
  for mItem in mRegistry.FindAll(IAtlasModuleContributions) do
  begin
    if Supports(mItem, IAtlasModuleContributions, Result) then
    begin
      Exit;
    end;
  end;
end;

function NewHost: TAtlasCommandsHost;
begin
  Result := Default(TAtlasCommandsHost);
  Result.Registry := AtlasModuleRegistry;
  Result.Contributions := ModuleContributions;
  Result.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  Result.PaletteCommands :=
    function: TArray<TAtlasCommand>
    begin
      Result := TAtlasIdeHost.PaletteCommands;
    end;
  Result.ExecuteCommand :=
    procedure(AId: string)
    begin
      TAtlasIdeHost.ExecuteCommand(AId);
    end;
  Result.PopupArea :=
    function: TRect
    begin
      Result := TAtlasIdeHost.PopupArea;
    end;
  Result.ProjectContext :=
    function(const AProject: IOTAProject): TAtlasProjectContext
    begin
      Result := TAtlasIdeProjectContext.Read(AProject);
    end;
  Result.ProjectMacros :=
    function(const AContext: TAtlasProjectContext): TAtlasPathMacros
    begin
      Result := TAtlasIdeProjectContext.Macros(AContext);
    end;
  Result.CommandInvoked :=
    procedure(AId: string)
    begin
      if ShortcutTips <> nil then
      begin
        ShortcutTips.Invoked(AId);
      end;
    end;
  Result.UsageOf :=
    function(const AId: string; out AEntry: TAtlasCommandUsageEntry): Boolean
    begin
      AEntry := TAtlasCommandUsageEntry.Create(AId);
      Result := (CommandUsage <> nil) and CommandUsage.Usage.Find(AId, AEntry);
    end;
end;

/// <summary>Laufende Anbieter der Hilfe zu Atlas-Elementen (Modul Hilfe), bei jedem Aufruf neu (Regel 3).</summary>
function HelpProviders: TAtlasHelpProvidersFunc;
begin
  Result :=
    function: TArray<IInterface>
    var
      mContributions: IAtlasModuleContributions;
    begin
      Result := nil;
      mContributions := ModuleContributions;
      if mContributions <> nil then
      begin
        Result := mContributions.Active(IAtlasHelpProvider);
      end;
    end;
end;

/// <summary>Aufrufe einer Taste der IDE; Release gibt ABinding frei.</summary>
function KeyParts(ABinding: TAtlasIdeKeyBinding): TAtlasKeyBindingParts;
begin
  Result.Rebind :=
    procedure(AKey: Word; APriority: Boolean; const AWhat: string)
    begin
      ABinding.Rebind(AKey, APriority, AWhat);
    end;
  Result.Key :=
    function: Word
    begin
      Result := ABinding.Key;
    end;
  Result.Release :=
    procedure
    begin
      ABinding.Free;
    end;
end;

/// <summary>Tastenbelegung über die Bindungen und die Konfliktprüfung der Befehle.</summary>
function KeyBindingsHooks: TAtlasKeyBindingsHooks;
begin
  Result.NewBinding :=
    function(const AName, ADisplayName: string; const AAction: TProc): TAtlasKeyBindingParts
    begin
      Result := KeyParts(TAtlasIdeKeyBinding.CreateWrapped(AName, ADisplayName, AAction));
    end;
  Result.Owner := TAtlasIdeKeys.Owner;
  Result.Decide := TAtlasIdeKeys.Decide;
  Result.ForeignCompletions := TAtlasIdeKeys.ForeignCompletions;
  Result.CommandShortCuts :=
    function: TFunc<string, string>
    begin
      Result := TAtlasIdeKeyMap.AtlasShortCuts();
    end;
end;

/// <summary>F1 über die Tasten von ElementHelp.</summary>
function HelpKeysHooks: TAtlasHelpKeysHooks;
begin
  // Ein Modul kann IAtlasHelpKeys noch nach dem Abbau halten: dann ohne Wirkung.
  Result.AddKey :=
    procedure(AOwner: TComponent; const ATopicOf: TAtlasHelpTopicFunc)
    begin
      if GHelp <> nil then
      begin
        GHelp.AddKey(AOwner, ATopicOf);
      end;
    end;
  Result.SetWindowTopic :=
    procedure(const AWindow: string; const ATopicOf: TAtlasHelpTopicFunc)
    begin
      if GHelp <> nil then
      begin
        GHelp.SetWindowTopic(AWindow, ATopicOf);
      end;
    end;
end;

function ElementHelp: TAtlasIdeHelp;
begin
  Result := GHelp;
end;

procedure InstallCommandsServices;
var
  mRegistry: IAtlasModuleRegistry;
  mBindings: IAtlasKeyBindings;
  mHelpKeys: IAtlasHelpKeys;
begin
  TAtlasCommandsServices.Use(NewHost);
  if GHelp = nil then
  begin
    GHelp := TAtlasIdeHelp.Create(HelpProviders());
  end;
  mRegistry := AtlasModuleRegistry;
  if mRegistry = nil then
  begin
    Exit;
  end;
  if GKeyBindings = nil then
  begin
    mBindings := TAtlasKeyBindings.Create(KeyBindingsHooks);
    GKeyBindings := mRegistry.Provide(IAtlasKeyBindings, mBindings);
  end;
  if GHelpKeys = nil then
  begin
    mHelpKeys := TAtlasHelpKeys.Create(HelpKeysHooks);
    GHelpKeys := mRegistry.Provide(IAtlasHelpKeys, mHelpKeys);
  end;
end;

/// <summary>Anmeldung ARegistration zurücknehmen und leeren.</summary>
procedure Revoke(var ARegistration: IAtlasRegistration);
begin
  if ARegistration <> nil then
  begin
    ARegistration.Revoke;
    ARegistration := nil;
  end;
end;

procedure RevokeCommandsServices;
begin
  Revoke(GHelpKeys);
  Revoke(GKeyBindings);
  FreeAndNil(GHelp);
  TAtlasCommandsServices.Use(Default(TAtlasCommandsHost));
end;

end.
