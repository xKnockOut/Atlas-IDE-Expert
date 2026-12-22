/// <summary>Befund-Cache für --check: übernimmt die Befunde einer Datei aus dem letzten Lauf, solange ihre Eingaben
/// gleich sind.</summary>
/// <remarks>
/// Host-Rolle Core: Befund-Cache für --check (#3957). Ablage in Atlas.Common.Checks.FindingsCache.
///
/// Laufschlüssel (ändert er sich, gilt der ganze Cache als leer):
/// - Server: Version, Größe und Zeitstempel des Programms (ein neuer Bau mit gleicher Version zählt als anderer
///   Server), Sprache der Meldungen, installierte Delphi-Versionen;
/// - Einstellungen: Text der globalen settings.json und der geltenden atlas.json, Regelprofil des Laufs;
/// - Projektdateien unter dem Ziel (.dpr, .dpk, .dproj, .groupproj, .optset, atlas.json, .editorconfig) mit Größe und
///   Zeitstempel: Sie bestimmen Defines, Auto-Create-Formulare und Package-Zugehörigkeit;
/// - Inhalt der Bibliotheks-Units im Index.
/// Stand je Datei (TFindingsCacheState, Core.Linter.FindingsKeys): Schlüssel der Datei (Text, Formular- und
/// Include-Dateien, sichtbarer Teil der uses-Hülle), Stand des Projekts (Inhalt aller Projekt-Units und Stand aller
/// .pas, .inc, .dfm und .fmx unter dem Ziel) und Stand der Deklarationen (dasselbe ohne die Rümpfe der
/// Projekt-Units).
///
/// Was ein Eintrag zum jetzigen Stand taugt, entscheidet Atlas.Common.Checks.FindingsReuse: Complete übernimmt alle
/// Befunde, UnitOnly und BodiesOnly lassen die Regeln neu rechnen, die mehr als die Hülle bzw. fremde Rümpfe lesen
/// (Rules.Scopes). Gleichen ihre Befunde denen im Cache, bleibt der ganze Eintrag; sonst prüft der Lauf die Datei
/// ganz, ebenso eine Datei mit Unterdrückungen (lsp-ignore, /ignore): Ob eine Unterdrückung etwas bewirkt, hängt auch
/// von den projektweiten Regeln ab (unused-suppression).
/// Die Baseline steht nicht im Schlüssel, weil der Cache die Befunde vor der Baseline hält.
/// Nie im Cache (Covers): die Programme (.dpr), solange sbom.vulnerabilities an ist. Was component-known-vulnerability
/// (#3616) dort meldet, hängt von OSV.dev und vom Datum ab und nicht vom Quelltext; ein Lauf ohne Netz hielte sonst
/// „keine Schwachstellen“ fest, bis sich das Projekt ändert. Die Antworten merkt der Zwischenspeicher des Abgleichs.
/// An nur ohne --no-findings-cache, mit check.cache und mit Index (der Cache liegt neben dem Index-Cache).
/// Schreiben nur, wenn dieser Prozess die Sperre des Index-Caches hält; die anderen lesen nur.
/// --verify-findings-cache: eine gleichmäßig verteilte Stichprobe der Dateien prüft trotz Treffer neu; jede
/// Abweichung (Regel und Zeile; bei UnitOnly und BodiesOnly nur die Befunde, die der Lauf ohne Stichprobe übernähme)
/// steht auf stderr, der Lauf nimmt das frische Ergebnis und endet mit mindestens 1.
/// Was aus jeder Datei wurde, zählt der Lauf mit --timings (Atlas.Common.Diagnostics.CheckCache).
/// </remarks>
unit Core.Linter.FindingsCache;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Checks.FindingsCache,
  Atlas.Common.Checks.FindingsReuse,
  Atlas.Common.Diagnostics.CheckCache,
  Core.CommandLine,
  Core.WorkspaceGroup,
  Core.Linter.FindingsKeys;

