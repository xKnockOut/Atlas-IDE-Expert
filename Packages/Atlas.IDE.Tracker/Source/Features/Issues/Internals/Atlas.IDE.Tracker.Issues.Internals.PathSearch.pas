/// <summary>Sucht Arbeitskopien für eine Zeile von issues.projects und prüft die hinterlegten.</summary>
/// <remarks>
/// Ablauf von „Prüfen“ (#1926) und „Vorschlagen …“ (#1929), läuft im Hintergrund. Gesucht wird nur dort, wo Atlas schon
/// war, in dieser Reihenfolge:
/// - Arbeitskopie aus „Gilt für“ mit ihren svn:externals bzw. Submodulen,
/// - die Projekte der .groupproj,
/// - bei einem Tracker-Projekt "owner/repo" die zuletzt geöffneten Projekte, deren origin darauf zeigt.
/// Kein Durchsuchen ganzer Laufwerke. Texte wertet Atlas.IDE.Tracker.Issues.Internals.PathSuggestions aus; die
/// Versionsverwaltung kommt als Haken von der Shell.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.PathSearch;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Paths,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
  /// <summary>Eine Suche; gehört dem Aufrufer.</summary>
  TAtlasTrackerPathSearch = class
  private
    FVcs: TAtlasTrackerVcsLookup;
    FKnown: TArray<string>;
    /// <summary>Arbeitskopie zu AFolder; nil ohne.</summary>
    function VcsOf(const AFolder: string): IAtlasVersionControl;
    /// <summary>Fund AFolder der Art AKind anhängen, wenn er neu ist.</summary>
    procedure Add(var AFound: TArray<TAtlasTrackerPathSuggestion>; const AFolder: string; AKind: TAtlasVcsKind;
      AReason: TAtlasTrackerPathReason; const ADetail: string);
    /// <summary>Externals bzw. Submodule der Arbeitskopie AVcs.</summary>
    procedure AddNested(var AFound: TArray<TAtlasTrackerPathSuggestion>; const AVcs: IAtlasVersionControl);
    /// <summary>Arbeitskopie von AFolder mit Grund und Beleg; AWithNested: auch ihre Externals bzw. Submodule.
    /// </summary>
    procedure AddWorkingCopy(var AFound: TArray<TAtlasTrackerPathSuggestion>; const AFolder: string;
      AReason: TAtlasTrackerPathReason; const ADetail: string; AWithNested: Boolean);
    /// <summary>Projekte der .groupproj AGroupFile mit ihren Arbeitskopien.</summary>
    procedure AddGroup(var AFound: TArray<TAtlasTrackerPathSuggestion>; const AGroupFile: string);
    /// <summary>Git-Arbeitskopie des Projekts AProject, wenn deren origin auf AOwnerRepo zeigt.</summary>
    procedure AddOrigin(var AFound: TArray<TAtlasTrackerPathSuggestion>; const AProject, AOwnerRepo: string);
  public
    /// <summary>Suche über die Versionsverwaltung AVcs; AKnown: Ordner, die schon hinterlegt sind.</summary>
    constructor Create(const AVcs: TAtlasTrackerVcsLookup; const AKnown: TArray<string>);
    /// <summary>Art und Branch der Arbeitskopie AFolder.</summary>
    function Check(const AFolder: string): TAtlasTrackerPathState;
    /// <summary>Funde zu AMapping an AFound anhängen; ARecent sind die zuletzt geöffneten Projekte.</summary>
    procedure Run(const AMapping: TAtlasTrackerProjectMapping; const ARecent: TArray<string>;
      var AFound: TArray<TAtlasTrackerPathSuggestion>);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.VersionControl.Repository.WorkingCopies,
  Atlas.IDE.Tracker.Issues.Internals.PathSuggestions;

const
  cGroupExtension = '.groupproj';
  cKindNames: array[TAtlasVcsKind] of string = ('', 'git', 'svn');

{ TAtlasTrackerPathSearch }

constructor TAtlasTrackerPathSearch.Create(const AVcs: TAtlasTrackerVcsLookup; const AKnown: TArray<string>);
begin
  inherited Create;
  FVcs := AVcs;
  FKnown := AKnown;
end;

function TAtlasTrackerPathSearch.VcsOf(const AFolder: string): IAtlasVersionControl;
begin
  Result := nil;
  if (AFolder <> '') and DirectoryExists(AFolder) then
  begin
    Result := FVcs(AFolder);
  end;
  if (Result <> nil) and ((Result.Kind = TAtlasVcsKind.None) or (Result.WorkingCopy.Root = '')) then
  begin
    Result := nil;
  end;
end;

function TAtlasTrackerPathSearch.Check(const AFolder: string): TAtlasTrackerPathState;
var
  mVcs: IAtlasVersionControl;
  mHead: TAtlasVcsHead;
