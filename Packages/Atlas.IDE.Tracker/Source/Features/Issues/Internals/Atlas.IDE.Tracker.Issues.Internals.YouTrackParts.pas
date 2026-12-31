/// <summary>Teile des Anbieters YouTrack, die je eine Fähigkeit umsetzen.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker, selbst Nachfahr von TAtlasYouTrackBulkParts
/// (Abfragen, Befehl auf mehrere Issues): hält die Teile und reicht ihre Verträge mit "implements" weiter. So
/// bleibt der Anbieter klein, und Supports findet die Fähigkeit am Anbieter. Die
/// Teile zählen über den Anbieter (TAggregatedObject).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackParts;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.YouTrackFields,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackHistory,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackReactions,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackRights,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackComments,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackStars,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackBulkParts,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.Reactions,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups;

type
  /// <summary>Hält die Teile des Anbieters.</summary>
  TAtlasYouTrackParts = class(TAtlasYouTrackBulkParts, IAtlasTrackerIssueFields, IAtlasTrackerHistory,
    IAtlasTrackerReactions, IAtlasTrackerRightsReader, IAtlasTrackerCommentGroups, IAtlasTrackerStars)
  private
    /// <summary>Felder eines Issues (#2434).</summary>
    FFields: TAtlasYouTrackFieldsPart;
    /// <summary>Verlauf eines Issues (#2451).</summary>
    FHistory: TAtlasYouTrackHistoryPart;
    /// <summary>Stimmen und Reaktionen (#2457).</summary>
    FReactions: TAtlasYouTrackReactionsPart;
    /// <summary>Lesen der Rechte (#2437).</summary>
    FRights: TAtlasYouTrackRightsPart;
    /// <summary>Gruppen und Vorgabe der Sichtbarkeit (#2436).</summary>
    FGroups: TAtlasYouTrackGroupsPart;
    /// <summary>Stern „Beobachten“ (#2435).</summary>
    FStars: TAtlasYouTrackStarsPart;
  public
    /// <summary>Anbieter samt seinen Teilen; Kommentare ohne Wahl sehen alle.</summary>
    constructor Create; overload;
    /// <summary>Anbieter samt seinen Teilen; ADefaults nennt je Projekt, wer Kommentare ohne Wahl sieht.</summary>
    constructor Create(const ADefaults: IAtlasCommentDefaults); overload;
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
    /// <summary>Sichtbarkeit von Kommentaren (#2436).</summary>
    property Groups: TAtlasYouTrackGroupsPart read FGroups implements IAtlasTrackerCommentGroups;
    /// <summary>Beobachten (#2435).</summary>
    property Stars: TAtlasYouTrackStarsPart read FStars implements IAtlasTrackerStars;
  end;

implementation

{ TAtlasYouTrackParts }

constructor TAtlasYouTrackParts.Create;
begin
  Create(nil);
end;

constructor TAtlasYouTrackParts.Create(const ADefaults: IAtlasCommentDefaults);
begin
  inherited Create;
  FFields := TAtlasYouTrackFieldsPart.Create(Self, ADefaults);
  FHistory := TAtlasYouTrackHistoryPart.Create(Self);
  FReactions := TAtlasYouTrackReactionsPart.Create(Self);
  FRights := TAtlasYouTrackRightsPart.Create(Self);
  FGroups := TAtlasYouTrackGroupsPart.Create(Self, ADefaults);
  FStars := TAtlasYouTrackStarsPart.Create(Self);
end;

destructor TAtlasYouTrackParts.Destroy;
begin
  FStars.Free;
  FGroups.Free;
  FRights.Free;
  FReactions.Free;
  FHistory.Free;
  FFields.Free;
  inherited Destroy;
end;

end.
