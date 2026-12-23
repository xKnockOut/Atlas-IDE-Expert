/// <summary>Befund-Cache auf der Platte (#3957): Befunde jeder geprüften Datei aus dem letzten Lauf, damit unveränderte
/// Dateien nicht neu geprüft werden.</summary>
/// <remarks>
/// Befund-Cache auf der Platte (#3957): die Befunde jeder geprüften Datei aus dem letzten Lauf, damit ein neuer
/// Lauf unveränderte Dateien nicht neu prüft.
/// - Ablage neben dem Index-Cache des Projekts (findings-&lt;Format&gt;-&lt;Lauf&gt;.atlasidx im selben Ordner):
///   gleiche Wurzel, Formatversion im Namen, und weil die Endung die der Index-Caches ist, gelten Aufräumen, verwaiste Caches und
///   „Index löschen“ bzw. --clear-cache auch für ihn. Schreiben darf nur, wer die Sperre des Index-Caches hält. Die
///   Projektprüfung des Servers hat daneben ihre eigene Datei (project-findings-&lt;Format&gt;.atlasidx).
/// - Laufschlüssel: Alles, was für alle Dateien gleich ist (Server, Einstellungen, Stand des Projekts), bildet der
///   Aufrufer zu einem Text. Passt er nicht zu dem der Datei, gilt der ganze Cache als leer.
/// - --check hat je Laufschlüssel eine Datei (sein Kürzel steht im Namen): Die Prüfung einer einzelnen Datei oder mit
///   anderem Profil verwirft so nicht, was über das ganze Projekt bekannt ist. Save behält die cMaxRuns zuletzt
///   benutzten und entfernt, was länger als cMaxRunDays liegt.
/// - Schlüssel je Datei: bildet der Aufrufer (Teil 1: SHA-256 des Inhalts, KeyOf; Teil 2 dazu Formulardatei und
///   interface-Teil der uses-Hülle). Er vergleicht ihn auch: Der Cache gibt den Eintrag zum Pfad zurück.
/// - Stand des Projekts (Teil 2) und der Deklarationen (Teil 4) je Eintrag: die Schlüssel, unter denen die Befunde der
///   projektweiten Regeln galten; der Aufrufer entscheidet, welche davon neu rechnen.
/// - Format 6 (Texttabelle seit 3, Deklarationen seit 4, Dateiname seit 5, eine Datei je Laufschlüssel seit 6): JSON {"format", "run", "units": [{"path",
///   "file", "key", "project", "declarations", "scopes", "findings"}], "texts"}, Befunde wie TFindingsJson mit
///   Texttabelle: Ganze Dateitexte, die Korrekturen als Basis tragen (etwa die .dproj bei project-form-comment in jeder
///   Formular-Unit), stehen nur einmal in "texts". Im Projekt mit 800 Formularen schrumpft die Datei so von 34 MB auf
///   unter 1 MB. Eine beschädigte oder fremde Datei ergibt einen leeren Cache, ohne Meldung; Dateien älterer Formate
///   daneben entfernt Save.
/// Threadsicher: TryGet und Put rufen die Arbeitsthreads der Prüfung (#2952).</remarks>
unit Atlas.Common.Checks.FindingsCache;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes;