type
  /// <summary>Was der Laufschlüssel außer dem Index braucht.</summary>
  TLinterFindingsCacheRun = record
    /// <summary>Ordner, für den die atlas.json gesucht wird.</summary>
    ConfigRoot: string;
    /// <summary>Wurzel der geprüften Dateien.</summary>
    Root: string;
    Settings: TServerSettings;
    InstalledVersions: TArray<string>;
    /// <summary>Zahl der geprüften Dateien (Abstand der Stichprobe).</summary>
    FileCount: Integer;
    /// <summary>Reichweite der Regeln (Rules.Scopes); nil = jede Regel liest fremde Rümpfe.</summary>
    ReachOf: TRuleReachOf;
  end;

  /// <summary>Was der Cache zu einer Datei weiß.</summary>
  TLinterFindingsLookup = record
    /// <summary>Was der Eintrag zum jetzigen Stand taugt.</summary>
    Hit: TFindingsCacheHit;
    /// <summary>Befunde und Bereiche des Eintrags; ohne Treffer leer.</summary>
    Findings: TArray<TRuleFinding>;
    /// <summary>Bereiche für die Baseline zu Findings.</summary>
    Scopes: TFindingScopes;
    /// <summary>Warum es bei None keinen Treffer gibt: neu, geändert oder Hülle geändert.</summary>
    Miss: TCheckCacheResult;
  end;

  TLinterFindingsCache = class
  private
    FCache: TFindingsCache;
    FKeys: TLinterFindingsKeys;
    /// <summary>Stand von Projekt und Deklarationen; der Schlüssel kommt je Datei dazu.</summary>
    FState: TFindingsCacheState;
    FReachOf: TRuleReachOf;
    FFileName: string;
    FWrites: Boolean;
    /// <summary>True, wenn der Lauf Komponenten mit OSV.dev abgleicht (sbom.vulnerabilities).</summary>
    FComparesComponents: Boolean;
    FVerifyStep: Integer;
    FVerifyLeft: Integer;
    FDeviations: TList<string>;
    /// <summary>Cache zum Laufschlüssel ARunKey aus der Datei AFileName mit den Schlüsseln AKeys (gehen in den
    /// Besitz über) und dem Stand AState des Projekts; AWrites: am Ende zurückschreiben.</summary>
    constructor Create(const ARunKey, AFileName: string; const AState: TFindingsCacheState;
      AKeys: TLinterFindingsKeys; AWrites: Boolean; const AReachOf: TRuleReachOf);
    /// <summary>Stichprobe: ASample der AFileCount Dateien werden trotz Treffer im Cache geprüft und
    /// verglichen.</summary>
    procedure SetSample(ASample, AFileCount: Integer);
    /// <summary>Laufschlüssel aus Server, Einstellungen, Bibliotheks-Units (AKeys) und Projektdateien unter ARun.Root;
    /// AState: Stand der Projekt-Units und der Quelldateien unter ARun.Root, noch ohne Schlüssel.</summary>
    class function RunKeys(AKeys: TLinterFindingsKeys; const ARun: TLinterFindingsCacheRun;
      out AState: TFindingsCacheState): string; static;
    /// <summary>Stand der Datei AFileName mit dem Inhalt AText.</summary>
    function StateOf(const AFileName, AText: string): TFindingsCacheState;
  public
    destructor Destroy; override;
    /// <summary>Cache des Laufs oder nil, wenn er aus ist (--no-findings-cache, check.cache, ohne Index).
    /// </summary>
    class function Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
      const ARun: TLinterFindingsCacheRun): TLinterFindingsCache; static;
    /// <summary>True, wenn der Cache Befunde der Datei AFileName halten darf; False für ein Programm, dessen Befunde
    /// auch vom Netz abhängen.</summary>
    function Covers(const AFileName: string): Boolean;
    /// <summary>Was der Cache zur Datei AFileName (relativ APath) mit dem Inhalt AText weiß. Threadsicher.</summary>
    function Lookup(const APath, AFileName, AText: string): TLinterFindingsLookup;
    /// <summary>True, wenn AFresh (Befunde der beim Treffer ALookup neu gerechneten Regeln) denen im Cache gleicht.
    /// </summary>
    function SameRechecked(const ALookup: TLinterFindingsLookup; const AFresh: TArray<TRuleFinding>): Boolean;
    /// <summary>True, wenn die Datei AIndex mit dem Inhalt AText trotz des Treffers ALookup neu geprüft wird
    /// (--verify-findings-cache). Hat sich das Projekt geändert, zählt eine Datei mit Unterdrückungen nicht zur
    /// Stichprobe: Ob eine Unterdrückung wirkt, hängt auch von projektweiten Regeln ab, und der Lauf prüft sie dann
    /// ohnehin ganz. Threadsicher.</summary>
    function Verifies(AIndex: Integer; const ALookup: TLinterFindingsLookup; const AText: string): Boolean;
    /// <summary>Nimmt das Ergebnis der Datei AFileName (relativ APath) mit dem Inhalt AText zum jetzigen Stand des
    /// Projekts auf. Threadsicher.</summary>
    procedure Store(const APath, AFileName, AText: string; const AFindings: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <summary>Vergleicht den Treffer ALookup mit dem frischen Ergebnis AFresh, ohne die Befunde der Regeln, die bei
    /// ihm ohnehin neu rechnen; eine Abweichung wird vermerkt. Nimmt das frische Ergebnis auf. Threadsicher.
    /// </summary>
    procedure Compare(const APath, AFileName, AText: string; const ALookup: TLinterFindingsLookup;
      const AFresh: TArray<TRuleFinding>; const AScopes: TFindingScopes);
    /// <summary>Schreibt den Cache (nur mit Sperre) und meldet die Abweichungen auf stderr; liefert ihre Zahl.
    /// </summary>
    function Finish: Integer;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  System.SyncObjs,
  Atlas.Text.Product.Version,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Checks.FindingsJson,
  Core.Bootstrap,
  Core.Linter.Output,
  Core.Linter.Settings;

{$SCOPEDENUMS ON}

type
  TFindingsCacheText = (Deviation, Summary);

const
  cTexts: array[TFindingsCacheText] of TAtlasText = (
    (De: 'Befund-Cache weicht ab: %s: %s'; En: 'Findings cache differs: %s: %s'),
    (De: 'Befund-Cache: %d Abweichung(en) in der Stichprobe; der Lauf verwendet die neu geprüften Befunde';
     En: 'Findings cache: %d difference(s) in the sample; the run uses the freshly checked findings'));

  /// <summary>Endungen der Projektdateien unter dem Ziel, deren Stand im Laufschlüssel steht.</summary>
  cProjectExtensions: array[0..4] of string = ('.dpr', '.dpk', '.dproj', '.groupproj', '.optset');
  /// <summary>Endung der Programme, an denen component-known-vulnerability meldet.</summary>
  cProgramExtension = '.dpr';
  /// <summary>Dateinamen unter dem Ziel, deren Stand im Laufschlüssel steht.</summary>
  cStampedNames: array[0..1] of string = ('atlas.json', '.editorconfig');
  /// <summary>Endungen der Quelldateien unter dem Ziel, deren Stand im Stand des Projekts steht.</summary>
  cSourceExtensions: array[0..3] of string = ('.pas', '.inc', '.dfm', '.fmx');

{$SCOPEDENUMS OFF}

type
  /// <summary>Zeilen, aus denen die Schlüssel eines Laufs entstehen.</summary>
  TRunParts = class
  private
    /// <summary>Laufschlüssel: Server, Einstellungen, Bibliotheks-Units, Projektdateien.</summary>
    FRun: TStringList;
    /// <summary>Stand des Projekts: Inhalt aller Units und Stand aller Quelldateien.</summary>
    FProject: TStringList;
    /// <summary>Stand der Deklarationen: wie FProject, ohne die Rümpfe der Projekt-Units.</summary>
    FDeclarations: TStringList;
  public
    /// <summary>Ohne Zeilen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Stand der Delphi-Dateien unter AFolder, ohne versteckte Ordner (.git, .svn) und ohne __history:
    /// Projektdateien in den Laufschlüssel, Quelldateien in den Stand des Projekts und der Deklarationen, Namen
    /// relativ zu ARoot. Die Rümpfe der Units, die AKeys kennt, zählen nicht zu den Deklarationen.</summary>
    procedure AddFolder(const AFolder, ARoot: string; AKeys: TLinterFindingsKeys);
    /// <summary>Hash über ALines; die Reihenfolge der Ordnerliste ist nicht zugesichert, deshalb sortiert.</summary>
    class function HashOf(ALines: TStringList): string; static;
  end;

constructor TRunParts.Create;
begin
  inherited Create;
  FRun := TStringList.Create;
  FProject := TStringList.Create;
  FDeclarations := TStringList.Create;
end;

destructor TRunParts.Destroy;
begin
  FDeclarations.Free;
  FProject.Free;
  FRun.Free;
  inherited Destroy;
end;

class function TRunParts.HashOf(ALines: TStringList): string;
begin
  ALines.Sort;
  Result := THashSHA2.GetHashString(ALines.Text);
end;

procedure TRunParts.AddFolder(const AFolder, ARoot: string; AKeys: TLinterFindingsKeys);
var
  mName, mStamp: string;
begin
  for mName in TDirectory.GetFiles(AFolder) do
  begin
    mStamp := ExtractRelativePath(ARoot, mName) + '|' + TLinterFindingsKeys.DiskStamp(mName);
    if MatchText(ExtractFileExt(mName), cProjectExtensions) or MatchText(ExtractFileName(mName), cStampedNames) then
    begin
      FRun.Add(mStamp);
    end
    else if MatchText(ExtractFileExt(mName), cSourceExtensions) then
    begin
      FProject.Add(mStamp);
      if AKeys.Knows(mName) then
      begin
        mStamp := ExtractRelativePath(ARoot, mName);
      end;
      FDeclarations.Add(mStamp);
    end;
  end;
  for mName in TDirectory.GetDirectories(AFolder) do
  begin
    if not StartsStr('.', ExtractFileName(mName)) and not StartsText('__', ExtractFileName(mName)) then
    begin
      AddFolder(mName, ARoot, AKeys);
    end;
  end;
end;

/// <summary>Schlüssel des Index für AGroup. Ohne DefinesKey und Art: Seit #3983 folgen beide fest aus den Projekten
/// der Gruppe und deren Defines; Projekte und Defines stehen in .dproj/.optset/atlas.json, die der Laufschlüssel
/// stempelt.</summary>
function KeysOf(AGroup: TCoreWorkspaceGroup): TLinterFindingsKeys;
begin
  Result := TLinterFindingsKeys.Create(AGroup.Index.Units, AGroup.Main.State.Namespaces,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(AFileName, AText);
    end,
    TLinterFindingsKeys.DiskStamps());
end;

/// <summary>Server und Einstellungen des Laufs.</summary>
procedure AddServer(const ARun: TLinterFindingsCacheRun; AParts: TStrings);
var
  mConfigText: string;
begin
  AParts.Add('format|' + IntToStr(TFindingsCache.cFormatVersion));
  AParts.Add('version|' + TAtlasVersion.cVersion + '|' + TLinterFindingsKeys.DiskStamp(ParamStr(0)));
  AParts.Add('language|' + TAtlasLocale.Code(TAtlasLocale.Language));
  AParts.Add('delphi|' + string.Join(',', ARun.InstalledVersions));
  AParts.Add('profile|' + ARun.Settings.Profile);
  AParts.Add('global|' + THashSHA2.GetHashString(TCoreBootstrap.LoadGlobalSettings(nil)));
  mConfigText := '';
  TCoreBootstrap.ReadSourceText(TLinterSettings.ConfigFileOf(ARun.ConfigRoot), mConfigText);
  AParts.Add('config|' + THashSHA2.GetHashString(mConfigText));
end;

{ TLinterFindingsCache }

constructor TLinterFindingsCache.Create(const ARunKey, AFileName: string; const AState: TFindingsCacheState;
  AKeys: TLinterFindingsKeys; AWrites: Boolean; const AReachOf: TRuleReachOf);
begin
  inherited Create;
  FCache := TFindingsCache.Create(ARunKey);
  FKeys := AKeys;
  FState := AState;
  FReachOf := AReachOf;
  FFileName := AFileName;
  FWrites := AWrites;
  FDeviations := TList<string>.Create;
  FCache.Load(FFileName);
end;

destructor TLinterFindingsCache.Destroy;
begin
  FDeviations.Free;
  FKeys.Free;
  FCache.Free;
  inherited Destroy;
end;

procedure TLinterFindingsCache.SetSample(ASample, AFileCount: Integer);
begin
  FVerifyLeft := ASample;
  FVerifyStep := 1;
  if (ASample > 0) and (AFileCount > ASample) then
  begin
    FVerifyStep := AFileCount div ASample;
  end;
end;

class function TLinterFindingsCache.RunKeys(AKeys: TLinterFindingsKeys; const ARun: TLinterFindingsCacheRun;
  out AState: TFindingsCacheState): string;
var
  mParts: TRunParts;
begin
  mParts := TRunParts.Create;
  try
    AddServer(ARun, mParts.FRun);
    mParts.FRun.Add('library|' + AKeys.LibraryKey);
    mParts.FProject.Add('units|' + AKeys.ProjectKey);
    mParts.FDeclarations.Add('units|' + AKeys.DeclarationsKey);
    if (ARun.Root <> '') and TDirectory.Exists(ARun.Root) then
    begin
      mParts.AddFolder(ExcludeTrailingPathDelimiter(ARun.Root), IncludeTrailingPathDelimiter(ARun.Root), AKeys);
    end;
    Result := TRunParts.HashOf(mParts.FRun);
    AState := Default(TFindingsCacheState);
    AState.Project := TRunParts.HashOf(mParts.FProject);
    AState.Declarations := TRunParts.HashOf(mParts.FDeclarations);
  finally
    mParts.Free;
  end;
end;

class function TLinterFindingsCache.Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
  const ARun: TLinterFindingsCacheRun): TLinterFindingsCache;
