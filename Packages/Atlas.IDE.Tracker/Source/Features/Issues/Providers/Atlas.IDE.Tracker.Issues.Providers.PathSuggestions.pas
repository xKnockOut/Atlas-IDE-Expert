/// <summary>Vorschläge für Arbeitskopien einer Projektzuordnung aus Gruppen, Repositorys und origin.</summary>
/// <remarks>
/// Setzt IAtlasTrackerPathSuggestions um (#1926). Lesen und Auswerten liegen im Rechenkern
/// (Atlas.IDE.Tracker.Issues.Internals.PathSuggestions); nur AddOrigin vergleicht hier origin mit dem
/// Tracker-Projekt.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.PathSuggestions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Paths;

type
  /// <summary>Setzt IAtlasTrackerPathSuggestions um.</summary>
  TAtlasTrackerPathSuggester = class(TInterfacedObject, IAtlasTrackerPathSuggestions)
  public
    /// <inheritdoc/>
    function IsOwnerRepo(const AProject: string): Boolean;
    /// <inheritdoc/>
    function RecentProjectOf(const AValue: string): string;
    /// <inheritdoc/>
    function GroupProjects(const AGroupFile, AText: string): TArray<string>;
    /// <inheritdoc/>
    procedure Add(var AList: TArray<TAtlasTrackerPathSuggestion>; const AFolder, AKind: string;
      AReason: TAtlasTrackerPathReason; const ADetail: string; const AKnown: TArray<string>);
    /// <inheritdoc/>
    procedure AddOrigin(var AList: TArray<TAtlasTrackerPathSuggestion>; const AProject, AOwnerRepo, AKind: string;
      const AKnown: TArray<string>);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.PathSuggestions;

{ TAtlasTrackerPathSuggester }

function TAtlasTrackerPathSuggester.IsOwnerRepo(const AProject: string): Boolean;
begin
  Result := TAtlasTrackerPathSuggestions.IsOwnerRepo(AProject);
end;

function TAtlasTrackerPathSuggester.RecentProjectOf(const AValue: string): string;
begin
  Result := TAtlasTrackerPathSuggestions.RecentProjectOf(AValue);
end;

function TAtlasTrackerPathSuggester.GroupProjects(const AGroupFile, AText: string): TArray<string>;
begin
  Result := TAtlasTrackerPathSuggestions.GroupProjects(AGroupFile, AText);
end;

procedure TAtlasTrackerPathSuggester.Add(var AList: TArray<TAtlasTrackerPathSuggestion>; const AFolder, AKind: string;
  AReason: TAtlasTrackerPathReason; const ADetail: string; const AKnown: TArray<string>);
begin
  TAtlasTrackerPathSuggestions.Add(AList, TAtlasTrackerPathSuggestions.Suggestion(AFolder, AKind, AReason, ADetail),
    AKnown);
end;

procedure TAtlasTrackerPathSuggester.AddOrigin(var AList: TArray<TAtlasTrackerPathSuggestion>;
  const AProject, AOwnerRepo, AKind: string;
  const AKnown: TArray<string>);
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
  Add(AList, mRoot, AKind, mReason, mUrl, AKnown);
end;

end.
