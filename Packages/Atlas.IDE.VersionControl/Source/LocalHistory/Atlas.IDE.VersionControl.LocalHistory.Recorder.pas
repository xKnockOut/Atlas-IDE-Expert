/// <summary>Aufzeichner des lokalen Verlaufs: nimmt Ereignisse im Hauptthread an und hält sie im Hintergrund fest.
/// </summary>
/// <remarks>
/// #4005: Zwischen der IDE und der Ablage (Atlas.Plugin.LocalHistory).
/// - Der Hauptthread reicht nur Namen und Texte herein. Lesen, Packen und Schreiben laufen in einer Warteschlange in
///   der Reihenfolge der Ereignisse.
/// - Was im Editor offen ist, beobachtet LocalHistory.Internals.Watch: Beim Öffnen merkt sich die Ablage den Inhalt,
///   beim Speichern entsteht ein Stand; „Alle speichern“ ergibt einen.
/// - Jeder Ordner hat einen Verlauf. Er bleibt bis zum Ende offen, damit ein Wechsel hin und zurück weder den Index neu
///   liest noch erneut aufräumt.
/// - Jede Marke trägt die Zeit ihres Ereignisses, die Texte ungespeicherter Puffer und die Projektdateien.
/// - Vor einem Befehl der Versionsverwaltung wartet dessen Thread auf die Marke, aber nur kurz: Hängt der Hauptthread
///   oder die Ablage, läuft der Befehl trotzdem.
/// - Nach jeder Arbeit bietet der Aufzeichner das Aufräumen an; die Ablage tut es höchstens stündlich und beim ersten
///   Mal.
/// Editor, Ablage und Uhr kommen als TAtlasLocalHistoryServices herein; ohne VCL und Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Recorder;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Internals.News,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Queue,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Watch;

