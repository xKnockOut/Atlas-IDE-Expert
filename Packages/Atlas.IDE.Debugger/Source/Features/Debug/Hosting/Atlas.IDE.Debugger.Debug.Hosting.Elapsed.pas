/// <summary>Laufzeit zwischen Haltepunkten in der IDE: misst die Zeit bis zum Halt und zeigt sie am
/// Zeilenende.</summary>
/// <remarks>
/// Laufzeit zwischen Haltepunkten (#579) in der IDE:
///   - Messung: Die Debug-Sitzung zählt, wie lange der Prozess vor dem gemeldeten Halt lief
///     (TAtlasIdeDebugSession.RunTimeBeforeStop); angehaltene Zeit und eigene Auswertungen zählen nicht.
///   - Ort: oberster Rahmen des angehaltenen Threads (LLDB liefert ihn verzögert, dann erneut über den Takt
///     der Basis); ohne Quelltext keine Anzeige, die Messung steht trotzdem im Verlauf.
///   - Anzeige: „+124 ms“ am Ende der Zeile des Ausführungspunkts (Zeichnen und Klick in der Basis
///     TAtlasIdeDebugLineNote). Am Haltepunkt immer, bei Schritten und Pausen ab 1 ms (TAtlasElapsed).
///   - Klick auf den Text: Menü mit dem Hinweis, dass die Zeit Debugger-Aufwand enthält, und den letzten 20
///     Messungen mit Start- und Zielzeile.
///   - Fortsetzen und Ende der Sitzung nehmen die Anzeige weg; eine neue Sitzung leert den Verlauf.
/// Ohne debug.showElapsed ist nichts angemeldet. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.Elapsed;

interface

uses
  Atlas.IDE.Debugger.Debug.Hosting.LineNote,
  Atlas.IDE.Debugger.Debug.Contract.Elapsed,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Laufender Teil zu TAtlasIdeDebugElapsed; es legt ihn beim Start an und gibt ihn frei.</summary>
  TAtlasIdeDebugElapsedView = class(TAtlasIdeDebugLineNote)
  private
    FModel: IAtlasElapsed;
    /// <summary>Laufzeit des jüngsten Halts, bis sein Ort gelesen ist.</summary>
    FMicros: Int64;
    FFileName: string;
    FLine: Integer;
    FLineText: string;
    /// <summary>Legt Modell und Zeitgeber an.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Verwirft die laufende Messung und die Anzeige im Editor.</summary>
    procedure Drop;
  protected
    procedure SessionStarted; override;
    procedure SessionStopped; override;
    procedure SessionResumed; override;
    procedure SessionEnded; override;
    function ReadLocation: Boolean; override;
    procedure Ask; override;
    function NoteText(const AFileName: string; ALine: Integer; out ALineText: string): string; override;
    function NoteShown: Boolean; override;
    procedure HistoryItems(out AHint, AHeader: string; out ALines: TArray<string>); override;
  public
    destructor Destroy; override;
  end;

  TAtlasIdeDebugElapsed = class
  private
    FDebug: TAtlasDebugContext;
    FInstance: TAtlasIdeDebugElapsedView;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Legt die Instanz an und meldet sie bei der Sitzung an.</summary>
    procedure Start;
    /// <summary>Gibt die Instanz frei.</summary>
    procedure Release;
    /// <summary>Ist die Funktion gestartet?</summary>
    function Started: Boolean;
    /// <summary>debug.showElapsed an (und Atlas an)?</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Settings.Values,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.Settings,
  Atlas.IDE.Debugger.Debug.Hosting.Breakpoints,
  Atlas.IDE.Debugger.Debug.Hosting.LineEnd,
  Atlas.IDE.Debugger.Debug.Hosting.ElapsedTexts,
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Contract.StopProgress;

const
  cTickMs = 10;
  cLocationRetries = 20;
  /// <summary>Wartezeit zwischen zwei Versuchen, den Ausführungspunkt zu lesen: so viele Takte.</summary>
  cLocationTicks = 5;

{ TAtlasIdeDebugElapsedView }

constructor TAtlasIdeDebugElapsedView.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create(ADebug);
  FLine := -1;
  FModel := FDebug.StopLogic.Elapsed.NewElapsed();
  CreateTimer(cTickMs);
end;

destructor TAtlasIdeDebugElapsedView.Destroy;
begin
  FModel := nil;
  FFileName := '';
  FLineText := '';
  inherited Destroy;
end;

procedure TAtlasIdeDebugElapsedView.Drop;
var
  mHad: Boolean;
begin
  if FTimer <> nil then
  begin
    FTimer.Enabled := False;
  end;
  FDebug.StopLogic.StopProgress.StopDiscard(FProgress);
  ForgetHit;
  mHad := FModel.LineText(FFileName, FLine) <> '';
  FModel.Hide;
  if mHad then
  begin
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

procedure TAtlasIdeDebugElapsedView.SessionStarted;
begin
  Drop;
  FModel.Clear;
end;

