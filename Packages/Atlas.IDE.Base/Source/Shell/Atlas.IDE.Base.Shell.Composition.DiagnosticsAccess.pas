/// <summary>Zugänge der Diagnose (#3093) zu Diensten anderer Teile von Base.</summary>
/// <remarks>
/// Zugänge der Diagnose (#3093) zu Diensten anderer Teile von Base, die sie selbst nicht einbinden darf: die
/// Einstellungen samt Schnellschaltern (#604) und Verlauf für den abgesicherten Start (#722), das
/// Umschalten, das Fenster, die Taste und das Warten auf das Ende
/// eines Compiles für den Diagnosemodus (#479) und Ordner
/// und Registrierungsschlüssel der IDE für das Update.
/// Auch die Eingabe des Diagnosepakets für „Auswerten“ (#3636) kommt von hier: Sie liest Projekte der IDE (ToolsAPI),
/// was der Diagnosemodus nicht einbinden darf. Das Stabilitätsbuch für seinen Reiter (#4016) liefert
/// Composition.Stability.
/// Der Diagnosemodus bekommt sein Umschalten ab der Unit-Initialisierung bis zur Finalisierung.</remarks>
unit Atlas.IDE.Base.Shell.Composition.DiagnosticsAccess;

interface

uses
  Atlas.IDE.Base.Core.Diagnostics.SafeMode,
  Atlas.IDE.Base.Core.Diagnostics.Timing,
  Atlas.Vcl.Updates.Service;

/// <summary>Einstellungen für den abgesicherten Start.</summary>
function SafeModeSettings: TAtlasSafeModeSettings;
/// <summary>Ordner der Packages und Registrierungsschlüssel der IDE für das Update.</summary>
function UpdateHost: TAtlasIdeUpdateHost;
/// <summary>Taste und Compile-Sperre für den Diagnosemodus anlegen; ReleaseDiagnosticModeHost gibt sie frei.
/// </summary>
function DiagnosticModeHost: TAtlasDiagnosticModeHost;
/// <summary>Taste zuerst abmelden (#493), danach die Compile-Sperre freigeben; nach dem Diagnosemodus aufrufen.
/// </summary>
procedure ReleaseDiagnosticModeHost;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Settings.Hosting.QuickToggles,
  Atlas.IDE.Base.Commands.Hosting.IdeKeys,
  Atlas.ToolsApi.Compile.IdleGate,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Package,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Vcl.Diagnostics.PluginFrame,
  Atlas.ToolsApi.Diagnostics.PackageInput,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Base.Shell.Composition.Stability;

var
  DiagnosticModeKey: TAtlasIdeKeyBinding;
  /// <summary>Öffnet das Fenster des Diagnosemodus erst ohne laufenden Compile.</summary>
  DiagnosticModeGate: TAtlasIdeBuildIdleGate;
  /// <summary>Fenster „Atlas-Diagnose“, zwischen Prepare und Release des Diagnosemodus.</summary>
  DiagnosticDock: TAtlasFrameDock;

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

/// <summary>Meldet das Fenster „Atlas-Diagnose“ bei der IDE an, damit es angedockt seinen Platz behält (#879); AOnFrame
/// bekommt jeden neuen Frame.</summary>
procedure PrepareDiagnosticDock(const AOnFrame: TProc<TAtlasDiagnosticsFrame>);
begin
  // Anmelden legt nichts an. Selbst öffnet der Diagnosemodus das Fenster erst nach dem Build
  // (TAtlasIdeBuildIdleGate): Ein Dockfenster während eines Builds anzulegen, lässt die IDE abstürzen.
  FreeAndNil(DiagnosticDock);
  DiagnosticDock := TAtlasFrameDock.Create('AtlasDiagnostics',
    function: string
    begin
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagnosticCaption);
    end, TAtlasDiagnosticsFrame,
    procedure(AFrame: TCustomFrame)
    begin
      AOnFrame(TAtlasDiagnosticsFrame(AFrame));
    end);
end;

/// <summary>Frame des Fensters „Atlas-Diagnose“; nil, solange es nicht angelegt ist.</summary>
function DiagnosticFrame: TAtlasDiagnosticsFrame;
begin
  Result := nil;
  if (DiagnosticDock <> nil) and (DiagnosticDock.Frame is TAtlasDiagnosticsFrame) then
  begin
    Result := TAtlasDiagnosticsFrame(DiagnosticDock.Frame);
  end;
end;

/// <summary>Das andockbare Fenster „Atlas-Diagnose“ für den Diagnosemodus.</summary>
function DiagnosticWindow: TAtlasDiagnosticWindow;
begin
  Result := Default(TAtlasDiagnosticWindow);
  Result.Prepare :=
    procedure(AOnFrame: TProc<TAtlasDiagnosticsFrame>)
    begin
      PrepareDiagnosticDock(AOnFrame);
    end;
  Result.Release :=
    procedure
    begin
      FreeAndNil(DiagnosticDock);
    end;
  Result.Show :=
    function: TAtlasDiagnosticsFrame
    begin
      if DiagnosticDock <> nil then
      begin
        DiagnosticDock.Show;
      end;
      Result := DiagnosticFrame;
    end;
  Result.Frame :=
    function: TAtlasDiagnosticsFrame
    begin
      Result := DiagnosticFrame;
    end;
  Result.Visible :=
    function: Boolean
    begin
      Result := TAtlasFrameDock.IsShown(DiagnosticDock);
    end;
  Result.Hide :=
    procedure
    begin
      TAtlasFrameDock.HideIfAny(DiagnosticDock);
    end;
  Result.ApplyTheme :=
    procedure
    begin
      TAtlasFrameDock.ThemeIfAny(DiagnosticDock);
    end;
end;

function DiagnosticModeHost: TAtlasDiagnosticModeHost;
begin
  ReleaseDiagnosticModeHost;
  DiagnosticModeGate := TAtlasIdeBuildIdleGate.Create(TAtlasFeature.Settings);
  DiagnosticModeKey := TAtlasIdeKeyBinding.Create('Atlas.DiagnosticMode', 'Atlas-Diagnosemodus',
    TAtlasFeature.Settings,
    procedure
    begin
      TAtlasIdeDiagnosticMode.Toggle;
    end);
  Result := Default(TAtlasDiagnosticModeHost);
  Result.RebindKey :=
    procedure(AKey: Word; APriority: Boolean; const AWhat: string)
    begin
      if DiagnosticModeKey <> nil then
      begin
        DiagnosticModeKey.Rebind(AKey, APriority, AWhat);
      end;
    end;
  Result.RunWhenIdle :=
    procedure(AProc: TProc)
    begin
      if DiagnosticModeGate <> nil then
      begin
        DiagnosticModeGate.Run(AProc);
      end;
    end;
  Result.Window := DiagnosticWindow;
  Result.PackageInput :=
    function: TAtlasPackageInput
    begin
      Result := TAtlasIdePackageInput.Current;
    end;
  Result.Stability := StabilityAccess;
end;

procedure ReleaseDiagnosticModeHost;
begin
  FreeAndNil(DiagnosticModeKey);
  FreeAndNil(DiagnosticModeGate);
end;

/// <summary>Zugang für den Diagnosemodus setzen.</summary>
procedure ProvideAccess;
begin
  TAtlasIdeDiagnosticMode.OnSwitch :=
    procedure(AKey: string)
    begin
      TAtlasIdeQuickToggles.Switch(AKey);
    end;
end;

initialization
  ProvideAccess;

finalization
  ReleaseDiagnosticModeHost;
  TAtlasIdeDiagnosticMode.OnSwitch := nil;

end.
