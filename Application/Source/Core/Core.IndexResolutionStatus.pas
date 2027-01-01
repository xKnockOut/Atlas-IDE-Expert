/// <summary>Auflösungsgüte der Projekt-Units für den Status des Servers, im Hintergrund gezählt.</summary>
/// <remarks>
/// Host-Rolle Core: Auflösungsgüte für den Status des Servers (#3958), Grundlage für „Auflösung 96 %“ im Statusfeld
/// der IDE neben den Index-Lücken (Core.IndexGapStatus), und für den Bericht dahinter (atlas.server.indexCoverage mit
/// section=resolution). Die Zählung (TResolutionCoverageAnalysis) liest, parst und löst jede Projekt-Unit auf; in
/// großen Projekten dauert das Minuten, der Status wird aber alle paar Sekunden geholt. Deshalb zählt ein Arbeiter im
/// Hintergrund (TDocTreeJob, höchstens einer):
/// - Zum aktuellen Stand des Index (Generation und Namensräume) gezählt: die Zahlen, Stale = False.
/// - Ein älterer Stand ist da: dessen Zahlen mit Stale = True; die neue Zählung startet.
/// - Noch keine Zählung: IndexResolutionKnown bleibt False.
/// Während eines Indexaufbaus (IIndexGaps.Building), bei leerem Index und in der Pause nach dem Start einer Zählung
/// startet keine neue. Beim Beenden (Stop, Freigeben) bricht die laufende Zählung ab; die Unit, die sie gerade zählt,
/// kommt nicht ins Gedächtnis.
///
/// Neu gezählt werden nur Units, deren Eingaben sich geändert haben: Das Gedächtnis (TResolutionStore) hält die Zahlen
/// je Unit mit einem Schlüssel aus Text, Include- und Formulardateien, sichtbarem Teil der uses-Hülle
/// samt Bibliotheks-Units (TLinterFindingsKeys), Defines der Unit und ihrer uses-Hülle, Namensräumen und Server.
/// Getippter Text steht ohne Defines-Schlüssel im Index (TIndexBuilder.ApplyText); für ihn gilt der zuletzt bekannte
/// seiner Datei, damit eine Tipp-Pause nur die getippte Unit neu zählt. Es liegt neben dem Index-Cache; nach
/// einem Neustart zählt der Server deshalb nur, was sich seitdem geändert hat. Schreiben darf es nur, wer die Sperre
/// des Index-Caches hält.</remarks>
unit Core.IndexResolutionStatus;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Text.TestSeam,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Atlas.Common.Semantics.ResolutionCoverage,
  Atlas.Common.Semantics.ResolutionCoverage.Memory,
  Core.DocBrowser.TreeJob;

