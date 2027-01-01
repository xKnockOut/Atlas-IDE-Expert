/// <summary>Quelle von TAtlasSettings (#3093) über die Einstellungen dieser IDE.</summary>
/// <remarks>
/// Quelle von TAtlasSettings (Atlas.Plugin.Settings.Access, #3093) über TAtlasIdeSettings
/// (Atlas.IDE.Base.Shell.Composition.PluginSettings): aktuelle und gespeicherte Werte, Speichern, Stand und die
/// Sitzungswerte der Schnellschalter (#604) samt Abgleich mit der IDE. So lesen die Module die Einstellungen, ohne
/// Atlas.IDE.Base.Core.Settings einzubinden;
/// Atlas.IDE.Base.Shell.Composition.BaseContracts meldet die Quelle an.</remarks>
unit Atlas.IDE.Base.Shell.Composition.SettingsSource;

interface

uses
  Atlas.Plugin.Settings.Access;

/// <summary>Quelle von TAtlasSettings über die Einstellungen dieser IDE.</summary>
function IdeSettingsSource: TAtlasSettingsSource;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.IDE.Base.Shell.Composition.PluginSettings,
  Atlas.ToolsApi.Editor.StructureSwitch;

/// <summary>Schnellschalter für die Quelle von TAtlasSettings: Sitzungswerte, Beschriftung, Abgleich mit der IDE.
/// </summary>
procedure AddSessionAccess(var ASource: TAtlasSettingsSource);
begin
  ASource.SessionValue :=
    function(const AKey: string; out AValue: Boolean): Boolean
    begin
      AValue := False;
      Result := PluginSettings.Session.TryGet(AKey, AValue);
    end;
  ASource.PutSessionValue :=
    procedure(AKey: string; AValue: Boolean)
    var
      mSession: TAtlasToggleSession;
    begin
      mSession := PluginSettings.Session;
      mSession.Put(AKey, AValue);
      PluginSettings.SetSession(mSession);
    end;
  ASource.DropSessionValue :=
    procedure(AKey: string)
    var
      mSession: TAtlasToggleSession;
    begin
      mSession := PluginSettings.Session;
      mSession.Drop(AKey);
      PluginSettings.SetSession(mSession);
    end;
  ASource.ToggleCaption :=
    function(AKey: string): string
    var
      mToggle: TAtlasQuickToggle;
    begin
      Result := '';
      if TAtlasQuickToggles.Find(PluginSettings.QuickToggles, AKey, mToggle) then
      begin
        Result := mToggle.Caption;
      end;
    end;
  ASource.SyncIde :=
    procedure
    begin
      TAtlasIdeStructureSwitch.Sync;
    end;
end;

function IdeSettingsSource: TAtlasSettingsSource;
begin
  Result := Default(TAtlasSettingsSource);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Result := PluginSettings.Current;
    end;
  Result.Stored :=
    function: TAtlasPluginSettings
    begin
      Result := PluginSettings.Stored;
    end;
  Result.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      PluginSettings.Update(ASettings);
    end;
  Result.Revision :=
    function: Cardinal
    begin
      Result := PluginSettings.Revision;
    end;
  AddSessionAccess(Result);
end;

end.
