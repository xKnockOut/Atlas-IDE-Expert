/// <summary>Teile des Anbieters YouTrack, die je eine Fähigkeit umsetzen.</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackTracker, selbst Nachfahr von TAtlasYouTrackBulkParts
/// (Abfragen, Befehl auf mehrere Issues): hält die Teile und reicht ihre Verträge mit "implements" weiter. So
/// bleibt der Anbieter klein, und Supports findet die Fähigkeit am Anbieter. Die
/// Teile zählen über den Anbieter (TAggregatedObject).</remarks>
unit Atlas.IDE.Tracker.Issues.YouTrackParts;

interface

uses
  Atlas.IDE.Tracker.Issues.YouTrackRights,
  Atlas.IDE.Tracker.Issues.YouTrackBulkParts,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Hält die Teile des Anbieters.</summary>
  TAtlasYouTrackParts = class(TAtlasYouTrackBulkParts, IAtlasTrackerRightsReader)
  private
    /// <summary>Lesen der Rechte (#2437).</summary>
    FRights: TAtlasYouTrackRightsPart;
  public
    /// <summary>Anbieter samt seinen Teilen.</summary>
    constructor Create;
    /// <summary>Gibt die Teile frei.</summary>
    destructor Destroy; override;
    /// <summary>Rechte des angemeldeten Benutzers (#2437).</summary>
    property Rights: TAtlasYouTrackRightsPart read FRights implements IAtlasTrackerRightsReader;
  end;

implementation

{ TAtlasYouTrackParts }

constructor TAtlasYouTrackParts.Create;
begin
  inherited Create;
  FRights := TAtlasYouTrackRightsPart.Create(Self);
end;

destructor TAtlasYouTrackParts.Destroy;
begin
  FRights.Free;
  inherited Destroy;
end;

end.
