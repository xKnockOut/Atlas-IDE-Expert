/// <summary>Schreiber des Stabilitätsbuchs in der IDE: nimmt Ereignisse aus jedem Thread an und hängt sie im
/// Hintergrund an die Datei an.</summary>
/// <remarks>
/// Stabilitätsbuch (#4016), Teil der IDE ohne VCL und Windows. Die Quellen meldet die Kompositionswurzel: Absturz einer
/// früheren Sitzung (abgesicherter Start, #722), Hänger (Einfrier-Wächter, #501), Abschaltung einer Funktion
/// (Sicherung, #493), Bremsung einer Funktion (Hänger-Sicherung, #4009), Absturz des Servers und interne
/// Compilerfehler.
/// - Kein Ereignis wartet auf die Datei: TStabilityBook.Append wartet bis zu zwei Sekunden, wenn eine andere IDE gerade
///   schreibt. Jede Meldung kommt darum in eine Warteschlange, die ein eigener Thread in ihrer Reihenfolge abarbeitet.
/// - Die Warteschlange lebt für sich (IStabilityQueue): Wartet der Thread beim Entladen noch auf die Datei, hält er sie
///   selbst fest und greift nicht auf den freigegebenen Rekorder zu.
/// - Ein Schreibfehler steht einmal je Grund in atlas.log und stört die IDE nicht; das Ereignis fehlt dann im Buch.
/// - Bekommt Windows keinen Thread (voller Adressraum, gerade bei internen Compilerfehlern), bleiben die Aufträge
///   liegen und der nächste startet neu; der Aufrufer merkt nichts.
/// - Abgeschaltet (diagnostics.stabilityLog) schreibt und kürzt der Rekorder nichts.
/// Enabled und Days setzt die Kompositionswurzel im Hauptthread, weil die Einstellungen nur dort lesbar sind; gemeldet
/// wird aus jedem Thread.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.Stability;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Base.Core.SafeMode,
  Atlas.Text.Stability.Contract;

