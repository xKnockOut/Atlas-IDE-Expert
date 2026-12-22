/// <summary>Geänderte Zeilen der Quelltexte eines Arbeitsbereichs gegenüber einer Basis für
/// atlas/changedLines.</summary>
/// <remarks>
/// Host-Rolle Core: geänderte Zeilen der Quelltexte eines Arbeitsbereichs gegenüber einer Basis für den Serverbefehl
/// atlas/changedLines (#2405; dieselbe Basiswahl braucht „Nur neuer Code“, #2374). Wählt, wie TVcsChanges.Load
/// aufgerufen wird:
///   uncommitted   Arbeitsverzeichnis gegen den letzten Stand (Git: HEAD, SVN: BASE), neue Dateien eingeschlossen
///   branch        Abzweig vom Zweig Ref der Anfrage, sonst vom Hauptzweig (Git: Merge-Base mit Ref bzw. main); SVN
///                 kennt keinen, dort gilt uncommitted und die Antwort sagt es (Substituted). Ist der Abzweig der
///                 letzte übertragene Stand selbst (Hauptzweig ausgecheckt, Zweig gemergt), sagt sie AtHead
///   days          Stand vor N Tagen (TVcsChanges.RefBefore), N von 1 bis 365
/// Bei branch und days zählt Nicht-Übertragenes mit, solange die Anfrage es nicht ausschließt.</remarks>
unit Core.ChangedLines;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.History.ChangedLinesReport,
  Core.VersionControlChanges;

type
  TCoreChangedQuery = record
    /// <summary>Ordner in der Arbeitskopie; dort laufen git bzw. svn.</summary>
    WorkingDir: string;
    Base: TChangedBase;
    /// <summary>Zweig, von dem bei Base = Branch abgezweigt wurde (#2053); '' = cMainBranch.</summary>
    Ref: string;
    /// <summary>Tage bei Base = Days; außerhalb von 1 bis 365 wird begrenzt.</summary>
    Days: Integer;
    /// <summary>Nicht Übertragenes mitzählen (bei uncommitted immer).</summary>
    IncludeUncommitted: Boolean;
  end;

  TCoreChangedLines = class
  public const
    /// <summary>Hauptzweig bei branch, wie die Vorgabe der betroffenen Tests.</summary>
    cMainBranch = 'main';
    cMinDays = 1;
    cMaxDays = 365;
  public
    /// <summary>Lädt die Änderungen aus AChanges (Load nach AQuery; ANow ist der Bezugspunkt für days) und fasst sie
    /// als Antwort zusammen.</summary>
    class function Determine(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery;
      ANow: TDateTime): TChangedLinesAnswer; static;
    /// <summary>Wählt Git oder SVN für AQuery.WorkingDir nach vcs.provider und ermittelt; EVcsChanges ohne
    /// Arbeitskopie oder bei Fehlern von git bzw. svn.</summary>
    class function Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AQuery: TCoreChangedQuery; ANow: TDateTime): TChangedLinesAnswer; static;
  end;

implementation

uses
  System.Math;

{ TCoreChangedLines }

class function TCoreChangedLines.Determine(AChanges: TVcsChanges; const AQuery: TCoreChangedQuery;
  ANow: TDateTime): TChangedLinesAnswer;
var
  mBase: TChangedBase;
begin
  Result := Default(TChangedLinesAnswer);
  Result.Vcs := AChanges.Name;
  mBase := AQuery.Base;
  if (mBase = TChangedBase.Branch) and not AChanges.HasMergeBase then
  begin
    mBase := TChangedBase.Uncommitted;
    Result.Substituted := True;
  end;
  Result.Base := mBase;
  case mBase of
    TChangedBase.Uncommitted:
      begin
        // SVN liest die geänderten Dateien aus svn status (Vorgabebasis), Git vergleicht mit HEAD.
        Result.Ref := AChanges.HeadRef;
        AChanges.Load(Result.Ref, False, not AChanges.HasMergeBase, True, True);
      end;
    TChangedBase.Branch:
      begin
        Result.Ref := AQuery.Ref;
        if Result.Ref = '' then
        begin
          Result.Ref := cMainBranch;
        end;
        AChanges.Load(Result.Ref, True, False, AQuery.IncludeUncommitted, True);
        Result.AtHead := AChanges.BaseIsHead;
      end;
    TChangedBase.Days:
      begin
        Result.Days := EnsureRange(AQuery.Days, cMinDays, cMaxDays);
        Result.Ref := AChanges.RefBefore(Result.Days, ANow);
        AChanges.Load(Result.Ref, False, False, AQuery.IncludeUncommitted, True);
      end;
  end;
  Result.RepoRoot := AChanges.RepoRoot;
  Result.Files := TChangedLinesReport.Sources(AChanges.Lines);
end;

class function TCoreChangedLines.Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AQuery: TCoreChangedQuery; ANow: TDateTime): TChangedLinesAnswer;
var
  mChanges: TVcsChanges;
begin
  mChanges := TVcsChanges.Detect(AAccess, AQuery.WorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
  try
    Result := Determine(mChanges, AQuery, ANow);
  finally
    mChanges.Free;
  end;
end;

end.
