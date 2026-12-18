/// <summary>Auflösungsgüte der Projekt-Units für den Status des Servers, im Hintergrund gezählt.</summary>
/// <remarks>
/// Host-Rolle Core: Auflösungsgüte für den Status des Servers (#3958), Grundlage für „Auflösung 96 %“ im Statusfeld
/// der IDE neben den Index-Lücken (Core.IndexGapStatus). Die Zählung (TResolutionCoverageAnalysis) liest, parst und
/// löst jede Projekt-Unit auf; in großen Projekten dauert das Minuten, der Status wird aber alle paar Sekunden geholt.
/// Deshalb zählt ein Arbeiter im Hintergrund (TDocTreeJob, höchstens einer):
/// - Zum aktuellen Stand des Index (Generation und Namensräume) gezählt: die Zahlen, Stale = False.
/// - Ein älterer Stand ist da: dessen Zahlen mit Stale = True; die neue Zählung startet.
/// - Noch keine Zählung: IndexResolutionKnown bleibt False.
/// Während eines Indexaufbaus (IIndexGaps.Building) und in der Pause nach dem Start einer Zählung startet keine neue;
/// so läuft bei ständigen Änderungen im Editor nicht dauernd eine volle Zählung. Beim Freigeben bricht die laufende
/// Zählung vor der nächsten Unit ab.</remarks>
unit Core.IndexResolutionStatus;

interface

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.DocBrowser.TreeJob;

type
  TCoreIndexResolutionStatus = class
  private
    FJob: TDocTreeJob;
    /// <summary>Schützt FSinceStart und die Entscheidung, ob eine Zählung startet (Status kommt nebenläufig).
    /// </summary>
    FLock: TObject;
    FReadText: TDocumentReadText;
    FPauseMs: Integer;
    /// <summary>Seit dem Start der letzten Zählung; läuft erst ab der ersten.</summary>
    FSinceStart: TStopwatch;
    /// <summary>Zählt AIndex mit den Namensräumen ANamespaces; Ergebnis als JSON-Text mit den Summen.</summary>
    function Compute(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>): TDocTreeCompute;
    /// <summary>Darf jetzt eine neue Zählung starten (kein Indexaufbau, Pause vorbei)?</summary>
    function MayStart(const AIndex: ISymbolIndex): Boolean;
    /// <summary>Stand zu AScope und AKey; startet eine Zählung, wenn MayStart. Eine gescheiterte Zählung gibt
    /// Pending (die nächste startet beim nächsten Abruf).</summary>
    function Outcome(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>;
      const AScope, AKey: string): TDocTreeOutcome;
  public
    /// <summary>Zählt mit dem Leser AReadText (nil = Datei von der Platte) und wartet nach dem Start einer Zählung
    /// mindestens APauseMs, bevor eine neue startet.</summary>
    constructor Create(const AReadText: TDocumentReadText = nil; APauseMs: Integer = 60000);
    /// <summary>Bricht eine laufende Zählung ab und wartet auf sie.</summary>
    destructor Destroy; override;
    /// <summary>Trägt die Auflösungsgüte der Projekt-Units in AStatus ein (IndexResolutionKnown, IndexResolution)
    /// und startet bei Bedarf eine Zählung im Hintergrund; ohne Index (nil) bleibt der Status unverändert.</summary>
    procedure Fill(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; var AStatus: TServerStatus);
    /// <summary>Wartet, bis keine Zählung mehr läuft (Tests).</summary>
    procedure WaitIdle;
    /// <summary>Wie oft gezählt wurde (Tests).</summary>
    function Counts: Integer;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Locked,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Semantics.ResolutionCoverage;

/// <summary>Leser von der Platte, wenn der Aufrufer keinen mitgibt.</summary>
function ReadFileText(const AFileName: string; out AText: string): Boolean;
begin
  Result := TFileEncoding.TryLoadText(AFileName, AText);
end;

/// <summary>Summen einer Zählung als JSON-Text (Ergebnis des Arbeiters).</summary>
function TotalJson(const ATotal: TUnitResolution): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  TJsonBuild.AddNumber(mObject, 'usages', ATotal.Usages);
  TJsonBuild.AddNumber(mObject, 'sure', ATotal.Sure);
  TJsonBuild.AddNumber(mObject, 'uncertain', ATotal.Uncertain);
  TJsonBuild.AddNumber(mObject, 'unresolved', ATotal.Unresolved);
  Result := TJsonBuild.TextAndFree(mObject);