type
  /// <summary>Was der Rekorder von der IDE braucht; setzt die Kompositionswurzel.</summary>
  TAtlasStabilityHost = record
    /// <summary>Datei des Buchs, in der IDE TStabilityBook.DefaultFile.</summary>
    FileName: string;
    /// <summary>Laufende Version von Atlas.</summary>
    AtlasVersion: string;
    /// <summary>Laufende IDE, z. B. „Delphi 13“.</summary>
    DelphiVersion: string;
    /// <summary>Uhr in UTC; aus jedem Thread.</summary>
    NowUtc: TFunc<TDateTime>;
    /// <summary>Abstand der Ortszeit zu UTC in Tagen; aus jedem Thread. Ohne Zuweisung 0.</summary>
    UtcOffset: TFunc<TDateTime>;
    /// <summary>Angehalten erzeugter Thread, der den übergebenen Auftrag ausführt. Ohne Zuweisung ein anonymer
    /// Thread; Tests stellen damit einen gescheiterten Start nach.</summary>
    NewThread: TFunc<TProc, TThread>;
    /// <summary>Zeile für atlas.log bei einem Schreibfehler; aus dem Thread des Schreibers.</summary>
    Log: TProc<string>;
  end;

  /// <summary>Bekommt den gelesenen Stand des Buchs; läuft im Thread des Schreibers.</summary>
  TAtlasStabilityAnswer = reference to procedure(const AContent: TAtlasStabilityContent);

  IStabilityQueue = interface;

  /// <summary>Ein Auftrag des Schreibers; AQueue ist seine Warteschlange (nicht einfangen: Der Auftrag liegt darin).
  /// </summary>
  TStabilityJob = reference to procedure(const AQueue: IStabilityQueue);

  /// <summary>Warteschlange des Schreibers; Thread und Rekorder halten sie gemeinsam.</summary>
  IStabilityQueue = interface
    ['{0C6B2C34-7D0E-4B0B-9E0A-6C6D3C0F5A41}']
    /// <summary>Reiht AJob ein; True, wenn dafür ein Thread zu starten ist (es läuft keiner).</summary>
    function Put(const AJob: TStabilityJob): Boolean;
    /// <summary>Arbeitet alle Aufträge ab, bis keiner mehr wartet; läuft im Thread des Schreibers.</summary>
    procedure Run;
    /// <summary>Hängt AEvent an das Buch an; ein neuer Grund für einen Schreibfehler geht an Log.</summary>
    procedure Append(const AEvent: TStabilityEvent);
    /// <summary>Der Thread nach Put kam nicht zustande (AError geht an Log): Die Aufträge bleiben liegen, das nächste
    /// Put verlangt wieder einen.</summary>
    procedure StartFailed(const AError: string);
  end;

  /// <summary>Schreiber des Stabilitätsbuchs (#4016). Alle Meldungen aus jedem Thread, ohne zu warten.</summary>
  TAtlasStabilityRecorder = class
  public const
    /// <summary>Aufbewahrung in Tagen ohne eigenen Wert für Days (Vorgabe von diagnostics.stabilityDays).</summary>
    cDefaultDays = 90;
  private
    FHost: TAtlasStabilityHost;
    FQueue: IStabilityQueue;
    FLock: TCriticalSection;
    FSlot: TAtlasWorkerSlot;
    FStopped: Boolean;
    FEnabled: Boolean;
    FDays: Integer;
    /// <summary>Reiht AJob ein und startet bei Bedarf den Thread; nach Stop nichts.</summary>
    procedure Enqueue(const AJob: TStabilityJob);
    /// <summary>Startet den Thread des Schreibers; scheitert das, wartet die Warteschlange auf den nächsten Auftrag.
    /// </summary>
    procedure StartWriter;
    /// <summary>Leeres Ereignis der Art AKind mit Zeit und den Versionen der laufenden IDE.</summary>
    function NewEvent(AKind: TStabilityKind): TStabilityEvent;
    /// <summary>Schreibt AEvent im Hintergrund.</summary>
    procedure Add(const AEvent: TStabilityEvent);
    /// <summary>Schreibt ein Ereignis der Art AKind zur Funktion AFeature mit dem Detail AReason.</summary>
    procedure AddFor(AKind: TStabilityKind; const AFeature, AReason: string);
  public
    /// <summary>Rekorder für AHost; zunächst abgeschaltet.</summary>
    constructor Create(const AHost: TAtlasStabilityHost);
    /// <summary>Stop mit TAtlasShutdown.cStopMs.</summary>
    destructor Destroy; override;
    /// <summary>Absturz einer früheren Sitzung mit der Marke ASession; das Ereignis trägt deren Versionen, die
    /// zuletzt fehlerhafte Funktion und als Detail ihren Start. Seine Zeit ist das letzte Lebenszeichen der Sitzung,
    /// nicht der Start der laufenden IDE.</summary>
    procedure Crash(const ASession: TAtlasSessionMarker);
    /// <summary>Hänger des Hauptthreads über der Schwelle AThresholdMs; AFeature '' = ohne Atlas, AFrame = oberster
    /// Rahmen von Atlas im Aufrufstapel („Modul+Offset“) oder ''.</summary>
    procedure Hang(ADurationMs: Int64; AThresholdMs: Integer; const AFeature, AFrame: string);
    /// <summary>Die Sicherung hat AFeature abgeschaltet; AReason = Klasse der Ausnahme, nie ihre Meldung.</summary>
    procedure Trip(const AFeature, AReason: string);
    /// <summary>Die Hänger-Sicherung (#4009) hat AFeature gebremst; AReason = Hänger und Takt.</summary>
    procedure Brake(const AFeature, AReason: string);
    /// <summary>Der Server endete von selbst; ACause = Ursache aus dem Exit-Code.</summary>
    procedure ServerCrash(const ACause: string);
    /// <summary>Compilerlauf beendet: Enthält AMessages einen internen Compilerfehler, kommt er mit seinen Codes und
    /// dem belegten Adressraum (MB) aus AAddressSpaceMb ins Buch. AAddressSpaceMb läuft nur dann, im Thread des
    /// Aufrufers.</summary>
    procedure Compiled(const AMessages: TArray<TAtlasCompilerMessage>; const AAddressSpaceMb: TFunc<Integer>);
    /// <summary>Entfernt im Hintergrund Ereignisse, die älter als Days Tage sind (beim Start der IDE).</summary>
    procedure Compact;
    /// <summary>Liest das Buch im Hintergrund, nach allen schon gemeldeten Ereignissen, und gibt den Stand an
    /// AAnswer; auch abgeschaltet. Nach Stop kommt keine Antwort.</summary>
    procedure Read(const AAnswer: TAtlasStabilityAnswer);
    /// <summary>Entfernt im Hintergrund alle Ereignisse und gibt den Stand danach an AAnswer.</summary>
    procedure Clear(const AAnswer: TAtlasStabilityAnswer);
    /// <summary>Nimmt nichts mehr an und wartet bis AMs, bis alles geschrieben ist; True, wenn der Thread beendet
    /// ist. Ein überfälliger Thread schreibt noch zu Ende (TAtlasOverdueThreads).</summary>
    function Stop(AMs: Cardinal): Boolean;
    /// <summary>Schreibt der Rekorder (diagnostics.stabilityLog)?</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Aufbewahrung in Tagen (diagnostics.stabilityDays).</summary>
    property Days: Integer read FDays write FDays;
  end;

