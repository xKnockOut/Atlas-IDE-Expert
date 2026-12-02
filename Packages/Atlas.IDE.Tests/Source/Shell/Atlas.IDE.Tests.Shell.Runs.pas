unit Atlas.IDE.Tests.Shell.Runs;

// Läufe des Moduls Tests für den Adapter Atlas.IDE.Tests.Adapters.Runs (#69, #1120, #763, #764, #1775): beantwortet
// Läufe, Build, Debuggen und Speichern mit den Teilen der Composition. Läufer, Debugger-Teil und Tests beim Speichern
// leben nur, solange der Teil Tests läuft; die Composition reicht sie als TAtlasTestsRunParts herein.

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Adapters.Runs,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Testing.OnSaveRuns;

type
  /// <summary>Teile der Composition; Läufer, Debugger-Teil und Tests beim Speichern sind nil, solange der Teil
  /// Tests nicht läuft.</summary>
  TAtlasTestsRunParts = record
    Tests: TFunc<TAtlasIdeTests>;
    Debugger: TFunc<TAtlasIdeTestDebugger>;
    OnSave: TFunc<TAtlasIdeTestsOnSave>;
    MutationBusy: TFunc<Boolean>;
    WarnTestsOff: TProc;
    ExplorerFileSaved: TAtlasTestsFileProc;
  end;

  TAtlasTestsShellRuns = class
  public
    /// <summary>Methodenreferenzen für TAtlasTestsRuns über AParts.</summary>
    class function Hooks(const AParts: TAtlasTestsRunParts): TAtlasTestsRunsHooks; static;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tests.Testing.Texts;

function BuildEvaluatedHook(const AParts: TAtlasTestsRunParts): TAtlasTestsBuildEvaluatedProc;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      const AVerdict: TAtlasBuildVerdict)
    var
      mTests: TAtlasIdeTests;
    begin
      // Tests nach dem Build (#69), nach derselben Bewertung wie Zusammenfassung und Benachrichtigung (#530).
      mTests := AParts.Tests();
      if mTests <> nil then
      begin
        mTests.BuildFinished(AProject, AVerdict.Effective);
      end;
    end;
end;

function RunTestsHook(const AParts: TAtlasTestsRunParts): TAtlasTestsRunTestsProc;
begin
  Result :=
    procedure(const AFileName: string; const ATests: TArray<string>)
    var
      mTests: TAtlasIdeTests;
    begin
      mTests := AParts.Tests();
      if mTests <> nil then
      begin
        mTests.RunTests(AFileName, ATests, False);
      end
      else
      begin
        AParts.WarnTestsOff();
      end;
    end;
end;

function RunProjectHook(const AParts: TAtlasTestsRunParts): TAtlasTestsRunProjectFunc;
begin
  Result :=
    function(const ATestProject: string; out AReason: string): Boolean
    var
      mTests: TAtlasIdeTests;
    begin
      mTests := AParts.Tests();
      if mTests = nil then
      begin
        AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.WelcomeQuickReasonTestsOff);
        Exit(False);
      end;
      Result := mTests.RunProject(ATestProject, AReason);
    end;
end;

function DebugByNameHook(const AParts: TAtlasTestsRunParts): TAtlasTestsDebugByNameFunc;
begin
  Result :=
    function(const AProject, AFullName: string; out AReason: string): Boolean
    var
      mDebugger: TAtlasIdeTestDebugger;
    begin
      AReason := '';
      Result := False;
      mDebugger := AParts.Debugger();
      if mDebugger <> nil then
      begin
        Result := mDebugger.DebugByName(AProject, AFullName, AReason);
      end;
    end;
end;

function LocateByNameHook: TAtlasTestsLocateByNameFunc;
begin
  Result :=
    function(const AProject, AFullName: string; out AFileName: string; out ALine: Integer): Boolean
    begin
      Result := TAtlasIdeTestDebugger.LocateByName(AProject, AFullName, AFileName, ALine);
    end;
end;

function BusyHook(const AParts: TAtlasTestsRunParts): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    var
      mTests: TAtlasIdeTests;
    begin
      mTests := AParts.Tests();
      Result := ((mTests <> nil) and mTests.Busy) or AParts.MutationBusy();
    end;
end;

function FileSavedHook(const AParts: TAtlasTestsRunParts): TAtlasTestsFileProc;
begin
  Result :=
    procedure(const AFileName: string)
    var
      mOnSave: TAtlasIdeTestsOnSave;
    begin
      // Fenster „Atlas-Tests“ (#1776): gespeicherte Testunit neu lesen.
      AParts.ExplorerFileSaved(AFileName);
      // Betroffene Tests beim Speichern (#1775).
      mOnSave := AParts.OnSave();
      if mOnSave <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.Build,
          procedure
          begin
            mOnSave.FileSaved(AFileName);
          end);
      end;
    end;
end;

{ TAtlasTestsShellRuns }

class function TAtlasTestsShellRuns.Hooks(const AParts: TAtlasTestsRunParts): TAtlasTestsRunsHooks;
begin
  // Jede Referenz in einer eigenen Routine: Gemeinsame Rahmen anonymer Methoden halten sich sonst fest.
  Result := Default(TAtlasTestsRunsHooks);
  Result.BuildEvaluated := BuildEvaluatedHook(AParts);
  Result.RunTests := RunTestsHook(AParts);
  Result.RunProject := RunProjectHook(AParts);
  Result.DebugByName := DebugByNameHook(AParts);
  Result.LocateByName := LocateByNameHook;
  Result.Busy := BusyHook(AParts);
  Result.FileSaved := FileSavedHook(AParts);
end;

end.
