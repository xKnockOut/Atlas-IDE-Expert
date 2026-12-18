/// <summary>Befund-Cache auf der Platte (#3957): Befunde jeder geprüften Datei aus dem letzten Lauf, damit unveränderte
/// Dateien nicht neu geprüft werden.</summary>
/// <remarks>
/// Befund-Cache auf der Platte (#3957): die Befunde jeder geprüften Datei aus dem letzten Lauf, damit ein neuer
/// Lauf unveränderte Dateien nicht neu prüft.
/// - Ablage neben dem Index-Cache des Projekts (findings-&lt;Format&gt;.atlasidx im selben Ordner): gleiche Wurzel,
///   Formatversion im Namen, und weil die Endung die der Index-Caches ist, gelten Aufräumen, verwaiste Caches und
///   „Index löschen“ bzw. --clear-cache auch für ihn. Schreiben darf nur, wer die Sperre des Index-Caches hält.
/// - Laufschlüssel: Alles, was für alle Dateien gleich ist (Server, Einstellungen, Stand des Projekts), bildet der
///   Aufrufer zu einem Text. Passt er nicht zu dem der Datei, gilt der ganze Cache als leer.
/// - Schlüssel je Datei: bildet der Aufrufer (Teil 1: SHA-256 des Inhalts, KeyOf; Teil 2 dazu Formulardatei und
///   interface-Teil der uses-Hülle). Ein Eintrag gilt nur mit gleichem Pfad und Schlüssel.
/// - Stand des Projekts je Eintrag (Teil 2): der Schlüssel, unter dem die Befunde der projektweiten Regeln galten;
///   der Aufrufer entscheidet, ob sie neu rechnen.
/// - Format: JSON {"format", "run", "units": [{"path", "key", "project", "scopes", "findings"}]}, Befunde wie
///   TFindingsJson. Eine beschädigte oder fremde Datei ergibt einen leeren Cache, ohne Meldung.
/// Threadsicher: TryGet und Put rufen die Arbeitsthreads der Prüfung (#2952).</remarks>
unit Atlas.Common.Checks.FindingsCache;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes;

