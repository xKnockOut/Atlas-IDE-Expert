/// <summary>Für Issues stimmen und auf Kommentare reagieren (#2457): Fähigkeit eines Anbieters.</summary>
/// <remarks>Gelesen werden Stimmen und Reaktionen mit den Details (TAtlasTrackerDetails.Votes,
/// TAtlasTrackerComment.Reactions).</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Reactions;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Stimmen und Reaktionen schreiben; optional am Anbieter. Im Hintergrund, höchstens ACall.TimeoutMs, nur
  /// mit Token beim eingetragenen Server.</summary>
  IAtlasTrackerReactions = interface
    ['{5B7E0C93-2D4A-4F61-A8C5-91E3D06B4F28}']
    /// <summary>Namen der Reaktionen zur Auswahl, häufige zuerst.</summary>
    function ReactionNames: TArray<string>;
    /// <summary>Für AKey stimmen (AOn) bzw. die eigene Stimme zurücknehmen.</summary>
    function Vote(const ACall: TAtlasTrackerCall; const AKey: string; AOn: Boolean): TAtlasTrackerWriteResult;
    /// <summary>Auf den Kommentar AComment von AKey mit AReaction (Name, zum Entfernen auch OwnId) reagieren bzw. die
    /// eigene Reaktion entfernen.</summary>
    function React(const ACall: TAtlasTrackerCall; const AKey: string; const AComment: TAtlasTrackerComment;
      const AReaction: TAtlasTrackerReaction; AOn: Boolean): TAtlasTrackerWriteResult;
  end;

implementation

end.
