/// <summary>Läufe des Moduls Tests für den Adapter: beantwortet Läufe, Build, Debuggen und Speichern mit den Teilen der
/// Composition.</summary>
/// <remarks>
/// Läufe des Moduls Tests für den Adapter Atlas.IDE.Tests.Adapters.Runs (#69, #1120, #763, #764, #1775): beantwortet
/// Läufe, Build, Debuggen und Speichern mit den Teilen der Composition. Läufer, Debugger-Teil und Tests beim Speichern
/// leben nur, solange der Teil Tests läuft; die Composition reicht sie als TAtlasTestsRunParts herein.</remarks>
unit Atlas.IDE.Tests.Shell.Runs;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Adapters.Runs,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.SeriesRun,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.OnSaveRuns,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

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
    /// <summary>Gelesene Units der Testprojekte, geteilt von Läufer, Fenster „Atlas-Tests“ und Testliste; lebt, solange
    /// das Modul angemeldet ist.</summary>
    Scans: IAtlasTestUnitScans;
  end;

  TAtlasTestsShellRuns = class
  public
    /// <summary>Methodenreferenzen für TAtlasTestsRuns über AParts.</summary>
    class function Hooks(const AParts: TAtlasTestsRunParts): TAtlasTestsRunsHooks; static;
    /// <summary>Läufe über AParts als IAtlasBuildVerdictListener, IAtlasFollowsSaves, IAtlasTestRunner und (Verträge
    /// zwischen Modulen) IAtlasTestsSource und IAtlasTestCatalog (#2644) in AScope bereitstellen.</summary>
    class procedure ProvideIn(const AScope: IAtlasModuleScope; const AParts: TAtlasTestsRunParts); static;
    /// <summary>Prozessläufer der Versionsverwaltung für das Testprogramm; bricht auch ab, wenn eine Serie
    /// abgebrochen wird (AStop, #1782).</summary>
    class function Process(AStop: TAtlasIdeTestStop): TAtlasTestsRunnerFactory; static;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Adapters.Catalog,
  Atlas.IDE.Tests.Testing.Internals.Texts;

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
      // Gespeicherte Unit beim nächsten Mal neu lesen; das Fenster „Atlas-Tests“ (#1776) füllt sich danach neu.
      AParts.Scans.Forget(AFileName);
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

/// <summary>Abbruch des Läufers (ACancelled, Entladen) oder der Serie (AStop, #1782); AKeep hält AStop am Leben,
/// solange der Thread des Laufs fragt.</summary>
function StopOrCancelled(const ACancelled: TFunc<Boolean>; AStop: TAtlasIdeTestStop;
  const AKeep: IInterface): TFunc<Boolean>;
var
  mCancelled: TFunc<Boolean>;
  mStop: TAtlasIdeTestStop;
  mKeep: IInterface;
begin
  mCancelled := ACancelled;
  mStop := AStop;
  mKeep := AKeep;
  Result :=
    function: Boolean
    begin
      Result := ((mKeep <> nil) and mStop.Requested) or (Assigned(mCancelled) and mCancelled());
    end;
end;

class function TAtlasTestsShellRuns.Process(AStop: TAtlasIdeTestStop): TAtlasTestsRunnerFactory;
var
  mStop: TAtlasIdeTestStop;
  mKeep: IInterface;
begin
  mStop := AStop;
  mKeep := AStop;
  Result :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsProcessRunner.Create(False, StopOrCancelled(ACancelled, mStop, mKeep));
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
  Result.LocateByName := LocateByNameHook();
  Result.Busy := BusyHook(AParts);
  Result.FileSaved := FileSavedHook(AParts);
end;

class procedure TAtlasTestsShellRuns.ProvideIn(const AScope: IAtlasModuleScope; const AParts: TAtlasTestsRunParts);
var
  mRuns: IInterface;
begin
  mRuns := TAtlasTestsRuns.Create(Hooks(AParts)) as IAtlasTestRunner;
  AScope.Provide(IAtlasBuildVerdictListener, mRuns);
  AScope.Provide(IAtlasFollowsSaves, mRuns);
  AScope.Provide(IAtlasTestRunner, mRuns);
  AScope.Provide(IAtlasTestsSource, mRuns);
  AScope.Provide(IAtlasTestCatalog, TAtlasIdeTestCatalog.Create(AParts.Tests, AParts.Scans) as IAtlasTestCatalog);
end;

end.
