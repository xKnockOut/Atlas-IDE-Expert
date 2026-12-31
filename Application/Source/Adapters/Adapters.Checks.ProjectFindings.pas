/// <summary>Befund-Cache der Projektprüfung im Server: Nach einem Neustart übernimmt sie die Befunde unveränderter
/// Dateien aus dem letzten Lauf.</summary>
/// <remarks>
/// Host-Adapter: Ablauf des Befund-Caches in der Projektprüfung (#3957). Laufschlüssel, Stand und Treffer wie bei
/// --check in Core.FindingsCache; hier die Lebensdauer im Server, in dem sich das Projekt während eines Laufs ändert:
/// - Den Stand bildet der Prüfthread vor der ersten Datei eines Laufs (Prepare), nicht der Lauf selbst: Er dauert bei
///   großen Projekten Sekunden und zählt so nicht zur Frist der Datei. Ohne fertigen Index gibt es keinen Stand; die
///   Regeln, die ihn brauchen, schweigen dann, und ihre Befunde dürfen nicht in den Cache.
/// - Ändert sich der Index (Stamp), gilt der Stand nur weiter, wenn die Projekt-Units dieselben sind (Fingerprint),
///   etwa wenn die Bibliothek nachlädt. Sonst entsteht er neu, höchstens in einem Zehntel der Zeit; bis dahin prüft der
///   Lauf ohne Cache.
/// - Abgelegt wird nur, was zu einem Stand gehört, der vor und nach der Prüfung derselbe war.
/// - Am Ende des Laufs und beim Beenden schreibt der Prozess mit der Sperre des Index-Caches die Datei und gibt die
///   Einträge frei. Prüfungen einzelner Dateien nach dem Speichern laufen danach ohne Cache; der nächste Start prüft
///   sie neu. Ein Prozess ohne die Sperre (zweite IDE, MCP neben der IDE) behält die Einträge im Speicher, sonst prüfte
///   jeder seiner Läufe alles neu.
/// Dieselbe Klasse dient get_diagnostics im MCP-Modus: Jeder Aufruf ohne Datei ist dort ein ganzer Lauf.
/// Offene Dateien gehören nicht hierher: Der Aufrufer prüft sie immer.</remarks>
unit Adapters.Checks.ProjectFindings;

interface

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract,
  Core.FindingsCache;

