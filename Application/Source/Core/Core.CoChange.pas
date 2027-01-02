/// <summary>Begleitänderungen (coChange, #3921) der nicht eingecheckten Änderungen eines Arbeitsbereichs.</summary>
/// <remarks>
/// Host-Rolle Core: Begleitänderungen (coChange, #3921) für die Prüfung vor dem Compile in der IDE. Holt die geänderten
/// Dateien wie --changed über TVcsChanges (Git oder SVN nach vcs.provider) und gleicht sie mit
/// Atlas.Common.History.CoChange ab. Verglichen wird mit dem letzten Commit (Git: HEAD, SVN: BASE), neue Dateien zählen
/// mit; Abzweigungen prüfen --check --changed und die MCP-Werkzeuge mit einer eigenen Basis. Dateien, die im Editor
/// geändert und noch nicht gespeichert sind, kennt die Versionsverwaltung nicht; der Aufrufer nennt sie (#4320). Ohne
/// Regeln und bei ausgeschalteter Regel startet keine Versionsverwaltung. Gemerkt wird das Ergebnis nicht: Ob es noch
/// gilt, ließe sich nur mit derselben Abfrage prüfen, und ein veralteter Befund sperrte den Bau. Für --check --changed
/// fügt AddTo die Befunde in den Bericht ein.</remarks>
unit Core.CoChange;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Output,
  Core.VersionControlChanges;

type
  /// <summary>Umfang eines Prüflaufs; Befunde co-change-missing außerhalb davon gehören nicht in seinen Bericht.
  /// </summary>
  TCoChangeScope = record
    /// <summary>Geprüfter Ordner, ab dem die Pfade des Berichts gelten.</summary>
    Root: string;
    /// <summary>Geprüft wird nur eine einzelne Quelldatei, nicht der ganze Ordner Root.</summary>
    SingleFile: Boolean;
    Filter: TFindingFilter;
    /// <summary>Das Format braucht Fingerabdrücke (SARIF, GitLab).</summary>
    WithMarks: Boolean;
    /// <summary>Zustand der Befunde in den Fingerabdrücken: New mit Baseline (dort stehen sie nie), sonst None.
    /// </summary>
    State: TBaselineState;
  end;

  /// <summary>Prüft Änderungen der Arbeitskopie auf fehlende Begleitänderungen (Regel co-change-missing).</summary>
  TCoreCoChange = class
  public
    /// <summary>Befunde co-change-missing zu den nicht eingecheckten Änderungen AChanges (noch nicht geladen); Muster
    /// relativ zu AConfigRoot (Ordner von atlas.json). AUnsaved sind im Editor geänderte, nicht gespeicherte Dateien
    /// (volle Pfade), sie zählen als geändert. Ausnahme EVcsChanges, wenn git bzw. svn scheitert.</summary>
    class function Uncommitted(AChanges: TVcsChanges; const ASettings: TServerSettings; const AConfigRoot: string;
      const AUnsaved: TArray<string>): TArray<TCheckedFile>; static;
    /// <summary>Wie Uncommitted für die Arbeitskopie über AConfigRoot; False mit dem Grund AError, wenn die
    /// Versionsverwaltung aus ist, fehlt oder scheitert.</summary>
    class function Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings; const AConfigRoot: string;
      const AUnsaved: TArray<string>; out AFiles: TArray<TCheckedFile>; out AError: string): Boolean; static;
    /// <summary>Kann ein Lauf mit AFilter überhaupt co-change-missing melden (Regeln vorhanden, nicht abgeschaltet,
    /// nicht von --rules oder --min-severity ausgeschlossen)?</summary>
    class function Wanted(const ASettings: TServerSettings; const AFilter: TFindingFilter): Boolean; static;
    /// <summary>AFiles mit den Befunden AFound im Umfang AScope: an einer schon geprüften Datei angehängt, sonst als
    /// neuer Eintrag mit dem Pfad ab AScope.Root.</summary>
    class function AddTo(const AFiles, AFound: TArray<TCheckedFile>; const AScope: TCoChangeScope):
      TArray<TCheckedFile>; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.PathKeys,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.History.CoChange,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Findings.Baseline;

{ TCoreCoChange }

/// <summary>AFiles und die Pfade aus AMore, die nicht schon darunter sind (jede Datei einmal, sonst gäbe es ihren
/// Befund doppelt).</summary>
function WithFiles(const AFiles, AMore: TArray<string>): TArray<string>;
var
  mFile, mKnown: string;
  mFound: Boolean;
begin
  Result := Copy(AFiles);
  for mFile in AMore do
  begin
    mFound := False;
    for mKnown in Result do
    begin
      mFound := mFound or TPathKeys.Same(mKnown, mFile);
    end;
    if not mFound then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

