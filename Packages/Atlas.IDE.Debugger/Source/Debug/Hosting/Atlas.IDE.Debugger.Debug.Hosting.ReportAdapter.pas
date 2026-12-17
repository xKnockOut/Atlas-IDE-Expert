/// <summary>Bericht über die laufende Debug-Sitzung für andere Module (#1455): stellt IAtlasDebugReportSource
/// bereit.</summary>
/// <remarks>
/// Bericht über die laufende Debug-Sitzung für andere Module (#1455): stellt
/// IAtlasDebugReportSource (Atlas.IDE.Base.Foundation.DebugReport) bereit (Prozess,
/// gestartetes Projekt, Debug-Notiz #582, Exception-Verlauf #517). Der Tracker
/// („An Issue anhängen …“, #1276) fragt den Vertrag über die Registry und kennt
/// den Debugger nicht. Die Notiz kommt aus Atlas.IDE.Debugger.Debug.Hosting.Report.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ReportAdapter;

interface

uses
  Atlas.IDE.Base.Foundation.DebugReport;

type
  TAtlasIdeDebugReportSource = class(TInterfacedObject, IAtlasDebugReportSource)
  public
    /// <inheritdoc/>
    function DebuggedProcessId: Cardinal;
    /// <inheritdoc/>
    function LaunchProject: string;
    /// <inheritdoc/>
    function DebugNote(out AMarkdown, AFileName: string): Boolean;
    /// <inheritdoc/>
    function ExceptionsText(AMax: Integer; out ACount: Integer): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  ToolsAPI,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions,
  Atlas.IDE.Debugger.Debug.Hosting.Report,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions,
  Atlas.IDE.Debugger.Debug.Contract.Note;

{ TAtlasIdeDebugReportSource }

function TAtlasIdeDebugReportSource.DebuggedProcessId: Cardinal;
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

function TAtlasIdeDebugReportSource.LaunchProject: string;
begin
  Result := TAtlasIdeDebugSession.LaunchProject;
end;

function TAtlasIdeDebugReportSource.DebugNote(out AMarkdown, AFileName: string): Boolean;
var
  mData: TAtlasDebugNoteData;
begin
  AMarkdown := '';
  AFileName := '';
  Result := TAtlasIdeDebugReport.NoteData(mData);
  if Result then
  begin
    AMarkdown := TAtlasDebugNoteSlot.Get.NoteMarkdown(mData, TAtlasIdeDebugReport.NoteTexts);
    AFileName := TAtlasIdeDebugReport.NoteFileName(mData.Time);
  end;
end;

function TAtlasIdeDebugReportSource.ExceptionsText(AMax: Integer; out ACount: Integer): string;
var
  mHistory: IAtlasDebugExceptionHistory;
  mIndexes: TArray<Integer>;
  mItems: TAtlasDebugExceptions;
  mIndex: Integer;
begin
  Result := '';
  ACount := 0;
  mHistory := TAtlasIdeDebugExceptions.History;
  if mHistory = nil then
  begin
    Exit;
  end;
  mIndexes := mHistory.Filter('', '');
  ACount := Length(mIndexes);
  mItems := nil;
  for mIndex in mIndexes do
  begin
    if Length(mItems) >= AMax then
    begin
      Break;
    end;
    mItems := mItems + [mHistory[mIndex]];
  end;
  Result := TAtlasDebugNoteSlot.Get.NoteHistoryText(mItems, AMax);
end;

end.