type
  /// <summary>Wovon das Ergebnis einer Datei abhängt.</summary>
  TFindingsCacheState = record
    /// <summary>Schlüssel der Datei: ihr Text und was die unit-lokalen Regeln sonst sehen.</summary>
    Key: string;
    /// <summary>Stand des ganzen Projekts.</summary>
    Project: string;
    /// <summary>Stand der Deklarationen des Projekts, ohne Rümpfe.</summary>
    Declarations: string;
  end;

  /// <summary>Ergebnis einer Datei im Befund-Cache mit allem, wovon es abhängt.</summary>
  TFindingsCacheEntry = record
    State: TFindingsCacheState;
    /// <summary>Voller Name der Datei; ohne ihn (oder wenn es sie nicht mehr gibt) entfernt RemoveMissing den
    /// Eintrag.</summary>
    FileName: string;
    Findings: TArray<TRuleFinding>;
    Scopes: TFindingScopes;
  end;

  TFindingsCache = class
  public const
    cFormatVersion = 6;
    /// <summary>So viele Dateien verschiedener Laufschlüssel behält --check je Projekt.</summary>
    cMaxRuns = 8;
    /// <summary>So viele Tage behält --check die Datei eines Laufschlüssels ohne Benutzung.</summary>
    cMaxRunDays = 30;
  private
    FRunKey: string;
    FEntries: TDictionary<string, TFindingsCacheEntry>;
    /// <summary>Pfade (PathKey), nach denen seit dem Laden gefragt wurde oder deren Ergebnis dazukam.</summary>
    FUsed: TDictionary<string, Boolean>;
    FChanged: Boolean;
    /// <summary>Schlüssel eines Pfads: Kleinbuchstaben, „\“ als „/“, damit Schreibweise und Trenner nicht
    /// zählen.</summary>
    class function PathKey(const APath: string): string; static;
    /// <summary>Übernimmt die Einträge aus AJson; False (ohne Einträge), wenn das JSON unlesbar ist oder Format bzw.
    /// Laufschlüssel nicht passen.</summary>
    function ReadUnits(const AJson: string): Boolean;
    /// <summary>Alle Einträge als JSON mit Format und Laufschlüssel, wie ReadUnits sie liest.</summary>
    function Json: string;
    /// <summary>Entfernt Dateien älterer Formate (gleicher Name wie AFileName mit den Nummern 1 … Format-1, mit oder
    /// ohne Laufschlüssel) in dessen Ordner.</summary>
    class procedure RemoveOlderFormats(const AFileName: string); static;
    /// <summary>Vermerkt die Benutzung von AFileName, wenn ihr Name einen Laufschlüssel trägt, und entfernt daneben die
    /// am längsten unbenutzten über cMaxRuns und alle älter als cMaxRunDays.</summary>
    class procedure KeepRecentRuns(const AFileName: string); static;
  public
    /// <summary>Leerer Cache für den Laufschlüssel ARunKey.</summary>
    constructor Create(const ARunKey: string);
    destructor Destroy; override;
    /// <summary>Datei des Befund-Caches von --check zum Laufschlüssel ARunKey im Ordner des Index-Caches
    /// AIndexCacheFile.</summary>
    class function FileBeside(const AIndexCacheFile, ARunKey: string): string; static;
    /// <summary>Wie FileBeside für die Projektprüfung des Servers: eigene Datei, weil sie für den Editor prüft und
    /// mehrere Projekte zusammen hält.</summary>
    class function ProjectFileBeside(const AIndexCacheFile: string): string; static;
    /// <summary>Wie FileBeside für get_diagnostics im MCP-Modus: eigene Datei, weil sie ohne die Typen der IDE prüft und
    /// der Server der IDE sie sonst verwürfe.</summary>
    class function McpFileBeside(const AIndexCacheFile: string): string; static;
    /// <summary>Schlüssel einer Datei mit dem Inhalt AText.</summary>
    class function KeyOf(const AText: string): string; static;
    /// <summary>Liest AFileName; False (und leer), wenn die Datei fehlt, beschädigt ist oder einen anderen
    /// Laufschlüssel oder ein anderes Format hat.</summary>
    function Load(const AFileName: string): Boolean;
    /// <summary>Schreibt den Cache nach AFileName, wenn Put ihn seit dem Laden geändert hat, und entfernt Dateien
    /// älterer Formate und lange unbenutzter Laufschlüssel daneben; False, wenn das Schreiben scheitert.</summary>
    function Save(const AFileName: string): Boolean;
    /// <summary>Eintrag der Datei APath, gleich mit welchem Schlüssel; False (leerer Eintrag) ohne.</summary>
    function TryGet(const APath: string; out AEntry: TFindingsCacheEntry): Boolean;
    /// <summary>Nimmt das Ergebnis AEntry der Datei APath auf oder ersetzt es.</summary>
    procedure Put(const APath: string; const AEntry: TFindingsCacheEntry);
    /// <summary>Entfernt die Einträge der Dateien, die es nicht mehr gibt. Nach Dateien, die seit dem Laden schon
    /// vorkamen, fragt es nicht: Nach einem ganzen Lauf bleiben so nur die gelöschten und umbenannten.</summary>
    procedure RemoveMissing;
    /// <summary>Verwirft alle Einträge; Save schreibt danach auch einen leeren Cache.</summary>
    procedure Clear;
    /// <summary>Zahl der Einträge.</summary>
    function Count: Integer;
  end;

