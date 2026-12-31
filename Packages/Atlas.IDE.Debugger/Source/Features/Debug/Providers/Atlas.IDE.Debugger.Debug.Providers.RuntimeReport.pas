/// <summary>Logik des Laufzeitberichts für das Hosting, umgesetzt mit den Internals des Features (#74,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.RuntimeReport;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Internals.RuntimeReport,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.IssueDrafts;

type
  /// <summary>Setzt IAtlasDebugRuntimeReportLogic um.</summary>
  TAtlasDebugRuntimeReportLogic = class(TInterfacedObject, IAtlasDebugRuntimeReportLogic)
  private
    /// <summary>Anfragen an den Server (NewestOnly).</summary>
    FRequests: IAtlasNewestRequest;
  public
    /// <summary>Logik mit eigener Zählung der Anfragen.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Arguments(const AProject, AText: string): string;
    /// <inheritdoc/>
    function ClearArguments(const AProject: string): string;
    /// <inheritdoc/>
    function FromJson(const AJson: string; out AReport: TAtlasRuntimeReport): Boolean;
    /// <inheritdoc/>
    function NewestOnly(const ADone: TProc<string>): TProc<string>;
    /// <inheritdoc/>
    function IssueStacks(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport): TArray<Integer>;
    /// <inheritdoc/>
    procedure OpenIssue(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport; AStack: Integer;
      const ABuild: TAtlasRuntimeBuildState);
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.RuntimeIssue;

{ TAtlasDebugRuntimeReportLogic }

constructor TAtlasDebugRuntimeReportLogic.Create;
begin
  inherited Create;
  FRequests := TAtlasNewestRequest.Create;
end;

function TAtlasDebugRuntimeReportLogic.Arguments(const AProject, AText: string): string;
begin
  Result := TAtlasRuntimeReports.ArgumentsJson(AProject, AText);
end;

function TAtlasDebugRuntimeReportLogic.ClearArguments(const AProject: string): string;
begin
  Result := TAtlasRuntimeReports.ClearArgumentsJson(AProject);
end;

function TAtlasDebugRuntimeReportLogic.FromJson(const AJson: string; out AReport: TAtlasRuntimeReport): Boolean;
begin
  Result := TAtlasRuntimeReports.FromJson(AJson, AReport);
end;

function TAtlasDebugRuntimeReportLogic.NewestOnly(const ADone: TProc<string>): TProc<string>;
begin
  Result := FRequests.Answer(ADone);
end;

function TAtlasDebugRuntimeReportLogic.IssueStacks(const ADrafts: IAtlasIssueDrafts;
  const AReport: TAtlasRuntimeReport): TArray<Integer>;
begin
  Result := TAtlasRuntimeIssues.Stacks(ADrafts, AReport);
end;

procedure TAtlasDebugRuntimeReportLogic.OpenIssue(const ADrafts: IAtlasIssueDrafts; const AReport: TAtlasRuntimeReport;
  AStack: Integer; const ABuild: TAtlasRuntimeBuildState);
begin
  TAtlasRuntimeIssues.Open(ADrafts, AReport, AStack, ABuild);
end;

end.
