/// <summary>Logik des Laufzeitberichts für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik des Laufzeitberichts (#74) für das Hosting (#3093): füllt TAtlasDebugRuntimeReportLogic mit
/// Atlas.IDE.Debugger.Debug.Internals.RuntimeReport und Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue (Root).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.RuntimeReport;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport;

/// <summary>Logik aus Root.</summary>
function RuntimeReportLogic: TAtlasDebugRuntimeReportLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseRuntimeReportLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseRuntimeReportLogic;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Debugger.Debug.Hosting.RunLogic,
  Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue,
  Atlas.IDE.Debugger.Debug.Internals.RuntimeReport;

function RuntimeReportLogic: TAtlasDebugRuntimeReportLogic;
begin
  Result.Arguments :=
    function(const AProject, AText: string): string
    begin
      Result := TAtlasRuntimeReports.ArgumentsJson(AProject, AText);
    end;
  Result.ClearArguments :=
    function(const AProject: string): string
    begin
      Result := TAtlasRuntimeReports.ClearArgumentsJson(AProject);
    end;
  Result.FromJson :=
    function(const AJson: string; out AReport: TAtlasRuntimeReport): Boolean
    begin
      Result := TAtlasRuntimeReports.FromJson(AJson, AReport);
    end;
  Result.NewestOnly :=
    function(const ADone: TProc<string>): TProc<string>
    begin
      Result := TAtlasRuntimeReports.NewestOnly(ADone);
    end;
  Result.IssueStacks :=
    function(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport): TArray<Integer>
    begin
      Result := TAtlasRuntimeIssues.Stacks(ADrafts, AReport);
    end;
  Result.OpenIssue :=
    procedure(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport; AStack: Integer;
      const ABuild: TAtlasRuntimeBuildState)
    begin
      TAtlasRuntimeIssues.Open(ADrafts, AReport, AStack, ABuild);
    end;
end;

procedure UseRuntimeReportLogic;
begin
  TAtlasDebugRuntimeReportSlot.Use(RuntimeReportLogic);
end;

procedure ReleaseRuntimeReportLogic;
begin
  TAtlasDebugRuntimeReportSlot.Release;
end;

end.
