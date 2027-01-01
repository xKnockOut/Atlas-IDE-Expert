/// <summary>Werte für „Debug-Zustand festhalten“ (#582): lokale Variablen und überwachte Ausdrücke am aktuellen Halt,
/// auch bei geschlossenem Fenster.</summary>
/// <remarks>
/// Werte für „Debug-Zustand festhalten“ (#582): lokale Variablen und die
/// überwachten Ausdrücke des Fensters „Variablen“ (#853) am aktuellen Halt,
/// auch wenn das Fenster zu ist.
///   - Die Namen der lokalen Variablen liefert der Server (wie im Fenster,
///     cAtlasVariablesCommand), die Ausdrücke kommen aus der Ablage des
///     Fensters (je Projekt).
///   - Ausgewertet wird über TAtlasIdeVariablesLists in Zeitscheiben ohne
///     Nebenwirkungen; Werte strukturierter Typen gehen als Ganzes in die
///     Notiz (Teile zerlegt TAtlasDebugLogic.StopLogic.Note.NoteValuesOf), Felder werden nicht
///     nachgeladen.
///   - Fertig ist die Sammlung, wenn alles ausgewertet ist, nach cTimeoutMs
///     oder wenn das Programm weiterläuft; was dann fehlt, steht als „nicht
///     ausgewertet“ in der Notiz.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.NoteValues;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.StopView,
  Atlas.IDE.Debugger.Debug.Hosting.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesLists,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesStore,
  Atlas.IDE.Debugger.Debug.Contract.Note,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Werte des Halts sind gesammelt.</summary>
  TAtlasNoteValuesDone = reference to procedure(const ALocals, AWatches: TAtlasDebugNoteValues);

  TAtlasIdeDebugNoteValues = class(TAtlasIdeDebugStopView)
  public const
    cTickMs = 10;
    cRequestTimeoutMs = 3000;
    /// <summary>Länger wartet die Notiz nicht auf Werte.</summary>
    cTimeoutMs = 5000;
  private
    FMark: IAtlasDebugLifeMark;
    FSession: TAtlasVariablesSessionFunc;
    FRun: TAtlasVariablesRunner;
    FLists: TAtlasIdeVariablesLists;
    FStore: TAtlasIdeVariablesStore;
    FDone: TAtlasNoteValuesDone;
    FFileName: string;
    FLine: Integer;
    FStarted: UInt64;
    /// <summary>Übernimmt die Antwort AAnswer zur Anfrage ARequest; ist der Halt vorbei, endet die
    /// Auswertung.</summary>
    procedure Accept(ARequest: Integer; const AAnswer: string);
    /// <summary>Beendet die Auswertung und reicht lokale Variablen und Ausdrücke an den Wartenden weiter.</summary>
    procedure Finish;
  protected
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    procedure Ask; override;
    procedure EvaluateSlice; override;
  public
    /// <summary>Legt die Auswertung an; ASession liefert die Sitzung, ARun schickt Befehle an den Server.</summary>
    constructor Create(ADebug: TAtlasDebugContext; const ASession: TAtlasVariablesSessionFunc;
      const ARun: TAtlasVariablesRunner);
    destructor Destroy; override;
    /// <summary>Werte am Halt AFileName, ALine (1-basiert) sammeln; ADone kommt genau einmal, auch ohne Ort oder
    /// Server (dann nur mit den Ausdrücken). Ohne angehaltenes Programm sofort mit leeren Listen.</summary>
    procedure Collect(const AFileName: string; ALine: Integer; const ADone: TAtlasNoteValuesDone);
    /// <summary>Sammelt gerade?</summary>
    function Busy: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Debugger.Debug.Hosting.Report,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress,
  Atlas.IDE.Debugger.Debug.Contract.Variables;

/// <summary>Alle Ausdrücke der Überwachung als Text, ohne Rücksicht auf ihre Bindung: Die Notiz hält jeden fest.
/// </summary>
function ExpressionsOf(const AWatches: TAtlasScopedWatches): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AWatches));
  for mIndex := 0 to High(AWatches) do
  begin
    Result[mIndex] := AWatches[mIndex].Expression;
  end;
end;

/// <summary>Antwort des Servers an AValues, solange es dieselbe Sammlung gibt.</summary>
function Answered(AValues: TAtlasIdeDebugNoteValues; ARequest: Integer): TProc<string>;
var
  mMark: IAtlasDebugLifeMark;
begin
  mMark := AValues.FMark;
  Result :=
    procedure(AAnswer: string)
    begin
      if mMark.Alive then
      begin
        AValues.Accept(ARequest, AAnswer);
      end;
    end;
end;

{ TAtlasIdeDebugNoteValues }

constructor TAtlasIdeDebugNoteValues.Create(ADebug: TAtlasDebugContext; const ASession: TAtlasVariablesSessionFunc;
  const ARun: TAtlasVariablesRunner);
begin
  inherited Create(ADebug);
  FMark := TAtlasDebugLifeMark.Create;
  FSession := ASession;
  FRun := ARun;
  FLists := TAtlasIdeVariablesLists.Create(FDebug, nil);
  FStore := TAtlasIdeVariablesStore.Create(FDebug);
  CreateTimer(cTickMs);
  Listen;