type
  /// <summary>Womit gezählt wird und wo das Gedächtnis liegt.</summary>
  TIndexResolutionScope = record
    /// <summary>Namensräume für kurze Unit-Namen.</summary>
    Namespaces: TArray<string>;
    /// <summary>Index-Cache des Projekts, neben dem das Gedächtnis liegt; '' = nur im Speicher.</summary>
    CacheFile: string;
    /// <summary>Dieser Prozess hält die Sperre des Index-Caches und darf schreiben.</summary>
    Writes: Boolean;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Umfang mit Namensräumen und Index-Cache.</summary>
    class function Create(const ANamespaces: TArray<string>; const ACacheFile: string = '';
      AWrites: Boolean = False): TIndexResolutionScope; static;
  end;

  /// <summary>Bericht zur Auflösungsgüte und wie aktuell er ist.</summary>
  TIndexResolutionReport = record
    State: TDocTreeState;
    /// <summary>Markdown; bei Pending der Hinweis, dass die Zählung läuft.</summary>
    Markdown: string;
  end;

  TCoreIndexResolutionStatus = class
  private
    FJob: TDocTreeJob;
    /// <summary>Schützt FSinceStart, FCoverage und die Entscheidung, ob eine Zählung startet (Status kommt
    /// nebenläufig).</summary>
    FLock: TObject;
    FReadText: TDocumentReadText;
    FPauseMs: Integer;
    /// <summary>Seit dem Start der letzten Zählung; läuft erst ab der ersten.</summary>
    FSinceStart: TStopwatch;
    /// <summary>Zahlen je Unit über die Zählungen hinweg; nur der Arbeiter benutzt es.</summary>
    FStore: TResolutionStore;
    /// <summary>Datei, aus der FStore geladen ist; nur der Arbeiter benutzt sie.</summary>
    FStoreFile: string;
    /// <summary>Projekt-Unit (TPathKeys) → zuletzt bekannter Defines-Schlüssel; nur der Arbeiter benutzt es.
    /// </summary>
    FDefines: TDictionary<string, string>;
    /// <summary>Ergebnis der letzten vollständigen Zählung.</summary>
    FCoverage: TResolutionCoverage;
    /// <summary>Lädt das Gedächtnis zu AScope, wenn es nicht schon geladen ist.</summary>
    procedure OpenStore(const AScope: TIndexResolutionScope);
    /// <summary>Schreibt das Gedächtnis zu AScope, wenn dieser Prozess darf.</summary>
    procedure SaveStore(const AScope: TIndexResolutionScope);
    /// <summary>Zählt AIndex; läuft im Arbeiter. Merkt sich das Ergebnis für Report.</summary>
    function CountUnits(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope;
      const ACancelled: TFunc<Boolean>): TResolutionCoverage;
    /// <summary>Zählung von AIndex für den Arbeiter; Ergebnis als JSON-Text mit den Summen.</summary>
    function Compute(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope): TDocTreeCompute;
    /// <summary>Darf jetzt eine neue Zählung starten (kein Indexaufbau, Pause vorbei)?</summary>
    function MayStart(const AIndex: ISymbolIndex): Boolean;
    /// <summary>Stand zu AIndex und AScope; startet eine Zählung, wenn MayStart. Eine gescheiterte Zählung gibt
    /// Pending (die nächste startet beim nächsten Abruf), ebenso ein leerer oder fehlender Index.</summary>
    function Outcome(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope): TDocTreeOutcome;
    /// <summary>Ergebnis der letzten vollständigen Zählung.</summary>
    function Coverage: TResolutionCoverage;
  public
    /// <summary>Zählt mit dem Leser AReadText (nil = Datei von der Platte) und wartet nach dem Start einer Zählung
    /// mindestens APauseMs, bevor eine neue startet.</summary>
    constructor Create(const AReadText: TDocumentReadText = nil; APauseMs: Integer = 60000);
    /// <summary>Bricht eine laufende Zählung ab und wartet auf sie.</summary>
    destructor Destroy; override;
    /// <summary>Beenden: bricht eine laufende Zählung ab und wartet auf sie; danach startet keine mehr. Der Server ruft
    /// es, bevor der Parser seine Anbieter (Defines, Include-Dateien, Declared) verliert.</summary>
    procedure Stop;
    /// <summary>Trägt die Auflösungsgüte der Projekt-Units in AStatus ein (IndexResolutionKnown, IndexResolution)
    /// und startet bei Bedarf eine Zählung im Hintergrund; ohne Index (nil) oder Units bleibt der Status
    /// unverändert.</summary>
    procedure Fill(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope; var AStatus: TServerStatus);
    /// <summary>Bericht aus der letzten Zählung mit allen Units, die nicht ganz auflösen; startet bei Bedarf eine
    /// Zählung im Hintergrund und wartet nie auf sie.</summary>
    function Report(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope): TIndexResolutionReport;
    /// <summary>Wartet, bis keine Zählung mehr läuft (Tests).</summary>
    [TestSeam]
    procedure WaitIdle;
    /// <summary>Wie oft gezählt wurde (Tests).</summary>
    [TestSeam]
    function Counts: Integer;
    /// <summary>Wie viele Units die letzte vollständige Zählung neu gezählt hat (Tests).</summary>
    [TestSeam]
    function LastCounted: Integer;
  end;

implementation

uses
  System.Classes,
  System.Hash,
  System.JSON,
  System.Math,
  Atlas.Text.Json,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys,
  Atlas.Text.Product.Version,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.ResolutionCoverage.Report,
  Atlas.Common.Architecture.Contract,
  Core.Linter.FindingsKeys;

type
{$SCOPEDENUMS ON}
  TIndexResolutionText = (Counting, Older);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TIndexResolutionText] of TAtlasText = (
    (De: 'Die Auflösung wird gerade gezählt. Bitte in einem Moment noch einmal öffnen.';
     En: 'The resolution is being counted right now. Please open it again in a moment.'),
    (De: 'Stand vor der letzten Änderung am Index; die neue Zählung läuft.';
     En: 'State before the last change to the index; the new count is running.'));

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

