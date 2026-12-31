/// <summary>Teile des Anbieters GitHub, die je eine Fähigkeit umsetzen.</summary>
/// <remarks>
/// Vorfahr von TAtlasGitHubTracker, selbst Nachfahr von TAtlasGitHubBulkParts
/// (Abfragen und Befehle), wie TAtlasYouTrackParts bei YouTrack: hält die Teile und reicht ihre
/// Verträge mit "implements" weiter. So bleibt der Anbieter klein, und Supports
/// findet die Fähigkeit am Anbieter. Die Teile zählen über den Anbieter
/// (TAggregatedObject).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubParts;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.GitHubBulkParts,
  Atlas.IDE.Tracker.Issues.Internals.GitHubIssuePart,
  Atlas.IDE.Tracker.Issues.Internals.GitHubRights,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Hält die Teile des Anbieters.</summary>
  TAtlasGitHubParts = class(TAtlasGitHubBulkParts, IAtlasTrackerIssueFields, IAtlasTrackerHistory,
    IAtlasTrackerReactions, IAtlasTrackerRightsReader)
  private
    /// <summary>Teil für Feldleiste (#2434), Verlauf (#2451), Stimmen und Reaktionen (#2457).</summary>
    FIssuePart: TAtlasGitHubIssuePart;
    /// <summary>Lesen der Rechte (#2437).</summary>
    FRights: TAtlasGitHubRightsPart;
  public
    /// <summary>Anbieter samt seinen Teilen.</summary>
    constructor Create;
    /// <summary>Gibt die Teile frei.</summary>
    destructor Destroy; override;
    /// <summary>Feldleiste (#2434), Verlauf (#2451), Stimmen und Reaktionen (#2457).</summary>
    property IssuePart: TAtlasGitHubIssuePart read FIssuePart
      implements IAtlasTrackerIssueFields, IAtlasTrackerHistory, IAtlasTrackerReactions;
    /// <summary>Rechte im Repository (#2437).</summary>
    property Rights: TAtlasGitHubRightsPart read FRights implements IAtlasTrackerRightsReader;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.GitHubParse;

{ TAtlasGitHubParts }

constructor TAtlasGitHubParts.Create;
begin
  inherited Create;
  FIssuePart := TAtlasGitHubIssuePart.Create(Self, TAtlasGitHubParse.UserOf);
  FRights := TAtlasGitHubRightsPart.Create(Self);
end;

destructor TAtlasGitHubParts.Destroy;
begin
  FRights.Free;
  FIssuePart.Free;
  inherited Destroy;
end;

end.