implementation

uses
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.Generics.Defaults,
  Atlas.Text.Files,
  Atlas.Text.Json,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Checks.FindingsJson;

const
  cUnits = 'units';
  cFile = 'file';
  cTexts = 'texts';
  /// <summary>Endung aller Dateien, wie die der Index-Caches.</summary>
  cExtension = '.atlasidx';
  /// <summary>Name der Datei mit Formatversion und Kürzel des Laufschlüssels (findings-6-1a2b3c4d5e6f7a8b.atlasidx).
  /// </summary>
  cFileName = 'findings-%d-%s' + cExtension;
  /// <summary>Länge des Kürzels. Zwei Laufschlüssel mit demselben verdrängen einander nur: Der ganze steht in der
  /// Datei.</summary>
  cRunLength = 16;
  /// <summary>Dasselbe für die Projektprüfung des Servers.</summary>
  cProjectFileName = 'project-findings-%d' + cExtension;
  /// <summary>Dasselbe für den MCP-Modus.</summary>
  cMcpFileName = 'mcp-findings-%d' + cExtension;

{ TFindingsCache }

constructor TFindingsCache.Create(const ARunKey: string);
begin
  inherited Create;
  FRunKey := ARunKey;
  FEntries := TDictionary<string, TFindingsCacheEntry>.Create;
  FUsed := TDictionary<string, Boolean>.Create;
end;

destructor TFindingsCache.Destroy;
begin
  FUsed.Free;
  FEntries.Free;
  inherited Destroy;
end;

class function TFindingsCache.FileBeside(const AIndexCacheFile, ARunKey: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(AIndexCacheFile), Format(cFileName, [cFormatVersion,
    Copy(KeyOf(ARunKey), 1, cRunLength)]));
end;

class function TFindingsCache.ProjectFileBeside(const AIndexCacheFile: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(AIndexCacheFile), Format(cProjectFileName, [cFormatVersion]));
end;

class function TFindingsCache.McpFileBeside(const AIndexCacheFile: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(AIndexCacheFile), Format(cMcpFileName, [cFormatVersion]));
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
  mEntry: TFindingsCacheEntry;
  mTexts: TArray<string>;
begin
  mRoot := TJsonRead.ParseObject(AJson);
  try
    Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormatVersion) and
      (TJsonRead.Text(mRoot, 'run') = FRunKey);
    if Result then
    begin
      // Ohne Tabelle lasen die Befunde ihre Texte aus sich selbst; seit Format 3 steht sie immer da.
      mTexts := TJsonRead.Strings(mRoot, cTexts);
      Result := mTexts <> nil;
    end;
    if not Result then
    begin
      Exit;
    end;
    for mItem in TJsonRead.Objects(mRoot, cUnits) do
    begin
      mEntry.FileName := TJsonRead.Text(mItem, cFile);
      mEntry.State.Key := TJsonRead.Text(mItem, 'key');
      mEntry.State.Project := TJsonRead.Text(mItem, 'project');
      mEntry.State.Declarations := TJsonRead.Text(mItem, 'declarations');
      mEntry.Findings := TFindingsJson.FindingsOf(TJsonRead.Items(mItem, 'findings'), mTexts);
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
    FUsed.Clear;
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
      // Verweis außerhalb der Texttabelle (TFindingsJson.FindingsOf).
      on EConvertError do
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
  mPair: TPair<string, TFindingsCacheEntry>;
  mTexts: TFindingsTexts;
