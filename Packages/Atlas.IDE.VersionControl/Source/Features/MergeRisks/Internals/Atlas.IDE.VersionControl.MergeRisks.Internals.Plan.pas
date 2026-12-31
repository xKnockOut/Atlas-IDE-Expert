/// <summary>Merge-Risiken ohne VCL und Open Tools API: AtlasServer --merge-risks starten, Bericht lesen, entscheiden,
/// was folgt.</summary>
/// <remarks>
/// Merge-Risiken (#3637) ohne VCL und Open Tools API:
///   AtlasServer --check &lt;Gruppe&gt; --merge-risks &lt;Hauptbranch&gt; --format json --locale &lt;Sprache&gt;
///   [--branch &lt;Branch&gt;]
/// Exit-Code 0, 1 (Risiken) und 3 (nicht prüfbar) kommen mit einem Bericht auf stdout; ohne ihn steht der Grund auf
/// stderr. Älteren Servern fehlt der Schalter: Dann gibt es keinen Bericht, also Failed.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Internals.Plan;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>Entscheidungen der Merge-Risiken ohne VCL und IDE; der Zugang ist TAtlasMergeRisksPlanProvider.</summary>
  TAtlasMergeRisksPlan = class
  public const
    /// <summary>Zeitlimit für den Prüflauf: etwas länger, als der Server auf einen neuen Index wartet (30 Minuten),
    /// damit er selbst sagt, woran es lag.</summary>
    cCheckTimeoutMs = 32 * 60 * 1000;
  public
    /// <summary>Ziel für ABranch ('' = ausgecheckter Branch) und den Hauptbranch AMainBranch; ohne ihn main, sonst
    /// master.</summary>
    class function TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string; AFetch: Boolean):
      TAtlasVcsMergeTarget; static;
    /// <summary>Argumente für AtlasServer.exe zu ARequest.</summary>
    class function Arguments(const ARequest: TAtlasMergeRiskRequest): TArray<string>; static;
    /// <summary>Bericht aus dem JSON des Servers; Pfade darin gelten zur Wurzel ARoot. Failed bei unlesbarem Text.
    /// </summary>
    class function ReportOf(const AJson, ARoot: string): TAtlasMergeRiskReport; static;
    /// <summary>Startet die Prüfung und liest den Bericht.</summary>
    class function Check(const ARunner: IAtlasVcsRunner; const ARequest: TAtlasMergeRiskRequest):
      TAtlasMergeRiskReport; static;
    /// <summary>Was nach der Prüfung folgt.</summary>
    class function Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
      const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Merge;

const
  /// <summary>Werte von „status“ im Bericht.</summary>
  cStatusDone = 'done';
  cStatusOldGit = 'oldGit';

/// <summary>Voller Pfad zu ARelative („/“ getrennt) unter ARoot.</summary>
function FullPath(const ARoot, ARelative: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ARoot) + ARelative.Replace('/', PathDelim);
end;

/// <summary>Textkonflikte des Berichts AReport als volle Pfade.</summary>
function ConflictsOf(AReport: TJSONObject; const ARoot: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := TJsonRead.TrimmedStrings(AReport, 'conflicts');
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := FullPath(ARoot, Result[mIndex]);
  end;
end;

/// <summary>Stellen des Berichts AReport in ihrer Reihenfolge.</summary>
function FindingsOf(AReport: TJSONObject; const ARoot: string): TArray<TAtlasMergeRiskFinding>;
var
  mItems: TArray<TJSONObject>;
  mIndex: Integer;
begin
  mItems := TJsonRead.Objects(AReport, 'findings');
  Result := nil;
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].FileName := FullPath(ARoot, TJsonRead.TrimmedText(mItems[mIndex], 'path'));
    Result[mIndex].Line := TJsonRead.IntOr(mItems[mIndex], 'line', 1);
    Result[mIndex].Message := TJsonRead.TrimmedText(mItems[mIndex], 'message');
    Result[mIndex].Commit := TJsonRead.TrimmedText(mItems[mIndex], 'commit');
    Result[mIndex].CommitTitle := TJsonRead.TrimmedText(mItems[mIndex], 'commitTitle');
  end;
end;

/// <summary>Wie weit die Prüfung laut AReport kam. Ohne lesbaren „status“ Failed, nie „geprüft“.</summary>
function StateOf(AReport: TJSONObject): TAtlasMergeRiskState;
var
  mStatus: string;
begin
  mStatus := TJsonRead.StrictText(AReport, 'status');
  if mStatus = cStatusOldGit then
  begin
    Exit(TAtlasMergeRiskState.OldGit);
  end;
  if mStatus <> cStatusDone then
  begin
    Exit(TAtlasMergeRiskState.Failed);
  end;
  Result := TAtlasMergeRiskState.Checked;
  if not TJsonRead.Flag(AReport, 'checkAvailable') then
  begin
    Result := TAtlasMergeRiskState.NamesUnchecked;
  end
  else if TJsonRead.IntOr(AReport, 'omitted', 0) > 0 then
  begin
    Result := TAtlasMergeRiskState.Partial;
  end;
