/// <summary>--check-ci und check_ci: meldet lokal in einem Aufruf, was die Prüf-Jobs der CI melden würden.</summary>
/// <remarks>
/// Host-Rolle Core: --check-ci und das MCP-Werkzeug check_ci (#3854). Meldet lokal in einem Aufruf, was die CI-Jobs
/// "pruefen (k/3)" melden würden: je betroffenem Plugin-Package (Plan in Core.CheckCi.Plan) nur die Treffer außerhalb
/// der Package-Baseline, nach Regel gruppiert mit Datei:Zeile und Lösungshinweis, dazu die Prüfskripte
/// (Tools/Check-*.ps1), die der Aufrufer für die Art der Änderungen noch ausführen soll. Atlas führt die Skripte
/// nicht aus und setzt PowerShell nicht voraus.
///
/// Jedes Package prüft ein eigener Prozess desselben Servers wie Tools/Linux/Check-PluginPackages.sh:
///   AtlasServer --check Packages/&lt;P&gt;/&lt;P&gt;.dproj --format json --fail-on never [--index-cache
///   &lt;Ordner&gt;]
/// Die Packages laufen nacheinander (ein Lauf braucht viel Speicher). Die Änderungen kommen aus Git:
///   git rev-parse --show-toplevel                  Wurzel
///   git merge-base HEAD &lt;Integrationsbranch&gt;       Vorgabe für --since (origin/main-merging, main-merging, main)
///   git rev-parse --verify --quiet &lt;Stand&gt;^{commit}   prüft ein angegebenes --since, bevor es an git diff geht
///   git diff --name-status --no-renames &lt;Stand&gt; --    geänderte Dateien samt Arbeitsverzeichnis; umbenannte als
///                                                  gelöscht und neu
///   git ls-files --others --exclude-standard       neue, nicht versionierte Dateien
///   git show &lt;Stand&gt;:&lt;Pfad&gt;                        alte Fassung geänderter Quelldateien (uses-Klausel)
/// Dazu die geänderten erzeugten Dateien (#3855) aus Tools/CI/generated-files.json, die die CI auf Prepare/**
/// selbst schreibt und an denen Tools/Check-GeneratedUntouched.ps1 einen Pull Request scheitern lässt; gemischte
/// Dateien (README.md, von Hand gepflegt mit erzeugten Regelzahlen) nur, wenn sich allein diese Zahlen unterscheiden.
/// Exit-Code: 0 ohne neue Treffer, 1 mit neuen Treffern oder geänderten erzeugten Dateien (die CI würde scheitern),
/// 3 bei Fehlern.</remarks>
unit Core.CheckCi;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Core.CommandLine,
  Core.CheckCi.Plan;

