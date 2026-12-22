/// <summary>Bedingungen der Erinnerungen an Notizen aus anderen Modulen: Issue beim Tracker, Branch bei der
/// Versionsverwaltung.</summary>
/// <remarks>
/// Bedingungen der Erinnerungen an Notizen (#2553) aus anderen Modulen, über die Verträge von Base (Modulregeln 6
/// und 9): Zustand eines Issues beim Tracker (IAtlasIssueWorkSource, aus dessen Zwischenspeicher), ob ein Branch
/// gemergt ist, bei der Versionsverwaltung (TAtlasIdeVcs, im Hintergrund). Fehlt ein Modul, bleibt die Bedingung
/// offen; die Shell reicht beides über TAtlasMarksBase an die Notizen.</remarks>
unit Atlas.IDE.Bookmarks.Shell.NoteChecks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract;

/// <summary>Zustand des Issues AKey im Tracker von AProject; Missing ohne Tracker-Modul.</summary>
function NoteIssueCheck(const AProject, AKey: string): TAtlasNoteCheckResult;
/// <summary>Ist ABranch im Hauptbranch der Arbeitskopie von AProject enthalten? ADone im Hauptthread; False ohne
/// Modul Versionsverwaltung.</summary>
function NoteBranchCheck(const AProject, ABranch: string; const ADone: TProc<TAtlasNoteCheckResult>): Boolean;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Bookmarks.Marks.NoteRemind,
  Atlas.IDE.Bookmarks.Marks.Texts;

const
  /// <summary>Hauptbranch, wenn die Einstellungen keinen nennen (Reihenfolge der Suche).</summary>
  cGuessedMains: array[0..1] of string = ('main', 'master');

function NoteIssueCheck(const AProject, AKey: string): TAtlasNoteCheckResult;
var
  mSource: IAtlasIssueWorkSource;
  mInfos: TArray<TAtlasIssueWorkInfo>;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasIssueWorkSource, mSource) then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Missing,
      TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindNoTracker));
    Exit;
  end;
  mInfos := mSource.Statuses(AProject, TArray<string>.Create(AKey));
  if Length(mInfos) = 0 then
  begin
    Result := TAtlasNoteReminds.IssueCheck(TAtlasIssueWorkStatus.Unknown);
  end
  else
  begin
    Result := TAtlasNoteReminds.IssueCheck(mInfos[0].Status);
  end;
end;

function HasRef(const ARefs: TArray<TAtlasVcsRef>; const AName: string): Boolean;
var
  mRef: TAtlasVcsRef;
begin
  Result := False;
  for mRef in ARefs do
  begin
    if SameText(mRef.Name, AName) or SameText(mRef.LocalName, AName) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Hauptbranch aus den Einstellungen, sonst der erste vorhandene aus cGuessedMains; '' ohne.</summary>
function MainOf(const AConfigured: string; const ARefs: TArray<TAtlasVcsRef>): string;
var
  mName: string;
begin
  Result := AConfigured;
  if Result <> '' then
  begin
    Exit;
  end;
  for mName in cGuessedMains do
  begin
    if HasRef(ARefs, mName) then
    begin
      Exit(mName);
    end;
  end;
end;

/// <summary>Im Hintergrund: Branch ABranch gegen den Hauptbranch der Arbeitskopie in AFolder; AOptions nennt bei
/// SVN den Ort der Branches.</summary>
function MergedState(const AFolder, ABranch, AMain: string; const AOptions: TAtlasVcsSvnBranchOptions)
  : TAtlasNoteCheckResult;
var
  mVcs: IAtlasVersionControl;
  mHistory: IAtlasVcsHistory;
  mRefs: TArray<TAtlasVcsRef>;
  mGit, mFound: Boolean;
  mAhead, mBehind: Integer;
  mMain: string;
begin
  mVcs := TAtlasIdeVcs.ForFolder(AFolder);
  if (mVcs = nil) or not Supports(mVcs, IAtlasVcsHistory, mHistory) or
    (mHistory.AllBranches(AOptions, mRefs) <> TAtlasVcsOutcome.Ok) then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown,
      TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindFailed));
    Exit;
  end;
  mGit := mVcs.Kind = TAtlasVcsKind.Git;
  mFound := HasRef(mRefs, ABranch);
  mAhead := -1;
  mMain := AMain;
  if mGit then
  begin
    mMain := MainOf(AMain, mRefs);
  end;
  // SVN: Der Hauptbranch steht nicht in der Liste; ohne Angabe gilt trunk.
  if mFound and (not mGit or (mMain <> '')) and
    (mHistory.Distance(ABranch, mMain, AOptions, mAhead, mBehind) <> TAtlasVcsOutcome.Ok) then
  begin
    mAhead := -1;
  end;
  Result := TAtlasNoteReminds.MergedCheck(ABranch, mGit, mFound, mAhead);
end;

function NoteBranchCheck(const AProject, ABranch: string; const ADone: TProc<TAtlasNoteCheckResult>): Boolean;
var
  mFolder, mMain: string;
  mOptions: TAtlasVcsSvnBranchOptions;
  mResult: TAtlasNoteCheckResult;
begin
  Result := False;
  if not TAtlasIdeVcs.Available or (AProject = '') then
  begin
    Exit;
  end;
  mFolder := ExtractFilePath(AProject);
  mMain := TAtlasIdeVcs.MainBranchOf(AProject, '');
  mOptions := TAtlasIdeVcs.Dialogs.SvnOptions(AProject);
  mResult := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown, '');
  Result := TAtlasIdeVcs.Run(
    procedure
    begin
      mResult := MergedState(mFolder, ABranch, mMain, mOptions);
    end,
    procedure
    begin
      ADone(mResult);
    end);
end;

end.
