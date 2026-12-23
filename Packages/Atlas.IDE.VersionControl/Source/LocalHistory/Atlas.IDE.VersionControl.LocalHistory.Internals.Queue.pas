/// <summary>Warteschlange des lokalen Verlaufs: Arbeiten im Hintergrund, eine nach der anderen in fester Reihenfolge.
/// </summary>
/// <remarks>
/// #4005: Ein Thread, der erst mit der ersten Arbeit beginnt. TAtlasBackgroundJobs passt hier nicht: Dort laufen
/// Arbeiten nebeneinander, und die Reihenfolge der Ereignisse ginge verloren.
/// - Gespeicherte Dateien sammelt AddFiles eine kurze Ruhezeit lang: „Alle speichern“ meldet jede Datei für sich und
///   ergibt so einen Stand. Sobald etwas anderes dahinter wartet, laufen sie sofort.
/// - Beim Anhalten entfallen Arbeiten der Art Drop (Lesen für ein Fenster), Aufzeichnungen laufen noch, solange die
///   Grenze reicht. Danach wird nur die angefangene fertig; TAtlasOverdueThreads gibt den Thread frei.
/// Aus jedem Thread, nur nicht aus den eigenen Arbeiten anhalten.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Queue;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections;

{$SCOPEDENUMS ON}

type
  /// <summary>Was mit einer wartenden Arbeit beim Anhalten geschieht.</summary>
  TAtlasLocalHistoryWorkKind = (
    /// <summary>Sie läuft noch, wenn die Zeit reicht (Aufzeichnen).</summary>
    Keep,
    /// <summary>Sie entfällt (Lesen für ein Fenster, das gleich weg ist).</summary>
    Drop);

  /// <summary>Führt Arbeiten nacheinander im Hintergrund aus.</summary>
  TAtlasLocalHistoryQueue = class
  private type
    /// <summary>Eine wartende Arbeit: Work oder FilesWork mit den gesammelten Files.</summary>
    TItem = record
      Work: TProc;
      FilesWork: TProc<TArray<string>>;
      Files: TArray<string>;
      /// <summary>Dateien mit demselben Schlüssel kommen zusammen.</summary>
      Key: string;
      Kind: TAtlasLocalHistoryWorkKind;
      /// <summary>Tickzähler, ab dem die Arbeit auch allein beginnt; 0 = sofort.</summary>
      DueMs: UInt64;
      /// <summary>So viele Millisekunden wartet die Arbeit noch auf weitere Dateien.</summary>
      function RemainingMs: Cardinal;
    end;
    /// <summary>Was der Thread als Nächstes tut.</summary>
    TStep = (Run, Wait, Done);
    /// <summary>Der Thread mit den wartenden Arbeiten; sie gehören ihm, damit er auch nach dem Ende der Warteschlange
    /// zu Ende arbeiten kann.</summary>
    TWorker = class(TThread)
    private
      FLock: TCriticalSection;
      FWake: TEvent;
      FItems: TList<TItem>;
      FStopping: Boolean;
      FAbandoned: Boolean;
      /// <summary>Nimmt die nächste Arbeit AItem heraus; bei Wait ist AWaitMs die Zeit bis zum nächsten Blick.
      /// </summary>
      function Take(out AItem: TItem; out AWaitMs: Cardinal): TStep;
      /// <summary>Führt AItem aus; ein Fehler zählt für den lokalen Verlauf.</summary>
      procedure Perform(const AItem: TItem);
    protected
      procedure Execute; override;
    public
      /// <summary>Angehalten erzeugt.</summary>
      constructor Create;
      destructor Destroy; override;
      /// <summary>Hängt AItem an; Dateien kommen zu denen der letzten wartenden Arbeit mit demselben Schlüssel.
      /// </summary>
      procedure Append(const AItem: TItem);
      /// <summary>Nur noch erledigen, was wartet; Arbeiten der Art Drop entfallen.</summary>
      procedure Finish;
      /// <summary>Nach der laufenden Arbeit aufhören.</summary>
      procedure Abandon;
    end;
  private
    FModule: HMODULE;
    FQuietMs: Cardinal;
    /// <summary>Schützt FWorker und FStopped.</summary>
    FLock: TCriticalSection;
    FWorker: TWorker;
    FStopped: Boolean;
    /// <summary>Reiht AItem ein; False nach Stop.</summary>
    function Enqueue(const AItem: TItem): Boolean;
  public
    /// <summary>AModule: Package, in dem der Code der Arbeiten liegt (im Package HInstance). AQuietMs: So lange sammelt
    /// AddFiles.</summary>
    constructor Create(AModule: HMODULE; AQuietMs: Cardinal);
    /// <summary>Stop mit der üblichen Grenze.</summary>
    destructor Destroy; override;
    /// <summary>Reiht AWork ein; False nach Stop, dann läuft es nicht.</summary>
    function Add(AKind: TAtlasLocalHistoryWorkKind; const AWork: TProc): Boolean;
    /// <summary>Reiht AWork für die Dateien AFiles ein. Folgt innerhalb der Ruhezeit direkt dahinter ein Aufruf mit
    /// demselben AKey, bekommt das erste AWork auch dessen Dateien; jede kommt nur einmal. False nach Stop.</summary>
    function AddFiles(const AKey: string; const AFiles: TArray<string>; const AWork: TProc<TArray<string>>): Boolean;
    /// <summary>Nimmt nichts mehr an und wartet höchstens AMs auf die Aufzeichnungen. True, wenn alle erledigt sind.
    /// </summary>
    function Stop(AMs: Cardinal): Boolean;
  end;