type
  /// <summary>git mit AArgs im Ordner ARoot; False, wenn git fehlt oder scheitert (AOutput dann der Grund).</summary>
  TCheckCiGit = reference to function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string):
    Boolean;
  /// <summary>Prüft AProject wie --check --format json; AJson die Ausgabe, sonst False mit AError.</summary>
  TCheckCiCheck = reference to function(const AProject: string; out AJson, AError: string): Boolean;

  /// <summary>Was check-ci von außen braucht.</summary>
  TCheckCiHost = record
    Git: TCheckCiGit;
    Check: TCheckCiCheck;
  end;

  /// <summary>Aufruf: Ordner im Repository, Vergleichsstand und Auswahl der Packages.</summary>
  TCheckCiRequest = record
    /// <summary>Ordner im Repository; die Wurzel kommt von Git.</summary>
    Folder: string;
    /// <summary>Vergleichsstand; '' = Abzweig vom Integrationsbranch.</summary>
    Since: string;
    /// <summary>Nur diese Plugin-Packages (Name wie Atlas.IDE.Designer); nil = alle.</summary>
    Packages: TArray<string>;
  end;

  /// <summary>Ein neuer Treffer.</summary>
  TCheckCiFinding = record
    /// <summary>Pfad relativ zur Wurzel des Repositorys, mit "/".</summary>
    Path: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    Rule: string;
    Message: string;
  end;

  /// <summary>Ergebnis eines Packages.</summary>
  TCheckCiPackage = record
    Name: string;
    /// <summary>Neue Treffer, nach Regel, Pfad und Zeile sortiert.</summary>
    Findings: TArray<TCheckCiFinding>;
    /// <summary>Treffer in Dateien, die die Änderung nicht berührt (zählen erst nach dem Merge).</summary>
    Ignored: Integer;
    /// <summary>Grund, wenn der Prüflauf scheiterte; '' sonst.</summary>
    Error: string;
  end;

  /// <summary>Gesamtergebnis.</summary>
  TCheckCiResult = record
    /// <summary>Vergleichsstand.</summary>
    Since: string;
    Scope: TCheckCiScope;
    Packages: TArray<TCheckCiPackage>;
    Scripts: TArray<TCheckCiScript>;
    Table: TCheckCiTable;
    /// <summary>Geänderte erzeugte Dateien mit dem Skript, das sie schreibt.</summary>
    Generated: TArray<TCheckCiGenerated>;
    /// <summary>Fehler vor den Prüfläufen (Git, Tabelle); '' sonst.</summary>
    Error: string;
    /// <summary>Zahl der neuen Treffer aller Packages.</summary>
    function NewFindings: Integer;
    /// <summary>Exit-Code: 0, 1 mit neuen Treffern oder geänderten erzeugten Dateien, 3 bei einem Fehler.</summary>
    function ExitCode: Integer;
  end;

  TCheckCi = class
  public
    /// <summary>Vergleichsstand: ASince, sonst der Abzweig vom ersten vorhandenen Integrationsbranch
    /// (origin/main-merging, main-merging, main); False, wenn keiner da ist (AError leer) oder Git den angegebenen
    /// Stand nicht kennt (AError nennt ihn). Ein geprüfter Stand kann git nicht mehr als Option erreichen.</summary>
    class function Base(const AGit: TCheckCiGit; const ARoot, ASince: string; out ABase, AError: string): Boolean;
      static;
    /// <summary>Neue Treffer eines Packages aus der JSON-Ausgabe von --check; zählen nach AScope.</summary>
    class function PackageOf(const AName, AJson: string; const AScope: TCheckCiScope): TCheckCiPackage; static;
    /// <summary>Ermittelt Änderungen, prüft die betroffenen Packages und nennt die Skripte.</summary>
    class function Run(const ARequest: TCheckCiRequest; const AHost: TCheckCiHost): TCheckCiResult; static;
    /// <summary>Bericht als Text in der aktuellen Sprache.</summary>
    class function Text(const AResult: TCheckCiResult): string; static;
    /// <summary>Bericht als JSON mit denselben Angaben.</summary>
    class function Json(const AResult: TCheckCiResult): string; static;
    /// <summary>Host über ARunner: git aus AGit, Prüfläufe mit dem Server AServer (und AIndexCache, '' = Vorgabe).
    /// </summary>
    class function ProcessHost(const ARunner: IAtlasVcsRunner; const AGit, AServer, AIndexCache: string):
      TCheckCiHost; static;
    /// <summary>Startet AExecutable mit AArgs im Ordner AFolder und liefert die Ausgabe als Text; False mit dem
    /// Grund in AOutput, wenn der Prozess nicht lief oder mit Exit-Code ungleich 0 endete (auch --run-corpus).
    /// </summary>
    class function RunText(const ARunner: IAtlasVcsRunner; const AExecutable, AFolder: string;
      const AArgs: TArray<string>; ATimeoutMs: Cardinal; out AOutput: string): Boolean; static;
    /// <summary>Warum der Aufruf ARun von AExecutable gescheitert ist: stderr, ohne den das fehlende Programm oder das
    /// Zeitlimit ATimeoutMs; '' ohne bekannten Grund.</summary>
    class function FailureOf(const ARun: TAtlasVcsRunResult; const AExecutable: string; ATimeoutMs: Cardinal): string;
      static;
    /// <summary>--check-ci: Bericht nach --format (text, json) auf stdout bzw. in --output; Exit-Code wie
    /// TCheckCiResult.ExitCode, 3 bei anderem Format.</summary>
    class function RunCommandLine(const AOptions: TCommandLineOptions; const AHost: TCheckCiHost): Integer; static;
  end;

implementation

uses
  Atlas.Text.Json,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Encoding,
  Atlas.Text.GeneratedFiles,
  Core.Linter.Output;

