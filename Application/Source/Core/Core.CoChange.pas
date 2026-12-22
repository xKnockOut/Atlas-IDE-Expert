/// <summary>Begleitänderungen (coChange, #3921) der nicht eingecheckten Änderungen eines Arbeitsbereichs.</summary>
/// <remarks>
/// Host-Rolle Core: Begleitänderungen (coChange, #3921) für die Prüfung vor dem Compile in der IDE. Holt die geänderten
/// Dateien wie --changed über TVcsChanges (Git oder SVN nach vcs.provider) und gleicht sie mit
/// Atlas.Common.History.CoChange ab. Verglichen wird mit dem letzten Commit (Git: HEAD, SVN: BASE), neue Dateien zählen
/// mit; Abzweigungen prüfen --check --changed und die MCP-Werkzeuge mit einer eigenen Basis. Ohne Regeln und bei
/// ausgeschalteter Regel startet keine Versionsverwaltung.</remarks>
unit Core.CoChange;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Output,
  Core.VersionControlChanges;

type
  /// <summary>Prüft Änderungen der Arbeitskopie auf fehlende Begleitänderungen (Regel co-change-missing).</summary>
  TCoreCoChange = class
  public
    /// <summary>Befunde co-change-missing zu den nicht eingecheckten Änderungen AChanges (noch nicht geladen); Muster
    /// relativ zu AConfigRoot (Ordner von atlas.json). Ausnahme EVcsChanges, wenn git bzw. svn scheitert.</summary>
    class function Uncommitted(AChanges: TVcsChanges; const ASettings: TServerSettings; const AConfigRoot: string):
      TArray<TCheckedFile>; static;
    /// <summary>Wie Uncommitted für die Arbeitskopie über AConfigRoot; False mit dem Grund AError, wenn die
    /// Versionsverwaltung aus ist, fehlt oder scheitert.</summary>
    class function Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings; const AConfigRoot: string;
      out AFiles: TArray<TCheckedFile>; out AError: string): Boolean; static;
  end;

implementation

uses
  Atlas.Common.History.CoChange;

{ TCoreCoChange }

class function TCoreCoChange.Uncommitted(AChanges: TVcsChanges; const ASettings: TServerSettings;
  const AConfigRoot: string): TArray<TCheckedFile>;
begin
  // SVN liest die geänderten Dateien aus svn status (Vorgabebasis), Git vergleicht mit HEAD.
  AChanges.Load(AChanges.HeadRef, False, not AChanges.HasMergeBase, True, False);
  Result := TCoChange.CheckedFiles(ASettings, AConfigRoot, AChanges.Files);
end;

/// <summary>Gibt es Regeln, und ist co-change-missing nicht abgeschaltet?</summary>
function HasRules(const ASettings: TServerSettings): Boolean;
begin
  Result := (Length(ASettings.CoChange) > 0) and
    (ASettings.RuleSeverity(TCoChange.cRuleId, TRuleSeverity.Warning) <> TRuleSeverity.Off);
end;

class function TCoreCoChange.Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AConfigRoot: string; out AFiles: TArray<TCheckedFile>; out AError: string): Boolean;
var
  mChanges: TVcsChanges;
begin
  AFiles := nil;
  AError := '';
  if not HasRules(ASettings) then
  begin
    Exit(True);
  end;
  mChanges := nil;
  try
    try
      mChanges := TVcsChanges.Detect(AAccess, AConfigRoot, ASettings.VcsProvider, ASettings.VcsGitPath,
        ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
      AFiles := Uncommitted(mChanges, ASettings, AConfigRoot);
    except
      on E: EVcsChanges do
        AError := E.Message;
    end;
  finally
    mChanges.Free;
  end;
  Result := AError = '';
end;

end.