begin
  Result.Folder := AFolder;
  Result.Kind := TAtlasVcsKind.None;
  Result.Branch := '';
  mVcs := VcsOf(AFolder);
  if mVcs = nil then
  begin
    Exit;
  end;
  Result.Kind := mVcs.Kind;
  if mVcs.Head(mHead) = TAtlasVcsOutcome.Ok then
  begin
    Result.Branch := mHead.Branch;
    if mHead.Detached then
    begin
      Result.Branch := mHead.ShortRevision(mVcs.Kind);
    end;
  end;
end;

procedure TAtlasTrackerPathSearch.Add(var AFound: TArray<TAtlasTrackerPathSuggestion>; const AFolder: string;
  AKind: TAtlasVcsKind; AReason: TAtlasTrackerPathReason; const ADetail: string);
begin
  TAtlasTrackerPathSuggestions.Add(AFound,
    TAtlasTrackerPathSuggestions.Suggestion(AFolder, cKindNames[AKind], AReason, ADetail), FKnown);
end;

procedure TAtlasTrackerPathSearch.AddNested(var AFound: TArray<TAtlasTrackerPathSuggestion>;
  const AVcs: IAtlasVersionControl);
var
  mRow: TAtlasVcsWorkingCopyRow;
  mReason: TAtlasTrackerPathReason;
begin
  for mRow in TAtlasVcsWorkingCopies.Folders(AVcs) do
  begin
    // Main ist die Arbeitskopie selbst und steht schon in der Liste.
    if mRow.Kind = TAtlasVcsWorkingCopyKind.Main then
    begin
      Continue;
    end;
    mReason := TAtlasTrackerPathReason.External;
    if mRow.Kind = TAtlasVcsWorkingCopyKind.Submodule then
    begin
      mReason := TAtlasTrackerPathReason.Submodule;
    end;
    Add(AFound, mRow.Folder, AVcs.Kind, mReason, AVcs.WorkingCopy.Root);
  end;
end;

procedure TAtlasTrackerPathSearch.AddWorkingCopy(var AFound: TArray<TAtlasTrackerPathSuggestion>;
  const AFolder: string; AReason: TAtlasTrackerPathReason; const ADetail: string; AWithNested: Boolean);
var
  mVcs: IAtlasVersionControl;
begin
  mVcs := VcsOf(AFolder);
  if mVcs = nil then
  begin
    Exit;
  end;
  Add(AFound, mVcs.WorkingCopy.Root, mVcs.Kind, AReason, ADetail);
  if AWithNested then
  begin
    AddNested(AFound, mVcs);
  end;
end;

procedure TAtlasTrackerPathSearch.AddGroup(var AFound: TArray<TAtlasTrackerPathSuggestion>;
  const AGroupFile: string);
var
  mProject: string;
begin
  if not SameText(ExtractFileExt(AGroupFile), cGroupExtension) or not FileExists(AGroupFile) then
  begin
    Exit;
  end;
  for mProject in TAtlasTrackerPathSuggestions.GroupProjects(AGroupFile,
    TFile.ReadAllText(AGroupFile, TEncoding.UTF8)) do
  begin
    AddWorkingCopy(AFound, ExtractFileDir(mProject), TAtlasTrackerPathReason.Group, ExtractFileName(AGroupFile),
      False);
  end;
end;

procedure TAtlasTrackerPathSearch.AddOrigin(var AFound: TArray<TAtlasTrackerPathSuggestion>;
  const AProject, AOwnerRepo: string);
var
  mRoot, mUrl: string;
  mWorktree: Boolean;
  mReason: TAtlasTrackerPathReason;
begin
  mRoot := TAtlasTrackerPathSuggestions.GitRootOf(ExtractFileDir(AProject));
  if mRoot = '' then
  begin
    Exit;
  end;
  mUrl := TAtlasTrackerPathSuggestions.OriginOf(mRoot, mWorktree);
  if not SameText(TAtlasTrackerPathSuggestions.OwnerRepo(mUrl), AOwnerRepo) then
  begin
    Exit;
  end;
  mReason := TAtlasTrackerPathReason.Remote;
  if mWorktree then
  begin
    mReason := TAtlasTrackerPathReason.Worktree;
  end;
  Add(AFound, mRoot, TAtlasVcsKind.Git, mReason, mUrl);
end;

procedure TAtlasTrackerPathSearch.Run(const AMapping: TAtlasTrackerProjectMapping; const ARecent: TArray<string>;
  var AFound: TArray<TAtlasTrackerPathSuggestion>);
var
  mProject: string;
begin
  AddWorkingCopy(AFound, AMapping.MatchFolder, TAtlasTrackerPathReason.Project, ExtractFileName(AMapping.Match),
    True);
  AddGroup(AFound, AMapping.Match);
  if not TAtlasTrackerPathSuggestions.IsOwnerRepo(AMapping.Project) then
  begin
    Exit;
  end;
  for mProject in ARecent do
  begin
    AddOrigin(AFound, mProject, Trim(AMapping.Project));
  end;
end;

end.
