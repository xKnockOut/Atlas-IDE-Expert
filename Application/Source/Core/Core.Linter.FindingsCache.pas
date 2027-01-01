/// <summary>Befund-Cache für --check: übernimmt die Befunde einer Datei aus dem letzten Lauf, solange ihre Eingaben
/// gleich sind.</summary>
/// <remarks>
/// Host-Rolle Core: Befund-Cache für --check (#3957). Laufschlüssel, Stand und Treffer in Core.FindingsCache; hier, was
/// nur der Lauf über die Kommandozeile hat: seine Einstellungen (Text der globalen settings.json und der geltenden
/// atlas.json, Regelprofil, installierte Delphi-Versionen), sein Ziel und die Stichprobe.
/// Das Ziel zählt, weil der Lauf die Dateien einer .dproj mit deren Defines und Suchpfaden prüft, die eines Ordners und
/// eine einzelne Datei ohne; der Stammordner und damit die Cache-Datei sind oft dieselben.
/// Jeder Laufschlüssel hat seine eigene Cache-Datei: Ein Commit-Hook über eine einzelne Datei, ein Unterordner oder ein
/// anderes Profil verwirft den Cache des ganzen Projekts nicht. Alte räumt TFindingsCache.Save auf.
/// Die Baseline steht nicht im Schlüssel, weil der Cache die Befunde vor der Baseline hält.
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
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Diagnostics.CheckCache,
  Core.CommandLine,
  Core.FindingsCache,
  Core.FindingsCache.Stamps,
  Core.WorkspaceGroup,
  Atlas.Common.Documents.Contract;