procedure TAtlasIdeDebugElapsedView.SessionStopped;
begin
  Drop;
  if not TAtlasIdeDebugElapsed.Enabled then
  begin
    Exit;
  end;
  // Gleich lesen: Die Sitzung zählt bis zum nächsten gemeldeten Halt weiter.
  FMicros := FDebug.Session.RunTimeBeforeStop;
  FDebug.StopLogic.StopProgress.StopRestart(FProgress, FDebug.Session.StopCount);
  if ReadLocation then
  begin
    Ask;
  end;
end;

procedure TAtlasIdeDebugElapsedView.SessionResumed;
begin
  Drop;
end;

procedure TAtlasIdeDebugElapsedView.SessionEnded;
begin
  Drop;
end;

function TAtlasIdeDebugElapsedView.ReadLocation: Boolean;
var
  mFrames: TAtlasDebugFrames;
  mBuffer: IOTAEditBuffer;
  mRead: TAtlasDebugStackRead;
  mWithoutSource: Boolean;
  mLines: TArray<string>;
begin
  mBuffer := nil;
  mRead := TAtlasIdeDebugSession.ReadStack(TAtlasIdeDebugSession.StoppedThread, 1, mFrames);
  mWithoutSource := (mRead = TAtlasDebugStackRead.Ready) and ((Length(mFrames) = 0) or not mFrames[0].HasSource);
  if (mRead = TAtlasDebugStackRead.Ready) and not mWithoutSource then
  begin
    FDebug.Sources.MarkFrames(mFrames);
    mBuffer := TAtlasIdeFiles.BufferOf(mFrames[0].FileName);
  end;
  case FDebug.StopLogic.StopProgress.StopLocate(FProgress, mRead = TAtlasDebugStackRead.None, mWithoutSource,
    mBuffer <> nil, cLocationRetries) of
    TAtlasStopLocation.Retry:
      begin
        FTimer.Interval := cTickMs * cLocationTicks;
        FTimer.Enabled := True;
        Exit(False);
      end;
    TAtlasStopLocation.GiveUp:
      begin
        // Ohne Quelltext: nur in den Verlauf.
        FModel.Add(FMicros, '', -1, False);
        Exit(False);
      end;
  end;
  FFileName := mBuffer.FileName;
  FLine := mFrames[0].Line - 1;
  mLines := TAtlasEditorBuffer.Text(mBuffer).Split([#13#10, #10]);
  FLineText := '';
  if (FLine >= 0) and (FLine <= High(mLines)) then
  begin
    FLineText := mLines[FLine];
  end;
  Result := True;
end;

procedure TAtlasIdeDebugElapsedView.Ask;
begin
  FTimer.Enabled := False;
  FProgress.Phase := TAtlasStopPhase.Idle;
  if FModel.Add(FMicros, FFileName, FLine, TAtlasIdeBreakpoints.Exists(FFileName, FLine)) then
  begin
    TAtlasDebugLineEnd.Invalidate;
  end;
end;

function TAtlasIdeDebugElapsedView.NoteText(const AFileName: string; ALine: Integer; out ALineText: string): string;
begin
  ALineText := FLineText;
  Result := FModel.LineText(AFileName, ALine);
end;

function TAtlasIdeDebugElapsedView.NoteShown: Boolean;
begin
  Result := FModel.LineText(FFileName, FLine) <> '';
end;

procedure TAtlasIdeDebugElapsedView.HistoryItems(out AHint, AHeader: string; out ALines: TArray<string>);
var
  mEntries: TArray<TAtlasElapsedEntry>;
  mIndex: Integer;
begin
  AHint := TAtlasElapsedStrings.Text(TAtlasElapsedTextId.ElapsedHint);
  AHeader := TAtlasElapsedStrings.Text(TAtlasElapsedTextId.ElapsedHistory);
  mEntries := FModel.Entries;
  ALines := nil;
  SetLength(ALines, Length(mEntries));
  for mIndex := 0 to High(mEntries) do
  begin
    ALines[mIndex] := FDebug.StopLogic.Elapsed.ElapsedHistoryLine(mEntries[mIndex],
      TAtlasElapsedStrings.Text(TAtlasElapsedTextId.ElapsedNoSource));
  end;
end;

{ TAtlasIdeDebugElapsed }

constructor TAtlasIdeDebugElapsed.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugElapsed.Start;
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeDebugElapsedView.Create(FDebug);
    FInstance.Listen;
  end;
  FDebug.Session.Start;
end;

procedure TAtlasIdeDebugElapsed.Release;
var
  mInstance: TAtlasIdeDebugElapsedView;
begin
  if FInstance = nil then
  begin
    Exit;
  end;
  mInstance := FInstance;
  FInstance := nil;
  mInstance.Free;
  TAtlasDebugLineEnd.Invalidate;
end;

function TAtlasIdeDebugElapsed.Started: Boolean;
begin
  Result := FInstance <> nil;
end;

class function TAtlasIdeDebugElapsed.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and TAtlasDebuggerSettings.From(mSettings).DebugShowElapsed;
end;

end.
