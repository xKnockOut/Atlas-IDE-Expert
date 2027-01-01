/// <summary>Modul Debugger, Teil der Komposition: Stichproben-Profiler (#2057).</summary>
/// <remarks>
/// Liefert das Teil der Feature-Tabelle (nur mit debug.profiler), die Befehle „Profil“ (Fenster), „Mit Profil
/// ausführen“ und „Profil starten/beenden“ (im Atlas-Menü über Atlas.IDE.Debugger.Shell.Commands) und das
/// Weiterreichen von Einstellungen und Thema; Atlas.IDE.Debugger.Shell.Composition stellt sie über den Scope des
/// Moduls bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Profiler;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Debugger.Debug.Composition.Objects;

type
  /// <summary>Teil und Befehle des Stichproben-Profilers.</summary>
  TAtlasDebugProfilerShell = class
  private
    FObjects: TAtlasDebugObjects;
  public
    /// <summary>Arbeitet mit AObjects; die Objekte müssen dieses überleben.</summary>
    constructor Create(AObjects: TAtlasDebugObjects);
    /// <summary>AScopeOf liefert den Scope des Moduls für Antworten des Servers.</summary>
    function ProfilerParts(const AScopeOf: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
    /// <summary>Befehle „Profil“, „Mit Profil ausführen“ und „Profil starten/beenden“.</summary>
    function ProfilerCommands: TArray<TAtlasModuleCommand>;
    /// <summary>Übernimmt geänderte Einstellungen debug.profiler* in das Profilfenster.</summary>
    procedure ApplyProfilerSettings;
    /// <summary>Überträgt ein neues IDE-Thema auf das Profilfenster.</summary>
    procedure ProfilerThemeChanged;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Shell.Entries,
  Atlas.IDE.Debugger.Adapters.Module;

const
  cWindowCommand = 'Atlas.DebugProfile';
  cRunCommand = 'Atlas.DebugProfileRun';
  cToggleCommand = 'Atlas.DebugProfileToggle';

function ProfilerVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugProfiler;
end;

{ TAtlasDebugProfilerShell }

constructor TAtlasDebugProfilerShell.Create(AObjects: TAtlasDebugObjects);
begin
  inherited Create;
  FObjects := AObjects;
end;

function TAtlasDebugProfilerShell.ProfilerParts(const AScopeOf: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Nur Zeitgeber und Fenster; gemessen wird im Server.
    TAtlasFeaturePart.When('DebugProfiler',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := NotMinimal(ALevel) and ProfilerVisible;
      end,
      function: Boolean
      begin
        Result := FObjects.Run.Profiler.Started;
      end,
      procedure
      begin
        FObjects.Run.Profiler.Start(AScopeOf,
          procedure(AText: string)
          begin
            TAtlasIdeHost.Message(AText);
          end);
      end, FObjects.Run.Profiler.Release)];
end;

/// <summary>Befehl abgesichert ausführen (#493), sichtbar nur mit debug.profiler.</summary>
function ProfilerCommand(const AId: string; ATextId: TAtlasProfileTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasDebugModule.Command(AId, TAtlasProfileStrings.Text(ATextId), ARun, AVisible);
end;

{ TAtlasDebugProfilerShell }

function TAtlasDebugProfilerShell.ProfilerCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    ProfilerCommand(cWindowCommand, TAtlasProfileTextId.ProfileWindowCommand, FObjects.Run.Profiler.ShowWindow,
      ProfilerVisible),
    ProfilerCommand(cRunCommand, TAtlasProfileTextId.ProfileRunCommand, FObjects.Run.Profiler.RunWithProfile,
      ProfilerVisible),
    ProfilerCommand(cToggleCommand, TAtlasProfileTextId.ProfileToggleCommand, FObjects.Run.Profiler.Toggle,
      ProfilerVisible)];
end;

procedure TAtlasDebugProfilerShell.ApplyProfilerSettings;
begin
  FObjects.Run.Profiler.ApplySettings;
end;

procedure TAtlasDebugProfilerShell.ProfilerThemeChanged;
begin
  FObjects.Run.Profiler.ThemeChanged;
end;

end.
