/// <summary>Ausblenden am Element als Teil der Feature-Tabelle: starten, Befehle setzen und anmelden.</summary>
/// <remarks>
/// Ausblenden am Element (#628) als Teil der Feature-Tabelle (Composition.EditorDrawing): startet das Feature mit der
/// Teamdatei des aktiven Projekts und der Optionsseite, setzt seine Befehle und meldet IAtlasElementHiding über den
/// Scope des Moduls an; beim Stoppen rückwärts.</remarks>
unit Atlas.IDE.Editor.Shell.Composition.EditorHiding;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Ausblenden starten und über AScope anmelden.</summary>
procedure StartEditorHiding(const AScope: IAtlasModuleScope);
/// <summary>Anmeldung zurücknehmen, Befehle leeren, Ausblenden stoppen.</summary>
procedure StopEditorHiding;
/// <summary>Läuft das Ausblenden?</summary>
function EditorHidingStarted: Boolean;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.IDE.Base.Foundation.ElementHiding,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Settings.Hosting.Options,
  Atlas.IDE.Editor.Hide.Contract,
  Atlas.IDE.Editor.Hide.TeamFile,
  Atlas.IDE.Editor.Hide.Composition,
  Atlas.IDE.Editor.Shell.Commands.FeatureActions,
  Atlas.IDE.Editor.Adapters.EditorElements,
  Atlas.IDE.Editor.Adapters.ElementHiding;

var
  // Solange das Ausblenden läuft (#628).
  GHiding: IAtlasRegistration;

/// <summary>Einstellung AKey auf der Optionsseite zeigen.</summary>
procedure ShowSetting(AKey: string);
var
  mKey: string;
begin
  mKey := AKey;
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasOptionsRegistration.ShowSetting(mKey);
    end);
end;

/// <summary>Teamdatei des aktiven Projekts für das Ausblenden.</summary>
function HideProjectFile: TAtlasHideProjectFile;
begin
  Result.TargetFile :=
    function: string
    begin
      Result := TAtlasIdeTeamFile.TargetFile;
    end;
  Result.LoadedFolder :=
    function: string
    var
      mTeam: TAtlasTeamSettings;
    begin
      Result := '';
      mTeam := TAtlasIdeTeamFile.Current;
      if mTeam.FileName <> '' then
      begin
        Result := mTeam.Folder;
      end;
    end;
  Result.Refresh :=
    procedure
    begin
      TAtlasIdeTeamFile.Refresh;
    end;
end;

procedure StartEditorHiding(const AScope: IAtlasModuleScope);
begin
  TAtlasHideComposition.Start(ShowSetting, TAtlasEditorElements.Proxy, HideProjectFile);
  TAtlasEditorFeatureActions.Hide := TAtlasHideComposition.Actions;
  GHiding := AScope.Provide(IAtlasElementHiding,
    TAtlasElementHidingAdapter.Create(TAtlasEditorFeatureActions.Hide) as IAtlasElementHiding);
end;

procedure StopEditorHiding;
begin
  if GHiding <> nil then
  begin
    GHiding.Revoke;
    GHiding := nil;
  end;
  TAtlasEditorFeatureActions.Hide := Default(TAtlasHideActions);
  TAtlasHideComposition.Stop;
end;

function EditorHidingStarted: Boolean;
begin
  Result := GHiding <> nil;
end;

end.