type
  /// <summary>Welcher Ordner aufgezeichnet wird und nach welchen Regeln.</summary>
  TAtlasLocalHistoryPlace = record
    /// <summary>Ist der Verlauf eingeschaltet (vcs.localHistory)?</summary>
    Enabled: Boolean;
    /// <summary>Ordner mit vollem Pfad; '' ohne gespeichertes Projekt.</summary>
    Root: string;
    /// <summary>Regeln der Ablage.</summary>
    Rules: TAtlasLocalHistoryRules;
  end;

  /// <summary>Was der Aufzeichner von außen braucht.</summary>
  TAtlasLocalHistoryServices = record
    /// <summary>Package, in dem der Code der Arbeiten liegt (HInstance).</summary>
    Module: HMODULE;
    /// <summary>Öffnet die Ablage des Ordners; liest und schreibt dabei noch nichts.</summary>
    Open: TFunc<string, IAtlasLocalHistory>;
    /// <summary>Uhrzeit, aus jedem Thread.</summary>
    UtcNow: TFunc<TDateTime>;
    /// <summary>Texte der ungespeicherten Puffer unter dem Ordner, im Hauptthread; nil = keine.</summary>
    Buffers: TFunc<string, TArray<TAtlasLocalHistoryBuffer>>;
    /// <summary>Projektdateien der geöffneten Projekte und im Editor offene Dateien für eine Marke, im Hauptthread;
    /// nil = keine. Es dürfen auch welche dabei sein, die es nicht gibt.</summary>
    ProjectFiles: TFunc<TArray<string>>;
    /// <summary>Zeile ins Protokoll, aus jedem Thread.</summary>
    Log: TProc<string>;
    /// <summary>Stempel einer Datei samt Formular, '' ohne Datei; aus dem Hintergrund gerufen.</summary>
    Stamp: TFunc<string, string>;
    /// <summary>So lange wartet ein Befehl der Versionsverwaltung auf die Puffer aus dem Hauptthread.</summary>
    BuffersWaitMs: Cardinal;
    /// <summary>So lange wartet er danach auf die Marke.</summary>
    MarkWaitMs: Cardinal;
    /// <summary>Uhr, Protokoll, Stempel und Zeiten für den Betrieb; der Rest bleibt leer.</summary>
    class function Standard: TAtlasLocalHistoryServices; static;
  end;

  /// <summary>Zugang zum Verlauf mit den Ereignissen der IDE. Nur im Hauptthread, außer BeforeVcs.</summary>
  IAtlasLocalHistoryRecorder = interface(IAtlasLocalHistoryAccess)
    ['{3D7C1F52-8E04-4B6A-9A25-C0F4E7B1D836}']
    /// <summary>Zeichnet ab jetzt APlace auf. Gleicher Ort und gleiche Regeln ändern nichts.</summary>
    procedure Use(const APlace: TAtlasLocalHistoryPlace);
    /// <summary>AFiles sind alle zurzeit im Editor offenen Dateien. Neu geöffnete merkt sich der Verlauf, gespeicherte
    /// hält er als Stand fest; gehört in den Takt.</summary>
    procedure Opened(const AFiles: TArray<string>);
    /// <summary>AFiles sind alle zurzeit ungespeicherten Dateien. Neu dazugekommene werden so gesichert, wie sie auf
    /// der Platte stehen.</summary>
    procedure Modified(const AFiles: TArray<string>);
    /// <summary>Setzt die Marke AMark, ergänzt um Zeit, Puffer und Projektdateien, wenn AWanted im Hintergrund zustimmt
    /// (nil = immer). Ohne Verlauf passiert nichts.</summary>
    procedure Mark(const AMark: TAtlasLocalHistoryMark; const AWanted: TFunc<Boolean>);
    /// <summary>Setzt ein Umbau gerade eine Marke? Nicht innerhalb von WithoutEditMark.</summary>
    function EditsAreMarked: Boolean;
    /// <summary>Gleich läuft der Befehl ACommand („git pull“) im Ordner AFolder: setzt die Marke und wartet kurz auf
    /// sie. Aus dem Thread des Befehls; im Hauptthread und in einem Ordner ohne Bezug zum Verlauf passiert nichts.
    /// </summary>
    procedure BeforeVcs(const ACommand, AFolder: string);
    /// <summary>Beendet das Aufzeichnen: Gemeldetes kommt noch hinein, solange die Zeit reicht.</summary>
    procedure Stop;
  end;

  /// <summary>Aufzeichner des lokalen Verlaufs.</summary>
  TAtlasLocalHistoryRecorder = class(TInterfacedObject, IAtlasLocalHistoryAccess, IAtlasLocalHistoryRecorder)
  private
    FServices: TAtlasLocalHistoryServices;
    FQueue: TAtlasLocalHistoryQueue;
    FNews: IAtlasLocalHistoryNews;
    /// <summary>Geöffnete Verläufe nach Ordner (TTextNames.FolderKey).</summary>
    FHistories: TDictionary<string, IAtlasLocalHistory>;
    /// <summary>Schützt FHistory für BeforeVcs; geschrieben wird nur im Hauptthread.</summary>
    FLock: TCriticalSection;
    /// <summary>Verlauf des geöffneten Ordners; nil ohne.</summary>
    FHistory: IAtlasLocalHistory;
    /// <summary>Beobachter der offenen Dateien zu FHistory; nil ohne.</summary>
    FWatch: IAtlasLocalHistoryWatch;
    FAvailability: TAtlasLocalHistoryAvailability;
    FRules: TAtlasLocalHistoryRules;
    /// <summary>Ungespeicherte Dateien beim letzten Blick.</summary>
    FModified: TArray<string>;
    /// <summary>Offene Aufrufe von WithoutEditMark.</summary>
    FUnmarked: Integer;
    FStopped: Boolean;
    /// <summary>Verlauf des Ordners ARoot, beim ersten Mal geöffnet.</summary>
    function HistoryOf(const ARoot: string): IAtlasLocalHistory;
    /// <summary>Verlauf des geöffneten Ordners, aus jedem Thread.</summary>
    function Current: IAtlasLocalHistory;
    /// <summary>Wechselt auf AHistory (nil = keiner) mit der Auskunft AAvailability.</summary>
    procedure Switch(const AHistory: IAtlasLocalHistory; AAvailability: TAtlasLocalHistoryAvailability);
    /// <summary>Reiht einen Blick auf die offenen Dateien ein; AFinal: den letzten in diesem Ordner.</summary>
    procedure LookAtOpen(AFinal: Boolean);
    /// <summary>Reiht AWork am geöffneten Verlauf ein; danach wird aufgeräumt und Neues gemeldet. False ohne Verlauf
    /// und nach Stop.</summary>
    function Enqueue(AKind: TAtlasLocalHistoryWorkKind; const AWork: TProc<IAtlasLocalHistory>): Boolean;
  public
    /// <summary>Noch ohne Ordner.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryServices);
    destructor Destroy; override;
    { IAtlasLocalHistoryAccess }
    /// <inheritdoc/>
    function Availability: TAtlasLocalHistoryAvailability;
    /// <inheritdoc/>
    function Root: string;
    /// <inheritdoc/>
    function Run(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc): Boolean;
    /// <inheritdoc/>
    function SetMark(const AMark: TAtlasLocalHistoryMark; const ADone: TProc<TAtlasLocalHistoryOutcome>): Boolean;
    /// <inheritdoc/>
    procedure WithoutEditMark(const AApply: TProc);
    /// <inheritdoc/>
    function AddListener(const AChanged: TProc): Integer;
    /// <inheritdoc/>
    procedure RemoveListener(AListener: Integer);
    { IAtlasLocalHistoryRecorder }
    /// <inheritdoc/>
    procedure Use(const APlace: TAtlasLocalHistoryPlace);
    /// <inheritdoc/>
    procedure Opened(const AFiles: TArray<string>);
    /// <inheritdoc/>
    procedure Modified(const AFiles: TArray<string>);
    /// <inheritdoc/>
    procedure Mark(const AMark: TAtlasLocalHistoryMark; const AWanted: TFunc<Boolean>);
    /// <inheritdoc/>
    function EditsAreMarked: Boolean;
    /// <inheritdoc/>
    procedure BeforeVcs(const ACommand, AFolder: string);
    /// <inheritdoc/>
    procedure Stop;
  end;