type
  TFindingsCache = class
  public const
    cFormatVersion = 2;
  private type
    TEntry = record
      Key: string;
      ProjectKey: string;
      Findings: TArray<TRuleFinding>;
      Scopes: TFindingScopes;
    end;
  private
    FRunKey: string;
    FEntries: TDictionary<string, TEntry>;
    FChanged: Boolean;
    /// <summary>Schlüssel eines Pfads: Kleinbuchstaben, „\“ als „/“, damit Schreibweise und Trenner nicht
    /// zählen.</summary>
    class function PathKey(const APath: string): string; static;
    /// <summary>Übernimmt die Einträge aus AJson; False (ohne Einträge), wenn das JSON unlesbar ist oder Format bzw.
    /// Laufschlüssel nicht passen.</summary>
    function ReadUnits(const AJson: string): Boolean;
    /// <summary>Alle Einträge als JSON mit Format und Laufschlüssel, wie ReadUnits sie liest.</summary>
    function Json: string;
  public
    /// <summary>Leerer Cache für den Laufschlüssel ARunKey.</summary>
    constructor Create(const ARunKey: string);
    destructor Destroy; override;
    /// <summary>Datei des Befund-Caches im Ordner des Index-Caches AIndexCacheFile.</summary>
    class function FileBeside(const AIndexCacheFile: string): string; static;
    /// <summary>Schlüssel einer Datei mit dem Inhalt AText.</summary>
    class function KeyOf(const AText: string): string; static;
    /// <summary>Liest AFileName; False (und leer), wenn die Datei fehlt, beschädigt ist oder einen anderen
    /// Laufschlüssel oder ein anderes Format hat.</summary>
    function Load(const AFileName: string): Boolean;
    /// <summary>Schreibt den Cache nach AFileName, wenn Put ihn seit dem Laden geändert hat; False, wenn das
    /// Schreiben scheitert.</summary>
    function Save(const AFileName: string): Boolean;
    /// <summary>Befunde, Bereiche und Stand des Projekts (AProjectKey) der Datei APath, wenn ein Eintrag mit dem
    /// Schlüssel AKey besteht.</summary>
    function TryGet(const APath, AKey: string; out AFindings: TArray<TRuleFinding>; out AScopes: TFindingScopes;
      out AProjectKey: string): Boolean;
    /// <summary>Nimmt das Ergebnis der Datei APath mit dem Schlüssel AKey und dem Stand des Projekts AProjectKey auf
    /// oder ersetzt es.</summary>
    procedure Put(const APath, AKey, AProjectKey: string; const AFindings: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <summary>Zahl der Einträge.</summary>
    function Count: Integer;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Checks.FindingsJson;

const
  cUnits = 'units';

{ TFindingsCache }

constructor TFindingsCache.Create(const ARunKey: string);
begin
  inherited Create;
  FRunKey := ARunKey;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TFindingsCache.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

class function TFindingsCache.FileBeside(const AIndexCacheFile: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(AIndexCacheFile), Format('findings-%d.atlasidx', [cFormatVersion]));
end;

class function TFindingsCache.KeyOf(const AText: string): string;
begin
  Result := THashSHA2.GetHashString(AText);
end;

class function TFindingsCache.PathKey(const APath: string): string;
begin
  Result := LowerCase(StringReplace(APath, '\', '/', [rfReplaceAll]));
end;

function TFindingsCache.ReadUnits(const AJson: string): Boolean;
var
  mRoot, mItem: TJSONObject;
  mEntry: TEntry;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormatVersion) and
      (TJsonRead.Text(mRoot, 'run') = FRunKey);
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJsonRead.Objects(mRoot, cUnits) do
    begin
      mEntry.Key := TJsonRead.Text(mItem, 'key');
      mEntry.ProjectKey := TJsonRead.Text(mItem, 'project');
      mEntry.Findings := TFindingsJson.FindingsOf(TJsonRead.Items(mItem, 'findings'));
      mEntry.Scopes := TFindingsJson.ScopesOf(TJsonRead.Obj(mItem, 'scopes'));
      FEntries.AddOrSetValue(PathKey(TJsonRead.Text(mItem, 'path')), mEntry);
    end;
  finally
    mRoot.Free;
  end;
end;

function TFindingsCache.Load(const AFileName: string): Boolean;
var
  mText: string;
begin
  TMonitor.Enter(FEntries);
  try
    FEntries.Clear;
    FChanged := False;
    Result := False;
    if not TFile.Exists(AFileName) then
    begin
      Exit;
    end;
    try
      mText := TFile.ReadAllText(AFileName, TEncoding.UTF8);
      Result := ReadUnits(mText);
    except
      on EInOutError do
        Result := False;
      on EStreamError do
        Result := False;
      on EEncodingError do
        Result := False;
    end;
    if not Result then
    begin
      FEntries.Clear;
    end;
  finally
    TMonitor.Exit(FEntries);
  end;
end;

function TFindingsCache.Json: string;
var
  mRoot, mItem: TJSONObject;
  mUnits: TJSONArray;
  mPair: TPair<string, TEntry>;
begin
  mRoot := TJSONObject.Create;
  TJsonBuild.AddNumber(mRoot, 'format', cFormatVersion);
  TJsonBuild.AddText(mRoot, 'run', FRunKey);
  mUnits := TJSONArray.Create;
  mRoot.AddPair(cUnits, mUnits);
  for mPair in FEntries do
  begin
    mItem := TJSONObject.Create;
    TJsonBuild.AddText(mItem, 'path', mPair.Key);
    TJsonBuild.AddText(mItem, 'key', mPair.Value.Key);
    TJsonBuild.AddText(mItem, 'project', mPair.Value.ProjectKey);
    mItem.AddPair('scopes', TFindingsJson.ScopesToJson(mPair.Value.Scopes));
    mItem.AddPair('findings', TFindingsJson.FindingsToJson(mPair.Value.Findings));
    mUnits.AddElement(mItem);
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

function TFindingsCache.Save(const AFileName: string): Boolean;
var
  mError: string;
begin
  TMonitor.Enter(FEntries);
  try
    Result := True;
    if not FChanged then
    begin
      Exit;
    end;
    // Über TAtomicFile: Ein abgebrochener Lauf hinterlässt nie eine halbe Datei. Ein Fehler kostet nur den
    // Cache; der nächste Lauf prüft dann neu.
    ForceDirectories(ExtractFileDir(AFileName));
    Result := TAtomicFile.TryWriteBytes(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Json), mError);
    if Result then
    begin
      FChanged := False;
    end;
  finally
    TMonitor.Exit(FEntries);
  end;
end;

function TFindingsCache.TryGet(const APath, AKey: string; out AFindings: TArray<TRuleFinding>;
  out AScopes: TFindingScopes; out AProjectKey: string): Boolean;
var
  mEntry: TEntry;
begin
  AFindings := nil;
  AProjectKey := '';
  AScopes := TFindingScopes.FromTree(nil);
  TMonitor.Enter(FEntries);
  try
    Result := FEntries.TryGetValue(PathKey(APath), mEntry) and (mEntry.Key = AKey);
  finally
    TMonitor.Exit(FEntries);
  end;
  if Result then
  begin
    AFindings := mEntry.Findings;
    AScopes := mEntry.Scopes;
    AProjectKey := mEntry.ProjectKey;
  end;
end;

procedure TFindingsCache.Put(const APath, AKey, AProjectKey: string; const AFindings: TArray<TRuleFinding>;
  const AScopes: TFindingScopes);
var
  mEntry: TEntry;
begin
  mEntry.Key := AKey;
  mEntry.ProjectKey := AProjectKey;
  mEntry.Findings := AFindings;
  mEntry.Scopes := AScopes;
  TMonitor.Enter(FEntries);
  try
    FEntries.AddOrSetValue(PathKey(APath), mEntry);
    FChanged := True;
  finally
    TMonitor.Exit(FEntries);
  end;
end;

function TFindingsCache.Count: Integer;
begin
  TMonitor.Enter(FEntries);
  try
    Result := FEntries.Count;
  finally
    TMonitor.Exit(FEntries);
  end;
end;

end.
