/// <summary>Debug-Notiz des Halts (#582) ohne Werte: Überschriften, Daten und Dateiname.</summary>
/// <remarks>
/// Nutzen „Debug-Zustand festhalten“ (Atlas.IDE.Debugger.Debug.Hosting.Note), das die Werte des Halts selbst nachlädt,
/// und der Bericht für andere Module (Atlas.IDE.Debugger.Debug.Adapters.ReportSource).</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Report;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Hosting.Context,
  Atlas.IDE.Debugger.Debug.Hosting.EventLog,
  Atlas.IDE.Debugger.Debug.Hosting.Exceptions;

type
  TAtlasIdeDebugReport = class
  private
    FDebug: TAtlasDebugContext;
    FEventLog: TAtlasIdeDebugEventLog;
    FExceptions: TAtlasIdeDebugExceptions;
  public const
    /// <summary>Zeilen des Ereignisprotokolls in der Notiz.</summary>
    cNoteEvents = cAtlasDebugNoteMaxEvents;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext; AEventLog: TAtlasIdeDebugEventLog;
      AExceptions: TAtlasIdeDebugExceptions);
    /// <summary>Überschriften der Notiz in der Sprache der Oberfläche.</summary>
    class function NoteTexts: TAtlasDebugNoteTexts; static;
    /// <summary>Zustand des Halts ohne Werte: Projekt, Ort mit Ausschnitt, Aufrufstapel, letzte Exception und die
    /// letzten Zeilen des Ereignisprotokolls; False, wenn das Programm nicht angehalten ist.</summary>
    function NoteData(out AData: TAtlasDebugNoteData): Boolean;
    /// <summary>Dateiname der Notiz zur Zeit ATime in der Sprache der Oberfläche.</summary>
    function NoteFileName(ATime: TDateTime): string;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Debugger.Debug.Hosting.ExceptionsTexts,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.NoteTexts,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

{ TAtlasIdeDebugReport }

constructor TAtlasIdeDebugReport.Create(ADebug: TAtlasDebugContext; AEventLog: TAtlasIdeDebugEventLog;
  AExceptions: TAtlasIdeDebugExceptions);
begin
  inherited Create;
  FDebug := ADebug;
  FEventLog := AEventLog;
  FExceptions := AExceptions;
end;

class function TAtlasIdeDebugReport.NoteTexts: TAtlasDebugNoteTexts;
begin
  Result.Title := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteTitle);
  Result.Project := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteProject);
  Result.Configuration := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteConfiguration);
  Result.TargetPlatform := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNotePlatform);
  Result.Time := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteTime);
  Result.Thread := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteThread);
  Result.Location := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteLocation);
  Result.CallStack := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteCallStack);
  Result.LastException := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteLastException);
  Result.Count := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteCount);
  Result.NoLocation := TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteNoLocation);
  Result.Locals := TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteLocals);
  Result.Watches := TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteWatches);
  Result.Events := TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteEvents);
  Result.Unavailable := TAtlasNoteStrings.Text(TAtlasNoteTextId.NoteUnavailable);
  Result.Pending := TAtlasNoteStrings.Text(TAtlasNoteTextId.NotePending);
end;

function TAtlasIdeDebugReport.NoteFileName(ATime: TDateTime): string;
begin
  Result := FDebug.StopLogic.Note.NoteFileName(
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugNoteFileStem), ATime);
end;

/// <summary>Aufrufstapel des Halts mit eigenem Code markiert, dazu die Routine des obersten Rahmens.</summary>
procedure AddFrames(ADebug: TAtlasDebugContext; var AData: TAtlasDebugNoteData; const AThread: IOTAThread);
var
  mFrames: TAtlasDebugFrames;
begin
  if TAtlasIdeDebugSession.ReadStack(AThread, cAtlasDebugNoteMaxFrames, mFrames) <> TAtlasDebugStackRead.Ready then
  begin
    Exit;
  end;
  ADebug.Sources.MarkFrames(mFrames);
  AData.Frames := mFrames;
  if Length(mFrames) > 0 then
  begin
    AData.Routine := ADebug.CallStackLogic.RoutineOf(mFrames[0].Header);
  end;
end;

/// <summary>Ausschnitt von der Platte; ohne Datei bleibt der Ort ohne Code.</summary>
procedure AddSource(ADebug: TAtlasDebugContext; var AData: TAtlasDebugNoteData);
var
  mFile: string;
begin
  if AData.FileName = '' then
  begin
    Exit;
  end;
  mFile := ADebug.Sources.Resolve(AData.FileName);
  if mFile = '' then
  begin
    Exit;
  end;
  try
    // Kodierung wie die IDE: BOM, sonst UTF-8, sonst ANSI des Systems.
    AData.Source := TTextLines.SplitLines(TAtlasTextFile.Decode(TFile.ReadAllBytes(mFile)).Text);
    AData.SourceFirstLine := 1;
  except
    on E: EInOutError do
      AData.Source := nil;
    on E: EFileStreamError do
      AData.Source := nil;
    on E: EAtlasTextFileError do
      AData.Source := nil;
  end;
end;

/// <summary>Neueste Exception der Sitzung.</summary>
procedure AddException(AExceptions: TAtlasIdeDebugExceptions; var AData: TAtlasDebugNoteData);
var
  mHistory: IAtlasDebugExceptionHistory;
  mNewest: TArray<Integer>;
begin
  mHistory := AExceptions.History;
  if mHistory = nil then
  begin
    Exit;
  end;
  mNewest := mHistory.Filter('', '');
  if Length(mNewest) > 0 then
  begin
    AData.HasException := True;
    AData.Exception := mHistory[mNewest[0]];
  end;
end;

{ TAtlasIdeDebugReport }

function TAtlasIdeDebugReport.NoteData(out AData: TAtlasDebugNoteData): Boolean;
var
  mThread: IOTAThread;
begin
  AData := FDebug.StopLogic.Note.EmptyNoteData();
  mThread := TAtlasIdeDebugSession.StoppedThread;
  if mThread = nil then
  begin
    Exit(False);
  end;
  AData.Project := FDebug.Session.Launch.Project;
  AData.Configuration := FDebug.Session.Launch.Configuration;
  AData.TargetPlatform := FDebug.Session.Launch.Target;
  AData.Time := Now;
  AData.Thread := FDebug.StopLogic.Exceptions.ExceptionThread(
    TAtlasDebugException.Create(0, '', '', mThread.GetOSThreadID, TAtlasIdeDebugSession.ThreadName(mThread)),
    TAtlasExceptionsStrings.Text(TAtlasExceptionsTextId.DebugExceptionsThread));
  AData.FileName := mThread.CurrentFile;
  AData.Line := Integer(mThread.CurrentLine);
  AddFrames(FDebug, AData, mThread);
  AddSource(FDebug, AData);
  AddException(FExceptions, AData);
  AData.Events := FEventLog.LastLines(cNoteEvents);
  Result := True;
end;

end.
