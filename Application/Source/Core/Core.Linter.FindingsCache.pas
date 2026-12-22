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
/// Schlüssel je Datei (Teil 2, Core.Linter.FindingsKeys): Text, Formular- und Include-Dateien und der sichtbare Teil
/// der uses-Hülle. Stand des Projekts: Inhalt aller Projekt-Units und Stand aller .pas, .inc, .dfm und .fmx unter dem
/// Ziel.
///
/// Treffer (Lookup):
/// - Complete: Schlüssel der Datei und Stand des Projekts gleich, alle Befunde kommen aus dem Cache.
/// - UnitOnly: nur der Schlüssel der Datei gleich. Die unit-lokalen Befunde gelten; die projektweiten Regeln
///   (Rules.Scopes) rechnen für die Datei neu. Gleichen ihre Befunde denen im Cache, bleibt der ganze Eintrag; sonst
///   prüft der Lauf die Datei ganz. Enthält die Datei Unterdrückungen (lsp-ignore, /ignore), prüft er sie ganz: Ob
///   eine Unterdrückung etwas bewirkt, hängt dann auch von den projektweiten Regeln ab (unused-suppression).
/// - None: Datei, Formular oder Hülle geändert; der Lauf prüft die Datei ganz.
/// Die Baseline steht nicht im Schlüssel, weil der Cache die Befunde vor der Baseline hält.
/// Nie im Cache (Covers): die Programme (.dpr), solange sbom.vulnerabilities an ist. Was component-known-vulnerability
/// (#3616) dort meldet, hängt von OSV.dev und vom Datum ab und nicht vom Quelltext; ein Lauf ohne Netz hielte sonst
/// „keine Schwachstellen“ fest, bis sich das Projekt ändert. Die Antworten merkt der Zwischenspeicher des Abgleichs.
/// An nur ohne --no-findings-cache, mit check.cache und mit Index (der Cache liegt neben dem Index-Cache).
/// Schreiben nur, wenn dieser Prozess die Sperre des Index-Caches hält; die anderen lesen nur.
/// --verify-findings-cache: eine gleichmäßig verteilte Stichprobe der Dateien prüft trotz Treffer neu; jede
/// Abweichung (Regel und Zeile; bei UnitOnly nur die unit-lokalen Befunde) steht auf stderr, der Lauf nimmt das
/// frische Ergebnis und endet mit mindestens 1.
/// </remarks>
unit Core.Linter.FindingsCache;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Checks.FindingsCache,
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
    /// <summary>True für die Kennung einer projektweiten Regel (Rules.Scopes).</summary>
    IsProjectRule: TFunc<string, Boolean>;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was ein Eintrag im Cache für eine Datei taugt.</summary>
  TFindingsCacheHit = (
    /// <summary>Kein Eintrag oder Datei, Formular bzw. Hülle geändert: ganz prüfen.</summary>
    None,
    /// <summary>Die unit-lokalen Befunde gelten, die projektweiten Regeln rechnen neu.</summary>
    UnitOnly,
    /// <summary>Alle Befunde gelten.</summary>
    Complete);
{$SCOPEDENUMS OFF}

  TLinterFindingsCache = class
  private
    FCache: TFindingsCache;
    FKeys: TLinterFindingsKeys;
    FProjectKey: string;
    FIsProjectRule: TFunc<string, Boolean>;
    FFileName: string;
    FWrites: Boolean;
    /// <summary>True, wenn der Lauf Komponenten mit OSV.dev abgleicht (sbom.vulnerabilities).</summary>
    FComparesComponents: Boolean;
    FVerifyStep: Integer;
    FVerifyLeft: Integer;
    FDeviations: TList<string>;
    /// <summary>Cache zum Laufschlüssel ARunKey aus der Datei AFileName mit den Schlüsseln AKeys (gehen in den
    /// Besitz über) und dem Stand des Projekts AProjectKey; AWrites: am Ende zurückschreiben.</summary>
    constructor Create(const ARunKey, AProjectKey, AFileName: string; AKeys: TLinterFindingsKeys; AWrites: Boolean;
      const AIsProjectRule: TFunc<string, Boolean>);
    /// <summary>Stichprobe: ASample der AFileCount Dateien werden trotz Treffer im Cache geprüft und
    /// verglichen.</summary>
    procedure SetSample(ASample, AFileCount: Integer);
    /// <summary>Laufschlüssel aus Server, Einstellungen, Bibliotheks-Units (AKeys) und Projektdateien unter ARun.Root;
    /// AProjectKey: Stand der Projekt-Units und der Quelldateien unter ARun.Root.</summary>
    class function RunKeys(AKeys: TLinterFindingsKeys; const ARun: TLinterFindingsCacheRun;
      out AProjectKey: string): string; static;
    /// <summary>Schlüssel der Datei AFileName mit dem Inhalt AText.</summary>
    function UnitKey(const AFileName, AText: string): string;
    /// <summary>Die Befunde projektweiter Regeln aus AFindings bzw. (AProject = False) die übrigen.</summary>
    function PartOf(const AFindings: TArray<TRuleFinding>; AProject: Boolean): TArray<TRuleFinding>;
  public
    destructor Destroy; override;
    /// <summary>Cache des Laufs oder nil, wenn er aus ist (--no-findings-cache, check.cache, ohne Index).
    /// </summary>
    class function Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
      const ARun: TLinterFindingsCacheRun): TLinterFindingsCache; static;
    /// <summary>True, wenn der Cache Befunde der Datei AFileName halten darf; False für ein Programm, dessen Befunde
    /// auch vom Netz abhängen.</summary>
    function Covers(const AFileName: string): Boolean;
    /// <summary>Befunde und Bereiche der Datei AFileName (relativ APath) mit dem Inhalt AText aus dem Cache und was
    /// sie taugen. Threadsicher.</summary>
    function Lookup(const APath, AFileName, AText: string; out AFindings: TArray<TRuleFinding>;
      out AScopes: TFindingScopes): TFindingsCacheHit;
    /// <summary>True, wenn bei UnitOnly die projektweiten Regeln allein neu rechnen dürfen: AText enthält keine
    /// Unterdrückung (lsp-ignore, /ignore), deren Wirkung von ihnen abhängen könnte.</summary>
    class function RechecksAlone(const AText: string): Boolean; static;
    /// <summary>True, wenn AFresh (Befunde der projektweiten Regeln) denen in ACached gleicht.</summary>
    function SameProjectFindings(const ACached, AFresh: TArray<TRuleFinding>): Boolean;
    /// <summary>True, wenn die Datei AIndex trotz Treffer neu geprüft wird (--verify-findings-cache). Threadsicher.
    /// </summary>
    function Verifies(AIndex: Integer): Boolean;
    /// <summary>Nimmt das Ergebnis der Datei AFileName (relativ APath) mit dem Inhalt AText zum jetzigen Stand des
    /// Projekts auf. Threadsicher.</summary>
    procedure Store(const APath, AFileName, AText: string; const AFindings: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <summary>Vergleicht den Treffer ACached (Art AHit; bei UnitOnly nur die unit-lokalen Befunde) mit dem frischen
    /// Ergebnis AFresh; eine Abweichung wird vermerkt. Nimmt das frische Ergebnis auf. Threadsicher.</summary>
    procedure Compare(const APath, AFileName, AText: string; AHit: TFindingsCacheHit;
      const ACached, AFresh: TArray<TRuleFinding>; const AScopes: TFindingScopes);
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
  Atlas.Common.Findings.Suppressions,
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
  /// <summary>Schnellbefehl, der eine Regel in der nächsten Zeile unterdrückt (slash-command, #297).</summary>
  cSlashIgnore = '/ignore';

{$SCOPEDENUMS OFF}

/// <summary>Stand der Delphi-Dateien unter AFolder, ohne versteckte Ordner (.git, .svn) und ohne __history:
/// Projektdateien nach AProjectFiles, Quelldateien nach ASources.</summary>
procedure AddFolderStamps(const AFolder, ARoot: string; AProjectFiles, ASources: TStrings);
var
  mName: string;
begin
  for mName in TDirectory.GetFiles(AFolder) do
  begin
    if MatchText(ExtractFileExt(mName), cProjectExtensions) or MatchText(ExtractFileName(mName), cStampedNames) then
    begin
      AProjectFiles.Add(ExtractRelativePath(ARoot, mName) + '|' + TLinterFindingsKeys.DiskStamp(mName));
    end
    else if MatchText(ExtractFileExt(mName), cSourceExtensions) then
    begin
      ASources.Add(ExtractRelativePath(ARoot, mName) + '|' + TLinterFindingsKeys.DiskStamp(mName));
    end;
  end;
  for mName in TDirectory.GetDirectories(AFolder) do
  begin
    if not StartsStr('.', ExtractFileName(mName)) and not StartsText('__', ExtractFileName(mName)) then
    begin
      AddFolderStamps(mName, ARoot, AProjectFiles, ASources);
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

constructor TLinterFindingsCache.Create(const ARunKey, AProjectKey, AFileName: string; AKeys: TLinterFindingsKeys;
  AWrites: Boolean; const AIsProjectRule: TFunc<string, Boolean>);
begin
  inherited Create;
  FCache := TFindingsCache.Create(ARunKey);
  FKeys := AKeys;
  FProjectKey := AProjectKey;
  FIsProjectRule := AIsProjectRule;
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
  out AProjectKey: string): string;
