/// <summary>„Prüfen“ und „Vorschlagen …“ für die Arbeitskopien einer Projektzuordnung.</summary>
/// <remarks>
/// Setzt IAtlasTrackerPathSuggestions um (#1926, #1929) über die Suche (Atlas.IDE.Tracker.Issues.Internals.PathSearch)
/// und das Auswerten von Texten (Atlas.IDE.Tracker.Issues.Internals.PathSuggestions).</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.PathSuggestions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Paths,
  Atlas.IDE.Tracker.Issues.Contract.Projects;

type
  /// <summary>Setzt IAtlasTrackerPathSuggestions um.</summary>
  TAtlasTrackerPathSuggester = class(TInterfacedObject, IAtlasTrackerPathSuggestions)
  public
    /// <inheritdoc/>
    function IsOwnerRepo(const AProject: string): Boolean;
    /// <inheritdoc/>
    function RecentProjectOf(const AValue: string): string;
    /// <inheritdoc/>
    function Check(const AFolder: string; const AVcs: TAtlasTrackerVcsLookup): TAtlasTrackerPathState;
    /// <inheritdoc/>
    procedure Search(const AMapping: TAtlasTrackerProjectMapping; const ARecent: TArray<string>;
      const AVcs: TAtlasTrackerVcsLookup; var AFound: TArray<TAtlasTrackerPathSuggestion>);
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.PathSearch,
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

function TAtlasTrackerPathSuggester.Check(const AFolder: string;
  const AVcs: TAtlasTrackerVcsLookup): TAtlasTrackerPathState;
var
  mSearch: TAtlasTrackerPathSearch;
begin
  mSearch := TAtlasTrackerPathSearch.Create(AVcs, nil);
  try
    Result := mSearch.Check(AFolder);
  finally
    mSearch.Free;
  end;
end;

procedure TAtlasTrackerPathSuggester.Search(const AMapping: TAtlasTrackerProjectMapping;
  const ARecent: TArray<string>; const AVcs: TAtlasTrackerVcsLookup;
  var AFound: TArray<TAtlasTrackerPathSuggestion>);
var
  mSearch: TAtlasTrackerPathSearch;
begin
  mSearch := TAtlasTrackerPathSearch.Create(AVcs, AMapping.Paths);
  try
    mSearch.Run(AMapping, ARecent, AFound);
  finally
    mSearch.Free;
  end;
end;

end.