var
  mIndexFile, mRunKey: string;
  mState: TFindingsCacheState;
  mKeys: TLinterFindingsKeys;
begin
  Result := nil;
  if AOptions.NoFindingsCache or not ARun.Settings.CheckFindingsCache or (AGroup = nil) then
  begin
    Exit;
  end;
  mIndexFile := AGroup.Main.Cache.Files.ProjectFile;
  if mIndexFile = '' then
  begin
    Exit;
  end;
  mKeys := KeysOf(AGroup);
  try
    mRunKey := RunKeys(mKeys, ARun, mState);
  except
    mKeys.Free;
    raise;
  end;
  Result := TLinterFindingsCache.Create(mRunKey, TFindingsCache.FileBeside(mIndexFile), mState, mKeys,
    AGroup.Main.Cache.Writes, ARun.ReachOf);
  Result.SetSample(AOptions.VerifyFindingsCache, ARun.FileCount);
  Result.FComparesComponents := ARun.Settings.SbomVulnerabilities <> TSbomVulnerabilitySource.Off;
end;

function TLinterFindingsCache.Covers(const AFileName: string): Boolean;
begin
  Result := not FComparesComponents or not SameText(ExtractFileExt(AFileName), cProgramExtension);
end;

function TLinterFindingsCache.StateOf(const AFileName, AText: string): TFindingsCacheState;
begin
  Result := FState;
  Result.Key := FKeys.UnitKey(AFileName, AText);
