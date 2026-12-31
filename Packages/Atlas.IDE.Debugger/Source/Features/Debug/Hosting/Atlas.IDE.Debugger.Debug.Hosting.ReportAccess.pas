/// <summary>Angaben der Debug-Sitzung aus der Open Tools API für den Bericht an andere Module.</summary>
/// <remarks>
/// Setzt IAtlasDebugReportAccess um: Prozess und gestartetes Projekt aus der Debug-Sitzung, die Notiz (#582) aus
/// Atlas.IDE.Debugger.Debug.Hosting.Report, der Exception-Verlauf (#517). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ReportAccess;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.ReportAccess;

type
  /// <summary>Angaben der laufenden Debug-Sitzung für den Bericht.</summary>
  TAtlasIdeDebugReportAccess = class(TInterfacedObject, IAtlasDebugReportAccess)
  public
    /// <inheritdoc/>
    function ProcessId: Cardinal;
    /// <inheritdoc/>
    function LaunchProject: string;
    /// <inheritdoc/>
    function NoteData(out AData: TAtlasDebugNoteData): Boolean;
    /// <inheritdoc/>
    function NoteTexts: TAtlasDebugNoteTexts;
    /// <inheritdoc/>
    function NoteFileName(ATime: TDateTime): string;
    /// <inheritdoc/>
    function History: IAtlasDebugExceptionHistory;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Report;

{ TAtlasIdeDebugReportAccess }

function TAtlasIdeDebugReportAccess.ProcessId: Cardinal;
var
  mProcess: IOTAProcess;
begin
  Result := 0;
  mProcess := TAtlasIdeDebugSession.Process;
  if mProcess <> nil then
  begin
    Result := mProcess.ProcessId;
  end;
end;

function TAtlasIdeDebugReportAccess.LaunchProject: string;
begin
  Result := TAtlasIdeDebugSession.LaunchProject;
end;

function TAtlasIdeDebugReportAccess.NoteData(out AData: TAtlasDebugNoteData): Boolean;
begin
  Result := TAtlasIdeDebugReport.NoteData(AData);
end;

function TAtlasIdeDebugReportAccess.NoteTexts: TAtlasDebugNoteTexts;
begin
  Result := TAtlasIdeDebugReport.NoteTexts;
end;

function TAtlasIdeDebugReportAccess.NoteFileName(ATime: TDateTime): string;
begin
  Result := TAtlasIdeDebugReport.NoteFileName(ATime);
end;

function TAtlasIdeDebugReportAccess.History: IAtlasDebugExceptionHistory;
begin
  Result := TAtlasIdeDebugExceptions.History;
end;

end.