/// <summary>Defines-Schlüssel der Datei AFileName aus ADefines; '' ohne.</summary>
function KnownDefines(ADefines: TDictionary<string, string>; const AFileName: string): string;
begin
  if not ADefines.TryGetValue(TPathKeys.KeyOf(AFileName), Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Übernimmt die Defines-Schlüssel der Projekt-Units AUnits nach ADefines; eine Fassung ohne Schlüssel behält
/// den bekannten.</summary>
procedure LearnDefines(const AUnits: TArray<TUnitIndex>; ADefines: TDictionary<string, string>);
var
  mUnit: TUnitIndex;
begin
  for mUnit in AUnits do
  begin
    if not mUnit.Library_ and (mUnit.DefinesKey <> '') then
    begin
      ADefines.AddOrSetValue(TPathKeys.KeyOf(mUnit.FileName), mUnit.DefinesKey);
    end;
  end;
end;

/// <summary>True, wenn die Projekt-Units AUnits nicht alle denselben Defines-Schlüssel aus ADefines haben (Gruppe mit
/// verschiedenen Defines).</summary>
function HasMixedDefines(const AUnits: TArray<TUnitIndex>; ADefines: TDictionary<string, string>): Boolean;
var
  mUnit: TUnitIndex;
  mFirst: string;
  mFound: Boolean;
begin
  Result := False;
  mFound := False;
  mFirst := '';
  for mUnit in AUnits do
  begin
    if mUnit.Library_ then
    begin
      Continue;
    end;
    if not mFound then
    begin
      mFirst := KnownDefines(ADefines, mUnit.FileName);
      mFound := True;
    end
    else if KnownDefines(ADefines, mUnit.FileName) <> mFirst then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Defines-Schlüssel in der uses-Hülle des Knotens ANode, die von AOwn abweichen, jeder einmal und sortiert;
/// '' ohne.</summary>
function OtherDefinesOf(AGraph: TUsesGraph; ANode: Integer; const AOwn: string;
  ADefines: TDictionary<string, string>): string;
var
  mKeys: TStringList;
  mOther: Integer;
  mKey: string;
begin
  mKeys := TStringList.Create;
  try
    mKeys.Sorted := True;
    mKeys.Duplicates := dupIgnore;
    for mOther in AGraph.VisibleInterfaces(ANode) do
    begin
      mKey := KnownDefines(ADefines, AGraph.Node(mOther).FileName);
      if mKey <> AOwn then
      begin
        mKeys.Add(mKey);
      end;
    end;
    Result := mKeys.Text;
  finally
    mKeys.Free;
  end;
end;

/// <summary>Projekt-Unit (TPathKeys) → abweichende Defines in ihrer uses-Hülle; nur Units mit solchen. Gehört dem
/// Aufrufer. Haben alle Units dieselben Defines (der übliche Fall), entsteht kein Graph.</summary>
function HullDefinesOf(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
  ADefines: TDictionary<string, string>): TDictionary<string, string>;
var
  mOptions: TUsesGraphOptions;
  mGraph: TUsesGraph;
  mUnit: TUnitIndex;
  mNode: Integer;
  mOther: string;
begin
  Result := TDictionary<string, string>.Create;
  if not HasMixedDefines(AUnits, ADefines) then
  begin
    Exit;
  end;
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ANamespaces;
  mGraph := TUsesGraph.Create(AUnits, mOptions);
  try
    for mUnit in AUnits do
    begin
      mNode := -1;
      if not mUnit.Library_ then
      begin
        mNode := mGraph.IndexOfFile(mUnit.FileName);
      end;
      if mNode >= 0 then
      begin
        mOther := OtherDefinesOf(mGraph, mNode, KnownDefines(ADefines, mUnit.FileName), ADefines);
        if mOther <> '' then
        begin
          Result.AddOrSetValue(TPathKeys.KeyOf(mUnit.FileName), mOther);
        end;
      end;
    end;
  finally
    mGraph.Free;
  end;
end;

/// <summary>Was für alle Units gleich ist: Server und Namensräume.</summary>
function RunKeyOf(const ANamespaces: TArray<string>): string;
begin
  Result := THashSHA2.GetHashString(string.Join(sLineBreak, TArray<string>.Create(
    TAtlasVersion.cVersion, TLinterFindingsKeys.DiskStamp(ParamStr(0)), string.Join(';', ANamespaces))));
end;

/// <summary>Schlüssel je Unit aus AKeys, ihren Defines ADefines, denen ihrer Hülle AHullDefines und dem gemeinsamen
/// Teil ARunKey.</summary>
function InputKeyOf(AKeys: TLinterFindingsKeys; ADefines, AHullDefines: TDictionary<string, string>;
  const ARunKey: string): TResolutionInputKey;
begin
  Result :=
    function(const AUnit: TUnitIndex; const AText: string): string
    begin
      Result := THashSHA2.GetHashString(string.Join('|', TArray<string>.Create(AKeys.UnitKey(AUnit.FileName, AText),
        ARunKey, KnownDefines(ADefines, AUnit.FileName), KnownDefines(AHullDefines, AUnit.FileName))));
    end;
end;

/// <summary>AReadText, bis ACancelled abbricht; danach ist nichts mehr lesbar.</summary>
function CancellableReader(const AReadText: TDocumentReadText; const ACancelled: TFunc<Boolean>): TLinterTextReader;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := not ACancelled() and AReadText(AFileName, AText);
    end;
end;

/// <summary>Zahl der Units, die nicht ganz auflösen; sie stehen in AUnits vorn.</summary>
function ImperfectCount(const AUnits: TArray<TUnitResolution>): Integer;
begin
  Result := 0;
  while (Result < Length(AUnits)) and (AUnits[Result].Sure < AUnits[Result].Usages) do
  begin
    Inc(Result);
  end;
end;

{ TIndexResolutionScope }

class function TIndexResolutionScope.Create(const ANamespaces: TArray<string>; const ACacheFile: string;
  AWrites: Boolean): TIndexResolutionScope;
begin
  Result.Namespaces := Copy(ANamespaces);
  Result.CacheFile := ACacheFile;
  Result.Writes := AWrites;
end;

{ TCoreIndexResolutionStatus }

constructor TCoreIndexResolutionStatus.Create(const AReadText: TDocumentReadText; APauseMs: Integer);
begin
  inherited Create;
  FJob := TDocTreeJob.Create;
  FLock := TAtlasSharedLock.New;
  FStore := TResolutionStore.Create;
  FDefines := TDictionary<string, string>.Create;
  FReadText := AReadText;
  if not Assigned(FReadText) then
  begin
    FReadText := ReadFileText;
  end;
  FPauseMs := APauseMs;
end;

destructor TCoreIndexResolutionStatus.Destroy;
begin
  // Zuerst der Auftrag: Er wartet auf den Arbeiter, der Gedächtnis und Sperre noch benutzt.
  FreeAndNil(FJob);
  FDefines.Free;
  FStore.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TCoreIndexResolutionStatus.Stop;
begin
  FJob.Stop;
end;

procedure TCoreIndexResolutionStatus.OpenStore(const AScope: TIndexResolutionScope);
var
  mFile: string;
begin
  if AScope.CacheFile = '' then
  begin
    Exit;
  end;
  mFile := TResolutionStore.FileBeside(AScope.CacheFile);
  if not TPathKeys.Same(mFile, FStoreFile) then
  begin
    FStore.Load(mFile);
    FStoreFile := mFile;
  end;
end;

procedure TCoreIndexResolutionStatus.SaveStore(const AScope: TIndexResolutionScope);
begin
  if AScope.Writes and (AScope.CacheFile <> '') then
  begin
    FStore.Save(FStoreFile);
  end;
end;

function TCoreIndexResolutionStatus.CountUnits(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope;
  const ACancelled: TFunc<Boolean>): TResolutionCoverage;
var
  mOptions: TResolutionCoverageOptions;
  mUnits: TArray<TUnitIndex>;
  mHullDefines: TDictionary<string, string>;
  mKeys: TLinterFindingsKeys;
begin
  OpenStore(AScope);
  mUnits := AIndex.Units;
  LearnDefines(mUnits, FDefines);
  mKeys := nil;
  mHullDefines := HullDefinesOf(mUnits, AScope.Namespaces, FDefines);
  try
    mKeys := TLinterFindingsKeys.Create(mUnits, AScope.Namespaces, CancellableReader(FReadText, ACancelled),
      TLinterFindingsKeys.DiskStates);
    mOptions := TResolutionCoverageOptions.Default;
    mOptions.Namespaces := AScope.Namespaces;
    mOptions.ReadText := FReadText;
    mOptions.SourceOf := AScope.SourceOf;
    mOptions.Cancelled := ACancelled;
    mOptions.Memory := FStore.MemoryFor(InputKeyOf(mKeys, FDefines, mHullDefines,
      RunKeyOf(AScope.Namespaces)));
    Result := TResolutionCoverageAnalysis.Analyze(AIndex, mOptions);
    // Die Schlüssel leben nur bis zum Ende dieser Routine.
    mOptions.Memory := nil;
  finally
    mKeys.Free;
    mHullDefines.Free;
  end;
  if not Result.Cancelled then
  begin
    FStore.Retain(Result.Units);
    System.TMonitor.Enter(FLock);
    try
      FCoverage := Result;
    finally
      System.TMonitor.Exit(FLock);
    end;
  end;
  SaveStore(AScope);
end;

function TCoreIndexResolutionStatus.Compute(const AIndex: ISymbolIndex;
  const AScope: TIndexResolutionScope): TDocTreeCompute;
var
  mIndex: ISymbolIndex;
  mScope: TIndexResolutionScope;
begin
  // Eigene Routine: Die anonyme Methode fängt nur diese Kopien ein. Self lebt länger: Der Destruktor wartet auf den
  // Arbeiter.
  mIndex := AIndex;
  mScope := AScope;
  Result :=
    function(const ACancelled: TFunc<Boolean>): string
    begin
      // Abgebrochen nur beim Beenden; TDocTreeJob verwirft das Ergebnis dann.
      Result := TotalJson(CountUnits(mIndex, mScope, ACancelled).Total);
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

function TCoreIndexResolutionStatus.Outcome(const AIndex: ISymbolIndex;
  const AScope: TIndexResolutionScope): TDocTreeOutcome;
var
  mScope, mKey: string;
  mJobs: Integer;
begin
  // Ein leerer Index ist nicht ganz aufgelöst, sondern noch nicht geladen.
  if (AIndex = nil) or (AIndex.UnitCount = 0) then
  begin
    Exit(Default(TDocTreeOutcome));
  end;
  mScope := string.Join(';', AScope.Namespaces);
  mKey := IntToStr(AIndex.Generation) + '|' + mScope;
  System.TMonitor.Enter(FLock);
  try
    if not MayStart(AIndex) then
    begin
      Exit(FJob.Peek(mScope, mKey));
    end;
    mJobs := FJob.Jobs;
    try
      Result := FJob.Take(mScope, mKey, Compute(AIndex, AScope));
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

function TCoreIndexResolutionStatus.Coverage: TResolutionCoverage;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FCoverage;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCoreIndexResolutionStatus.Fill(const AIndex: ISymbolIndex; const AScope: TIndexResolutionScope;
  var AStatus: TServerStatus);
var
  mOutcome: TDocTreeOutcome;
begin
  mOutcome := Outcome(AIndex, AScope);
  if mOutcome.State = TDocTreeState.Pending then
  begin
    Exit;
  end;
  AStatus.IndexResolutionKnown := True;
  AStatus.IndexResolution := ResolutionOf(mOutcome.Json, mOutcome.State = TDocTreeState.Stale);
end;

function TCoreIndexResolutionStatus.Report(const AIndex: ISymbolIndex;
  const AScope: TIndexResolutionScope): TIndexResolutionReport;
var
  mCoverage: TResolutionCoverage;
begin
  Result.State := Outcome(AIndex, AScope).State;
  if Result.State = TDocTreeState.Pending then
  begin
    Result.Markdown := cTexts[TIndexResolutionText.Counting].Text + sLineBreak;
    Exit;
  end;
  mCoverage := Coverage;
  // Höchstens die Units mit unsicheren oder unaufgelösten Verwendungen, mindestens eine (0 hieße Vorgabe).
  Result.Markdown := TResolutionCoverageReport.Markdown(mCoverage, Max(1, ImperfectCount(mCoverage.Units)));
  if Result.State = TDocTreeState.Stale then
  begin
    Result.Markdown := cTexts[TIndexResolutionText.Older].Text + sLineBreak + sLineBreak + Result.Markdown;
  end;
end;

procedure TCoreIndexResolutionStatus.WaitIdle;
begin
  FJob.WaitIdle;
end;

function TCoreIndexResolutionStatus.Counts: Integer;
begin
  Result := FJob.Jobs;
end;

function TCoreIndexResolutionStatus.LastCounted: Integer;
begin
  Result := Coverage.Counted;
end;

initialization
  TAtlasTextTables.Add('Core.IndexResolutionStatus', cTexts);

end.