implementation

uses
  Atlas.Text.Arrays,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Diagnostics.WorkerSlot;

const
  /// <summary>So oft sieht der Thread ohne Arbeit nach, falls ihn ein Wecken nicht erreicht hat.</summary>
  cIdleMs = 1000;

{ TAtlasLocalHistoryQueue.TItem }

function TAtlasLocalHistoryQueue.TItem.RemainingMs: Cardinal;
var
  mNow: UInt64;
begin
  Result := 0;
  mNow := TThread.GetTickCount64;
  if DueMs > mNow then
  begin
    Result := Cardinal(DueMs - mNow);
  end;
end;

{ TAtlasLocalHistoryQueue.TWorker }

constructor TAtlasLocalHistoryQueue.TWorker.Create;
begin
  inherited Create(True);
  FLock := TCriticalSection.Create;
  FWake := TEvent.Create(nil, False, False, '');
  FItems := TList<TItem>.Create;
end;

destructor TAtlasLocalHistoryQueue.TWorker.Destroy;
begin
  inherited Destroy;
  FItems.Free;
  FWake.Free;
  FLock.Free;
end;

procedure TAtlasLocalHistoryQueue.TWorker.Execute;
var
  mItem: TItem;
  mStep: TStep;
  mWaitMs: Cardinal;
begin
  try
    NameThreadForDebugging('Atlas.LocalHistory');
    repeat
      mStep := Take(mItem, mWaitMs);
      if mStep = TStep.Run then
      begin
        Perform(mItem);
      end
      else if mStep = TStep.Wait then
      begin
        FWake.WaitFor(mWaitMs);
      end;
    until mStep = TStep.Done;
  except
    // Fehler einer Arbeit meldet schon Perform.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LocalHistory, E);
  end;
end;

function TAtlasLocalHistoryQueue.TWorker.Take(out AItem: TItem; out AWaitMs: Cardinal): TStep;
begin
  AItem := Default(TItem);
  AWaitMs := cIdleMs;
  Result := TStep.Wait;
  FLock.Enter;
  try
    if FAbandoned or (FStopping and (FItems.Count = 0)) then
    begin
      Result := TStep.Done;
    end
    else if FItems.Count > 0 then
    begin
      AWaitMs := FItems[0].RemainingMs;
      // Was dahinter wartet, soll nicht auf weitere Dateien warten.
      if FStopping or (FItems.Count > 1) or (AWaitMs = 0) then
      begin
        AItem := FItems[0];
        FItems.Delete(0);
        Result := TStep.Run;
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TAtlasLocalHistoryQueue.TWorker.Perform(const AItem: TItem);
begin
  try
    if Assigned(AItem.FilesWork) then
    begin
      AItem.FilesWork(AItem.Files);
    end
    else
    begin
      AItem.Work();
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LocalHistory, E);
  end;