implementation

uses
  System.DateUtils,
  System.StrUtils,
  Atlas.Text.Arrays,
  Atlas.Text.Names,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown;

const
  /// <summary>Übliche Zeiten.</summary>
  cBuffersWaitMs = 1000;
  cMarkWaitMs = 3000;

type
  /// <summary>Einmaliges Zeichen aus einem anderen Thread. Beide Seiten halten es: Wer zu lange wartet, geht, und das
  /// Zeichen kommt trotzdem nicht ins Leere.</summary>
  ISignal = interface
    ['{C5E2A7F0-4B19-4D63-8F0E-1A97D3B25C48}']
    /// <summary>Gibt das Zeichen.</summary>
    procedure Give;
    /// <summary>Wartet höchstens AMs auf das Zeichen; False ohne und sobald die IDE schließt.</summary>
    function Await(AMs: Cardinal): Boolean;
  end;

  /// <summary>Zeichen über ein Ereignis.</summary>
  TSignal = class(TInterfacedObject, ISignal)
  private
    FEvent: TEvent;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Give;
    function Await(AMs: Cardinal): Boolean;
  end;

{ TSignal }

constructor TSignal.Create;
begin
  inherited Create;
  FEvent := TEvent.Create(nil, True, False, '');
end;

destructor TSignal.Destroy;
begin
  FEvent.Free;
  inherited Destroy;
end;

procedure TSignal.Give;
begin
  FEvent.SetEvent;
end;

function TSignal.Await(AMs: Cardinal): Boolean;
begin
  Result := TAtlasShutdown.WaitFor(FEvent, AMs) = wrSignaled;
end;

/// <summary>Ist einer der beiden Ordner der andere, oder liegt er darin?</summary>
function AreRelated(const ALeft, ARight: string): Boolean;
var
  mLeft, mRight: string;
