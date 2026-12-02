unit Atlas.IDE.Base.Shell.Composition.DiagnosticsAccess;

// Zugänge der Diagnose (#3093) zu Diensten anderer Teile von Base, die sie selbst nicht einbinden darf: die
// Einstellungen samt Schnellschaltern (#604) und Verlauf für den abgesicherten Start (#722), die
// experimentellen Funktionen für den Fehlerbericht (#108), das Umschalten des Diagnosemodus (#479) und Ordner
// und Registrierungsschlüssel der IDE für das Update.
// Fehlerbericht und Diagnosemodus bekommen ihre Zugänge ab der Unit-Initialisierung bis zur Finalisierung.

interface

uses
  Atlas.IDE.Base.Core.Diagnostics.SafeMode,
  Atlas.IDE.Base.Platform.Updates.Service;

/// <summary>Einstellungen für den abgesicherten Start.</summary>
function SafeModeSettings: TAtlasSafeModeSettings;
/// <summary>Ordner der Packages und Registrierungsschlüssel der IDE für das Update.</summary>
function UpdateHost: TAtlasIdeUpdateHost;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Core.Settings.QuickToggles,
  Atlas.IDE.Foundation.Settings,
  Atlas.IDE.Foundation.Host,
  Atlas.IDE.Settings.QuickToggles,
  Atlas.IDE.Base.Core.Diagnostics.Timing,
  Atlas.IDE.Base.Platform.Diagnostics.BugReport;

function EnabledFeatures: TArray<string>;
var
  mToggle: TAtlasQuickToggle;
  mSettings: TAtlasPluginSettings;
  mValue: Boolean;
begin
  Result := nil;
  mSettings := TAtlasIdeSettings.Current;
  for mToggle in TAtlasIdeSettings.QuickToggles do
  begin
    if TAtlasQuickToggles.GetFlag(mSettings, mToggle.Key, mValue) and mValue then
    begin
      Result := Result + [mToggle.Key];
    end;
  end;
end;

function Suggestions(const AChangedKeys: TArray<string>; const AFailures: TFunc<string, Integer>): TArray<string>;
var
  mToggles: TArray<TAtlasQuickToggle>;
  mToggle: TAtlasQuickToggle;
  mKey: string;
begin
  Result := nil;
  mToggles := TAtlasIdeSettings.QuickToggles;
  for mKey in TAtlasQuickToggles.SafeSuggestions(mToggles, AChangedKeys, AFailures) do
  begin
    if TAtlasQuickToggles.Find(mToggles, mKey, mToggle) then
    begin
      Result := Result + [mToggle.Caption];
    end;
  end;
end;

function LastChangeAt: TDateTime;
begin
  Result := 0;
  if TAtlasIdeSettings.History.Count > 0 then
  begin
    Result := TAtlasIdeSettings.History[0].ChangedAt;
  end;
end;

function SafeModeSettings: TAtlasSafeModeSettings;
begin
  Result := Default(TAtlasSafeModeSettings);
  Result.EnabledFeatures :=
    function: TArray<string>
    begin
      Result := EnabledFeatures;
    end;
  Result.EnterSafeSession :=
    procedure
    begin
      TAtlasIdeSettings.SetSession(TAtlasQuickToggles.SafeSession(TAtlasIdeSettings.QuickToggles));
    end;
  Result.LeaveSafeSession :=
    procedure
    begin
      TAtlasIdeSettings.SetSession(Default(TAtlasToggleSession));
    end;
  Result.Suggestions := Suggestions;
  Result.LastChangedKeys :=
    function: TArray<string>
    begin
      Result := TAtlasIdeSettings.History.LastChangedKeys(TAtlasIdeSettings.Stored);
    end;
  Result.LastChangeAt :=
    function: TDateTime
    begin
      Result := LastChangeAt;
    end;
  Result.RestoreLast :=
    procedure
    begin
      TAtlasIdeSettings.Restore(0);
    end;
end;

function UpdateHost: TAtlasIdeUpdateHost;
begin
  Result := Default(TAtlasIdeUpdateHost);
  Result.InstallFolder := TAtlasIdeHost.InstallFolder;
  Result.RegistryKey := TAtlasIdeHost.BaseRegistryKey;
end;

/// <summary>Zugänge für Fehlerbericht und Diagnosemodus setzen.</summary>
procedure ProvideAccess;
begin
  TAtlasIdeBugReport.Experimental :=
    function: TArray<string>
    begin
      Result := TAtlasIdeSettings.ActiveExperimental;
    end;
  TAtlasIdeDiagnosticMode.OnSwitch :=
    procedure(AKey: string)
    begin
      TAtlasIdeQuickToggles.Switch(AKey);
    end;
end;

initialization
  ProvideAccess;

finalization
  TAtlasIdeDiagnosticMode.OnSwitch := nil;
  TAtlasIdeBugReport.Experimental := nil;

end.
