/// <summary>Haken des Code Insight-Managers für die Editor-Funktionen (#2935).</summary>
/// <remarks>
/// Haken des CodeInsight-Managers für die Editor-Funktionen (#2935): Zu Serverprozess und Ordnerbeobachter aus
/// Composition.HostAdapters kommen die Probleme (#398) und die Code-Metriken (#66), die der Manager mit der Sitzung
/// führt, und die Dienste, die er über die Registry anbietet: Probleme an einer Stelle (IAtlasProblemsAt) und der
/// Sprung zur Definition (IAtlasDefinitionJump). Die Editor-Features selbst findet der Manager über
/// IAtlasEditorFeatureSource (Modul Atlas.IDE.Editor).</remarks>
unit Atlas.IDE.Base.Shell.Composition.EditorServices;

interface

uses
  Atlas.IDE.Base.Shell.Session.State;

/// <summary>Alle Haken des Managers.</summary>
function ManagerAdapters: TAtlasCodeInsightAdapters;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Store,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.IDE.Base.Foundation.CodeInsight,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Base.Core.Diagnostics.Throttle,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Shell.Session.Editors,
  Atlas.IDE.Base.Adapters.BaseServices,
  Atlas.Plugin.Projects.Contract,
  Atlas.ToolsApi.Problems.Controller,
  Atlas.ToolsApi.Projects.Context,
  Atlas.ToolsApi.EditorLines.MetricsSource,
  Atlas.IDE.Base.Shell.Composition.ProblemsAdapters,
  Atlas.IDE.Base.Shell.Composition.HostAdapters;

/// <summary>Probleme des Managers (#398) über TAtlasProblemsController; ihren Takt bremst die Hänger-Sicherung (#4009)
/// über die Registry.</summary>
function NewSessionProblems(const ASession: TAtlasSessionProblemsSession;
  const ADiagnose: TProc<string>): TAtlasSessionProblems;
var
  mSession: TAtlasSessionProblemsSession;
  mDiagnose: TProc<string>;
  mController: TAtlasProblemsController;
  mThrottle: IAtlasThrottle;
  mProvided: IAtlasRegistration;
begin
  mSession := ASession;
  mDiagnose := ADiagnose;
  mThrottle := TAtlasTickThrottle.Create(TAtlasFeature.Problems, TAtlasProblemsController.cTickMs);
  mProvided := AtlasModuleRegistry.Provide(IAtlasThrottle, mThrottle);
  mController := TAtlasProblemsController.Create(ProblemsServices(),
    function(AStart: Boolean): TLspSession
    begin
      Result := mSession(AStart);
    end,
    procedure(const AMessage: string)
    begin
      mDiagnose(AMessage);
    end,
    function(AMs: Integer): Integer
    begin
      Result := mThrottle.Stretched(AMs);
    end);
  Result.ProblemsAt :=
    function(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>
    begin
      Result := mController.ProblemsAt(AFileName, ALine, ACharacter);
    end;
  Result.Store :=
    function: TAtlasProblemStore
    begin
      Result := TAtlasProblemsController.Current;
    end;
  Result.BeginShutdown :=
    procedure
    begin
      mController.BeginShutdown;
    end;
  Result.WaitShutdown :=
    procedure
    begin
      mController.WaitShutdown;
    end;
  Result.Release :=
    procedure
    begin
      mProvided.Revoke;
      FreeAndNil(mController);
    end;
end;

/// <summary>Code-Metriken für Statusleiste und die Lens im Modul Analyse (#66, #1756) über
/// TAtlasEditorMetricsSource.</summary>
function NewSessionMetrics(const AReady: TFunc<TLspSession>; const ARun: TAtlasLensCommandProc): TProc;
var
  mReady: TFunc<TLspSession>;
  mSource: TAtlasEditorMetricsSource;
begin
  mReady := AReady;
  mSource := TAtlasEditorMetricsSource.Create(
    function: TLspSession
    begin
      Result := mReady();
    end, ARun);
  Result :=
    procedure
    begin
      FreeAndNil(mSource);
    end;
end;

function ManagerAdapters: TAtlasCodeInsightAdapters;
begin
  Result := CodeInsightAdapters;
  Result.Editors.NewProblems := NewSessionProblems;
  Result.Editors.NewMetrics := NewSessionMetrics;
  Result.ProjectContexts :=
    function: TArray<TAtlasProjectContext>
    begin
      Result := TAtlasIdeProjectContext.Group;
    end;
  Result.Editors.ProvideProblemsAt :=
    function(const AProblemsAt: TAtlasProblemsAtFunc): IAtlasRegistration
    begin
      Result := AtlasModuleRegistry.Provide(IAtlasProblemsAt,
        TAtlasProblemsAtAdapter.Create(AProblemsAt) as IAtlasProblemsAt);
    end;
  Result.ProvideDefinitionJump :=
    function(const AJump: TAtlasDefinitionJumpProc): IAtlasRegistration
    begin
      Result := AtlasModuleRegistry.Provide(IAtlasDefinitionJump,
        TAtlasDefinitionJumpAdapter.Create(AJump) as IAtlasDefinitionJump);
    end;
end;

end.