end;

/// <summary>Warum ein Eintrag mit dem Schlüssel AOld ('' = keiner) für den Schlüssel ANew nicht gilt.</summary>
function MissOf(const AOld, ANew: string): TCheckCacheResult;
begin
  Result := TCheckCacheResult.UsedUnitChanged;
  if AOld = '' then
  begin
    Result := TCheckCacheResult.NewFile;
  end
  else if TLinterFindingsKeys.OwnPart(AOld) <> TLinterFindingsKeys.OwnPart(ANew) then
  begin
    Result := TCheckCacheResult.FileChanged;
  end;
end;

function TLinterFindingsCache.Lookup(const APath, AFileName, AText: string): TLinterFindingsLookup;
var
  mEntry: TFindingsCacheEntry;
  mNow: TFindingsCacheState;
begin
  Result := Default(TLinterFindingsLookup);
  mNow := StateOf(AFileName, AText);
  // Ohne Eintrag ist er leer: Dann passt auch der Schlüssel nicht.
  FCache.TryGet(APath, mEntry);
  Result.Hit := TFindingsReuse.HitOf(AFileName, mEntry, mNow, FReachOf);
  Result.Miss := MissOf(mEntry.State.Key, mNow.Key);
  Result.Scopes := mEntry.Scopes;
  if Result.Hit <> TFindingsCacheHit.None then
  begin
    Result.Findings := mEntry.Findings;
  end;
