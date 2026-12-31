/// <summary>Stimmen und Reaktionen im Fenster „Atlas-Issue“ (#2457): Vertrag zwischen Ansicht und Steuerung.</summary>
/// <remarks>Gezeigt wird, was in TAtlasTrackerDetails.Votes und TAtlasTrackerComment.Reactions steht; die Ansicht
/// baut beides mit jedem ShowDetails neu auf. Die Steuerung sagt nur, was erlaubt ist, und reicht nach einem Klick den
/// vorläufigen Stand nach, damit nicht das ganze Issue neu gebaut wird.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.ReactionsView;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Was am gezeigten Issue erlaubt ist.</summary>
  TAtlasIssueReactionsRules = record
    /// <summary>Stimmen und Reaktionen zeigen (issues.reactions an); sonst fehlen sie ganz.</summary>
    Shown: Boolean;
    /// <summary>Warum man nicht abstimmen kann, als Tooltip am Abzeichen; '' = Klick erlaubt.</summary>
    VoteLock: string;
    /// <summary>Warum man nicht reagieren kann, als Tooltip an der Reaktion; '' = Klick erlaubt.</summary>
    ReactLock: string;
    /// <summary>Namen für die Auswahl „＋“, häufige zuerst; leer = ohne „＋“.</summary>
    Names: TArray<string>;
  end;

  /// <summary>Wünsche der Ansicht an die Steuerung; nil = nichts.</summary>
  TAtlasIssueReactionsEvents = record
    /// <summary>Abzeichen der Stimmen angeklickt: True = stimmen, False = eigene Stimme zurücknehmen.</summary>
    Vote: TProc<Boolean>;
    /// <summary>Reaktion (Kommentar-ID, Name) angeklickt bzw. gewählt: True = setzen, False = entfernen.</summary>
    React: TProc<string, string, Boolean>;
  end;

  /// <summary>Stimmen im Kopf und Reaktionen unter den Kommentaren.</summary>
  IAtlasIssueReactionsView = interface
    ['{E2D60B7A-4F13-4C58-9A8E-1B7C3F0592D4}']
    /// <summary>Gilt für das gezeigte und für jedes weitere Issue, bis zum nächsten Aufruf.</summary>
    procedure SetRules(const ARules: TAtlasIssueReactionsRules);
    /// <summary>Stimmen des gezeigten Issues; Bildlauf und Fokus bleiben.</summary>
    procedure ShowVotes(const AVotes: TAtlasTrackerVotes);
    /// <summary>Reaktionen des Kommentars ACommentId; ein eingeklappter oder unbekannter Kommentar wird
    /// übergangen, der neue Stand gilt auch nach dem Aufklappen.</summary>
    procedure ShowReactions(const ACommentId: string; const AReactions: TArray<TAtlasTrackerReaction>);
    /// <summary>Lesezugriff für Events.</summary>
    function GetEvents: TAtlasIssueReactionsEvents;
    /// <summary>Schreibzugriff für Events.</summary>
    procedure SetEvents(const AEvents: TAtlasIssueReactionsEvents);
    /// <summary>Wünsche der Ansicht.</summary>
    property Events: TAtlasIssueReactionsEvents read GetEvents write SetEvents;
  end;

implementation

end.