end;

procedure TAtlasLocalHistoryQueue.TWorker.Append(const AItem: TItem);
var
  mLast: TItem;
begin
  FLock.Enter;
  try
    if Assigned(AItem.FilesWork) and (FItems.Count > 0) and Assigned(FItems.Last.FilesWork) and
      (FItems.Last.Key = AItem.Key) then
    begin
      mLast := FItems.Last;
      TTextArrays.AddMissingTexts(mLast.Files, AItem.Files);
      FItems[FItems.Count - 1] := mLast;
    end
    else
    begin
      FItems.Add(AItem);
    end;
  finally
    FLock.Leave;
  end;
  FWake.SetEvent;
end;

procedure TAtlasLocalHistoryQueue.TWorker.Finish;
var
  mIndex: Integer;
begin
  FLock.Enter;
  try
    FStopping := True;
    for mIndex := FItems.Count - 1 downto 0 do
    begin
      if FItems[mIndex].Kind = TAtlasLocalHistoryWorkKind.Drop then
      begin
        FItems.Delete(mIndex);
      end;
    end;
  finally
    FLock.Leave;
  end;
  FWake.SetEvent;
end;

procedure TAtlasLocalHistoryQueue.TWorker.Abandon;
begin
  FLock.Enter;
  try
    FAbandoned := True;
  finally
    FLock.Leave;
  end;
  FWake.SetEvent;
end;

{ TAtlasLocalHistoryQueue }

constructor TAtlasLocalHistoryQueue.Create(AModule: HMODULE; AQuietMs: Cardinal);
begin
  inherited Create;
  FModule := AModule;
  FQuietMs := AQuietMs;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasLocalHistoryQueue.Destroy;
begin
  Stop(TAtlasShutdown.cStopMs);
  FLock.Free;
  inherited Destroy;
end;

function TAtlasLocalHistoryQueue.Enqueue(const AItem: TItem): Boolean;
begin
  FLock.Enter;
  try
    Result := not FStopped;
    if Result then
    begin
      if FWorker = nil then
      begin
        FWorker := TWorker.Create;
        FWorker.Start;
      end;
      FWorker.Append(AItem);
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasLocalHistoryQueue.Add(AKind: TAtlasLocalHistoryWorkKind; const AWork: TProc): Boolean;
var
  mItem: TItem;
begin
  mItem := Default(TItem);
  mItem.Kind := AKind;
  mItem.Work := AWork;
  Result := Enqueue(mItem);
end;

function TAtlasLocalHistoryQueue.AddFiles(const AKey: string; const AFiles: TArray<string>;
  const AWork: TProc<TArray<string>>): Boolean;
var
  mItem: TItem;
begin
  mItem := Default(TItem);
  mItem.Kind := TAtlasLocalHistoryWorkKind.Keep;
  mItem.Key := AKey;
  mItem.Files := Copy(AFiles);
  mItem.FilesWork := AWork;
  mItem.DueMs := TThread.GetTickCount64 + FQuietMs;
  Result := Enqueue(mItem);
end;

function TAtlasLocalHistoryQueue.Stop(AMs: Cardinal): Boolean;
var
  mWorker: TWorker;
begin
  FLock.Enter;
  try
    FStopped := True;
    mWorker := FWorker;
    FWorker := nil;
  finally
    FLock.Leave;
  end;
  Result := mWorker = nil;
  if Result then
  begin
    Exit;
  end;
  mWorker.Finish;
  Result := TAtlasShutdown.WaitForThreads([TThread(mWorker)], AMs);
  if Result then
  begin
    mWorker.Free;
  end
  else
  begin
    mWorker.Abandon;
    TAtlasOverdueThreads.Adopt(mWorker, FModule);
  end;
end;

end.