type
  /// <summary>Was der Laufschlüssel außer dem Index braucht.</summary>
  TLinterFindingsCacheRun = record
    /// <summary>Ordner, für den die atlas.json gesucht wird.</summary>
    ConfigRoot: string;
    /// <summary>Wurzel der geprüften Dateien.</summary>
    Root: string;
    Settings: TServerSettings;
    InstalledVersions: TArray<string>;
    /// <summary>Vorgabe-Codepage je Ordner zum Lesen der Quelltexte.</summary>
    Encodings: IFileEncodings;
    /// <summary>Zahl der geprüften Dateien (Abstand der Stichprobe).</summary>
    FileCount: Integer;
    /// <summary>Reichweite der Regeln (Rules.Internals.Scopes); nil = jede Regel liest fremde Rümpfe.</summary>
    ReachOf: TRuleReachOf;
  end;

  TLinterFindingsCache = class
  private
    FCache: ICoreFindingsCache;
    FState: ICoreFindingsState;
    /// <summary>Dateistände des Laufs und die Datei, in der sie der nächste findet.</summary>
    FStamps: ICoreContentStamps;
    FStampsFile: string;
    FReachOf: TRuleReachOf;
    FWrites: Boolean;
    FVerifyStep: Integer;
    FVerifyLeft: Integer;
    FDeviations: TList<string>;
    /// <summary>Cache zum Lauf ARun über die Gruppe AGroup neben dem Index-Cache AIndexFile; ATarget: Ziel des Laufs.
    /// </summary>
    constructor Create(const AIndexFile, ATarget: string; AGroup: TCoreWorkspaceGroup;
      const ARun: TLinterFindingsCacheRun);
    /// <summary>Stichprobe: ASample der AFileCount Dateien werden trotz Treffer im Cache geprüft und
    /// verglichen.</summary>
    procedure SetSample(ASample, AFileCount: Integer);
    /// <summary>Stand von Server, Einstellungen, Ziel ATarget, Projekten und Index der Gruppe und Dateien unter
    /// ARun.Root; AStamps: Stand der Dateien.</summary>
    class function StateOf(const ATarget: string; AGroup: TCoreWorkspaceGroup; const ARun: TLinterFindingsCacheRun;
      const AStamps: ICoreContentStamps): ICoreFindingsState; static;
  public
    destructor Destroy; override;
    /// <summary>Cache des Laufs oder nil, wenn er aus ist (--no-findings-cache, check.cache, ohne Index).
    /// </summary>
    class function Open(const AOptions: TCommandLineOptions; AGroup: TCoreWorkspaceGroup;
      const ARun: TLinterFindingsCacheRun): TLinterFindingsCache; static;
    /// <summary>True, wenn der Cache Befunde der Datei AFileName mit dem Inhalt AText halten darf
    /// (ICoreFindingsState.Covers). Threadsicher.</summary>
    function Covers(const AFileName, AText: string): Boolean;
    /// <summary>Was der Cache zur Datei AFileName (relativ APath) mit dem Inhalt AText weiß. Threadsicher.</summary>
    function Lookup(const APath, AFileName, AText: string): TCoreFindingsLookup;
    /// <summary>True, wenn die Befunde aus ALookup noch gelten, sofort oder nachdem ARun die betroffenen Regeln neu
    /// gerechnet hat; der Eintrag gilt dann zum jetzigen Stand. AResult nennt, was geschah. Threadsicher.</summary>
    function Reuses(const APath, AText: string; const ALookup: TCoreFindingsLookup;
      const ARun: TFindingsRun; out AResult: TCheckCacheResult): Boolean;
    /// <summary>True, wenn die Datei AIndex mit dem Inhalt AText trotz des Treffers ALookup neu geprüft wird
    /// (--verify-findings-cache). Hat sich das Projekt geändert, zählt eine Datei mit Unterdrückungen nicht zur
    /// Stichprobe: Ob eine Unterdrückung wirkt, hängt auch von projektweiten Regeln ab, und der Lauf prüft sie dann
    /// ohnehin ganz. Threadsicher.</summary>
    function Verifies(AIndex: Integer; const ALookup: TCoreFindingsLookup; const AText: string): Boolean;
    /// <summary>Nimmt das Ergebnis der Datei APath zum Stand aus ALookup auf. Threadsicher.</summary>
    procedure Store(const APath: string; const ALookup: TCoreFindingsLookup; const AFindings: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <summary>Vergleicht den Treffer ALookup mit dem frischen Ergebnis AFresh, ohne die Befunde der Regeln, die bei
    /// ihm ohnehin neu rechnen; eine Abweichung wird vermerkt. Nimmt das frische Ergebnis auf. Threadsicher.
    /// </summary>
    procedure Compare(const APath: string; const ALookup: TCoreFindingsLookup; const AFresh: TArray<TRuleFinding>;
      const AScopes: TFindingScopes);
    /// <summary>Schreibt den Cache (nur mit Sperre) und meldet die Abweichungen auf stderr; liefert ihre Zahl.
    /// </summary>
    function Finish: Integer;
  end;

implementation

uses
  System.IOUtils,
  System.Hash,
  System.SyncObjs,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Checks.FindingsCache,
  Atlas.Common.Checks.FindingsJson,
  Atlas.Common.Checks.FindingsReuse,
  Core.Bootstrap,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Workspace,
  Atlas.Common.Sbom.Contract,
  Atlas.Common.Sbom.Settings;

{$SCOPEDENUMS ON}

type
  TFindingsCacheText = (Deviation, Summary);

const
  cTexts: array[TFindingsCacheText] of TAtlasText = (
    (De: 'Befund-Cache weicht ab: %s: %s'; En: 'Findings cache differs: %s: %s'),
    (De: 'Befund-Cache: %d Abweichung(en) in der Stichprobe; der Lauf verwendet die neu geprüften Befunde';
     En: 'Findings cache: %d difference(s) in the sample; the run uses the freshly checked findings'));

{$SCOPEDENUMS OFF}

/// <summary>Einstellungen des Laufs für den Laufschlüssel.</summary>
procedure AddSettings(const ARun: TLinterFindingsCacheRun; AInputs: TCoreFindingsInputs);
var
  mConfigText: string;
begin
  AInputs.AddRunLine('delphi', string.Join(',', ARun.InstalledVersions));
  AInputs.AddRunLine('profile', ARun.Settings.Profile);
  AInputs.AddRunLine('global', THashSHA2.GetHashString(TCoreBootstrap.LoadGlobalSettings(nil)));
  mConfigText := '';
  TCoreBootstrap.ReadSourceText(TLinterSettings.ConfigFileOf(ARun.ConfigRoot), ARun.Encodings, mConfigText);
  AInputs.AddRunLine('config', THashSHA2.GetHashString(mConfigText));
end;

/// <summary>Womit der Lauf die Dateien von ATarget prüft: die Projektdatei, sonst ob es ein Ordner oder eine Datei
/// ist. Der Name einer einzelnen Datei zählt nicht: Ihre Prüfung hängt nicht davon ab, welche es ist.</summary>
function TargetKind(const ATarget: string): string;
begin
  if TDirectory.Exists(ATarget) then
  begin
    Result := 'folder';
  end
  else if SameText(ExtractFileExt(ATarget), '.dproj') then
  begin
    Result := 'project|' + TPath.GetFullPath(ATarget);
  end
  else
  begin
    Result := 'file';
  end;
end;

{ TLinterFindingsCache }

constructor TLinterFindingsCache.Create(const AIndexFile, ATarget: string; AGroup: TCoreWorkspaceGroup;
  const ARun: TLinterFindingsCacheRun);
begin
  inherited Create;
  FStampsFile := TCoreContentStamps.FileBeside(AIndexFile);
  FStamps := TCoreContentStamps.Create(FStampsFile);
  FState := StateOf(ATarget, AGroup, ARun, FStamps);
  FCache := TCoreFindingsCache.Create(TFindingsCache.FileBeside(AIndexFile, FState.RunKey), FState.RunKey,
    ARun.ReachOf);
  FReachOf := ARun.ReachOf;
  FWrites := AGroup.Main.Cache.Writes;
  FDeviations := TList<string>.Create;
end;

destructor TLinterFindingsCache.Destroy;
begin
  FDeviations.Free;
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

class function TLinterFindingsCache.StateOf(const ATarget: string; AGroup: TCoreWorkspaceGroup;
  const ARun: TLinterFindingsCacheRun; const AStamps: ICoreContentStamps): ICoreFindingsState;
var
  mInputs: TCoreFindingsInputs;
  mEncodings: IFileEncodings;
  mWorkspace: TCoreWorkspace;
begin
  // Ohne DefinesKey und Art der Units des Index: Seit #3983 folgen beide fest aus den Projekten der Gruppe und deren
  // Defines, und die nimmt AddWorkspace auf.
  mEncodings := ARun.Encodings;
  mInputs := TCoreFindingsInputs.Create(AGroup.Index.Units, AGroup.Main.State.Namespaces,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(AFileName, mEncodings, AText);
    end, AStamps);
  try
    AddSettings(ARun, mInputs);
    mInputs.AddRunLine('target', TargetKind(ATarget));
    mInputs.ComparesComponents := TSbomSettings.From(ARun.Settings).Vulnerabilities <> TSbomVulnerabilitySource.Off;
    mInputs.AddFolder(ARun.Root);
    for mWorkspace in AGroup.Workspaces do
    begin
      mInputs.AddWorkspace(TCoreFindingsWorkspace.OfWorkspace(mWorkspace));
    end;
    Result := mInputs.State;
  finally
    mInputs.Free;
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
  Result := TLinterFindingsCache.Create(mIndexFile, AOptions.CheckTarget, AGroup, ARun);
  Result.SetSample(AOptions.VerifyFindingsCache, ARun.FileCount);
end;

function TLinterFindingsCache.Covers(const AFileName, AText: string): Boolean;
begin
  Result := FState.Covers(AFileName, AText);
end;

function TLinterFindingsCache.Lookup(const APath, AFileName, AText: string): TCoreFindingsLookup;
begin
  Result := FCache.Lookup(FState, APath, AFileName, AText);
end;

function TLinterFindingsCache.Reuses(const APath, AText: string; const ALookup: TCoreFindingsLookup;
  const ARun: TFindingsRun; out AResult: TCheckCacheResult): Boolean;
begin
  Result := FCache.Reuses(ALookup, AText, ARun, AResult);
  if Result and (ALookup.Hit <> TFindingsCacheHit.Complete) then
  begin
    FCache.Store(APath, ALookup, ALookup.Findings, ALookup.Scopes);
  end;
end;

function TLinterFindingsCache.Verifies(AIndex: Integer; const ALookup: TCoreFindingsLookup;
  const AText: string): Boolean;
begin
  Result := (ALookup.Hit = TFindingsCacheHit.Complete) or ((ALookup.Hit <> TFindingsCacheHit.None) and
    TFindingsReuse.RechecksAlone(AText));
  Result := Result and (FVerifyLeft > 0) and (AIndex mod FVerifyStep = 0) and
    (TInterlocked.Decrement(FVerifyLeft) >= 0);
end;

procedure TLinterFindingsCache.Store(const APath: string; const ALookup: TCoreFindingsLookup;
  const AFindings: TArray<TRuleFinding>; const AScopes: TFindingScopes);
begin
  FCache.Store(APath, ALookup, AFindings, AScopes);
end;

procedure TLinterFindingsCache.Compare(const APath: string; const ALookup: TCoreFindingsLookup;
  const AFresh: TArray<TRuleFinding>; const AScopes: TFindingScopes);
var
  mDifferences: TArray<string>;
begin
  Store(APath, ALookup, AFresh, AScopes);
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
    FCache.Save;
    FStamps.Save(FStampsFile);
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