var
  mParts, mSources: TStringList;
begin
  mParts := TStringList.Create;
  mSources := TStringList.Create;
  try
    AddServer(ARun, mParts);
    mParts.Add('library|' + AKeys.LibraryKey);
    mSources.Add('units|' + AKeys.ProjectKey);
    if (ARun.Root <> '') and TDirectory.Exists(ARun.Root) then
    begin
      AddFolderStamps(ExcludeTrailingPathDelimiter(ARun.Root), IncludeTrailingPathDelimiter(ARun.Root), mParts,
        mSources);
    end;
    // Die Reihenfolge der Ordnerliste ist nicht zugesichert.
    mParts.Sort;
    mSources.Sort;
    Result := THashSHA2.GetHashString(mParts.Text);
    AProjectKey := THashSHA2.GetHashString(mSources.Text);
  finally
    mSources.Free;
    mParts.Free;
  end;
end;

class function TLinterFindingsCache.Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
  const ARun: TLinterFindingsCacheRun): TLinterFindingsCache;
var
  mIndexFile, mRunKey, mProjectKey: string;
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
    mRunKey := RunKeys(mKeys, ARun, mProjectKey);
  except
    mKeys.Free;
    raise;
  end;
  Result := TLinterFindingsCache.Create(mRunKey, mProjectKey, TFindingsCache.FileBeside(mIndexFile), mKeys,
    AGroup.Main.Cache.Writes, ARun.IsProjectRule);
  Result.SetSample(AOptions.VerifyFindingsCache, ARun.FileCount);
  Result.FComparesComponents := ARun.Settings.SbomVulnerabilities <> TSbomVulnerabilitySource.Off;
