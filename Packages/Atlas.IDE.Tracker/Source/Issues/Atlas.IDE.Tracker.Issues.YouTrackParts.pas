/// <summary>Teile des Anbieters YouTrack, die je eine Fähigkeit umsetzen.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker, selbst Nachfahr von TAtlasYouTrackBulkParts
/// (Abfragen, Befehl auf mehrere Issues): hält die Teile und reicht ihre Verträge mit "implements" weiter. So
/// bleibt der Anbieter klein, und Supports findet die Fähigkeit am Anbieter. Die
/// Teile zählen über den Anbieter (TAggregatedObject).</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackParts;

interface

uses
  Atlas.IDE.Tracker.Issues.YouTrackFields,
  Atlas.IDE.Tracker.Issues.YouTrackHistory,
  Atlas.IDE.Tracker.Issues.YouTrackReactions,
  Atlas.IDE.Tracker.Issues.YouTrackRights,
  Atlas.IDE.Tracker.Issues.YouTrackBulkParts,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Hält die Teile des Anbieters.</summary>
  TAtlasYouTrackParts = class(TAtlasYouTrackBulkParts, IAtlasTrackerIssueFields, IAtlasTrackerHistory,
    IAtlasTrackerReactions, IAtlasTrackerRightsReader)
  private
    /// <summary>Felder eines Issues (#2434).</summary>
    FFields: TAtlasYouTrackFieldsPart;
    /// <summary>Verlauf eines Issues (#2451).</summary>
    FHistory: TAtlasYouTrackHistoryPart;
    /// <summary>Stimmen und Reaktionen (#2457).</summary>
    FReactions: TAtlasYouTrackReactionsPart;
    /// <summary>Lesen der Rechte (#2437).</summary>
    FRights: TAtlasYouTrackRightsPart;
  public
    /// <summary>Anbieter samt seinen Teilen.</summary>
    constructor Create;
    /// <summary>Gibt die Teile frei.</summary>
    destructor Destroy; override;
    /// <summary>Felder eines Issues lesen und ändern (#2434).</summary>
    property IssueFields: TAtlasYouTrackFieldsPart read FFields implements IAtlasTrackerIssueFields;
    /// <summary>Verlauf eines Issues (#2451).</summary>
    property History: TAtlasYouTrackHistoryPart read FHistory implements IAtlasTrackerHistory;
    /// <summary>Stimmen am Issue und Reaktionen auf Kommentare (#2457).</summary>
    property Reactions: TAtlasYouTrackReactionsPart read FReactions implements IAtlasTrackerReactions;
    /// <summary>Rechte des angemeldeten Benutzers (#2437).</summary>
    property Rights: TAtlasYouTrackRightsPart read FRights implements IAtlasTrackerRightsReader;
  end;

implementation

{ TAtlasYouTrackParts }

constructor TAtlasYouTrackParts.Create;
begin
  inherited Create;
  FFields := TAtlasYouTrackFieldsPart.Create(Self);
  FHistory := TAtlasYouTrackHistoryPart.Create(Self);
  FReactions := TAtlasYouTrackReactionsPart.Create(Self);
  FRights := TAtlasYouTrackRightsPart.Create(Self);
end;

destructor TAtlasYouTrackParts.Destroy;
begin
  FRights.Free;
  FReactions.Free;
  FHistory.Free;
  FFields.Free;
  inherited Destroy;
end;

end.