implementation

uses
  System.Math,
  System.TypInfo,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.Plugin.Build.InternalError,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Text.Json,
  Atlas.Text.Stability.Book;

const
  cWriteFailed = 'Stabilitätsbuch: Ereignis nicht geschrieben: %s'; // german-ok: Protokollzeile

type
  /// <summary>Warteschlange mit eigener Sperre.</summary>
  TStabilityQueue = class(TInterfacedObject, IStabilityQueue)
  private
    FFileName: string;
    FLog: TProc<string>;
    FLock: TCriticalSection;
    FJobs: TQueue<TStabilityJob>;
    FRunning: Boolean;
    FLastError: string;
    /// <summary>Führt AJob aus; eine Ausnahme beendet den Schreiber nicht, sie geht an Log.</summary>
    procedure Execute(const AJob: TStabilityJob);
    /// <summary>Zeile AError über einen Schreibfehler an Log.</summary>
    procedure Report(const AError: string);
    /// <summary>Nächster Auftrag; False, wenn keiner wartet (dann gilt der Thread als beendet).</summary>
    function Take(out AJob: TStabilityJob): Boolean;
  public
    /// <summary>Warteschlange für die Datei AFileName; Schreibfehler an ALog.</summary>
    constructor Create(const AFileName: string; const ALog: TProc<string>);
    destructor Destroy; override;
    function Put(const AJob: TStabilityJob): Boolean;
    procedure Run;
    procedure Append(const AEvent: TStabilityEvent);
    procedure StartFailed(const AError: string);
  end;

/// <summary>Arbeit des Threads: AQueue abarbeiten.</summary>
function WriterWork(const AQueue: IStabilityQueue): TProc;
var
  mQueue: IStabilityQueue;
begin
  mQueue := AQueue;
  Result :=
    procedure
    begin
      mQueue.Run;
    end;
end;

/// <summary>Thread, der AQueue abarbeitet; angehalten erzeugt.</summary>
function WriterThread(const AHost: TAtlasStabilityHost; const AQueue: IStabilityQueue): TThread;
begin
  if Assigned(AHost.NewThread) then
  begin
    Result := AHost.NewThread(WriterWork(AQueue));
  end
  else
  begin
    Result := TThread.CreateAnonymousThread(WriterWork(AQueue));
  end;
end;

/// <summary>Auftrag, der AEvent anhängt.</summary>
function AppendJob(const AEvent: TStabilityEvent): TStabilityJob;
var
  mEvent: TStabilityEvent;
begin
  mEvent := AEvent;
  Result :=
    procedure(const AQueue: IStabilityQueue)
    begin
      AQueue.Append(mEvent);
    end;
end;

/// <summary>Auftrag, der die Datei AFileName auf die letzten ADays Tage vor ANowUtc kürzt.</summary>
function CompactJob(const AFileName: string; ANowUtc: TDateTime; ADays: Integer): TStabilityJob;
var
  mFileName: string;
begin
  mFileName := AFileName;
  Result :=
    procedure(const AQueue: IStabilityQueue)
    begin
      TStabilityBook.Compact(mFileName, ANowUtc, ADays);
    end;
end;

/// <summary>Stand des Buchs von AHost, bei AClear nach dem Leeren; nennt den Grund, wenn es nicht zu leeren oder zu
/// lesen war. Ein nicht geleertes Buch wird nicht noch gelesen: Der Reiter behält, was er zeigt.</summary>
function ContentOf(const AHost: TAtlasStabilityHost; AClear: Boolean): TAtlasStabilityContent;
var
  mText: string;
begin
  Result := Default(TAtlasStabilityContent);
  mText := '';
  Result.ClearFailed := AClear and not TStabilityBook.Clear(AHost.FileName, Result.Error);
  if not Result.ClearFailed then
  begin
    TStabilityBook.ReadText(AHost.FileName, mText, Result.Error);
  end;
  Result.Read := TStabilityBook.Parse(mText);
  Result.SizeBytes := TEncoding.UTF8.GetByteCount(mText);
  if Assigned(AHost.UtcOffset) then
  begin
    Result.UtcOffset := AHost.UtcOffset();
  end;
  Result.ReadAt := AHost.NowUtc() + Result.UtcOffset;
end;

