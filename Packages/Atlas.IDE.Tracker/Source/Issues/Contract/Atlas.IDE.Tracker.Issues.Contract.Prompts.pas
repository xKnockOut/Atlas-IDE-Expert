/// <summary>Rückfragen und Zwischenablage für die Steuerung des Trackers; ohne Fenster antwortet eine stille
/// Fassung.</summary>
/// <remarks>
/// Rückfragen und Zwischenablage für die Steuerung des Trackers (#3093): Die Logik fragt über IAtlasTrackerPrompts,
/// das Fenster (Hosting) zeigt die Abfrage. Ohne Fenster (Tests) antwortet eine stille Fassung mit „Nein“.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Prompts;

interface

type
  /// <summary>Abfragen an den Benutzer; modal im Hauptthread.</summary>
  IAtlasTrackerPrompts = interface
    ['{673705AE-632D-4E59-948C-4EA9F1DE165F}']
    /// <summary>Frage mit „Ja“ und „Nein“; True bei „Ja“.</summary>
    function Confirm(const AText: string): Boolean;
    /// <summary>Wie Confirm für einen Schritt, den Atlas nicht zurücknehmen kann: Die Eingabetaste wählt „Nein“.
    /// </summary>
    function ConfirmRisk(const AText: string): Boolean;
    /// <summary>Hinweis mit „OK“.</summary>
    procedure Inform(const AText: string);
    /// <summary>Warnung mit „OK“.</summary>
    procedure Warn(const AText: string);
    /// <summary>Einzeiliger Text mit Titel ACaption und Beschriftung APrompt; AValue vorbelegt. False bei Abbruch.
    /// </summary>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <summary>Benutzer und API-Token für den Build-Server AServer (#763); das Token verdeckt und nie vorbelegt.
    /// AUserOptional: Der Server nimmt auch ein Token ohne Benutzer (#1435), die Beschriftung sagt es. False bei
    /// Abbruch; beide leer = Zugang entfernen.</summary>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <summary>Nur ein Token, verdeckt (Issue-Tracker #765, GitHub Actions und GitLab CI #1435). False bei Abbruch;
    /// leer = Zugang entfernen.</summary>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <summary>Text in die Zwischenablage; False, wenn sie gerade belegt ist.</summary>
    function CopyText(const AText: string): Boolean;
  end;

implementation

end.
