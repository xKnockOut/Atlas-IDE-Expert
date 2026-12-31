/// <summary>Bericht über die laufende Debug-Sitzung für andere Module (#1455): stellt IAtlasDebugReportSource
/// bereit.</summary>
/// <remarks>
/// Prozess, gestartetes Projekt, Debug-Notiz (#582) und Exception-Verlauf (#517). Der Tracker („An Issue anhängen …“,
/// #1276) fragt den Vertrag über die Registry und kennt den Debugger nicht. Die Angaben liest IAtlasDebugReportAccess
/// (Hosting). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Adapters.ReportSource;

interface

uses
  Atlas.IDE.Base.Foundation.DebugReport,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Contract.ReportAccess;

type
  /// <summary>Bericht über die laufende Debug-Sitzung.</summary>
  TAtlasDebugReportSourceAdapter = class(TInterfacedObject, IAtlasDebugReportSource)
  private
    FAccess: IAtlasDebugReportAccess;
    FNote: IAtlasDebugNoteLogic;
  public
    /// <summary>AAccess liest die Sitzung, ANote schreibt Notiz und Verlauf als Text.</summary>
    constructor Create(const AAccess: IAtlasDebugReportAccess; const ANote: IAtlasDebugNoteLogic);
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
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

{ TAtlasDebugReportSourceAdapter }

constructor TAtlasDebugReportSourceAdapter.Create(const AAccess: IAtlasDebugReportAccess;
  const ANote: IAtlasDebugNoteLogic);
begin
  inherited Create;
  FAccess := AAccess;
  FNote := ANote;
end;

function TAtlasDebugReportSourceAdapter.DebuggedProcessId: Cardinal;
begin
  Result := FAccess.ProcessId;
end;

function TAtlasDebugReportSourceAdapter.LaunchProject: string;
begin
  Result := FAccess.LaunchProject;
end;

function TAtlasDebugReportSourceAdapter.DebugNote(out AMarkdown, AFileName: string): Boolean;
var
  mData: TAtlasDebugNoteData;
begin
  AMarkdown := '';
  AFileName := '';
  Result := FAccess.NoteData(mData);
  if Result then
  begin
    AMarkdown := FNote.NoteMarkdown(mData, FAccess.NoteTexts);
    AFileName := FAccess.NoteFileName(mData.Time);
  end;
end;

function TAtlasDebugReportSourceAdapter.ExceptionsText(AMax: Integer; out ACount: Integer): string;
var
  mHistory: IAtlasDebugExceptionHistory;
  mIndexes: TArray<Integer>;
  mItems: TAtlasDebugExceptions;
  mIndex: Integer;
begin
  Result := '';
  ACount := 0;
  mHistory := FAccess.History;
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
  Result := FNote.NoteHistoryText(mItems, AMax);
end;

end.