begin
  mRoot := TJSONObject.Create;
  mTexts := TFindingsTexts.Create;
  try
    TJsonBuild.AddNumber(mRoot, 'format', cFormatVersion);
    TJsonBuild.AddText(mRoot, 'run', FRunKey);
    mUnits := TJSONArray.Create;
    mRoot.AddPair(cUnits, mUnits);
    // Eintrag 0 ist der leere Text: Auch ein Cache ohne Korrekturen hat eine Tabelle (ReadUnits verlangt sie).
    mTexts.IndexOf('');
    for mPair in FEntries do
    begin
      mItem := TJSONObject.Create;
      TJsonBuild.AddText(mItem, 'path', mPair.Key);
      TJsonBuild.AddText(mItem, cFile, mPair.Value.FileName);
      TJsonBuild.AddText(mItem, 'key', mPair.Value.State.Key);
      TJsonBuild.AddText(mItem, 'project', mPair.Value.State.Project);
      TJsonBuild.AddText(mItem, 'declarations', mPair.Value.State.Declarations);
      mItem.AddPair('scopes', TFindingsJson.ScopesToJson(mPair.Value.Scopes));
      mItem.AddPair('findings', TFindingsJson.FindingsToJson(mPair.Value.Findings, mTexts));
      mUnits.AddElement(mItem);
    end;
    mRoot.AddPair(cTexts, TJsonBuild.Strings(mTexts.Items));
  finally
    mTexts.Free;
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

/// <summary>Teil des Dateinamens von AFileName (mit Ordner) vor der Formatnummer: findings-, project-findings- bzw.
/// mcp-findings-.</summary>
function FamilyOf(const AFileName: string): string;
begin
  Result := ExtractFileName(AFileName);
  Result := ExtractFilePath(AFileName) + Copy(Result, 1, Pos('-' + IntToStr(TFindingsCache.cFormatVersion), Result));
end;

/// <summary>Dateien, deren Name mit APrefix (mit Ordner) beginnt.</summary>
function FilesWith(const APrefix: string): TArray<string>;
begin
  Result := TDirectory.GetFiles(ExtractFileDir(APrefix), ExtractFileName(APrefix) + '*' + cExtension);
end;

class procedure TFindingsCache.RemoveOlderFormats(const AFileName: string);
var
  mFamily, mFile, mNumber: string;
  mVersion: Integer;
begin
  mFamily := FamilyOf(AFileName);
  for mFile in FilesWith(mFamily) do
  begin
    // findings-5.atlasidx bzw. findings-6-<Lauf>.atlasidx
    mNumber := ChangeFileExt(Copy(mFile, Length(mFamily) + 1, MaxInt), '').Split(['-'])[0];
    // Scheitert das Löschen (Datei gesperrt), kostet das nur Platz; der nächste Lauf versucht es wieder.
    if TryStrToInt(mNumber, mVersion) and (mVersion < cFormatVersion) then
    begin
      TTextFiles.DeleteQuietly(mFile);
    end;
  end;
end;

/// <summary>Setzt den Zeitstempel von AFileName auf jetzt. Scheitert das (gesperrt), gilt die Datei nur als länger
/// unbenutzt.</summary>
procedure TouchQuietly(const AFileName: string);
begin
  try
    TFile.SetLastWriteTime(AFileName, Now);
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

type
  /// <summary>Cache-Datei eines Laufschlüssels mit dem Zeitpunkt ihrer letzten Benutzung.</summary>
  TRunFile = record
    FileName: string;
    Used: TDateTime;
  end;

