/// <summary>Modul Debugger, Teil der Komposition: Stichproben-Profiler.</summary>
/// <remarks>
/// Modul Debugger, Teil der Komposition: Stichproben-Profiler (#2057). Liefert
/// das Teil der Feature-Tabelle (nur mit debug.profiler), die Befehle
/// „Profil“ (Fenster), „Mit Profil ausführen“ und „Profil starten/beenden“
/// (im Atlas-Menü über Atlas.IDE.Debugger.Shell.Composition) und das Weiterreichen von Einstellungen und
/// Thema; Atlas.IDE.Debugger.Shell.Composition stellt sie über den Scope des Moduls
/// bereit.</remarks>
unit Atlas.IDE.Debugger.Shell.Profiler;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>AScopeOf liefert den Scope des Moduls für Antworten des Servers.</summary>
function ProfilerParts(const AScopeOf: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
/// <summary>Befehle „Profil“, „Mit Profil ausführen“ und „Profil starten/beenden“.</summary>
function ProfilerCommands: TArray<TAtlasModuleCommand>;
/// <summary>Übernimmt geänderte Einstellungen debug.profiler* in das Profilfenster.</summary>
procedure ApplyProfilerSettings;
/// <summary>Überträgt ein neues IDE-Thema auf das Profilfenster.</summary>
procedure ProfilerThemeChanged;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Debugger.Debug.Hosting.Profiler,
  Atlas.IDE.Debugger.Debug.Hosting.ProfileTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Settings;

const
  cWindowCommand = 'Atlas.DebugProfile';
  cRunCommand = 'Atlas.DebugProfileRun';
  cToggleCommand = 'Atlas.DebugProfileToggle';

function ProfilerVisible: Boolean;
begin
  Result := TAtlasDebuggerSettings.Current.DebugProfiler;
end;

function ProfilerParts(const AScopeOf: TFunc<IAtlasModuleScope>): TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Nur Zeitgeber und Fenster; gemessen wird im Server.
    TAtlasFeaturePart.When('DebugProfiler',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and ProfilerVisible;
      end,
      function: Boolean
      begin
        Result := TAtlasIdeDebugProfiler.Started;
      end,
      procedure
      begin
        TAtlasIdeDebugProfiler.Start(AScopeOf,
          procedure(AText: string)
          begin
            TAtlasIdeHost.Message(AText);
          end);
      end, TAtlasIdeDebugProfiler.Release)];
end;

/// <summary>Befehl abgesichert ausführen (#493), sichtbar nur mit debug.profiler.</summary>
function ProfilerCommand(const AId: string; ATextId: TAtlasProfileTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasProfileStrings.Text(ATextId);
  Result.Run :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Debugger, ARun);
    end;
  Result.Visible := AVisible;
end;

function ProfilerCommands: TArray<TAtlasModuleCommand>;
begin
  Result := [
    ProfilerCommand(cWindowCommand, TAtlasProfileTextId.ProfileWindowCommand, TAtlasIdeDebugProfiler.ShowWindow,
      ProfilerVisible),
    ProfilerCommand(cRunCommand, TAtlasProfileTextId.ProfileRunCommand, TAtlasIdeDebugProfiler.RunWithProfile,
      ProfilerVisible),
    ProfilerCommand(cToggleCommand, TAtlasProfileTextId.ProfileToggleCommand, TAtlasIdeDebugProfiler.Toggle,
      ProfilerVisible)];
end;

procedure ApplyProfilerSettings;
begin
  TAtlasIdeDebugProfiler.ApplySettings;
end;

procedure ProfilerThemeChanged;
begin
  TAtlasIdeDebugProfiler.ThemeChanged;
end;

end.