type
{$SCOPEDENUMS ON}
  TCheckCiText = (Header, AllPackages, PackageLine, Ignored, Failed, Scripts, NoScripts, ResultFailed, ResultClean,
    NoBase, TableUnreadable, Formats, NoRepository, Generated, GeneratedNumbers, GeneratedReset, ResultGenerated,
    UnknownSince, ToolMissing, TimedOut);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCheckCiText] of TAtlasText = (
    (De: 'Geändert seit %s: %d Dateien, %d Packages zu prüfen'; En: 'Changed since %s: %d files, %d packages to check'),
    (De: '%s betrifft alle Packages: alle Treffer zählen'; En: '%s affects all packages: all findings count'),
    (De: '%s: %d neue Treffer'; En: '%s: %d new findings'),
    (De: '  (%d Treffer in nicht geänderten Dateien nicht gewertet; der Lauf nach dem Merge zählt sie)';
    En: '  (%d findings in unchanged files not counted; the run after the merge counts them)'),
    (De: '%s: Prüflauf gescheitert: %s'; En: '%s: check run failed: %s'),
    (De: 'Noch auszuführen:'; En: 'Still to run:'),
    (De: 'Keine Prüfskripte nötig.'; En: 'No check scripts needed.'),
    (De: 'Ergebnis: %d neue Treffer (die CI würde scheitern)'; En: 'Result: %d new findings (CI would fail)'),
    (De: 'Ergebnis: keine neuen Treffer'; En: 'Result: no new findings'),
    (De: 'Kein Vergleichsstand: weder origin/main-merging noch main-merging noch main; --since angeben';
    En: 'No base to compare with: neither origin/main-merging nor main-merging nor main; pass --since'),
    (De: '%s lässt sich nicht lesen: %s'; En: '%s cannot be read: %s'),
    (De: '--check-ci gibt es mit --format text (Standard) oder json';
    En: '--check-ci exists with --format text (default) or json'),
    (De: 'Kein Git-Repository: %s'; En: 'Not a Git repository: %s'),
    (De: 'Erzeugte Dateien geändert (die CI erzeugt sie selbst):';
    En: 'Generated files changed (the CI generates them itself):'),
    (De: '  %s  (nur die Zahlen aus %s)'; En: '  %s  (only the numbers from %s)'),
    (De: '  Zurücksetzen: git checkout %s -- <Dateien>'; En: '  Reset: git checkout %s -- <files>'),
    (De: 'Ergebnis: %d erzeugte Dateien geändert (die CI würde scheitern)';
    En: 'Result: %d generated files changed (CI would fail)'),
    (De: 'Stand nicht gefunden: %s'; En: 'Revision not found: %s'),
    (De: '%s nicht gefunden'; En: '%s not found'),
    (De: '%s lief länger als %d Sekunden und wurde beendet'; En: '%s ran for more than %d seconds and was stopped'));

  cBaseCandidates: array[0..2] of string = ('origin/main-merging', 'main-merging', 'main');

  /// <summary>Zeitlimit eines Prüflaufs je Package (ein großes Package braucht ohne Cache einige Minuten).</summary>
  cCheckTimeoutMs = 30 * 60 * 1000;
  /// <summary>Zeitlimit je Aufruf von git; ein neuer Worktree eines großen Repositorys dauert Minuten.</summary>
  cGitTimeoutMs = 10 * 60 * 1000;

{ TCheckCiResult }

function TCheckCiResult.NewFindings: Integer;
var
  mPackage: TCheckCiPackage;
begin
  Result := 0;
  for mPackage in Packages do
  begin
    Result := Result + Length(mPackage.Findings);
  end;
end;

function TCheckCiResult.ExitCode: Integer;
var
  mPackage: TCheckCiPackage;
begin
  if Error <> '' then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  for mPackage in Packages do
  begin
    if mPackage.Error <> '' then
    begin
      Exit(TFindingsOutput.cExitFailure);
    end;
  end;
  Result := TFindingsOutput.cExitClean;
  if (NewFindings > 0) or (Generated <> nil) then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

{ TCheckCi }

function CompareFindings(const ALeft, ARight: TCheckCiFinding): Integer;
begin
  Result := CompareStr(ALeft.Rule, ARight.Rule);
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Path, ARight.Path);
  end;
  if Result = 0 then
  begin
    Result := ALeft.Line - ARight.Line;
  end;
end;

/// <summary>range.start.line eines Treffers (ab 0); 0 ohne Angabe.</summary>
function LineOf(AFinding: TJSONValue): Integer;
var
  mRange, mStart: TJSONObject;
begin
  Result := 0;
  if AFinding.TryGetValue<TJSONObject>('range', mRange) and mRange.TryGetValue<TJSONObject>('start', mStart) then
  begin
    mStart.TryGetValue<Integer>('line', Result);
  end;
end;

/// <summary>Treffer einer Datei aus der Ausgabe von --check an APackage anhängen bzw. zählen.</summary>
procedure AddFileFindings(var APackage: TCheckCiPackage; AFile: TJSONObject; const AScope: TCheckCiScope);
var
  mPath: string;
  mFindings: TJSONArray;
  mItem: TJSONValue;
  mFinding: TCheckCiFinding;