end;

function TLinterFindingsCache.SameRechecked(const ALookup: TLinterFindingsLookup;
  const AFresh: TArray<TRuleFinding>): Boolean;
begin
  Result := TFindingsReuse.SameRechecked(ALookup.Findings, AFresh, ALookup.Hit, FReachOf);
end;

function TLinterFindingsCache.Verifies(AIndex: Integer; const ALookup: TLinterFindingsLookup;
  const AText: string): Boolean;
begin
  Result := (ALookup.Hit = TFindingsCacheHit.Complete) or ((ALookup.Hit <> TFindingsCacheHit.None) and
    TFindingsReuse.RechecksAlone(AText));
  Result := Result and (FVerifyLeft > 0) and (AIndex mod FVerifyStep = 0) and
    (TInterlocked.Decrement(FVerifyLeft) >= 0);
end;

procedure TLinterFindingsCache.Store(const APath, AFileName, AText: string; const AFindings: TArray<TRuleFinding>;
  const AScopes: TFindingScopes);
var
  mEntry: TFindingsCacheEntry;
begin
  mEntry := Default(TFindingsCacheEntry);
  mEntry.State := StateOf(AFileName, AText);
  mEntry.Findings := AFindings;
  mEntry.Scopes := AScopes;
  FCache.Put(APath, mEntry);