type
  /// <summary>Kurztext, der sich ändert, sobald sich etwas geändert haben kann.</summary>
  TProjectFindingsText = reference to function: string;
  /// <summary>Bildet den Stand des Projekts; bricht mit EAbort ab, sobald ACancelled True sagt. nil = kein Cache.
  /// </summary>
  TProjectFindingsBuild = reference to function(const ACancelled: TFunc<Boolean>): ICoreFindingsState;
  /// <summary>Cache-Datei; '' = kein Cache. AWrites: Dieser Prozess darf sie schreiben.</summary>
  TProjectFindingsFile = reference to function(out AWrites: Boolean): string;
  /// <summary>Name der Datei AFileName im Cache.</summary>
  TProjectFindingsName = reference to function(const AFileName: string): string;
  /// <summary>Zeile fürs Log.</summary>
  TProjectFindingsLog = reference to procedure(const AMessage: string);

  /// <summary>Was die Projektprüfung vom Server braucht.</summary>
  TProjectFindingsHooks = record
    /// <summary>Stand des Index und der Einstellungen, billig bei jeder Datei; '' ohne fertigen Index.</summary>
    Stamp: TProjectFindingsText;
    /// <summary>Wie Stamp, nennt aber statt des Index den Inhalt der Projekt-Units.</summary>
    Fingerprint: TProjectFindingsText;
    Build: TProjectFindingsBuild;
    CacheFile: TProjectFindingsFile;
    /// <summary>Name einer Datei im Cache; nil = ihr Pfad. Gehört sie zu mehreren Projekten, nennt er das, mit dem sie
    /// geprüft wird: Defines und Einstellungen folgen ihm.</summary>
    NameOf: TProjectFindingsName;
    /// <summary>Reichweite der Regeln (Rules.Internals.Scopes); nil = jede Regel liest fremde Rümpfe.</summary>
    ReachOf: TRuleReachOf;
    Log: TProjectFindingsLog;
  end;

  /// <summary>Befund-Cache der Projektprüfung. Threadsicher.</summary>
  IProjectFindingsCache = interface(IFindingsStore)
    ['{0C5E7A92-6B1D-4F38-A2C4-91D7E3B86F05}']
    /// <summary>Der ganze Lauf ARun beginnt: Vor seiner ersten Datei entsteht der Stand neu.</summary>
    procedure BeginRun(ARun: Integer);
    /// <summary>Etwas am Projekt hat sich geändert, das der Index nicht zeigt (z. B. eine Formulardatei): Der Stand gilt
    /// nicht mehr.</summary>
    procedure Invalidate;
    /// <summary>Vor jeder Datei, außerhalb ihrer Frist: bildet den Stand, wenn der Lauf einen neuen braucht.</summary>
    procedure Prepare;
    /// <summary>Der ganze Lauf ARun ist fertig: schreibt den Cache und gibt ihn frei. Eine ältere Nummer als die des
    /// letzten BeginRun bleibt ohne Wirkung.</summary>
    procedure EndRun(ARun: Integer);
    /// <summary>Der nächste Lauf übernimmt nichts aus dem Cache („neu prüfen“).</summary>
    procedure Forget;
    /// <summary>Beenden: bricht einen laufenden Aufbau des Stands ab; danach prüft alles ohne Cache. Auch eine Datei,
    /// deren Prüfung vorher begann, kommt nicht mehr hinein: Der Abbau nimmt dem Parser seine Anbieter.</summary>
    procedure Cancel;
    /// <summary>Beenden, nachdem die Prüfthreads fertig sind: schreibt, was ein unterbrochener Lauf abgelegt hat.
    /// </summary>
    procedure Close;
  end;

  /// <summary>Befund-Cache der Projektprüfung über die Rückrufe des Servers.</summary>
  TProjectFindingsCache = class(TInterfacedObject, IFindingsStore, IProjectFindingsCache)
  public const
    /// <summary>Nach einem Aufbau des Stands vergeht mindestens das Neunfache seiner Dauer bis zum nächsten im selben
    /// Lauf: Wer während des Laufs laufend speichert, verliert so höchstens ein Zehntel der Zeit.</summary>
    cBuildPauseFactor = 9;
  private type
    /// <summary>Stand, zu dem Einträge gelten und entstehen.</summary>
    TCurrent = record
      State: ICoreFindingsState;
      Cache: ICoreFindingsCache;
      Stamp: string;
      Fingerprint: string;
    end;

    /// <summary>Geladene Cache-Datei.</summary>
    TLoaded = record
      Cache: ICoreFindingsCache;
      RunKey: string;
      Writes: Boolean;
    end;
  private
    FHooks: TProjectFindingsHooks;
    /// <summary>Nur ein Thread bildet den Stand oder schreibt; die anderen warten in Prepare.</summary>
    FBuildLock: TObject;
    /// <summary>Alles Folgende; nie während eines Rückrufs gehalten.</summary>
    FLock: TObject;
    FCurrent: TCurrent;
    FLoaded: TLoaded;
    FClock: TStopwatch;
    FRun: Integer;
    FActive: Boolean;
    FForget: Boolean;
    FClosed: Boolean;
    /// <summary>Steigt mit jedem BeginRun und Invalidate: Ein Aufbau, der davor begann, gilt nicht mehr.</summary>
    FChange: Integer;
    /// <summary>Steigt nur mit BeginRun: Die Pause nach einem Aufbau gilt nur in dem Lauf, in dem er begann.</summary>
    FRunStart: Integer;
    /// <summary>Frühester nächster Aufbau auf FClock in ms.</summary>
    FNextBuild: Int64;
    /// <summary>Geltender Stand; False ohne und nach Cancel. Übernimmt einen neuen Stamp, wenn die Projekt-Units
    /// dieselben sind.</summary>
    function Current(out ACurrent: TCurrent): Boolean;
    /// <summary>True, wenn der laufende Lauf jetzt einen Stand bilden soll.</summary>
    function NeedsBuild: Boolean;
    /// <summary>Bildet den Stand und lädt die Cache-Datei; nur unter FBuildLock.</summary>
    procedure Build;
    /// <summary>Zähler des laufenden Laufs für PauseBuilds.</summary>
    function RunStart: Integer;
    /// <summary>Kein neuer Aufbau vor ANextBuild (FClock in ms), solange noch der Lauf ARunStart gilt; ein seither
    /// begonnener bildet seinen Stand sofort.</summary>
    procedure PauseBuilds(ARunStart: Integer; ANextBuild: Int64);
    /// <summary>Lädt die Cache-Datei zum Laufschlüssel ARunKey oder behält die geladene; nur unter FBuildLock.
    /// </summary>
    function CacheFor(const ARunKey, AFileName: string; AWrites: Boolean): ICoreFindingsCache;
    /// <summary>Beendet den Lauf, schreibt den Cache und gibt ihn frei; mit AKeep bleibt er im Speicher, wenn dieser
    /// Prozess nicht schreiben darf.</summary>
    procedure Finish(AKeep: Boolean);
    /// <summary>Name der Datei AFileName im Cache.</summary>
    function NameOf(const AFileName: string): string;
    /// <summary>True, sobald Cancel gerufen wurde.</summary>
    function IsClosed: Boolean;
    /// <summary>Schreibt AMessage ins Log, wenn es eins gibt.</summary>
    procedure Log(const AMessage: string);
  public
    /// <summary>Cache mit den Rückrufen AHooks; vor dem ersten BeginRun ohne Wirkung.</summary>
    constructor Create(const AHooks: TProjectFindingsHooks);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
    /// <inheritdoc/>
    procedure BeginRun(ARun: Integer);
    /// <inheritdoc/>
    procedure Invalidate;
    /// <inheritdoc/>
    procedure Prepare;
    /// <inheritdoc/>
    procedure EndRun(ARun: Integer);
    /// <inheritdoc/>
    procedure Forget;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Close;
  end;