end;

/// <summary>Letzte nicht leere Zeile von AText: Davor steht auf stderr der Fortschritt.</summary>
function LastLineOf(const AText: string): string;
var
  mText: string;
begin
  mText := AText.TrimRight;
  Result := mText.Substring(mText.LastIndexOfAny([#10, #13]) + 1).Trim;
end;

/// <summary>Bericht eines beendeten Laufs ARun; ohne lesbaren Bericht der Grund von stderr.</summary>
function ReportOfRun(const ARun: TAtlasVcsRunResult; const ARoot: string): TAtlasMergeRiskReport;
begin
  Result := TAtlasMergeRisksPlan.ReportOf(TEncoding.UTF8.GetString(ARun.Output), ARoot);
  if (Result.State = TAtlasMergeRiskState.Failed) and (Result.Reason = '') then
  begin
    Result.Reason := LastLineOf(ARun.ErrorText);
  end;
end;

/// <summary>Gruppe bzw. Projekt für die Prüfung: Eine Gruppe außerhalb der Arbeitskopie gehört zu einem anderen
/// Repository.</summary>
function CheckTarget(const ARequest: TAtlasMergeRiskRequest): string;
begin
  Result := TAtlasVcsBranchPlan.ProjectInFolder(ARequest.Group, ARequest.Target.Root, ARequest.Target.Root);
  if Result = '' then
  begin
    Result := ARequest.Project;
  end;
end;

{ TAtlasMergeRisksPlan }

class function TAtlasMergeRisksPlan.TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string;
  AFetch: Boolean): TAtlasVcsMergeTarget;
begin
  Result := TAtlasVcsMerge.TargetOf(AVcs, ABranch, TAtlasVcsBranchNames.Bases(False, '', AMainBranch), AFetch);
end;

class function TAtlasMergeRisksPlan.Arguments(const ARequest: TAtlasMergeRiskRequest): TArray<string>;
begin
  // Voller Ref und Commit: Ein Tag gleichen Namens ginge in Git einem kurzen Branchnamen vor.
  Result := TArray<string>.Create('--check', CheckTarget(ARequest), '--merge-risks', ARequest.Target.Ref,
    '--format', 'json', '--locale', ARequest.Language);
  if not ARequest.Target.CheckedOut then
  begin
    Result := Result + TArray<string>.Create('--branch', ARequest.Target.Head);
  end;
end;

class function TAtlasMergeRisksPlan.ReportOf(const AJson, ARoot: string): TAtlasMergeRiskReport;
var
  mReport: TJSONObject;
begin
  Result := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.Failed, '');
  mReport := TJsonRead.ParseObject(AJson);
  if mReport = nil then
  begin
    Exit;
  end;
  try
    Result.State := StateOf(mReport);
    Result.Reason := TJsonRead.TrimmedText(mReport, 'message');
    Result.Conflicts := ConflictsOf(mReport, ARoot);
    Result.Findings := FindingsOf(mReport, ARoot);
    Result.CheckedUnits := Length(TJsonRead.Strings(mReport, 'checked'));
  finally
    mReport.Free;
  end;
end;

class function TAtlasMergeRisksPlan.Check(const ARunner: IAtlasVcsRunner;
  const ARequest: TAtlasMergeRiskRequest): TAtlasMergeRiskReport;
var
  mRun: TAtlasVcsRunResult;
begin
  if (ARunner = nil) or (ARequest.Server = '') then
  begin
    Exit(TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.ServerMissing, ''));
  end;
  mRun := ARunner.Run(ARequest.Server, Arguments(ARequest), ARequest.Target.Root, cCheckTimeoutMs);
  case mRun.Outcome of
    TAtlasVcsOutcome.Ok:
      Result := ReportOfRun(mRun, ARequest.Target.Root);
    TAtlasVcsOutcome.ToolMissing:
      Result := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.ServerMissing, '');
    TAtlasVcsOutcome.TimedOut:
      Result := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.TimedOut, '');
  else
    Result := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.Failed, LastLineOf(mRun.ErrorText));
  end;
end;

class function TAtlasMergeRisksPlan.Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
begin
  if AReport.HasRisks then
  begin
    Exit(TAtlasMergeRiskNext.Bar);
  end;
  if AReport.State = TAtlasMergeRiskState.Checked then
  begin
    if (ATrigger = TAtlasMergeRiskTrigger.Merge) and ATarget.CheckedOut then
    begin
      Exit(TAtlasMergeRiskNext.Merge);
    end;
    Exit(TAtlasMergeRiskNext.Report);
  end;
  case ATrigger of
    TAtlasMergeRiskTrigger.Check:
      Result := TAtlasMergeRiskNext.Report;
    TAtlasMergeRiskTrigger.Merge:
      Result := TAtlasMergeRiskNext.Bar;
  else
    Result := TAtlasMergeRiskNext.Nothing;
  end;
end;

end.