class function TCoreCoChange.Uncommitted(AChanges: TVcsChanges; const ASettings: TServerSettings;
  const AConfigRoot: string; const AUnsaved: TArray<string>): TArray<TCheckedFile>;
begin
  // SVN liest die geänderten Dateien aus svn status (Vorgabebasis), Git vergleicht mit HEAD.
  AChanges.Load(AChanges.HeadRef, False, not AChanges.HasMergeBase, True, False);
  Result := TCoChange.CheckedFiles(ASettings, AConfigRoot, WithFiles(AChanges.Files, AUnsaved));
end;

class function TCoreCoChange.Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AConfigRoot: string; const AUnsaved: TArray<string>; out AFiles: TArray<TCheckedFile>;
  out AError: string): Boolean;
var
  mChanges: TVcsChanges;
begin
  AFiles := nil;
  AError := '';
  if not TCoChange.HasRules(ASettings) then
  begin
    Exit(True);
  end;
  mChanges := nil;
  try
    try
      mChanges := TVcsChanges.Detect(AAccess, AConfigRoot, ASettings.VcsProvider, ASettings.VcsGitPath,
        ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
      AFiles := Uncommitted(mChanges, ASettings, AConfigRoot, AUnsaved);
    except
      on E: EVcsChanges do
        AError := E.Message;
    end;
  finally
    mChanges.Free;
  end;
  Result := AError = '';
end;

class function TCoreCoChange.Wanted(const ASettings: TServerSettings; const AFilter: TFindingFilter): Boolean;
var
  mProbe: TRuleFinding;
begin
  mProbe := Default(TRuleFinding);
  mProbe.RuleId := TCoChange.cRuleId;
  mProbe.Severity := ASettings.RuleSeverity(TCoChange.cRuleId, TRuleSeverity.Warning);
  Result := TCoChange.HasRules(ASettings) and AFilter.AcceptsFinding(mProbe);
end;

/// <summary>Stelle von AFullPath in AFiles; -1, wenn die Datei fehlt.</summary>
function IndexOfFile(const AFiles: TArray<TCheckedFile>; const AFullPath: string): Integer;
begin
  Result := High(AFiles);
  while (Result >= 0) and not TPathKeys.Same(AFiles[Result].FullPath, AFullPath) do
  begin
    Dec(Result);
  end;
end;

/// <summary>Hängt AFindings an AFile an, mit Fingerabdrücken, wenn AScope sie verlangt: SARIF und GitLab lesen bei
/// einer Datei mit Fingerabdrücken nur diese.</summary>
procedure AppendFindings(var AFile: TCheckedFile; const AFindings: TArray<TRuleFinding>; const AScope: TCoChangeScope);
var
  mMark: TBaselineMark;
begin
  AFile.Findings := AFile.Findings + AFindings;
  if not AScope.WithMarks then
  begin
    Exit;
  end;
  // Ohne Text: Der Befund gilt der Datei, nicht ihrer ersten Zeile.
  for mMark in TRuleBaseline.Mark('', Default(TFindingScopes), AFindings) do
  begin
    AFile.Marks := AFile.Marks + [mMark];
    AFile.Marks[High(AFile.Marks)].State := AScope.State;
  end;
end;

class function TCoreCoChange.AddTo(const AFiles, AFound: TArray<TCheckedFile>; const AScope: TCoChangeScope):
  TArray<TCheckedFile>;
var
  mFile, mAdded: TCheckedFile;
  mFindings: TArray<TRuleFinding>;
  mIndex: Integer;
  mInTarget: Boolean;
begin
  Result := Copy(AFiles);
  for mFile in AFound do
  begin
    mAdded := Default(TCheckedFile);
    mAdded.FullPath := TPath.GetFullPath(mFile.FullPath);
    mAdded.Path := ExtractRelativePath(IncludeTrailingPathDelimiter(AScope.Root), mAdded.FullPath);
    mFindings := AScope.Filter.Apply(mFile.Findings);
    mIndex := IndexOfFile(Result, mAdded.FullPath);
    // Units eines Projekts können neben Root liegen: Was geprüft ist, gehört immer zum Ziel.
    mInTarget := (mIndex >= 0) or not (AScope.SingleFile or mAdded.Path.StartsWith('..') or
      (mAdded.Path = mAdded.FullPath));
    if (Length(mFindings) = 0) or not mInTarget or not AScope.Filter.AcceptsFile(mAdded.Path) then
    begin
      Continue;
    end;
    if mIndex < 0 then
    begin
      Result := Result + [mAdded];
      mIndex := High(Result);
    end;
    AppendFindings(Result[mIndex], mFindings, AScope);
  end;
end;

end.