/// <summary>Auftrag, der das Buch von AHost liest, bei AClear vorher leert, und den Stand an AAnswer gibt.</summary>
function ReadJob(const AHost: TAtlasStabilityHost; AClear: Boolean; const AAnswer: TAtlasStabilityAnswer):
  TStabilityJob;
var
  mAnswer: TAtlasStabilityAnswer;
  mHost: TAtlasStabilityHost;
begin
  mAnswer := AAnswer;
  mHost := AHost;
  Result :=
    procedure(const AQueue: IStabilityQueue)
    begin
      mAnswer(ContentOf(mHost, AClear));
    end;
end;

/// <summary>Name der Funktion zu ihrem Bezeichner AIdentifier in der Sitzungsmarke; '' für einen unbekannten (Marke
/// einer anderen Fassung von Atlas).</summary>
function FeatureNameOf(const AIdentifier: string): string;
var
  mFeature: TAtlasFeature;
begin
  Result := '';
  for mFeature := Low(TAtlasFeature) to High(TAtlasFeature) do
  begin
    if SameText(GetEnumName(TypeInfo(TAtlasFeature), Ord(mFeature)), AIdentifier) then
    begin
      Result := TAtlasGuard.FeatureName(mFeature);
    end;
  end;
end;

{ TStabilityQueue }

constructor TStabilityQueue.Create(const AFileName: string; const ALog: TProc<string>);
begin
  inherited Create;
  FFileName := AFileName;
  FLog := ALog;
  FLock := TCriticalSection.Create;
  FJobs := TQueue<TStabilityJob>.Create;
end;

destructor TStabilityQueue.Destroy;
begin
  FJobs.Free;
  FLock.Free;
  inherited Destroy;
end;

function TStabilityQueue.Put(const AJob: TStabilityJob): Boolean;
begin
  FLock.Enter;
  try
    FJobs.Enqueue(AJob);
    Result := not FRunning;
    FRunning := True;
  finally
    FLock.Leave;
  end;
end;

function TStabilityQueue.Take(out AJob: TStabilityJob): Boolean;
begin
  AJob := nil;
  FLock.Enter;
  try
    Result := FJobs.Count > 0;
    if Result then
    begin
      // Mit (): Dequeue liefert eine Methodenreferenz, ohne Klammern sieht Delphi die Methode selbst (E2010).
      AJob := FJobs.Dequeue();
    end
    else
    begin
      FRunning := False;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TStabilityQueue.Report(const AError: string);
begin
  // Derselbe Grund hintereinander steht nur einmal im Protokoll.
  if (AError <> '') and (AError <> FLastError) and Assigned(FLog) then
  begin
    FLog(Format(cWriteFailed, [AError]));
  end;
  FLastError := AError;
end;

procedure TStabilityQueue.Execute(const AJob: TStabilityJob);
begin
  try
    AJob(Self);
  except
    on E: Exception do
    begin
      Report(E.ClassName);
    end;
  end;
end;

procedure TStabilityQueue.Run;
var
  mJob: TStabilityJob;
begin
  while Take(mJob) do
  begin
    Execute(mJob);
  end;
end;

procedure TStabilityQueue.Append(const AEvent: TStabilityEvent);
var
  mError: string;
begin
  if TStabilityBook.Append(FFileName, AEvent, mError) then
  begin
    mError := '';
  end;
  Report(mError);
end;

procedure TStabilityQueue.StartFailed(const AError: string);
begin
  FLock.Enter;
  try
    FRunning := False;
  finally
    FLock.Leave;
  end;
  Report(AError);
end;

{ TAtlasStabilityRecorder }

constructor TAtlasStabilityRecorder.Create(const AHost: TAtlasStabilityHost);
begin
  inherited Create;
  FHost := AHost;
  FDays := cDefaultDays;
  FQueue := TStabilityQueue.Create(AHost.FileName, AHost.Log);
  FLock := TCriticalSection.Create;
  FSlot := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasStabilityRecorder.Destroy;
begin
  if FLock <> nil then
  begin
    Stop(TAtlasShutdown.cStopMs);
  end;
  FSlot.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TAtlasStabilityRecorder.Enqueue(const AJob: TStabilityJob);
begin
  FLock.Enter;
  try
    if not FStopped and FQueue.Put(AJob) then
    begin
      StartWriter;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasStabilityRecorder.StartWriter;
begin
  try
    FSlot.Start(WriterThread(FHost, FQueue));
  except
    // Die Meldung kommt aus Hänger-Wächter, Sicherung oder Compilerlauf: Deren Arbeit darf daran nicht scheitern.
    on E: Exception do
    begin
      FQueue.StartFailed(E.ClassName);
    end;
  end;
end;