/// <summary>AFiles, die zuletzt benutzten zuerst.</summary>
function ByUse(const AFiles: TArray<string>): TArray<TRunFile>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    Result[mIndex].FileName := AFiles[mIndex];
    // Zwischen Liste und Frage gelöscht: 0, gilt also als unbenutzt.
    TTextFiles.LastWriteUtc(AFiles[mIndex], Result[mIndex].Used);
  end;
  TArray.Sort<TRunFile>(Result, TComparer<TRunFile>.Construct(
    function(const ALeft, ARight: TRunFile): Integer
    begin
      Result := CompareDateTime(ARight.Used, ALeft.Used);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.FileName, ARight.FileName);
      end;
    end));
end;

class procedure TFindingsCache.KeepRecentRuns(const AFileName: string);
var
  mPrefix: string;
  mFile: TRunFile;
  mOldest: TDateTime;
  mKept: Integer;
begin
  mPrefix := FamilyOf(AFileName) + IntToStr(cFormatVersion) + '-';
  if not SameText(Copy(AFileName, 1, Length(mPrefix)), mPrefix) or not TFile.Exists(AFileName) then
  begin
    Exit;
  end;
  // Ein Lauf, der alles übernimmt, schreibt nicht; benutzt ist seine Datei trotzdem.
  TouchQuietly(AFileName);
  mOldest := TTimeZone.Local.ToUniversalTime(Now) - cMaxRunDays;
  // Die eigene bleibt immer, auch bei gleichem Zeitstempel.
  mKept := 1;
  for mFile in ByUse(FilesWith(mPrefix)) do
  begin
    if SameText(mFile.FileName, AFileName) then
    begin
      Continue;
    end;
    Inc(mKept);
    if (mKept > cMaxRuns) or (mFile.Used < mOldest) then
    begin
      TTextFiles.DeleteQuietly(mFile.FileName);
    end;
  end;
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
      KeepRecentRuns(AFileName);
      Exit;
    end;
    // Über TAtomicFile: Ein abgebrochener Lauf hinterlässt nie eine halbe Datei. Ein Fehler kostet nur den
    // Cache; der nächste Lauf prüft dann neu.
    ForceDirectories(ExtractFileDir(AFileName));
    Result := TAtomicFile.TryWriteBytes(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Json), mError);
    if Result then
    begin
      FChanged := False;
      RemoveOlderFormats(AFileName);
      KeepRecentRuns(AFileName);
    end;
  finally
    TMonitor.Exit(FEntries);
  end;
end;

function TFindingsCache.TryGet(const APath: string; out AEntry: TFindingsCacheEntry): Boolean;
begin
  TMonitor.Enter(FEntries);
  try
    Result := FEntries.TryGetValue(PathKey(APath), AEntry);
    FUsed.AddOrSetValue(PathKey(APath), True);
  finally
    TMonitor.Exit(FEntries);
  end;
  if not Result then
  begin
    AEntry := Default(TFindingsCacheEntry);
    AEntry.Scopes := TFindingScopes.FromTree(nil);
  end;
end;

procedure TFindingsCache.Put(const APath: string; const AEntry: TFindingsCacheEntry);
begin
  TMonitor.Enter(FEntries);
  try
    FEntries.AddOrSetValue(PathKey(APath), AEntry);
    FUsed.AddOrSetValue(PathKey(APath), True);
    FChanged := True;
  finally
    TMonitor.Exit(FEntries);
  end;
end;

procedure TFindingsCache.RemoveMissing;
var
  mPair: TPair<string, TFindingsCacheEntry>;
  mMissing: TList<string>;
  mPath: string;
begin
  mMissing := TList<string>.Create;
  try
    TMonitor.Enter(FEntries);
    try
      for mPair in FEntries do
      begin
        if not FUsed.ContainsKey(mPair.Key) and not FileExists(mPair.Value.FileName) then
        begin
          mMissing.Add(mPair.Key);
        end;
      end;
      for mPath in mMissing do
      begin
        FEntries.Remove(mPath);
      end;
      FChanged := FChanged or (mMissing.Count > 0);
    finally
      TMonitor.Exit(FEntries);
    end;
  finally
    mMissing.Free;
  end;
end;

procedure TFindingsCache.Clear;
begin
  TMonitor.Enter(FEntries);
  try
    FEntries.Clear;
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