end;

destructor TAtlasIdeDebugNoteValues.Destroy;
begin
  // Scheitert der Konstruktor vorher, gibt es die Marke noch nicht.
  if FMark <> nil then
  begin
    FMark.Finish;
  end;
  FDone := nil;
  FreeAndNil(FStore);
  FreeAndNil(FLists);
  FFileName := '';
  inherited Destroy;
end;

function TAtlasIdeDebugNoteValues.Busy: Boolean;
begin
  Result := Assigned(FDone);
end;

procedure TAtlasIdeDebugNoteValues.Collect(const AFileName: string; ALine: Integer;
  const ADone: TAtlasNoteValuesDone);
var
  mProject: string;
begin
  FDone := ADone;
  FFileName := AFileName;
  FLine := ALine - 1;
  FStarted := GetTickCount64;
  FDebug.StopLogic.StopProgress.StopRestart(FProgress, FDebug.Session.StopCount);
  FLists.Cancel;
  FLists.BeginStop;
  FLists[TAtlasVariablesTab.Autos].Replace(nil);
  FLists[TAtlasVariablesTab.Locals].Replace(nil);
  // Nur das Projekt; ob es gewechselt hat, braucht die Notiz nicht (eigener Store, jede Sammlung liest neu).
  mProject := FDebug.CurrentProject.FileName;
  FLists[TAtlasVariablesTab.Watch].Replace(ExpressionsOf(FStore.Items(mProject)));
  if not StillAtStop then
  begin
    Finish;
    Exit;
  end;
  Ask;
end;

procedure TAtlasIdeDebugNoteValues.Ask;
var
  mSession: TLspSession;
  mText: string;
  mRequest: Integer;
begin
  mRequest := FDebug.StopLogic.StopProgress.StopNextRequest(FProgress);
  FProgress.Phase := TAtlasStopPhase.Request;
  mSession := nil;
  if Assigned(FSession) then
  begin
    mSession := FSession();
  end;
  // Ohne Ort, Server oder lesbare Datei: nur die Ausdrücke.
  if (FFileName = '') or (FLine < 0) or (mSession = nil) or not Assigned(FRun) or
    not TAtlasIdeFiles.SourceText(FFileName, mText) then
  begin
    Accept(mRequest, '');
    Exit;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  mSession.Sync(FFileName, mText);
  if not FRun(cAtlasVariablesCommand,
    FDebug.ValueLogic.Variables.Arguments(TLspSession.PathToUri(FFileName), FLine, -1), cRequestTimeoutMs,
    Answered(Self, mRequest)) then
  begin
    Accept(mRequest, '');
  end;
end;

procedure TAtlasIdeDebugNoteValues.Accept(ARequest: Integer; const AAnswer: string);
var
  mAnswer: TAtlasVariablesAnswer;
begin
  if not Busy or not FDebug.StopLogic.StopProgress.StopAccepts(FProgress, ARequest) then
  begin
    Exit;
  end;
  if not StillAtStop then
  begin
    Finish;
    Exit;
  end;
  if FDebug.ValueLogic.Variables.ReadAnswerText(AAnswer, mAnswer) then
  begin
    FLists[TAtlasVariablesTab.Locals].Replace(mAnswer.Locals);
  end;
  BeginEvaluate(cTickMs);
end;

procedure TAtlasIdeDebugNoteValues.EvaluateSlice;
var
  mChanged: Boolean;
begin
  if not Busy or not StillAtStop or (GetTickCount64 - FStarted > cTimeoutMs) then
  begin
    Finish;
    Exit;
  end;
  // Verzögerter Wert (LLDB): warten.
  if FLists.Busy then
  begin
    Exit;
  end;
  case FLists.Slice(TAtlasVariablesTab.Locals, FFileName, FLine, mChanged) of
    TAtlasVariablesStep.Done, TAtlasVariablesStep.Stopped:
      Finish;
    TAtlasVariablesStep.More, TAtlasVariablesStep.Wait: ;
  end;
end;

procedure TAtlasIdeDebugNoteValues.SessionResumed;
begin
  // Weiter mit dem, was da ist: Das Programm läuft, Werte kommen keine mehr.
  if Busy then
  begin
    Finish;
  end;
end;

procedure TAtlasIdeDebugNoteValues.SessionEnded;
begin
  if Busy then
  begin
    Finish;
  end;
end;

procedure TAtlasIdeDebugNoteValues.Finish;
var
  mDone: TAtlasNoteValuesDone;
  mTexts: TAtlasDebugNoteTexts;
begin
  FTimer.Enabled := False;
  FDebug.StopLogic.StopProgress.StopDiscard(FProgress);
  FLists.Cancel;
  mDone := FDone;
  FDone := nil;
  if not Assigned(mDone) then
  begin
    Exit;
  end;
  mTexts := TAtlasIdeDebugReport.NoteTexts;
  mDone(FDebug.StopLogic.Note.NoteValuesOf(FLists[TAtlasVariablesTab.Locals], mTexts),
    FDebug.StopLogic.Note.NoteValuesOf(FLists[TAtlasVariablesTab.Watch], mTexts));
end;

end.