begin
  mLeft := TTextNames.FolderKey(ALeft) + '\';
  mRight := TTextNames.FolderKey(ARight) + '\';
  Result := (mLeft <> '\') and (mRight <> '\') and (mLeft.StartsWith(mRight) or mRight.StartsWith(mLeft));
end;

/// <summary>Gelten mit ALeft und ARight dieselben Regeln?</summary>
function SameRules(const ALeft, ARight: TAtlasLocalHistoryRules): Boolean;
begin
  Result := (ALeft.Days = ARight.Days) and (ALeft.MaxBytes = ARight.MaxBytes) and
    TTextArrays.Same<string>(ALeft.Exclude, ARight.Exclude) and
    TTextArrays.Same<string>(ALeft.OutputFolders, ARight.OutputFolders);
end;

/// <summary>Name der Datei eines Puffers.</summary>
function NameOfBuffer: TFunc<TAtlasLocalHistoryBuffer, string>;
begin
  Result :=
    function(ABuffer: TAtlasLocalHistoryBuffer): string
    begin
      Result := ABuffer.FileName;
    end;
end;

/// <summary>AMark mit Zeit, den ungespeicherten Puffern unter ARoot und den Projektdateien aus AServices; nur im
/// Hauptthread. Texte, die AMark schon hat, bleiben: Der Aufrufer kennt sie genauer.</summary>
function Completed(const AServices: TAtlasLocalHistoryServices; const ARoot: string;
  const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryMark;
var
  mKnown: TArray<string>;
  mBuffer: TAtlasLocalHistoryBuffer;
begin
  Result := AMark;
  if Result.TimeUtc = 0 then
  begin
    Result.TimeUtc := AServices.UtcNow();
  end;
  if Assigned(AServices.Buffers) then
  begin
    mKnown := TTextArrays.Texts<TAtlasLocalHistoryBuffer>(AMark.Buffers, NameOfBuffer());
    for mBuffer in AServices.Buffers(ARoot) do
    begin
      if not MatchText(mBuffer.FileName, mKnown) then
      begin
        Result.Buffers := Result.Buffers + [mBuffer];
      end;
    end;
  end;
  if Assigned(AServices.ProjectFiles) then
  begin
    Result.Files := Result.Files + AServices.ProjectFiles();
  end;
end;

/// <summary>Wie Completed, aus einem anderen Thread: Der Hauptthread ergänzt AMark. Antwortet er nicht in der Frist,
/// bleibt sie, wie sie ist.</summary>
function CompletedByMainThread(const AServices: TAtlasLocalHistoryServices; const ARoot: string;
  const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryMark;
var
  mServices: TAtlasLocalHistoryServices;
  mRoot: string;
  mMark, mAnswer: TAtlasLocalHistoryMark;
  mAnswered: ISignal;
begin
  mServices := AServices;
  mRoot := ARoot;
  mMark := AMark;
  mAnswered := TSignal.Create;
  TAtlasMainThread.Queue(TAtlasFeature.LocalHistory,
    procedure
    begin
      mAnswer := Completed(mServices, mRoot, mMark);
      mAnswered.Give;
    end);
  Result := AMark;
  // Nach der Frist gehört mAnswer allein dem Hauptthread.
  if mAnswered.Await(AServices.BuffersWaitMs) then
  begin
    Result := mAnswer;
  end;
end;

/// <summary>Arbeit, die AMark setzt und danach ADone das Zeichen gibt.</summary>
function SignalledMark(const AMark: TAtlasLocalHistoryMark; const ADone: ISignal): TProc<IAtlasLocalHistory>;
var
  mMark: TAtlasLocalHistoryMark;
  mDone: ISignal;
begin
  mMark := AMark;
  mDone := ADone;
  Result :=
    procedure(AHistory: IAtlasLocalHistory)
    begin
      AHistory.SetMark(mMark);
      mDone.Give;
    end;
end;

/// <summary>Stellt AOutcome über ANews an ADone zu. Eine eigene Routine: Als anonyme Methode neben der Arbeit hielte
/// sie deren Rahmen fest.</summary>
procedure DeliverOutcome(const ANews: IAtlasLocalHistoryNews; ATurn: Integer;
  const ADone: TProc<TAtlasLocalHistoryOutcome>; const AOutcome: TAtlasLocalHistoryOutcome);
var
  mDone: TProc<TAtlasLocalHistoryOutcome>;
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  if not Assigned(ADone) then
  begin
    Exit;
  end;
  mDone := ADone;
  mOutcome := AOutcome;
  ANews.Deliver(ATurn,
    procedure
    begin
      mDone(mOutcome);
    end);
end;

{ TAtlasLocalHistoryServices }

class function TAtlasLocalHistoryServices.Standard: TAtlasLocalHistoryServices;
begin
  Result := Default(TAtlasLocalHistoryServices);
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := TTimeZone.Local.ToUniversalTime(Now);
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      TAtlasGuard.Log(AText);
    end;
  Result.Stamp :=
    function(AFileName: string): string
    begin
      Result := TAtlasLocalHistoryWatch.DiskStamp(AFileName);
    end;
  Result.BuffersWaitMs := cBuffersWaitMs;
  Result.MarkWaitMs := cMarkWaitMs;
end;

{ TAtlasLocalHistoryRecorder }

constructor TAtlasLocalHistoryRecorder.Create(const AServices: TAtlasLocalHistoryServices);
begin
  inherited Create;
  FServices := AServices;
  FLock := TCriticalSection.Create;
  FHistories := TDictionary<string, IAtlasLocalHistory>.Create;
  FNews := TAtlasLocalHistoryNews.Create(AServices.Log);
  FQueue := TAtlasLocalHistoryQueue.Create(AServices.Module);
  FAvailability := TAtlasLocalHistoryAvailability.NoFolder;
end;

destructor TAtlasLocalHistoryRecorder.Destroy;
begin
  Stop;
  FQueue.Free;
  FHistories.Free;
  FLock.Free;
  inherited Destroy;
end;

function TAtlasLocalHistoryRecorder.Current: IAtlasLocalHistory;
begin
  FLock.Enter;
  try
    Result := FHistory;
  finally
    FLock.Leave;
  end;
end;

function TAtlasLocalHistoryRecorder.HistoryOf(const ARoot: string): IAtlasLocalHistory;
var
  mKey: string;
begin
  mKey := TTextNames.FolderKey(ARoot);
  if not FHistories.TryGetValue(mKey, Result) then
  begin
    Result := FServices.Open(ARoot);
    FHistories.Add(mKey, Result);
  end;
end;

procedure TAtlasLocalHistoryRecorder.Switch(const AHistory: IAtlasLocalHistory;
  AAvailability: TAtlasLocalHistoryAvailability);
begin
  // Was im bisherigen Ordner eben gespeichert wurde, gehört noch in dessen Verlauf.
  LookAtOpen(True);
  FLock.Enter;
  try
    FHistory := AHistory;
  finally
    FLock.Leave;
  end;
  FAvailability := AAvailability;
  FWatch := nil;
  if AHistory <> nil then
  begin
    FWatch := TAtlasLocalHistoryWatch.Create(FServices.Stamp);
  end;
  // Im anderen Ordner ist noch keine Datei gesichert, und Ergebnisse zum bisherigen will niemand mehr.
  FModified := nil;
  FNews.Renew;
end;

procedure TAtlasLocalHistoryRecorder.Use(const APlace: TAtlasLocalHistoryPlace);
var
  mHistory: IAtlasLocalHistory;
  mAvailability: TAtlasLocalHistoryAvailability;
  mRules: TAtlasLocalHistoryRules;
  mMoved: Boolean;
begin
  if FStopped then
  begin
    Exit;
  end;
  mHistory := nil;
  mAvailability := TAtlasLocalHistoryAvailability.Off;
  if APlace.Enabled then
  begin
    mAvailability := TAtlasLocalHistoryAvailability.NoFolder;
    if APlace.Root <> '' then
    begin
      mAvailability := TAtlasLocalHistoryAvailability.Ready;
      mHistory := HistoryOf(APlace.Root);
    end;
  end;
  mMoved := (mAvailability <> FAvailability) or (mHistory <> FHistory);
  if mMoved then
  begin
    Switch(mHistory, mAvailability);
  end;
  if (mHistory <> nil) and (mMoved or not SameRules(APlace.Rules, FRules)) then
  begin
    FRules := APlace.Rules;
    mRules := APlace.Rules;
    Enqueue(TAtlasLocalHistoryWorkKind.Keep,
      procedure(AHistory: IAtlasLocalHistory)
      begin
        AHistory.UseRules(mRules);
      end);
  end;
  if mMoved then
  begin
    FNews.Tell;
  end;
end;

function TAtlasLocalHistoryRecorder.Enqueue(AKind: TAtlasLocalHistoryWorkKind;
  const AWork: TProc<IAtlasLocalHistory>): Boolean;
var
  mHistory: IAtlasLocalHistory;
  mNews: IAtlasLocalHistoryNews;
  mWork: TProc<IAtlasLocalHistory>;
begin
  // Alles, was die Arbeit braucht, in eigene Variablen: Der Aufzeichner kann vor ihr enden.
  mHistory := Current;
  mNews := FNews;
  mWork := AWork;
  Result := (mHistory <> nil) and FQueue.Add(AKind,
    procedure
    begin
      mWork(mHistory);
      mHistory.CleanUp(False);
      mNews.Look(mHistory);
    end);
end;

function TAtlasLocalHistoryRecorder.Availability: TAtlasLocalHistoryAvailability;
begin
  Result := FAvailability;
end;

function TAtlasLocalHistoryRecorder.Root: string;
begin
  Result := '';
  if FHistory <> nil then
  begin
    Result := FHistory.Root;
  end;
end;

procedure TAtlasLocalHistoryRecorder.LookAtOpen(AFinal: Boolean);
var
  mWatch: IAtlasLocalHistoryWatch;
  mKind: TAtlasLocalHistoryWorkKind;
  mFinal: Boolean;
begin
  mWatch := FWatch;
  mFinal := AFinal;
  mKind := TAtlasLocalHistoryWorkKind.Drop;
  if mFinal then
  begin
    mKind := TAtlasLocalHistoryWorkKind.Keep;
  end;
  if mWatch = nil then
  begin
    Exit;
  end;
  Enqueue(mKind,
    procedure(AHistory: IAtlasLocalHistory)
    var
      mFound: TAtlasLocalHistoryFound;
    begin
      mFound := mWatch.Look(mFinal);
      if mFound.Opened <> nil then
      begin
        AHistory.RecordOpened(mFound.Opened);
      end;
      if mFound.Saved <> nil then
      begin
        AHistory.RecordSaved(mFound.Saved);
      end;
    end);
end;

procedure TAtlasLocalHistoryRecorder.Opened(const AFiles: TArray<string>);
begin
  if (FWatch <> nil) and FWatch.TryBegin(AFiles) then
  begin
    LookAtOpen(False);
  end;
end;

procedure TAtlasLocalHistoryRecorder.Modified(const AFiles: TArray<string>);
var
  mNew: TArray<string>;
begin
  if FHistory = nil then
  begin
    Exit;
  end;
  mNew := TTextArrays.WithoutTexts(AFiles, FModified);
  FModified := Copy(AFiles);
  if mNew <> nil then
  begin
    Enqueue(TAtlasLocalHistoryWorkKind.Keep,
      procedure(AHistory: IAtlasLocalHistory)
      begin
        AHistory.SecureBaseline(mNew);
      end);
  end;
end;

procedure TAtlasLocalHistoryRecorder.Mark(const AMark: TAtlasLocalHistoryMark; const AWanted: TFunc<Boolean>);
var
  mMark: TAtlasLocalHistoryMark;
  mWanted: TFunc<Boolean>;
begin
  if FHistory = nil then
  begin
    Exit;
  end;
  mMark := Completed(FServices, FHistory.Root, AMark);
  mWanted := AWanted;
  Enqueue(TAtlasLocalHistoryWorkKind.Keep,
    procedure(AHistory: IAtlasLocalHistory)
    begin
      if not Assigned(mWanted) or mWanted() then
      begin
        AHistory.SetMark(mMark);
      end;
    end);
end;

function TAtlasLocalHistoryRecorder.SetMark(const AMark: TAtlasLocalHistoryMark;
  const ADone: TProc<TAtlasLocalHistoryOutcome>): Boolean;
var
  mMark: TAtlasLocalHistoryMark;
  mDone: TProc<TAtlasLocalHistoryOutcome>;
  mNews: IAtlasLocalHistoryNews;
  mTurn: Integer;
begin
  Result := FHistory <> nil;
  if not Result then
  begin
    Exit;
  end;
  mMark := Completed(FServices, FHistory.Root, AMark);
  mDone := ADone;
  mNews := FNews;
  mTurn := FNews.Turn;
  Result := Enqueue(TAtlasLocalHistoryWorkKind.Keep,
    procedure(AHistory: IAtlasLocalHistory)
    begin
      DeliverOutcome(mNews, mTurn, mDone, AHistory.SetMark(mMark));
    end);
end;

function TAtlasLocalHistoryRecorder.Run(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc): Boolean;
var
  mWork: TProc<IAtlasLocalHistory>;
  mDone: TProc;
  mNews: IAtlasLocalHistoryNews;
  mTurn: Integer;
begin
  mWork := AWork;
  mDone := ADone;
  mNews := FNews;
  mTurn := FNews.Turn;
  Result := Enqueue(TAtlasLocalHistoryWorkKind.Drop,
    procedure(AHistory: IAtlasLocalHistory)
    begin
      try
        mWork(AHistory);
      finally
        // Auch nach einem Fehler: Das Fenster wartet sonst vergeblich.
        mNews.Deliver(mTurn, mDone);
      end;
    end);
end;

procedure TAtlasLocalHistoryRecorder.BeforeVcs(const ACommand, AFolder: string);
var
  mHistory: IAtlasLocalHistory;
  mMark: TAtlasLocalHistoryMark;
  mDone: ISignal;
begin
  mHistory := Current;
  if TAtlasMainThread.IsMain or (mHistory = nil) or not AreRelated(AFolder, mHistory.Root) then
  begin
    Exit;
  end;
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.BeforeVcs;
  mMark.Text := ACommand;
  mMark.TimeUtc := FServices.UtcNow();
  mMark := CompletedByMainThread(FServices, mHistory.Root, mMark);
  mDone := TSignal.Create;
  if Enqueue(TAtlasLocalHistoryWorkKind.Keep, SignalledMark(mMark, mDone)) then
  begin
    mDone.Await(FServices.MarkWaitMs);
  end;
end;

procedure TAtlasLocalHistoryRecorder.WithoutEditMark(const AApply: TProc);
begin
  Inc(FUnmarked);
  try
    AApply();
  finally
    Dec(FUnmarked);
  end;
end;

function TAtlasLocalHistoryRecorder.EditsAreMarked: Boolean;
begin
  Result := FUnmarked = 0;
end;

function TAtlasLocalHistoryRecorder.AddListener(const AChanged: TProc): Integer;
begin
  Result := FNews.AddListener(AChanged);
end;

procedure TAtlasLocalHistoryRecorder.RemoveListener(AListener: Integer);
begin
  FNews.RemoveListener(AListener);
end;

procedure TAtlasLocalHistoryRecorder.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  Switch(nil, TAtlasLocalHistoryAvailability.NoFolder);
  FNews.Silence;
  FQueue.Stop(TAtlasShutdown.cStopMs);
  FHistories.Clear;
end;

end.
