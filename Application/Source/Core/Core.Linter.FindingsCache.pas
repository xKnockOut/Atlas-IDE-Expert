/// <summary>Befund-Cache für --check: übernimmt die Befunde einer Datei aus dem letzten Lauf bei gleichem
/// Inhalt.</summary>
/// <remarks>
/// Host-Rolle Core: Befund-Cache für --check (#3957, Teil 1). Der Lauf übernimmt die Befunde einer Datei aus dem
/// letzten Lauf, wenn ihr Inhalt und der Laufschlüssel gleich sind (Atlas.Common.Checks.FindingsCache).
///
/// Laufschlüssel: alles, was eine Regel außerhalb der geprüften Datei lesen kann:
/// - Server: Version, Größe und Zeitstempel des Programms (ein neuer Bau mit gleicher Version zählt als anderer
///   Server), Sprache der Meldungen, installierte Delphi-Versionen;
/// - Einstellungen: Text der globalen settings.json und der geltenden atlas.json, Regelprofil des Laufs;
/// - Projekt: je Unit des Symbolindex Datei, Inhalts-Hash, Schlüssel der bedingten Symbole und Include-Dateien
///   mit Zeitstempel; dazu Größe und Zeitstempel aller Delphi-Dateien unter dem Ziel (.pas, .inc, .dpr, .dpk,
///   .dproj, .groupproj, .dfm, .fmx, .optset) sowie atlas.json und .editorconfig.
/// Bewusst grob (Teil 1): Ändert sich eine Datei des Projekts, prüft der Lauf alles neu. Die Baseline steht nicht
/// im Schlüssel, weil der Cache die Befunde vor der Baseline hält.
/// An nur ohne --no-findings-cache, mit check.cache und mit Index (der Cache liegt neben dem Index-Cache).
/// Schreiben nur, wenn dieser Prozess die Sperre des Index-Caches hält; die anderen lesen nur.
/// --verify-findings-cache: eine gleichmäßig verteilte Stichprobe der Dateien prüft trotz Treffer neu; jede
/// Abweichung (Regel und Zeile) steht auf stderr, der Lauf nimmt das frische Ergebnis und endet mit mindestens 1.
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
  Core.WorkspaceGroup;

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
  end;

  TLinterFindingsCache = class
  private
    FCache: TFindingsCache;
    FFileName: string;
    FWrites: Boolean;
    FVerifyStep: Integer;
    FVerifyLeft: Integer;
    FDeviations: TList<string>;
    /// <summary>Cache zum Laufschlüssel ARunKey aus der Datei AFileName; AWrites: am Ende zurückschreiben.</summary>
    constructor Create(const ARunKey, AFileName: string; AWrites: Boolean);
    /// <summary>Stichprobe: ASample der AFileCount Dateien werden trotz Treffer im Cache geprüft und
    /// verglichen.</summary>
    procedure SetSample(ASample, AFileCount: Integer);
    /// <summary>Laufschlüssel aus Server, Einstellungen, Index von AGroup und den Dateien unter ARun.Root.
    /// </summary>
    class function RunKey(AGroup: TCoreWorkspaceGroup; const ARun: TLinterFindingsCacheRun): string; static;
  public
    destructor Destroy; override;
    /// <summary>Cache des Laufs oder nil, wenn er aus ist (--no-findings-cache, check.cache, ohne Index).
    /// </summary>
    class function Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
      const ARun: TLinterFindingsCacheRun): TLinterFindingsCache; static;
    /// <summary>Befunde und Bereiche der Datei APath mit dem Inhalt AText aus dem Cache. Threadsicher.</summary>
    function Lookup(const APath, AText: string; out AFindings: TArray<TRuleFinding>;
      out AScopes: TFindingScopes): Boolean;
    /// <summary>True, wenn die Datei AIndex trotz Treffer neu geprüft wird (--verify-findings-cache). Threadsicher.
    /// </summary>
    function Verifies(AIndex: Integer): Boolean;
    /// <summary>Nimmt das Ergebnis der Datei APath mit dem Inhalt AText auf. Threadsicher.</summary>
    procedure Store(const APath, AText: string; const AFindings: TArray<TRuleFinding>; const AScopes: TFindingScopes);
    /// <summary>Vergleicht den Treffer ACached mit dem frischen Ergebnis AFresh; eine Abweichung wird vermerkt und
    /// das frische Ergebnis aufgenommen. Threadsicher.</summary>
    procedure Compare(const APath, AText: string; const ACached, AFresh: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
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

  /// <summary>Endungen der Dateien unter dem Ziel, deren Stand im Laufschlüssel steht.</summary>
  cStampedExtensions: array[0..8] of string = ('.pas', '.inc', '.dpr', '.dpk', '.dproj', '.groupproj', '.dfm',
    '.fmx', '.optset');
  /// <summary>Dateinamen unter dem Ziel, deren Stand im Laufschlüssel steht.</summary>
  cStampedNames: array[0..1] of string = ('atlas.json', '.editorconfig');

{$SCOPEDENUMS OFF}

function FileStampText(const AFileName: string): string;
begin
  Result := '';
  if TFile.Exists(AFileName) then
  begin
    Result := Format('%d|%s', [TFile.GetSize(AFileName),
      FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(AFileName))]);
  end;
end;

function IsStamped(const AFileName: string): Boolean;
begin
  Result := MatchText(ExtractFileExt(AFileName), cStampedExtensions) or
    MatchText(ExtractFileName(AFileName), cStampedNames);
end;

/// <summary>Stand der Delphi-Dateien unter AFolder, ohne versteckte Ordner (.git, .svn) und ohne __history.
/// </summary>
procedure AddFolderStamps(const AFolder, ARoot: string; AParts: TStrings);
var
  mName: string;