end;

/// <summary>Zahlen aus TotalJson; AStale bei einem älteren Stand.</summary>
function ResolutionOf(const AJson: string; AStale: Boolean): TServerIndexResolution;
var
  mObject: TJSONObject;
begin
  mObject := TJsonRead.ParseObjectOrEmpty(AJson);
  try
    Result := TServerIndexResolution.Make(TJsonRead.Int(mObject, 'usages'), TJsonRead.Int(mObject, 'sure'),
      TJsonRead.Int(mObject, 'uncertain'), TJsonRead.Int(mObject, 'unresolved'), AStale);
  finally
    mObject.Free;
  end;
end;

{ TCoreIndexResolutionStatus }

constructor TCoreIndexResolutionStatus.Create(const AReadText: TDocumentReadText; APauseMs: Integer);
begin
  inherited Create;
  FJob := TDocTreeJob.Create;
  FLock := TAtlasSharedLock.New;
  FReadText := AReadText;
  if not Assigned(FReadText) then
  begin
    FReadText := ReadFileText;
  end;
  FPauseMs := APauseMs;
end;

destructor TCoreIndexResolutionStatus.Destroy;
begin
  FreeAndNil(FJob);
  FLock.Free;
  inherited Destroy;
end;

function TCoreIndexResolutionStatus.Compute(const AIndex: ISymbolIndex;
  const ANamespaces: TArray<string>): TDocTreeCompute;
var
  mIndex: ISymbolIndex;
  mNamespaces: TArray<string>;
  mReadText: TDocumentReadText;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein.
  mIndex := AIndex;
  mNamespaces := Copy(ANamespaces);
  mReadText := FReadText;
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    var
      mOptions: TResolutionCoverageOptions;
      mResult: TResolutionCoverage;
    begin
      mOptions := TResolutionCoverageOptions.Default;
      mOptions.Namespaces := mNamespaces;
      mOptions.ReadText := mReadText;
      mOptions.Cancelled := ACancelled;
      mResult := TResolutionCoverageAnalysis.Analyze(mIndex, mOptions);
      // Abgebrochen nur beim Freigeben; TDocTreeJob verwirft das Ergebnis dann.
      Result := TotalJson(mResult.Total);
    end;
end;

function TCoreIndexResolutionStatus.MayStart(const AIndex: ISymbolIndex): Boolean;
var
  mGaps: IIndexGaps;
begin
  if Supports(AIndex, IIndexGaps, mGaps) and mGaps.Building then
  begin
    Exit(False);
  end;
  Result := not FSinceStart.IsRunning or (FSinceStart.ElapsedMilliseconds >= FPauseMs);
end;

function TCoreIndexResolutionStatus.Outcome(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>;
  const AScope, AKey: string): TDocTreeOutcome;
var
  mJobs: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    if not MayStart(AIndex) then
    begin
      Exit(FJob.Peek(AScope, AKey));
    end;
    mJobs := FJob.Jobs;
    try
      Result := FJob.Take(AScope, AKey, Compute(AIndex, ANamespaces));
    except
      on EDocTreeJob do
        Result := Default(TDocTreeOutcome);
    end;
    if FJob.Jobs <> mJobs then
    begin
      FSinceStart := TStopwatch.StartNew;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreIndexResolutionStatus.Fill(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>;
  var AStatus: TServerStatus);
var
  mScope: string;
  mOutcome: TDocTreeOutcome;
begin
  if AIndex = nil then
  begin
    Exit;
  end;
  mScope := string.Join(';', ANamespaces);
  mOutcome := Outcome(AIndex, ANamespaces, mScope, IntToStr(AIndex.Generation) + '|' + mScope);
  if mOutcome.State = TDocTreeState.Pending then
  begin
    Exit;
  end;
  AStatus.IndexResolutionKnown := True;
  AStatus.IndexResolution := ResolutionOf(mOutcome.Json, mOutcome.State = TDocTreeState.Stale);
end;

procedure TCoreIndexResolutionStatus.WaitIdle;
begin
  FJob.WaitIdle;
end;

function TCoreIndexResolutionStatus.Counts: Integer;
begin
  Result := FJob.Jobs;
end;

end.