end;

procedure TLinterFindingsCache.Compare(const APath, AFileName, AText: string; const ALookup: TLinterFindingsLookup;
  const AFresh: TArray<TRuleFinding>; const AScopes: TFindingScopes);
var
  mDifferences: TArray<string>;
begin
  Store(APath, AFileName, AText, AFresh, AScopes);
  // Befunde der Regeln, die bei diesem Treffer neu rechnen, dürfen abweichen: Das Projekt hat sich geändert.
  mDifferences := TFindingsJson.Differences(TFindingsReuse.PartOf(ALookup.Findings, ALookup.Hit, False, FReachOf),
    TFindingsReuse.PartOf(AFresh, ALookup.Hit, False, FReachOf));
  if Length(mDifferences) = 0 then
  begin
    Exit;
  end;
  TMonitor.Enter(FDeviations);
  try
    FDeviations.Add(cTexts[TFindingsCacheText.Deviation].Fmt([APath, string.Join(', ', mDifferences)]));
  finally
    TMonitor.Exit(FDeviations);
  end;
end;

function TLinterFindingsCache.Finish: Integer;
var
  mDeviation: string;
begin
  if FWrites then
  begin
    FCache.Save(FFileName);
  end;
  // Dateireihenfolge statt der Reihenfolge der Arbeitsthreads.
  FDeviations.Sort;
  for mDeviation in FDeviations do
  begin
    TLinterOutput.Error(mDeviation);
  end;
  Result := FDeviations.Count;
  if Result > 0 then
  begin
    TLinterOutput.Error(cTexts[TFindingsCacheText.Summary].Fmt([Result]));
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.FindingsCache', cTexts);

end.