begin
  if not AFile.TryGetValue<string>('path', mPath) or not AFile.TryGetValue<TJSONArray>('findings', mFindings) then
  begin
    Exit;
  end;
  mPath := 'Packages/' + APackage.Name + '/' + mPath.Replace('\', '/');
  for mItem in mFindings do
  begin
    if not AScope.CountsAll(APackage.Name) and not AScope.IsChanged(mPath) then
    begin
      Inc(APackage.Ignored);
      Continue;
    end;
    mFinding := Default(TCheckCiFinding);
    mFinding.Path := mPath;
    mItem.TryGetValue<string>('rule', mFinding.Rule);
    mItem.TryGetValue<string>('message', mFinding.Message);
    mFinding.Line := LineOf(mItem) + 1;
    APackage.Findings := APackage.Findings + [mFinding];
  end;
end;

class function TCheckCi.PackageOf(const AName, AJson: string; const AScope: TCheckCiScope): TCheckCiPackage;
var
  mRoot: TJSONValue;
  mFiles: TJSONArray;
  mFile: TJSONValue;
begin
  Result := Default(TCheckCiPackage);
  Result.Name := AName;
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    if (mRoot = nil) or not mRoot.TryGetValue<TJSONArray>('files', mFiles) then
    begin
      Result.Error := Copy(AJson, 1, 200);
      Exit;
    end;
    for mFile in mFiles do
    begin
      if mFile is TJSONObject then
      begin
        AddFileFindings(Result, TJSONObject(mFile), AScope);
      end;
    end;
  finally
    mRoot.Free;
  end;
  TArray.Sort<TCheckCiFinding>(Result.Findings, TComparer<TCheckCiFinding>.Construct(CompareFindings));
end;

class function TCheckCi.Base(const AGit: TCheckCiGit; const ARoot, ASince: string; out ABase, AError: string):
  Boolean;
var
  mCandidate: string;
begin
  ABase := '';
  AError := '';
  Result := False;
  if ASince <> '' then
  begin
    // Mit „-“ am Anfang läse git den Stand als Option (--output=… überschriebe eine Datei).
    if ASince.StartsWith('-') or not AGit(ARoot, ['rev-parse', '--verify', '--quiet', ASince + '^{commit}'], ABase) then
    begin
      ABase := '';
      AError := cTexts[TCheckCiText.UnknownSince].Fmt([ASince]);
      Exit;
    end;
    // Der Name aus dem Aufruf bleibt, damit Bericht und Rücksetzhinweis lesbar sind.
    ABase := ASince;
    Result := True;
  end;
  for mCandidate in cBaseCandidates do
  begin
    if Result then
    begin
      Break;
    end;
    Result := AGit(ARoot, ['merge-base', 'HEAD', mCandidate], ABase);
    ABase := Trim(ABase);
  end;
end;

/// <summary>Plugin-Packages auf der Platte (Packages/Atlas.IDE.*/&lt;Name&gt;.dproj), mit AChosen nur diese.</summary>
function KnownPackages(const ARoot: string; const AChosen: TArray<string>): TArray<string>;
var
  mFolder, mName: string;
  mFolders: TArray<string>;
begin
  Result := nil;
  if not TDirectory.Exists(TPath.Combine(ARoot, 'Packages')) then
  begin
    Exit;
  end;
  mFolders := TDirectory.GetDirectories(TPath.Combine(ARoot, 'Packages'), 'Atlas.IDE.*');
  TArray.Sort<string>(mFolders);
  for mFolder in mFolders do
  begin
    mName := ExtractFileName(mFolder);
    if TFile.Exists(TPath.Combine(mFolder, mName + '.dproj')) and
      ((AChosen = nil) or (IndexText(mName, AChosen) >= 0)) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

/// <summary>Hat sich die uses-Klausel von AChange seit ABase geändert? Neue Quelldateien mit uses: ja.</summary>
function UsesChanged(const AHost: TCheckCiHost; const ARoot, ABase: string; const AChange: TCheckCiChange): Boolean;
var
  mOld, mNew, mFile: string;
begin
  mFile := TPath.Combine(ARoot, AChange.Path.Replace('/', PathDelim));
  if AChange.Deleted or not TCheckCiPlan.IsSource(AChange.Path) or not TFile.Exists(mFile) then
  begin
    Exit(False);
  end;
  mNew := TFile.ReadAllText(mFile, TEncoding.UTF8);
  if AChange.Added or not AHost.Git(ARoot, ['show', ABase + ':' + AChange.Path], mOld) then
  begin
    mOld := '';
  end;
  Result := not TCheckCiPlan.SameUses(mOld, mNew);
end;

/// <summary>Änderungen seit ABase laut Git; False mit Grund in AError.</summary>
function ChangesOf(const AHost: TCheckCiHost; const ARoot, ABase: string; out AChanges: TArray<TCheckCiChange>;
  out AError: string): Boolean;
var
  mStatus, mUntracked: string;
  mIndex: Integer;
begin
  AChanges := nil;
  Result := AHost.Git(ARoot, ['diff', '--name-status', '--no-renames', ABase, '--'], mStatus) and
    AHost.Git(ARoot, ['ls-files', '--others', '--exclude-standard'], mUntracked);
  if not Result then
  begin
    AError := Trim(mStatus + ' ' + mUntracked);
    Exit;
  end;
  AChanges := TCheckCiPlan.ParseGit(mStatus, mUntracked);
  for mIndex := 0 to High(AChanges) do
  begin
    AChanges[mIndex].UsesChanged := UsesChanged(AHost, ARoot, ABase, AChanges[mIndex]);
  end;
end;

/// <summary>Tabelle der Skripte; False mit Grund in AError, wenn sie fehlt oder ungültig ist.</summary>
function TableOf(const ARoot: string; out ATable: TCheckCiTable; out AError: string): Boolean;
var
  mFile: string;
begin
  mFile := TPath.Combine(ARoot, TCheckCiPlan.cTableFile.Replace('/', PathDelim));
  try
    ATable := TCheckCiPlan.ParseTable(TFile.ReadAllText(mFile, TEncoding.UTF8));
    Result := True;
  except
    on E: Exception do
    begin
      AError := cTexts[TCheckCiText.TableUnreadable].Fmt([string(TCheckCiPlan.cTableFile), E.Message]);
      Result := False;
    end;
  end;
end;

function CheckPackage(const AHost: TCheckCiHost; const ARoot, AName: string; const AScope: TCheckCiScope):
  TCheckCiPackage;
var
  mJson, mError: string;
begin
  if AHost.Check(TPath.Combine(TPath.Combine(TPath.Combine(ARoot, 'Packages'), AName), AName + '.dproj'), mJson,
    mError) then
  begin
    Result := TCheckCi.PackageOf(AName, mJson, AScope);
  end
  else
  begin
    Result := Default(TCheckCiPackage);
    Result.Name := AName;
    Result.Error := mError;
  end;
end;

/// <summary>Gemischte Dateien (README.md) aus AResult.Scope.Changed, an denen sich seit AResult.Since nur die
/// erzeugten Zahlen geändert haben; Änderungen von Hand sind erlaubt und fehlen.</summary>
function NumbersChanged(const AHost: TCheckCiHost; const ARoot: string; const AResult: TCheckCiResult;
  const AMixed: TArray<TTextGeneratedFile>): TArray<TCheckCiGenerated>;
var
  mGenerated: TCheckCiGenerated;
  mEntry: TTextGeneratedFile;
  mFile, mOld: string;
begin
  Result := nil;
  for mGenerated in TCheckCiPlan.GeneratedChanged(AResult.Scope.Changed, AMixed) do
  begin
    mFile := TPath.Combine(ARoot, mGenerated.Path.Replace('/', PathDelim));
    if TFile.Exists(mFile) and TTextGeneratedFiles.Find(AMixed, mGenerated.Path, mEntry) and
      AHost.Git(ARoot, ['show', AResult.Since + ':' + mGenerated.Path], mOld) and
      TTextGeneratedFiles.OnlyNumbersChanged(mEntry, mOld, TFile.ReadAllText(mFile, TEncoding.UTF8)) then
    begin
      Result := Result + [mGenerated];
      Result[High(Result)].NumbersOnly := True;
    end;
  end;
end;

/// <summary>Trägt die geänderten erzeugten Dateien laut generated-files.json in AResult.Generated ein; ohne die
/// Liste keine. False mit Grund in AResult.Error, wenn die Liste ungültig ist.</summary>
function FillGenerated(const AHost: TCheckCiHost; const ARoot: string; var AResult: TCheckCiResult): Boolean;
var
  mFile: string;
  mTable: TTextGeneratedTable;
begin
  mFile := TPath.Combine(ARoot, TCheckCiPlan.cGeneratedFile.Replace('/', PathDelim));
  if not TFile.Exists(mFile) then
  begin
    Exit(True);
  end;
  try
    mTable := TCheckCiPlan.ParseGenerated(TFile.ReadAllText(mFile, TEncoding.UTF8));
    AResult.Generated := TCheckCiPlan.GeneratedChanged(AResult.Scope.Changed, mTable.Files) +
      NumbersChanged(AHost, ARoot, AResult, mTable.Mixed);
    Result := True;
  except
    on E: Exception do
    begin
      AResult.Error := cTexts[TCheckCiText.TableUnreadable].Fmt([string(TCheckCiPlan.cGeneratedFile), E.Message]);
      Result := False;
    end;
  end;
end;

/// <summary>Wurzel, Stand, Änderungen und Tabelle; False mit AResult.Error.</summary>
function Prepare(const ARequest: TCheckCiRequest; const AHost: TCheckCiHost; var AResult: TCheckCiResult;
  out ARoot: string; out AChanges: TArray<TCheckCiChange>): Boolean;
begin
  Result := AHost.Git(ARequest.Folder, ['rev-parse', '--show-toplevel'], ARoot);
  ARoot := Trim(ARoot);
  if not Result then
  begin
    AResult.Error := cTexts[TCheckCiText.NoRepository].Fmt([ARequest.Folder]);
    Exit;
  end;
  Result := TCheckCi.Base(AHost.Git, ARoot, ARequest.Since, AResult.Since, AResult.Error);
  if not Result then
  begin
    if AResult.Error = '' then
    begin
      AResult.Error := cTexts[TCheckCiText.NoBase].Text;
    end;
    Exit;
  end;
  Result := ChangesOf(AHost, ARoot, AResult.Since, AChanges, AResult.Error) and
    TableOf(ARoot, AResult.Table, AResult.Error);
end;

class function TCheckCi.Run(const ARequest: TCheckCiRequest; const AHost: TCheckCiHost): TCheckCiResult;
var
  mRoot, mName: string;
  mChanges: TArray<TCheckCiChange>;
begin
  Result := Default(TCheckCiResult);
  if not Prepare(ARequest, AHost, Result, mRoot, mChanges) then
  begin
    Exit;
  end;
  Result.Scope := TCheckCiPlan.Scope(mChanges, KnownPackages(mRoot, ARequest.Packages));
  if not FillGenerated(AHost, mRoot, Result) then
  begin
    Exit;
  end;
  Result.Scripts := TCheckCiPlan.Scripts(mChanges, Result.Table);
  for mName in Result.Scope.Packages do
  begin
    Result.Packages := Result.Packages + [CheckPackage(AHost, mRoot, mName, Result.Scope)];
  end;
end;

procedure AddPackageText(ALines: TStrings; const APackage: TCheckCiPackage; const ATable: TCheckCiTable);
var
  mFinding: TCheckCiFinding;
  mRule, mHint: string;
begin
  if APackage.Error <> '' then
  begin
    ALines.Add(cTexts[TCheckCiText.Failed].Fmt([APackage.Name, APackage.Error]));
    Exit;
  end;
  ALines.Add(cTexts[TCheckCiText.PackageLine].Fmt([APackage.Name, Length(APackage.Findings)]));
  mRule := '';
  for mFinding in APackage.Findings do
  begin
    if mFinding.Rule <> mRule then
    begin
      mRule := mFinding.Rule;
      ALines.Add('  ' + mRule);
      mHint := ATable.HintFor(mRule);
      if mHint <> '' then
      begin
        ALines.Add('    -> ' + mHint);
      end;
    end;
    ALines.Add(Format('    %s:%d  %s', [mFinding.Path, mFinding.Line, mFinding.Message]));
  end;
  if APackage.Ignored > 0 then
  begin
    ALines.Add(cTexts[TCheckCiText.Ignored].Fmt([APackage.Ignored]));
  end;
end;

function KindsText(AKinds: TCheckCiKinds): string;
var
  mKind: TCheckCiKind;
begin
  Result := '';
  for mKind := Low(TCheckCiKind) to High(TCheckCiKind) do
  begin
    if mKind in AKinds then
    begin
      if Result <> '' then
      begin
        Result := Result + ', ';
      end;
      Result := Result + TCheckCiPlan.KindName(mKind);
    end;
  end;
end;

procedure AddScriptsText(ALines: TStrings; const AScripts: TArray<TCheckCiScript>);
var
  mScript: TCheckCiScript;
begin
  if AScripts = nil then
  begin
    ALines.Add(cTexts[TCheckCiText.NoScripts].Text);
    Exit;
  end;
  ALines.Add(cTexts[TCheckCiText.Scripts].Text);
  for mScript in AScripts do
  begin
    ALines.Add(Format('  pwsh %s  (%s)', [mScript.Script, KindsText(mScript.Kinds)]));
  end;
end;

procedure AddGeneratedText(ALines: TStrings; const AResult: TCheckCiResult);
var
  mFile: TCheckCiGenerated;
begin
  if AResult.Generated = nil then
  begin
    Exit;
  end;
  ALines.Add(cTexts[TCheckCiText.Generated].Text);
  for mFile in AResult.Generated do
  begin
    if mFile.NumbersOnly then
    begin
      ALines.Add(cTexts[TCheckCiText.GeneratedNumbers].Fmt([mFile.Path, mFile.Script]));
    end
    else
    begin
      ALines.Add(Format('  %s  (%s)', [mFile.Path, mFile.Script]));
    end;
  end;
  ALines.Add(cTexts[TCheckCiText.GeneratedReset].Fmt([AResult.Since]));
  ALines.Add('');
end;

procedure AddResultText(ALines: TStrings; const AResult: TCheckCiResult);
var
  mPackage: TCheckCiPackage;
begin
  ALines.Add(cTexts[TCheckCiText.Header].Fmt([AResult.Since, Length(AResult.Scope.Changed),
    Length(AResult.Scope.Packages)]));
  if AResult.Scope.All then
  begin
    ALines.Add(cTexts[TCheckCiText.AllPackages].Fmt([AResult.Scope.AllReason]));
  end;
  ALines.Add('');
  for mPackage in AResult.Packages do
  begin
    AddPackageText(ALines, mPackage, AResult.Table);
  end;
  ALines.Add('');
  AddScriptsText(ALines, AResult.Scripts);
  ALines.Add('');
  AddGeneratedText(ALines, AResult);
  if AResult.NewFindings > 0 then
  begin
    ALines.Add(cTexts[TCheckCiText.ResultFailed].Fmt([AResult.NewFindings]));
  end;
  if AResult.Generated <> nil then
  begin
    ALines.Add(cTexts[TCheckCiText.ResultGenerated].Fmt([Length(AResult.Generated)]));
  end;
  if AResult.ExitCode = TFindingsOutput.cExitClean then
  begin
    ALines.Add(cTexts[TCheckCiText.ResultClean].Text);
  end;
end;

class function TCheckCi.Text(const AResult: TCheckCiResult): string;
var
  mLines: TStringList;
begin
  if AResult.Error <> '' then
  begin
    Exit(AResult.Error + sLineBreak);
  end;
  mLines := TStringList.Create;
  try
    AddResultText(mLines, AResult);
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

/// <summary>Treffer eines Packages nach Regel: [{"rule","hint","findings":[{"path","line","message"}]}].</summary>
function RulesJson(const APackage: TCheckCiPackage; const ATable: TCheckCiTable): TJSONArray;
var
  mFinding: TCheckCiFinding;
  mRule: TJSONObject;
  mFindings: TJSONArray;
  mItem: TJSONObject;
  mRuleName: string;
begin
  Result := TJSONArray.Create;
  mFindings := nil;
  mRule := nil;
  mRuleName := '';
  for mFinding in APackage.Findings do
  begin
    if (mRule = nil) or (mRuleName <> mFinding.Rule) then
    begin
      mRuleName := mFinding.Rule;
      mRule := TJSONObject.Create;
      Result.AddElement(mRule);
      mRule.AddPair('rule', mFinding.Rule);
      mRule.AddPair('hint', ATable.HintFor(mFinding.Rule));
      mFindings := TJSONArray.Create;
      mRule.AddPair('findings', mFindings);
    end;
    mItem := TJSONObject.Create;
    mFindings.AddElement(mItem);
    mItem.AddPair('path', mFinding.Path);
    mItem.AddPair('line', TJSONNumber.Create(mFinding.Line));
    mItem.AddPair('message', mFinding.Message);
  end;
end;

function PackagesJson(const AResult: TCheckCiResult): TJSONArray;
var
  mPackage: TCheckCiPackage;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mPackage in AResult.Packages do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('name', mPackage.Name);
    mItem.AddPair('newFindings', TJSONNumber.Create(Length(mPackage.Findings)));
    mItem.AddPair('ignored', TJSONNumber.Create(mPackage.Ignored));
    mItem.AddPair('error', mPackage.Error);
    mItem.AddPair('rules', RulesJson(mPackage, AResult.Table));
  end;
end;

function ScriptsJson(const AScripts: TArray<TCheckCiScript>): TJSONArray;
var
  mScript: TCheckCiScript;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mScript in AScripts do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('script', mScript.Script);
    mItem.AddPair('kinds', TJsonBuild.Strings(KindsText(mScript.Kinds).Split([', '])));
  end;
end;

function GeneratedJson(const AGenerated: TArray<TCheckCiGenerated>): TJSONArray;
var
  mFile: TCheckCiGenerated;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mFile in AGenerated do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    TJsonBuild.AddText(mItem, 'path', mFile.Path);
    TJsonBuild.AddText(mItem, 'script', mFile.Script);
    TJsonBuild.AddFlag(mItem, 'numbersOnly', mFile.NumbersOnly);
  end;
end;

class function TCheckCi.Json(const AResult: TCheckCiResult): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('since', AResult.Since);
    mRoot.AddPair('error', AResult.Error);
    mRoot.AddPair('changedFiles', TJSONNumber.Create(Length(AResult.Scope.Changed)));
    mRoot.AddPair('allPackages', TJSONBool.Create(AResult.Scope.All));
    mRoot.AddPair('allReason', AResult.Scope.AllReason);
    mRoot.AddPair('packages', PackagesJson(AResult));
    mRoot.AddPair('scripts', ScriptsJson(AResult.Scripts));
    mRoot.AddPair('generated', GeneratedJson(AResult.Generated));
    mRoot.AddPair('newFindings', TJSONNumber.Create(AResult.NewFindings));
    mRoot.AddPair('exitCode', TJSONNumber.Create(AResult.ExitCode));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TCheckCi.RunText(const ARunner: IAtlasVcsRunner; const AExecutable, AFolder: string;
  const AArgs: TArray<string>; ATimeoutMs: Cardinal; out AOutput: string): Boolean;
var
  mRun: TAtlasVcsRunResult;
begin
  mRun := ARunner.Run(AExecutable, AArgs, AFolder, ATimeoutMs);
  // Nicht TEncoding.UTF8: Das wirft in Delphi bei einer ANSI-Quelle (git show, git diff); ein BOM fällt weg.
  AOutput := TTextEncodingProbe.DecodeMixedLines(mRun.Output);
  Result := (mRun.Outcome = TAtlasVcsOutcome.Ok) and (mRun.ExitCode = 0);
  if not Result then
  begin
    AOutput := FailureOf(mRun, AExecutable, ATimeoutMs);
  end;
end;

class function TCheckCi.FailureOf(const ARun: TAtlasVcsRunResult; const AExecutable: string;
  ATimeoutMs: Cardinal): string;
begin
  Result := Trim(ARun.ErrorText);
  if (Result = '') and (ARun.Outcome = TAtlasVcsOutcome.ToolMissing) then
  begin
    Result := cTexts[TCheckCiText.ToolMissing].Fmt([AExecutable]);
  end
  else if (Result = '') and (ARun.Outcome = TAtlasVcsOutcome.TimedOut) then
  begin
    Result := cTexts[TCheckCiText.TimedOut].Fmt([ExtractFileName(AExecutable), Integer(ATimeoutMs div 1000)]);
  end;
end;

class function TCheckCi.ProcessHost(const ARunner: IAtlasVcsRunner; const AGit, AServer, AIndexCache: string):
  TCheckCiHost;
begin
  Result.Git :=
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      // Pfade mit Umlauten unverändert (UTF-8) statt in Anführungszeichen mit Oktalfolgen.
      Result := RunText(ARunner, AGit, ARoot, TArray<string>.Create('-c', 'core.quotepath=off') + AArgs, cGitTimeoutMs,
        AOutput);
    end;
  Result.Check :=
    function(const AProject: string; out AJson, AError: string): Boolean
    var
      mArgs: TArray<string>;
    begin
      mArgs := ['--check', AProject, '--format', 'json', '--fail-on', 'never'];
      if AIndexCache <> '' then
      begin
        mArgs := mArgs + ['--index-cache', AIndexCache];
      end;
      Result := RunText(ARunner, AServer, ExtractFilePath(AProject), mArgs, cCheckTimeoutMs, AJson);
      AError := '';
      if not Result then
      begin
        AError := AJson;
      end;
    end;
end;

class function TCheckCi.RunCommandLine(const AOptions: TCommandLineOptions; const AHost: TCheckCiHost): Integer;
var
  mRequest: TCheckCiRequest;
  mResult: TCheckCiResult;
  mJson: Boolean;
begin
  TLinterOutput.Warnings(AOptions);
  mJson := SameText(AOptions.FormatText, 'json');
  if not mJson and (AOptions.FormatText <> '') and not SameText(AOptions.FormatText, 'text') then
  begin
    TLinterOutput.Error(cTexts[TCheckCiText.Formats].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  mRequest := Default(TCheckCiRequest);
  mRequest.Folder := GetCurrentDir;
  mRequest.Since := AOptions.CheckCiSince;
  mRequest.Packages := AOptions.CheckCiPackages;
  mResult := TCheckCi.Run(mRequest, AHost);
  if mJson then
  begin
    TLinterOutput.Write(AOptions, TCheckCi.Json(mResult));
  end
  else
  begin
    TLinterOutput.Write(AOptions, TCheckCi.Text(mResult));
  end;
  Result := mResult.ExitCode;
end;

initialization
  TAtlasTextTables.Add('Core.CheckCi', cTexts);

end.