function TAtlasStabilityRecorder.NewEvent(AKind: TStabilityKind): TStabilityEvent;
begin
  Result := Default(TStabilityEvent);
  Result.Kind := AKind;
  Result.TimeUtc := FHost.NowUtc();
  Result.AtlasVersion := FHost.AtlasVersion;
  Result.DelphiVersion := FHost.DelphiVersion;
end;

procedure TAtlasStabilityRecorder.Add(const AEvent: TStabilityEvent);
begin
  if FEnabled then
  begin
    Enqueue(AppendJob(AEvent));
  end;
end;

procedure TAtlasStabilityRecorder.Crash(const ASession: TAtlasSessionMarker);
var
  mEvent: TStabilityEvent;
  mSeen: TDateTime;
begin
  mEvent := NewEvent(TStabilityKind.Crash);
  mSeen := Max(ASession.SeenAt, ASession.StartedAt);
  // Später als jetzt geht nur mit verstellter Uhr.
  if (mSeen > 0) and (mSeen < mEvent.TimeUtc) then
  begin
    mEvent.TimeUtc := mSeen;
  end;
  mEvent.AtlasVersion := ASession.Version;
  mEvent.DelphiVersion := ASession.Delphi;
  mEvent.Feature := FeatureNameOf(ASession.LastFailure);
  mEvent.Detail := TJsonBuild.IsoTime(ASession.StartedAt);
  Add(mEvent);
end;

procedure TAtlasStabilityRecorder.Hang(ADurationMs: Int64; AThresholdMs: Integer; const AFeature, AFrame: string);
var
  mEvent: TStabilityEvent;
begin
  mEvent := NewEvent(TStabilityKind.Hang);
  mEvent.DurationMs := ADurationMs;
  mEvent.ThresholdMs := AThresholdMs;
  mEvent.Feature := AFeature;
  mEvent.Detail := AFrame;
  Add(mEvent);
end;

procedure TAtlasStabilityRecorder.AddFor(AKind: TStabilityKind; const AFeature, AReason: string);
var
  mEvent: TStabilityEvent;
begin
  mEvent := NewEvent(AKind);
  mEvent.Feature := AFeature;
  mEvent.Detail := AReason;
  Add(mEvent);
end;

procedure TAtlasStabilityRecorder.Trip(const AFeature, AReason: string);
begin
  AddFor(TStabilityKind.Trip, AFeature, AReason);
end;

procedure TAtlasStabilityRecorder.Brake(const AFeature, AReason: string);
begin
  AddFor(TStabilityKind.Brake, AFeature, AReason);
end;

procedure TAtlasStabilityRecorder.ServerCrash(const ACause: string);
var
  mEvent: TStabilityEvent;
begin
  mEvent := NewEvent(TStabilityKind.ServerCrash);
  mEvent.Detail := ACause;
  mEvent.Count := 1;
  Add(mEvent);
end;

procedure TAtlasStabilityRecorder.Compiled(const AMessages: TArray<TAtlasCompilerMessage>;
  const AAddressSpaceMb: TFunc<Integer>);
var
  mError: TAtlasInternalError;
  mEvent: TStabilityEvent;
begin
  if not FEnabled or not TAtlasInternalErrors.Find(AMessages, mError) then
  begin
    Exit;
  end;
  mEvent := NewEvent(TStabilityKind.CompilerInternal);
  // Das Buch behält davon nur die Codes am Anfang und hinter einem Doppelpunkt.
  mEvent.Detail := mError.Code + ': ' + mError.Text;
  if Assigned(AAddressSpaceMb) then
  begin
    mEvent.AddressSpaceMb := AAddressSpaceMb();
  end;
  Add(mEvent);
end;

procedure TAtlasStabilityRecorder.Compact;
begin
  if FEnabled then
  begin
    Enqueue(CompactJob(FHost.FileName, FHost.NowUtc(), FDays));
  end;
end;

procedure TAtlasStabilityRecorder.Read(const AAnswer: TAtlasStabilityAnswer);
begin
  Enqueue(ReadJob(FHost, False, AAnswer));
end;

procedure TAtlasStabilityRecorder.Clear(const AAnswer: TAtlasStabilityAnswer);
begin
  Enqueue(ReadJob(FHost, True, AAnswer));
end;

function TAtlasStabilityRecorder.Stop(AMs: Cardinal): Boolean;
begin
  FLock.Enter;
  try
    FStopped := True;
  finally
    FLock.Leave;
  end;
  // Außerhalb der Sperre warten: Nach FStopped startet niemand mehr einen Thread.
  Result := FSlot.Stop(AMs);
end;

end.
