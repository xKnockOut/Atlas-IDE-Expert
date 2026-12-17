/// <summary>Quelle von TAtlasSettings (#3093) über TAtlasIdeSettings.</summary>
/// <remarks>
/// Quelle von TAtlasSettings (Atlas.Plugin.Settings.Access, #3093) über TAtlasIdeSettings: aktuelle und gespeicherte
/// Werte, Speichern, Stand und die Sitzungswerte der Schnellschalter (#604) samt Abgleich mit der IDE. So lesen die
/// Module die Einstellungen, ohne Atlas.IDE.Base.Core.Settings einzubinden;
/// Atlas.IDE.Base.Shell.Composition.BaseContracts meldet die Quelle an.</remarks>
unit Atlas.IDE.Base.Shell.Composition.SettingsSource;

interface

uses
  Atlas.Plugin.Settings.Access;

/// <summary>Quelle von TAtlasSettings über TAtlasIdeSettings.</summary>
function IdeSettingsSource: TAtlasSettingsSource;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Platform.StructureSwitch;

/// <summary>Schnellschalter für die Quelle von TAtlasSettings: Sitzungswerte, Beschriftung, Abgleich mit der IDE.
/// </summary>
procedure AddSessionAccess(var ASource: TAtlasSettingsSource);
begin
  ASource.SessionValue :=
    function(const AKey: string; out AValue: Boolean): Boolean
    begin
      AValue := False;
      Result := TAtlasIdeSettings.Session.TryGet(AKey, AValue);
    end;
  ASource.PutSessionValue :=
    procedure(AKey: string; AValue: Boolean)
    var
      mSession: TAtlasToggleSession;
    begin
      mSession := TAtlasIdeSettings.Session;
      mSession.Put(AKey, AValue);
      TAtlasIdeSettings.SetSession(mSession);
    end;
  ASource.DropSessionValue :=
    procedure(AKey: string)
    var
      mSession: TAtlasToggleSession;
    begin
      mSession := TAtlasIdeSettings.Session;
      mSession.Drop(AKey);
      TAtlasIdeSettings.SetSession(mSession);
    end;
  ASource.ToggleCaption :=
    function(AKey: string): string
    var
      mToggle: TAtlasQuickToggle;
    begin
      Result := '';
      if TAtlasQuickToggles.Find(TAtlasIdeSettings.QuickToggles, AKey, mToggle) then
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
      Result := TAtlasIdeSettings.Current;
    end;
  Result.Stored :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasIdeSettings.Stored;
    end;
  Result.Update :=
    procedure(ASettings: TAtlasPluginSettings)
    begin
      TAtlasIdeSettings.Update(ASettings);
    end;
  Result.Revision :=
    function: Cardinal
    begin
      Result := TAtlasIdeSettings.Revision;
    end;
  AddSessionAccess(Result);
end;

end.