begin
  for mName in TDirectory.GetFiles(AFolder) do
  begin
    if IsStamped(mName) then
    begin
      AParts.Add(ExtractRelativePath(ARoot, mName) + '|' + FileStampText(mName));
    end;
  end;
  for mName in TDirectory.GetDirectories(AFolder) do
  begin
    if not StartsStr('.', ExtractFileName(mName)) and not StartsText('__', ExtractFileName(mName)) then
    begin
      AddFolderStamps(mName, ARoot, AParts);
    end;
  end;
end;

procedure AddIndexUnits(AGroup: TCoreWorkspaceGroup; AParts: TStrings);
var
  mUnit: TUnitIndex;
  mIndex: Integer;
begin
  for mUnit in AGroup.Index.Units do
  begin
    // Ohne DefinesKey und Art: Seit #3983 folgen beide fest aus den Projekten der Gruppe und deren Defines,
    // unabhängig von Reihenfolge und Threads der Aufbauten (Projekt-Unit vor Bibliotheksfassung, bei gleicher
    // Art der kleinste Schlüssel, eingetragen über ISymbolIndex.AddUnitUnless). Projekte und Defines stehen in
    // .dproj/.optset/atlas.json, die der Schlüssel schon stempelt; DefinesKey brächte nichts Neues dazu.
    AParts.Add(mUnit.FileName + '|' + mUnit.Hash);
    for mIndex := 0 to High(mUnit.Includes) do
    begin
      AParts.Add(mUnit.Includes[mIndex] + '|' + FileStampText(mUnit.Includes[mIndex]));
    end;
  end;
end;

/// <summary>Server und Einstellungen des Laufs.</summary>
procedure AddServer(const ARun: TLinterFindingsCacheRun; AParts: TStrings);
var
  mConfigText: string;
begin
  AParts.Add('format|' + IntToStr(TFindingsCache.cFormatVersion));
  AParts.Add('version|' + TAtlasVersion.cVersion + '|' + FileStampText(ParamStr(0)));
  AParts.Add('language|' + TAtlasLocale.Code(TAtlasLocale.Language));
  AParts.Add('delphi|' + string.Join(',', ARun.InstalledVersions));
  AParts.Add('profile|' + ARun.Settings.Profile);
  AParts.Add('global|' + THashSHA2.GetHashString(TCoreBootstrap.LoadGlobalSettings(nil)));
  mConfigText := '';
  TCoreBootstrap.ReadSourceText(TLinterSettings.ConfigFileOf(ARun.ConfigRoot), mConfigText);
  AParts.Add('config|' + THashSHA2.GetHashString(mConfigText));
end;

{ TLinterFindingsCache }

constructor TLinterFindingsCache.Create(const ARunKey, AFileName: string; AWrites: Boolean);
begin
  inherited Create;
  FCache := TFindingsCache.Create(ARunKey);
  FFileName := AFileName;
  FWrites := AWrites;
  FDeviations := TList<string>.Create;
  FCache.Load(FFileName);
end;

destructor TLinterFindingsCache.Destroy;
begin
  FDeviations.Free;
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

class function TLinterFindingsCache.RunKey(AGroup: TCoreWorkspaceGroup; const ARun: TLinterFindingsCacheRun): string;
var
  mParts: TStringList;
begin
  mParts := TStringList.Create;
  try
    AddServer(ARun, mParts);
    AddIndexUnits(AGroup, mParts);
    if (ARun.Root <> '') and TDirectory.Exists(ARun.Root) then
    begin
      AddFolderStamps(ExcludeTrailingPathDelimiter(ARun.Root), IncludeTrailingPathDelimiter(ARun.Root), mParts);
    end;
    // Reihenfolge des Index und der Ordnerliste ist nicht zugesichert.
    mParts.Sort;
    Result := THashSHA2.GetHashString(mParts.Text);
  finally
    mParts.Free;
  end;
end;

class function TLinterFindingsCache.Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
  const ARun: TLinterFindingsCacheRun): TLinterFindingsCache;
var
  mIndexFile: string;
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
  Result := TLinterFindingsCache.Create(RunKey(AGroup, ARun), TFindingsCache.FileBeside(mIndexFile),
    AGroup.Main.Cache.Writes);
  Result.SetSample(AOptions.VerifyFindingsCache, ARun.FileCount);
end;

function TLinterFindingsCache.Lookup(const APath, AText: string; out AFindings: TArray<TRuleFinding>;
  out AScopes: TFindingScopes): Boolean;
begin
  Result := FCache.TryGet(APath, TFindingsCache.KeyOf(AText), AFindings, AScopes);
end;

function TLinterFindingsCache.Verifies(AIndex: Integer): Boolean;
begin
  Result := (FVerifyLeft > 0) and (AIndex mod FVerifyStep = 0) and (TInterlocked.Decrement(FVerifyLeft) >= 0);
end;

procedure TLinterFindingsCache.Store(const APath, AText: string; const AFindings: TArray<TRuleFinding>;
  const AScopes: TFindingScopes);
begin
  FCache.Put(APath, TFindingsCache.KeyOf(AText), AFindings, AScopes);
end;

procedure TLinterFindingsCache.Compare(const APath, AText: string; const ACached, AFresh: TArray<TRuleFinding>;
  const AScopes: TFindingScopes);
var
  mDifferences: TArray<string>;
begin
  mDifferences := TFindingsJson.Differences(ACached, AFresh);
  if Length(mDifferences) = 0 then
  begin
    Exit;
  end;
  Store(APath, AText, AFresh, AScopes);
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