end;

function TLinterFindingsCache.Covers(const AFileName: string): Boolean;
begin
  Result := not FComparesComponents or not SameText(ExtractFileExt(AFileName), cProgramExtension);
end;

function TLinterFindingsCache.UnitKey(const AFileName, AText: string): string;
begin
  Result := FKeys.UnitKey(AFileName, AText);
end;

function TLinterFindingsCache.PartOf(const AFindings: TArray<TRuleFinding>; AProject: Boolean): TArray<TRuleFinding>;
var
  mFinding: TRuleFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    // Ohne Angabe gilt jede Regel als projektweit: Dann rechnet bei UnitOnly alles neu.
    if (not Assigned(FIsProjectRule) or FIsProjectRule(mFinding.RuleId)) = AProject then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

function TLinterFindingsCache.Lookup(const APath, AFileName, AText: string; out AFindings: TArray<TRuleFinding>;
  out AScopes: TFindingScopes): TFindingsCacheHit;
var
  mProjectKey: string;
begin
  Result := TFindingsCacheHit.None;
  if FCache.TryGet(APath, UnitKey(AFileName, AText), AFindings, AScopes, mProjectKey) then
  begin
    Result := TFindingsCacheHit.UnitOnly;
    if mProjectKey = FProjectKey then
    begin
      Result := TFindingsCacheHit.Complete;
    end;
  end;
end;

class function TLinterFindingsCache.RechecksAlone(const AText: string): Boolean;
begin
  Result := not ContainsText(AText, TSuppressions.LineMarker) and not ContainsText(AText, TSuppressions.FileMarker) and
    not ContainsText(AText, cSlashIgnore);
end;

function TLinterFindingsCache.SameProjectFindings(const ACached, AFresh: TArray<TRuleFinding>): Boolean;
var
  mCached: TArray<TRuleFinding>;
begin
  mCached := PartOf(ACached, True);
  // Meist gleich und in derselben Reihenfolge: Feldvergleich statt JSON (Teil 3); sonst ohne Reihenfolge.
  Result := TFindingsJson.SameInOrder(mCached, AFresh) or (Length(TFindingsJson.Differences(mCached, AFresh)) = 0);
end;

function TLinterFindingsCache.Verifies(AIndex: Integer): Boolean;
begin
  Result := (FVerifyLeft > 0) and (AIndex mod FVerifyStep = 0) and (TInterlocked.Decrement(FVerifyLeft) >= 0);
end;

procedure TLinterFindingsCache.Store(const APath, AFileName, AText: string; const AFindings: TArray<TRuleFinding>;
  const AScopes: TFindingScopes);
begin
  FCache.Put(APath, UnitKey(AFileName, AText), FProjectKey, AFindings, AScopes);
end;

procedure TLinterFindingsCache.Compare(const APath, AFileName, AText: string; AHit: TFindingsCacheHit;
  const ACached, AFresh: TArray<TRuleFinding>; const AScopes: TFindingScopes);
var
  mDifferences: TArray<string>;
begin
  Store(APath, AFileName, AText, AFresh, AScopes);
  // Bei UnitOnly dürfen die projektweiten Befunde abweichen: Das Projekt hat sich seitdem geändert.
  if AHit = TFindingsCacheHit.UnitOnly then
  begin
    mDifferences := TFindingsJson.Differences(PartOf(ACached, False), PartOf(AFresh, False));
  end
  else
  begin
    mDifferences := TFindingsJson.Differences(ACached, AFresh);
  end;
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
