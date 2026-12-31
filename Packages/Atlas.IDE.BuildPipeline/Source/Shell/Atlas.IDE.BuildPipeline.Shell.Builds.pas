/// <summary>Builds auf Auftrag und Bewertung der Builds des Benutzers im Modul Build-Pipeline.</summary>
/// <remarks>
/// Builds auf Auftrag (#261) und Bewertung der Builds des Benutzers (#530) des Moduls Build-Pipeline: erzeugt den
/// Läufer (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Runner) mit den Entscheidungen des Features und dem, was nur Base
/// kennt (Prüfung beim Speichern), und beantwortet für die Modulklasse IAtlasBuildJobs, IAtlasBuildRequests,
/// IAtlasCompilerMessagesListener und IAtlasBuildEvaluator. Die Basislinie fragt die Bewertung über den laufenden
/// Server (TAtlasIdeHost); die Folgen gehen über TAtlasBuildPipeline.Announce an jeden IAtlasBuildVerdictListener. Der
/// Vergleich mit dem letzten erfolgreichen Build (#2637) steht in Atlas.IDE.BuildPipeline.Shell.Compare. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Shell.Builds;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.BuildPipeline;

type
  TAtlasPipelineBuilds = class
  public
    /// <summary>Läufer an AEvents anlegen (Teil BuildPipeline).</summary>
    class procedure Start(AEvents: TAtlasCompileEvents); static;
    /// <summary>Läufer freigeben; ein offener Auftrag endet ohne Ergebnis.</summary>
    class procedure Stop; static;
    /// <summary>Gibt es den Läufer (Start gelaufen, Stop noch nicht)?</summary>
    class function Started: Boolean; static;
    /// <summary>IAtlasBuildJobs.Start.</summary>
    class function StartJob(const AJob: TAtlasBuildJob; const ADone: TAtlasBuildJobDone;
      out AReason: string): Boolean; static;
    /// <summary>IAtlasBuildRequests.Start.</summary>
    class function StartRequest(const ARequest: TAtlasBuildRequest; const ARequestedBy: string;
      const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean; static;
    /// <summary>IAtlasBuildRequests.Forget.</summary>
    class procedure Forget(const ARequestedBy: string); static;
    /// <summary>Läuft ein Auftrag? False ohne Läufer.</summary>
    class function Busy: Boolean; static;
    /// <summary>IAtlasBuildRequests.Obstacle; ohne Läufer dessen Grund.</summary>
    class function Obstacle: string; static;
    /// <summary>Meldungen des Lesers (#528) an den Läufer.</summary>
    class procedure MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject); static;
    /// <summary>Bewertung eines Builds des Benutzers (#530); Antworten des Servers nur bei offenem AScope.</summary>
    class function Evaluate(const AScope: IAtlasModuleScope; const AMessages: TArray<TAtlasCompilerMessage>;
      const AProject: TAtlasCompileProject; ASucceeded: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Build.Verdict,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Core.Host,
  Atlas.Vcl.Compile.Progress,
  Atlas.IDE.Base.Core.BuildPipeline,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Runner,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.Plan,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Compare,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Runner,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Summary,
  Atlas.IDE.BuildPipeline.Shell.Compare,
  Atlas.IDE.BuildPipeline.Shell.Settings;

var
  /// <summary>Läufer der Builds auf Auftrag (#261); lebt mit dem Teil BuildPipeline.</summary>
  GRunner: TAtlasIdeBuildRunner;
  /// <summary>Compile-Ereignisse der IDE (gehören Base) für den Ablauf der Builds (#2302); nil ohne Läufer.</summary>
  GEvents: TAtlasCompileEvents;

/// <summary>Was der Läufer vom Feature und von Base braucht.</summary>
function RunnerHooks: TAtlasIdeBuildRunnerHooks;
var
  mPlan: IAtlasBuildPipelinePlan;
begin
  mPlan := TAtlasBuildPipelinePlan.Create;
  Result := Default(TAtlasIdeBuildRunnerHooks);
  Result.Refusal :=
    function(ABusy, AForeignBuild, ADebugging: Boolean; AKind: TAtlasCompileKind): TAtlasBuildRefusal
    begin
      Result := mPlan.Refusal(ABusy, AForeignBuild, ADebugging, AKind);
    end;
  Result.CompilerBusy :=
    function: Boolean
    begin
      Result := TAtlasIdeCompilerProgress.Busy;
    end;
  Result.PressProgressOk :=
    procedure
    begin
      TAtlasIdeCompilerProgress.PressOk;
    end;
end;

/// <summary>Grund, aus dem ohne Läufer nicht gebaut wird.</summary>
function NoRunner(out AReason: string): Boolean;
begin
  Result := GRunner = nil;
  AReason := '';
  if Result then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.TestsNoBuildRunner);
  end;
