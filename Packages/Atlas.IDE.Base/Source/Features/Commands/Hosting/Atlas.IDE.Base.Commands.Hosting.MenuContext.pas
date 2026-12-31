/// <summary>Lage beim Öffnen des Untermenüs „Atlas“ im Editor: Datei, Formular, Debugger und Befunde.</summary>
/// <remarks>
/// Lage beim Öffnen des Untermenüs „Atlas“ im Kontextmenü des Editors
/// (TAtlasMenuContext, Regeln in Atlas.IDE.Base.Commands.Hosting.MenuRules): Datei und
/// Text der obersten Editoransicht, ob ihr Modul ein Formular hat, ob ein
/// Prozess debuggt wird, Zahl der Befunde der Datei. Refresh liest sie beim
/// Öffnen des Menüs neu (nie im Leerlauf). Solange sie nie gelesen wurde oder
/// das Lesen scheiterte, gilt sie als unbekannt und alle Einträge bleiben
/// sichtbar.
/// Die Einstellungen commands.editorContextMenu.contextual (nur passende
/// Einträge) und commands.editorContextMenu.groups (gezeigte Untermenüs) fragt
/// das Kontextmenü hier ab.
/// Das Hauptmenü „Atlas“ fragt MainMenuApplies: Lage aus „Projekt offen“
/// (TAtlasIdeOpenWatch) und „Debug-Sitzung“, nach commands.atlasMenu.contextual.</remarks>
unit Atlas.IDE.Base.Commands.Hosting.MenuContext;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasIdeMenuContext = class
  private class var
    FContext: TAtlasMenuContext;
    FKnown: Boolean;
  public
    /// <summary>Lage aus der IDE neu lesen; bei einem Fehler unbekannt.</summary>
    class procedure Refresh; static;
    /// <summary>Zuletzt gelesene Lage.</summary>
    class function Current: TAtlasMenuContext; static;
    /// <summary>Passt ein Eintrag mit der Bedingung AWhen? Ohne Lage oder mit abgeschalteter Einstellung immer.
    /// </summary>
    class function Applies(const AWhen: TAtlasMenuWhen): Boolean; static;
    /// <summary>Passt ein Eintrag des Hauptmenüs „Atlas“ mit der Bedingung AWhen? Lage aus „Projekt offen“ und
    /// „Debug-Sitzung“, jedes Mal neu gelesen; mit commands.atlasMenu.contextual aus immer.</summary>
    class function MainMenuApplies(const AWhen: TAtlasMenuWhen): Boolean; static;
    /// <summary>Zeigt commands.editorContextMenu.groups das Untermenü mit der Kennung AKey?</summary>
    class function GroupShown(const AKey: string): Boolean; static;
    /// <summary>Zahl der Befunde der Datei, wenn nur Passendes gezeigt wird und die Lage bekannt ist; sonst 0.
    /// </summary>
    class function ProblemCount: Integer; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Commands.Hosting.MenuRules,
  Atlas.Plugin.Settings.ContextMenuGroups,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Commands.Hosting.Services;

/// <summary>Hat das Modul ein Formular (DFM bzw. FMX im Designer)?</summary>
function ModuleHasForm(const AModule: IOTAModule): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if AModule = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if Supports(AModule.ModuleFileEditors[mIndex], IOTAFormEditor) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Wird gerade ein Prozess debuggt?</summary>
function Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

/// <summary>Zahl der Befunde von AFileName aus dem Problemspeicher der Registry (IAtlasProblemStore); 0 ohne
/// Quelle.</summary>
function ProblemsOf(const AFileName: string): Integer;
var
  mRegistry: IAtlasModuleRegistry;
  mItem: IInterface;
  mStore: IAtlasProblemStore;
begin
  Result := 0;
  mRegistry := TAtlasCommandsServices.Registry;
  if (AFileName = '') or (mRegistry = nil) then
  begin
    Exit;
  end;
  for mItem in mRegistry.FindAll(IAtlasProblemStore) do
  begin
    if Supports(mItem, IAtlasProblemStore, mStore) and mStore.Available then
    begin
      Result := Length(mStore.ForFile(AFileName));
      Exit;
    end;
  end;
end;

{ TAtlasIdeMenuContext }

class procedure TAtlasIdeMenuContext.Refresh;
var
  mEditors: IOTAEditorServices;
  mView: IOTAEditView;
  mFileName, mText: string;
  mForm: Boolean;
begin
  FKnown := False;
  try
    mFileName := '';
    mText := '';
    mForm := False;
    if Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
    begin
      mView := mEditors.TopView;
    end;
    if (mView <> nil) and (mView.Buffer <> nil) then
    begin
      mFileName := mView.Buffer.FileName;
      mText := TAtlasEditorBuffer.Text(mView.Buffer);
      mForm := ModuleHasForm(mView.Buffer.Module);
    end;
    FContext := TAtlasMenuContextRules.Read(mFileName, mText, mForm, Debugging, ProblemsOf(mFileName));
    FContext.ProjectOpen := TAtlasIdeOpenWatch.ProjectOpen;
    FKnown := True;
  except
    on E: Exception do
      TAtlasGuard.Log('Context menu: cannot read the editor state: ' + E.Message);
  end;
end;

class function TAtlasIdeMenuContext.Current: TAtlasMenuContext;
begin
  Result := FContext;
end;

class function TAtlasIdeMenuContext.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Result := TAtlasMenuContextRules.Applies(FKnown, TAtlasSettings.Current.EditorContextMenuContextual, AWhen,
    FContext);
end;

class function TAtlasIdeMenuContext.MainMenuApplies(const AWhen: TAtlasMenuWhen): Boolean;
var
  mContext: TAtlasMenuContext;
begin
  if not Assigned(AWhen) or not TAtlasSettings.Current.AtlasMenuContextual then
  begin
    Exit(True);
  end;
  Result := True;
  try
    mContext := TAtlasMenuContextRules.MainMenu(TAtlasIdeOpenWatch.ProjectOpen, Debugging);
    Result := TAtlasMenuContextRules.Applies(True, True, AWhen, mContext);
  except
    on E: Exception do
      TAtlasGuard.Log('Atlas menu: cannot read the IDE state: ' + E.Message);
  end;
end;

class function TAtlasIdeMenuContext.GroupShown(const AKey: string): Boolean;
begin
  Result := TAtlasContextMenuGroupNames.Shown(TAtlasSettings.Current.EditorContextMenuGroups, AKey);
end;

class function TAtlasIdeMenuContext.ProblemCount: Integer;
begin
  Result := 0;
  if FKnown and TAtlasSettings.Current.EditorContextMenuContextual then
  begin
    Result := FContext.ProblemCount;
  end;
end;

end.
