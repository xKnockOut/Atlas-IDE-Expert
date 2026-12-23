/// <summary>Sammlung der Datenquellen der Vervollständigung: ein Query an alle Quellen, je Quelle mit Zeitlimit und
/// Sicherung.</summary>
/// <remarks>
/// Führt mehrere Datenquellen der Vervollständigung zusammen (#408). Ein Query
/// geht an alle Quellen; ihre Teilmengen werden sofort weitergereicht, Complete
/// kommt einmal, wenn alle Quellen fertig sind. Nach Cancel oder einem neuen
/// Query gelangt nichts mehr aus dem alten Query an dessen Senke, auch wenn sich
/// eine Quelle nicht daran hält.
/// Absturzsicherheit (#493): Jede Quelle läuft mit Zeitlimit (TAtlasTimeLimit,
/// Standard 200 ms) und über die Sicherung je Quelle. Wirft eine Quelle, hängt
/// sie oder ist sie abgeschaltet, gilt ihr Teil als fertig; die übrigen Quellen
/// liefern weiter. Nach 3 Fehlern in 5 Minuten fällt nur diese Quelle aus.
/// Eine Zeitüberschreitung ist kein Fehler: Sie zählt nicht zur Sicherung,
/// sondern steht als „langsam“ im Protokoll (ReportProviderSlow). Früher
/// schaltete ein beschäftigter Rechner so nach drei langsamen Anfragen die
/// Quelle ab. Damit eine Quelle, die länger braucht, nicht bei jedem Tastendruck
/// einen weiteren Arbeiter belegt, wird sie übersprungen, solange ihr voriger
/// Aufruf noch läuft. Jeder Eintrag merkt sich das Package, in dem der Code der
/// Quelle liegt: Hängt ihr Aufruf, wenn sich das Modul dieses Packages abmeldet,
/// hält TAtlasOverdueThreads dieses Package fest und nicht nur Base.
/// Diagnosemodus (#479): Ist die Messung an, meldet jede Teilsenke beim ersten
/// Complete Name, Dauer seit ihrem Query und Zahl ihrer Einträge an
/// TAtlasQueryTimings (auch bei Fehler oder Zeitlimit); aus nimmt sie keinen
/// Zeitstempel.</remarks>
unit Atlas.IDE.Editor.Completion.Composite;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.Plugin.Completion.Contract,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.TimeLimit;