end;

/// <summary>Ende eines Builds auf Auftrag als Ergebnis des Vertrags; eigene Routine, damit die Referenz nichts aus
/// StartJob einfängt.</summary>
function JobDone(const ADone: TAtlasBuildJobDone): TAtlasBuildDoneProc;
begin
  Result := nil;
  if not Assigned(ADone) then
  begin
    Exit;
  end;
  Result :=
    procedure(const AReport: TAtlasBuildReport; const AError: string)
    var
      mResult: TAtlasBuildJobResult;
    begin
      mResult := Default(TAtlasBuildJobResult);
      mResult.Error := AError;
      mResult.Succeeded := (AError = '') and AReport.Succeeded;
      mResult.OutputFile := AReport.Project.OutputFile;
      mResult.DurationMs := AReport.DurationMs;
      ADone(mResult);
    end;
end;

{ Bewertung (#530) }

/// <summary>Antwort des Servers (JSON-Text, '' bei Zeitlimit oder Fehler) als Basislinie je Meldung; nil = alles
/// zählt.</summary>
function BaselinedOfAnswer(const AAnswer: string; ACount: Integer): TArray<Boolean>;
var
  mValue: TJSONValue;
begin
  mValue := nil;
  if AAnswer <> '' then
  begin
    mValue := TJSONObject.ParseJSONValue(AAnswer);
  end;
  try
    Result := TAtlasBuildVerdicts.BaselinedOf(mValue, ACount);
  finally
    mValue.Free;
  end;
end;

/// <summary>Fragt den laufenden Server, welche Meldungen eines Builds von AProjectFile in der Basislinie stehen;
/// ohne laufenden Server nicht (False), dann zählt alles. Den Server startet Atlas dafür nicht (#874).</summary>
function BaselineClassifier(const AScope: IAtlasModuleScope; const AProjectFile: string): TAtlasBuildClassify;
var
  mScope: IAtlasModuleScope;
  mUri: string;
begin
  mScope := AScope;
  mUri := TLspSession.PathToUri(AProjectFile);
  Result :=
    function(const AMessages: TArray<TAtlasCompilerMessage>; const ADone: TAtlasBuildBaselined): Boolean
    var
      mCount: Integer;
      mDone: TAtlasBuildBaselined;
    begin
      mCount := Length(AMessages);
      mDone := ADone;
      Result := TAtlasIdeHost.RunServerCommandAsync(mScope, TAtlasFeature.Build, TAtlasBuildVerdicts.cClassifyCommand,
        TAtlasBuildVerdicts.Arguments(mUri, AMessages), TAtlasBuildVerdicts.cClassifyTimeoutMs,
        procedure(AAnswer: string)
        begin
          mDone(BaselinedOfAnswer(AAnswer, mCount));
        end);
    end;
end;

/// <summary>Ablauf des Builds von AProject (#2302): die Schritte der Teilnehmer und der Compile, mit Namen in der
/// Sprache der Oberfläche.</summary>
function StepsOf(const AProject: TAtlasCompileProject): TAtlasBuildSteps;
begin
  Result := nil;
  if GEvents <> nil then
  begin
    Result := TAtlasBuildPipelineSteps.Localized(GEvents.StepsOf(AProject.FileName), AProject);
  end;
end;

/// <summary>Folgen eines bewerteten Builds: Zusammenfassung (#530), dann jeder IAtlasBuildVerdictListener
/// (Benachrichtigungszentrale #601, Tests nach dem Build #69) nach derselben Bewertung.</summary>
procedure BuildEvaluated(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
  const AVerdict: TAtlasBuildVerdict);
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mProject: TAtlasCompileProject;
  mVerdict: TAtlasBuildVerdict;
  mFailure: string;
  mView: TAtlasStepView;
  mCompare: TAtlasCompareView;
  mOverview: IAtlasStepOverview;
begin
  mMessages := AMessages;
  mProject := AProject;
  mVerdict := AVerdict;
  mOverview := TAtlasStepOverview.Create;
  mView := mOverview.View(StepsOf(AProject), TAtlasPipelineShellSettings.Current.BuildSummary, AVerdict);
  mCompare := TAtlasPipelineCompare.Evaluate(AMessages, AProject, AVerdict);
  TAtlasGuard.Run(TAtlasFeature.Build,
    procedure
    begin
      TAtlasIdeBuildSummary.Report(mMessages, mProject, mVerdict, TAtlasPipelineShellSettings.Current.BuildSummary,
        mView,
        mCompare);
    end);
  for mFailure in TAtlasBuildPipeline.Announce(mMessages, mProject, mVerdict) do
  begin
    TAtlasGuard.Log('Bewertung des Builds: ' + mFailure); // german-ok Protokoll
  end;
end;

function VerdictDone(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject): TAtlasBuildVerdictDone;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mProject: TAtlasCompileProject;
begin
  mMessages := AMessages;
  mProject := AProject;
  Result :=
    procedure(const AVerdict: TAtlasBuildVerdict)
    begin
      BuildEvaluated(mMessages, mProject, AVerdict);
    end;
end;

{ TAtlasPipelineBuilds }

class procedure TAtlasPipelineBuilds.Start(AEvents: TAtlasCompileEvents);
begin
  GEvents := AEvents;
  GRunner := TAtlasIdeBuildRunner.Create(AEvents, RunnerHooks);
end;

class procedure TAtlasPipelineBuilds.Stop;
begin
  FreeAndNil(GRunner);
  GEvents := nil;
end;

class function TAtlasPipelineBuilds.Started: Boolean;
begin
  Result := GRunner <> nil;
end;

class function TAtlasPipelineBuilds.StartJob(const AJob: TAtlasBuildJob; const ADone: TAtlasBuildJobDone;
  out AReason: string): Boolean;
var
  mRequest: TAtlasBuildRequest;
begin
  if NoRunner(AReason) then
  begin
    Exit(False);
  end;
  mRequest := Default(TAtlasBuildRequest);
  mRequest.Project := AJob.Project;
  mRequest.Configuration := AJob.Configuration;
  mRequest.Platform := AJob.Platform;
  case AJob.Kind of
    TAtlasBuildJobKind.Build:
      mRequest.Kind := TAtlasCompileKind.Build;
    TAtlasBuildJobKind.Check:
      mRequest.Kind := TAtlasCompileKind.Check;
  else
    mRequest.Kind := TAtlasCompileKind.Make;
  end;
  Result := GRunner.Start(mRequest, AJob.RequestedBy, JobDone(ADone), AReason);
end;

class function TAtlasPipelineBuilds.StartRequest(const ARequest: TAtlasBuildRequest; const ARequestedBy: string;
  const AOnDone: TAtlasBuildDoneProc; out AReason: string): Boolean;
begin
  if NoRunner(AReason) then
  begin
    Exit(False);
  end;
  Result := GRunner.Start(ARequest, ARequestedBy, AOnDone, AReason);
end;

class procedure TAtlasPipelineBuilds.Forget(const ARequestedBy: string);
begin
  if GRunner <> nil then
  begin
    GRunner.Forget(ARequestedBy);
  end;
end;

class function TAtlasPipelineBuilds.Busy: Boolean;
begin
  Result := (GRunner <> nil) and GRunner.Busy;
end;

class function TAtlasPipelineBuilds.Obstacle: string;
begin
  if not NoRunner(Result) then
  begin
    Result := GRunner.Obstacle;
  end;
end;

class procedure TAtlasPipelineBuilds.MessagesRead(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject);
begin
  // Builds auf Auftrag (#261) warten auf ihre Meldungen.
  if GRunner <> nil then
  begin
    GRunner.MessagesRead(AMessages, AProject);
  end;
end;

class function TAtlasPipelineBuilds.Evaluate(const AScope: IAtlasModuleScope;
  const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject; ASucceeded: Boolean): Boolean;
var
  mSettings: TAtlasPipelineShellValues;
begin
  // Basislinie über den Server, build.zeroHints und build.warningsAsErrors; die Folgen bei Server-Frage später im
  // Hauptthread.
  Result := True;
  mSettings := TAtlasPipelineShellSettings.Current;
  TAtlasBuildVerdicts.Run(AMessages, ASucceeded,
    TAtlasBuildVerdictSettings.Create(mSettings.BuildZeroHints, mSettings.BuildWarningsAsErrors),
    BaselineClassifier(AScope, AProject.FileName), VerdictDone(AMessages, AProject));
end;

end.