implementation

uses
  System.Math,
  Atlas.Common.Diagnostics.CheckCache,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TProjectFindingsMessage = (NotBuilt, NotWritten);

const
  cTexts: array[TProjectFindingsMessage] of TAtlasText = (
    (De: 'Projektprüfung ohne Befund-Cache: %s: %s'; En: 'Project check without findings cache: %s: %s'),
    (De: 'Befund-Cache der Projektprüfung nicht geschrieben'; En: 'Findings cache of the project check not written'));

{$SCOPEDENUMS OFF}

{ TProjectFindingsCache }

constructor TProjectFindingsCache.Create(const AHooks: TProjectFindingsHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FBuildLock := TObject.Create;
  FLock := TObject.Create;
  FClock := TStopwatch.StartNew;
end;

destructor TProjectFindingsCache.Destroy;
begin
  FLock.Free;
  FBuildLock.Free;
  inherited Destroy;
end;

procedure TProjectFindingsCache.Log(const AMessage: string);
begin
  if Assigned(FHooks.Log) then
  begin
    FHooks.Log(AMessage);
  end;
end;

function TProjectFindingsCache.NameOf(const AFileName: string): string;
begin
  Result := AFileName;
  if Assigned(FHooks.NameOf) then
  begin
    Result := FHooks.NameOf(AFileName);
  end;
end;

function TProjectFindingsCache.IsClosed: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := FClosed;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TProjectFindingsCache.Current(out ACurrent: TCurrent): Boolean;
var
  mStamp: string;
begin
  TMonitor.Enter(FLock);
  try
    ACurrent := Default(TCurrent);
    if not FClosed then
    begin
      ACurrent := FCurrent;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  Result := False;
  if ACurrent.State = nil then
  begin
    Exit;
  end;
  mStamp := FHooks.Stamp();
  if (mStamp = '') or ((mStamp <> ACurrent.Stamp) and (FHooks.Fingerprint() <> ACurrent.Fingerprint)) then
  begin
    Exit;
  end;
  Result := True;
  if mStamp <> ACurrent.Stamp then
  begin
    ACurrent.Stamp := mStamp;
    TMonitor.Enter(FLock);
    try
      if FCurrent.State = ACurrent.State then
      begin
        FCurrent.Stamp := mStamp;
      end;
    finally
      TMonitor.Exit(FLock);
    end;
  end;
end;

function TProjectFindingsCache.NeedsBuild: Boolean;
var
  mCurrent: TCurrent;
begin
  TMonitor.Enter(FLock);
  try
    Result := FActive and not FClosed and (FClock.ElapsedMilliseconds >= FNextBuild);
  finally
    TMonitor.Exit(FLock);
  end;
  Result := Result and not Current(mCurrent) and (FHooks.Stamp() <> '');
end;

function TProjectFindingsCache.CacheFor(const ARunKey, AFileName: string; AWrites: Boolean): ICoreFindingsCache;
var
  mForget: Boolean;
begin
  TMonitor.Enter(FLock);
  try
    mForget := FForget;
    FForget := False;
    Result := FLoaded.Cache;
    if FLoaded.RunKey <> ARunKey then
    begin
      Result := nil;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  if Result = nil then
  begin
    Result := TCoreFindingsCache.Create(AFileName, ARunKey, FHooks.ReachOf);
  end;
  if mForget then
  begin
    Result.Clear;
  end;
  TMonitor.Enter(FLock);
  try
    FLoaded.Cache := Result;
    FLoaded.RunKey := ARunKey;
    FLoaded.Writes := AWrites;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TProjectFindingsCache.RunStart: Integer;
begin
  TMonitor.Enter(FLock);
  try
    Result := FRunStart;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProjectFindingsCache.PauseBuilds(ARunStart: Integer; ANextBuild: Int64);
begin
  TMonitor.Enter(FLock);
  try
    if FRunStart = ARunStart then
    begin
      FNextBuild := ANextBuild;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProjectFindingsCache.Build;
var
  mNew: TCurrent;
  mFileName: string;
  mWrites: Boolean;
  mChange, mRunStart: Integer;
  mStarted, mNext: Int64;
begin
  TMonitor.Enter(FLock);
  try
    mChange := FChange;
    mRunStart := FRunStart;
  finally
    TMonitor.Exit(FLock);
  end;
  mStarted := FClock.ElapsedMilliseconds;
  // Vor dem Aufbau: Ändert sich währenddessen etwas, passt der Stand schon bei der ersten Datei nicht mehr.
  mNew := Default(TCurrent);
  mNew.Stamp := FHooks.Stamp();
  mNew.Fingerprint := FHooks.Fingerprint();
  mFileName := FHooks.CacheFile(mWrites);
  if mFileName <> '' then
  begin
    mNew.State := FHooks.Build(IsClosed);
  end;
  if mNew.State <> nil then
  begin
    mNew.Cache := CacheFor(mNew.State.RunKey, mFileName, mWrites);
  end;
  mNext := FClock.ElapsedMilliseconds;
  mNext := mNext + cBuildPauseFactor * (mNext - mStarted);
  if mNew.State = nil then
  begin
    // Ohne Cache bleibt es in diesem Lauf dabei.
    mNext := High(Int64);
  end;
  TMonitor.Enter(FLock);
  try
    if FChange = mChange then
    begin
      FCurrent := mNew;
    end;
  finally
    TMonitor.Exit(FLock);
  end;
  PauseBuilds(mRunStart, mNext);
end;

procedure TProjectFindingsCache.Prepare;
var
  mRunStart: Integer;
begin
  if not NeedsBuild then
  begin
    Exit;
  end;
  TMonitor.Enter(FBuildLock);
  try
    // Ein anderer Prüfthread kann den Stand inzwischen gebildet haben.
    mRunStart := RunStart;
    if NeedsBuild then
    begin
      try
        Build;
      except
        on E: Exception do
        begin
          // Der Lauf geht ohne Cache weiter; beim Beenden bricht der Aufbau mit EAbort ab.
          PauseBuilds(mRunStart, High(Int64));
          if not (E is EAbort) then
          begin
            Log(cTexts[TProjectFindingsMessage.NotBuilt].Fmt([E.ClassName, E.Message]));
          end;
        end;
      end;
    end;
  finally
    TMonitor.Exit(FBuildLock);
  end;
end;

function TProjectFindingsCache.Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
var
  mCurrent, mAfter: TCurrent;
  mLookup: TCoreFindingsLookup;
  mResult: TCheckCacheResult;
  mReused: Boolean;
  mName: string;
begin
  if not Current(mCurrent) or not mCurrent.State.Covers(AFileName, AText) then
  begin
    Result := ARun(TFindingsCacheHit.None);
    Exit;
  end;
  mName := NameOf(AFileName);
  mLookup := mCurrent.Cache.Lookup(mCurrent.State, mName, AFileName, AText);
  mReused := mCurrent.Cache.Reuses(mLookup, AText, ARun, mResult);
  if mReused then
  begin
    Result := mLookup.Findings;
  end
  else
  begin
    Result := ARun(TFindingsCacheHit.None);
  end;
  TCheckProfiler.CacheCounted(mResult);
  if (mLookup.Hit <> TFindingsCacheHit.Complete) and Current(mAfter) and (mAfter.State = mCurrent.State) then
  begin
    mCurrent.Cache.Store(mName, mLookup, Result, TFindingScopeReader.FromTree(nil));
  end;
end;

procedure TProjectFindingsCache.BeginRun(ARun: Integer);
begin
  TMonitor.Enter(FLock);
  try
    // Zwei Starts zugleich können sich hier überholen: Das Ende meldet nur der jüngere.
    FRun := Max(FRun, ARun);
    FActive := True;
    Inc(FRunStart);
    Inc(FChange);
    FCurrent := Default(TCurrent);
    FNextBuild := 0;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProjectFindingsCache.Invalidate;
begin
  TMonitor.Enter(FLock);
  try
    Inc(FChange);
    FCurrent := Default(TCurrent);
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProjectFindingsCache.Finish(AKeep: Boolean);
var
  mLoaded: TLoaded;
begin
  TMonitor.Enter(FLock);
  try
    mLoaded := FLoaded;
    if mLoaded.Writes or not AKeep then
    begin
      FLoaded := Default(TLoaded);
    end;
    FCurrent := Default(TCurrent);
    FActive := False;
  finally
    TMonitor.Exit(FLock);
  end;
  if (mLoaded.Cache <> nil) and mLoaded.Writes and not mLoaded.Cache.Save then
  begin
    Log(cTexts[TProjectFindingsMessage.NotWritten].Text);
  end;
end;

procedure TProjectFindingsCache.EndRun(ARun: Integer);
var
  mEnds: Boolean;
begin
  // Unter der Bausperre: Ein neuer Lauf lädt die Datei erst, wenn sie geschrieben ist.
  TMonitor.Enter(FBuildLock);
  try
    TMonitor.Enter(FLock);
    try
      mEnds := FActive and (ARun = FRun);
    finally
      TMonitor.Exit(FLock);
    end;
    if mEnds then
    begin
      Finish(True);
    end;
  finally
    TMonitor.Exit(FBuildLock);
  end;
end;

procedure TProjectFindingsCache.Forget;
begin
  TMonitor.Enter(FLock);
  try
    FForget := True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProjectFindingsCache.Cancel;
begin
  TMonitor.Enter(FLock);
  try
    FClosed := True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TProjectFindingsCache.Close;
begin
  Cancel;
  TMonitor.Enter(FBuildLock);
  try
    Finish(False);
  finally
    TMonitor.Exit(FBuildLock);
  end;
end;

initialization
  TAtlasTextTables.Add('Adapters.Checks.ProjectFindings', cTexts);

end.