type
  TAtlasCompletionProviders = class(TInterfacedObject, IAtlasCompletionProvider, IAtlasCompletionProviders)
  private type
    /// <summary>Gemeinsamer Zustand eines Query; lebt, solange eine Teilsenke ihn hält.</summary>
    TQueryState = class(TInterfacedObject)
    private
      FLock: TCriticalSection;
      FSink: IAtlasCompletionSink;
      FRemaining: Integer;
    public
      /// <summary>Zustand für ASink; ACount Quellen müssen fertig melden, bevor Complete an ASink geht.</summary>
      constructor Create(const ASink: IAtlasCompletionSink; ACount: Integer);
      destructor Destroy; override;
      /// <summary>Reicht AItems an die Senke weiter, solange der Query nicht abgebrochen ist; leere Mengen
      /// nicht.</summary>
      procedure Add(const AItems: TAtlasCompletionItems);
      /// <summary>Meldet der Senke eine gekürzte Liste; eine gekürzte Quelle kürzt die ganze Liste.</summary>
      procedure Incomplete;
      /// <summary>Reicht den Hinweis bei unvollständigem Code an die Senke weiter.</summary>
      procedure Syntax(const ANotice: TAtlasSyntaxNotice);
      /// <summary>Eine Quelle ist fertig; nach der letzten geht Complete einmal an die Senke, danach nichts
      /// mehr.</summary>
      procedure PartDone;
      /// <summary>Trennt die Senke ab; danach erreicht sie nichts mehr aus diesem Query.</summary>
      procedure Cancel;
    end;

    /// <summary>Senke je Quelle; zählt deren Complete nur einmal.</summary>
    TPartSink = class(TInterfacedObject, IAtlasCompletionSink)
    private
      FState: TQueryState;
      FStateRef: IInterface;
      FDone: Integer;
      // Diagnosemodus (#479): Name der Quelle, Abfrage (0 = keine Messung), Beginn und Zahl der Einträge.
      FName: string;
      FTimingId: Integer;
      FStarted: Int64;
      FCount: Integer;
    public
      /// <summary>Teilsenke der Quelle AName für AState; ATimingId &gt; 0 misst ihre Dauer im
      /// Diagnosemodus.</summary>
      constructor Create(AState: TQueryState; const AName: string; ATimingId: Integer);
      /// <inheritdoc/>
      procedure AddItems(const AItems: TAtlasCompletionItems);
      /// <inheritdoc/>
      procedure MarkIncomplete;
      /// <inheritdoc/>
      procedure MarkSyntax(const ANotice: TAtlasSyntaxNotice);
      /// <inheritdoc/>
      procedure Complete;
    end;
    /// <summary>Läuft der vorige Aufruf einer Quelle noch (nach dem Zeitlimit aufgegeben)? Lebt, solange ein
    /// Arbeiter ihn hält.</summary>
    TRunning = class(TInterfacedObject)
    public
      Active: Integer;
      Started: Int64;
    end;
    TEntry = record
      Provider: IAtlasCompletionProvider;
      Name: string;
      /// <summary>Package mit dem Code der Quelle (TAtlasTimeLimit.Run).</summary>
      Module: HMODULE;
      Running: TRunning;
      RunningRef: IInterface;
    end;
  private
    FLock: TCriticalSection;
    FProviders: TArray<TEntry>;
    FCurrent: TQueryState;
    FCurrentRef: IInterface;
    FTimeLimitMs: Integer;
    /// <summary>Quelle antwortet nicht in der Zeit: Teil abschließen, Abbruch anfordern, melden.</summary>
    procedure Abandon(const AEntry: TEntry; const APart: IAtlasCompletionSink);
    /// <summary>Fragt die Quelle AEntry mit Zeitlimit; abgeschaltet oder noch beschäftigt gilt ihr Teil APart sofort
    /// als fertig.</summary>
    procedure QueryOne(const AEntry: TEntry; const AContext: TAtlasContext; const APart: IAtlasCompletionSink);
    /// <summary>Arbeit eines Arbeiters für AEntry: fragt die Quelle, misst sie und gibt Running wieder frei.
    /// </summary>
    class function Work(const AEntry: TEntry; const AContext: TAtlasContext;
      const APart: IAtlasCompletionSink): TProc; static;
  public
    /// <summary>Name einer Quelle ohne IAtlasNamedProvider, in der Sprache der Oberfläche.</summary>
    class function DefaultName: string; static;
    /// <summary>Leere Sammlung mit dem Standard-Zeitlimit.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Quelle anmelden; ihr Name (IAtlasNamedProvider) gilt für die Sicherung je Quelle.</summary>
    procedure Add(const AProvider: IAtlasCompletionProvider);
    /// <summary>Zeitlimit je Quelle im aufrufenden Thread; -1 (Standard) = TAtlasTimeLimit.LimitMs.</summary>
    property TimeLimitMs: Integer read FTimeLimitMs write FTimeLimitMs;
    { IAtlasCompletionProvider }
    /// <inheritdoc/>
    procedure Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
    /// <inheritdoc/>
    procedure Cancel;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.Timing,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TCompositeText = (Completion);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TCompositeText] of string = (
    ('Vervollständigung'),
    ('Completion'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TCompositeText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

function TimeLimitOf(ALimitMs: Integer): Integer;
begin
  Result := ALimitMs;
  if Result < 0 then
  begin
    Result := TAtlasTimeLimit.LimitMs;
  end;
end;

{ TAtlasCompletionProviders.TQueryState }

constructor TAtlasCompletionProviders.TQueryState.Create(const ASink: IAtlasCompletionSink; ACount: Integer);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FSink := ASink;
  FRemaining := ACount;
end;

destructor TAtlasCompletionProviders.TQueryState.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasCompletionProviders.TQueryState.Add(const AItems: TAtlasCompletionItems);
begin
  if Length(AItems) = 0 then
  begin
    Exit;
  end;
  FLock.Enter;
  try
    if FSink <> nil then
    begin
      FSink.AddItems(AItems);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasCompletionProviders.TQueryState.Incomplete;
begin
  // Ist eine Quelle gekürzt, ist es die ganze Liste.
  FLock.Enter;
  try
    if FSink <> nil then
    begin
      FSink.MarkIncomplete;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasCompletionProviders.TQueryState.Syntax(const ANotice: TAtlasSyntaxNotice);
begin
  // Hinweis bei unvollständigem Code (#457): Ihn meldet nur der Server; weiterreichen wie gekürzt.
  FLock.Enter;
  try
    if FSink <> nil then
    begin
      FSink.MarkSyntax(ANotice);
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasCompletionProviders.TQueryState.PartDone;
begin
  FLock.Enter;
  try
    Dec(FRemaining);
    if (FRemaining = 0) and (FSink <> nil) then
    begin
      FSink.Complete;
      FSink := nil;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasCompletionProviders.TQueryState.Cancel;
begin
  FLock.Enter;
  try
    FSink := nil;
  finally
    FLock.Leave;
  end;
end;

{ TAtlasCompletionProviders.TPartSink }

constructor TAtlasCompletionProviders.TPartSink.Create(AState: TQueryState; const AName: string;
  ATimingId: Integer);
begin
  inherited Create;
  FState := AState;
  FStateRef := AState;
  FName := AName;
  FTimingId := ATimingId;
  if FTimingId > 0 then
  begin
    FStarted := TAtlasQueryTimings.Stamp;
  end;
end;

procedure TAtlasCompletionProviders.TPartSink.AddItems(const AItems: TAtlasCompletionItems);
begin
  if TInterlocked.CompareExchange(FDone, 0, 0) = 0 then
  begin
    if FTimingId > 0 then
    begin
      TInterlocked.Add(FCount, Length(AItems));
    end;
    FState.Add(AItems);
  end;
end;

procedure TAtlasCompletionProviders.TPartSink.MarkIncomplete;
begin
  if TInterlocked.CompareExchange(FDone, 0, 0) = 0 then
  begin
    FState.Incomplete;
  end;
end;

procedure TAtlasCompletionProviders.TPartSink.MarkSyntax(const ANotice: TAtlasSyntaxNotice);
begin
  if TInterlocked.CompareExchange(FDone, 0, 0) = 0 then
  begin
    FState.Syntax(ANotice);
  end;
end;

procedure TAtlasCompletionProviders.TPartSink.Complete;
var
  mTimings: TAtlasQueryTimings;
begin
  if TInterlocked.Exchange(FDone, 1) <> 0 then
  begin
    Exit;
  end;
  // Vor PartDone: Das Popup soll die Zeit der Quelle schon kennen, wenn die Liste fertig ist.
  mTimings := TAtlasQueryTimings.Shared;
  if (FTimingId > 0) and TAtlasQueryTimings.Enabled and (mTimings <> nil) then
  begin
    mTimings.ProviderDone(FTimingId, FName, TAtlasQueryTimings.MsSince(FStarted),
      TInterlocked.CompareExchange(FCount, 0, 0));
  end;
  FState.PartDone;
end;

{ TAtlasCompletionProviders }

constructor TAtlasCompletionProviders.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FTimeLimitMs := -1;
end;

destructor TAtlasCompletionProviders.Destroy;
begin
  Cancel;
  FLock.Free;
  inherited;
end;

const
  cNoAnswer = 'keine Antwort innerhalb von %d ms';
  cStillRunning = 'vorige Anfrage läuft seit %d ms, übersprungen';

procedure TAtlasCompletionProviders.Abandon(const AEntry: TEntry; const APart: IAtlasCompletionSink);
begin
  // Langsam: nicht länger warten und abbrechen; was später noch kommt, verwirft die Teilsenke. Kein Fehler.
  APart.Complete;
  try
    AEntry.Provider.Cancel;
  except
    on E: Exception do
      TAtlasGuard.ReportProvider(AEntry.Name, E);
  end;
  TAtlasGuard.ReportProviderSlow(AEntry.Name, Format(cNoAnswer, [TimeLimitOf(FTimeLimitMs)]));
end;

procedure TAtlasCompletionProviders.QueryOne(const AEntry: TEntry; const AContext: TAtlasContext;
  const APart: IAtlasCompletionSink);
var
  mPart: IAtlasCompletionSink;
  mRunning: TRunning;
  mError: string;
begin
  if TAtlasGuard.ProviderDisabled(AEntry.Name) then
  begin
    APart.Complete;
    Exit;
  end;
  mRunning := AEntry.Running;
  // Der vorige Aufruf läuft noch: keinen weiteren Arbeiter belegen, diesmal ohne diese Quelle.
  if TInterlocked.CompareExchange(mRunning.Active, 1, 0) <> 0 then
  begin
    APart.Complete;
    TAtlasGuard.ReportProviderSlow(AEntry.Name, Format(cStillRunning,
      [Int64(TThread.GetTickCount64) - TInterlocked.Read(mRunning.Started)]));
    Exit;
  end;
  TInterlocked.Exchange(mRunning.Started, Int64(TThread.GetTickCount64));
  mPart := APart;
  case TAtlasTimeLimit.Run(Work(AEntry, AContext, APart), mError, FTimeLimitMs, AEntry.Module) of
    TAtlasTimedOutcome.Done:
      ;
    TAtlasTimedOutcome.Failed:
      begin
        // Auch ohne gestarteten Aufruf (Atlas wird beendet) wieder frei.
        TInterlocked.Exchange(mRunning.Active, 0);
        mPart.Complete;
        TAtlasGuard.ReportProvider(AEntry.Name, mError);
      end;
  else
    Abandon(AEntry, mPart);
  end;
end;

class function TAtlasCompletionProviders.Work(const AEntry: TEntry; const AContext: TAtlasContext;
  const APart: IAtlasCompletionSink): TProc;
var
  mProvider: IAtlasCompletionProvider;
  mPart: IAtlasCompletionSink;
  mContext: TAtlasContext;
  mRunning: TRunning;
  mRunningRef: IInterface;
  mName: string;
begin
  mProvider := AEntry.Provider;
  mPart := APart;
  mContext := AContext;
  mRunning := AEntry.Running;
  mRunningRef := AEntry.RunningRef;
  mName := AEntry.Name;
  Result :=
    procedure
    var
      mStarted: Int64;
    begin
      // Diagnose-Fenster, Reiter „Hintergrund“: Arbeitszeit der Quelle, auch über dem Zeitlimit.
      mStarted := TAtlasPluginTimings.StampIfEnabled;
      try
        // Der Selbsttest lässt die Abfrage hier scheitern (#4013); sonst ohne Wirkung.
        TAtlasFaultPoints.BeforeProvider(mName);
        mProvider.Query(mContext, mPart);
      finally
        TAtlasPluginTimings.NoteSource(mName, mStarted);
        // Über mRunningRef lebt der Zustand, auch wenn die Quellen inzwischen freigegeben sind.
        if mRunningRef <> nil then
        begin
          TInterlocked.Exchange(mRunning.Active, 0);
        end;
      end;
    end;
end;

class function TAtlasCompletionProviders.DefaultName: string;
begin
  Result := UiText(TCompositeText.Completion);
end;

procedure TAtlasCompletionProviders.Add(const AProvider: IAtlasCompletionProvider);
var
  mEntry: TEntry;
  mNamed: IAtlasNamedProvider;
begin
  mEntry.Provider := AProvider;
  mEntry.Module := TAtlasMainThread.CodeModuleOf(AProvider);
  mEntry.Name := DefaultName;
  if Supports(AProvider, IAtlasNamedProvider, mNamed) and (mNamed.ProviderName <> '') then
  begin
    mEntry.Name := mNamed.ProviderName;
  end;
  mEntry.Running := TRunning.Create;
  mEntry.RunningRef := mEntry.Running;
  FLock.Enter;
  try
    FProviders := FProviders + [mEntry];
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasCompletionProviders.Query(const AContext: TAtlasContext; const ASink: IAtlasCompletionSink);
var
  mProviders: TArray<TEntry>;
  mState: TQueryState;
  mStateRef: IInterface;
  mEntry: TEntry;
  mPart: IAtlasCompletionSink;
  mTimingId: Integer;
begin
  Cancel;
  // Diagnosemodus (#479): Zeiten gehören zur laufenden Abfrage; aus wird nichts gemessen.
  mTimingId := 0;
  if TAtlasQueryTimings.Enabled and (TAtlasQueryTimings.Shared <> nil) then
  begin
    mTimingId := TAtlasQueryTimings.Shared.Current;
  end;
  FLock.Enter;
  try
    mProviders := FProviders;
    mState := TQueryState.Create(ASink, Length(mProviders));
    mStateRef := mState;
    FCurrent := mState;
    FCurrentRef := mStateRef;
  finally
    FLock.Leave;
  end;
  if Length(mProviders) = 0 then
  begin
    ASink.Complete;
    Exit;
  end;
  for mEntry in mProviders do
  begin
    // Nicht direkt an den const-Parameter übergeben, sonst zählt niemand die Referenz.
    mPart := TPartSink.Create(mState, mEntry.Name, mTimingId);
    QueryOne(mEntry, AContext, mPart);
  end;
end;

procedure TAtlasCompletionProviders.Cancel;
var
  mProviders: TArray<TEntry>;
  mEntry: TEntry;
  mProvider: IAtlasCompletionProvider;
begin
  FLock.Enter;
  try
    mProviders := FProviders;
    if FCurrent <> nil then
    begin
      FCurrent.Cancel;
    end;
    FCurrent := nil;
    // Teilsenken, die noch laufen, halten den Zustand selbst am Leben.
    FCurrentRef := nil;
  finally
    FLock.Leave;
  end;
  for mEntry in mProviders do
  begin
    mProvider := mEntry.Provider;
    TAtlasGuard.RunProvider(mEntry.Name,
      procedure
      begin
        mProvider.Cancel;
      end);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Completion.Composite', cTexts[TAtlasLanguage.German], cTexts[TAtlasLanguage.English]);

end.
