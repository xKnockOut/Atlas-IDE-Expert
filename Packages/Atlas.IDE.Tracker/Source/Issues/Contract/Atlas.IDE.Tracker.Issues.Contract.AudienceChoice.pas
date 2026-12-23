/// <summary>Vertrag der Auswahl „Für alle“ bzw. einer Gruppe an einem Kommentarfeld (#2436).</summary>
/// <remarks>
/// Ein Fenster bekommt je Tracker-Projekt eine Auswahl und behält sie; das Steuerelement zeigt sie nur an. Beim Senden
/// fragt der Aufrufer Audience. Ohne Auswahl (nil: GitHub) gibt es nichts zu wählen. Bis der Benutzer wählt, folgt sie
/// der Vorgabe des Projekts. Geänderte Einstellungen, ein anderer Zugang und das Schließen des Fensters ändern
/// dasselbe Objekt, und das Steuerelement erfährt es: So wird immer für die gesendet, die es zeigt.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Contract.AudienceChoice;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Auswahl, wer einen neuen Kommentar sieht. Nur im Hauptthread.</summary>
  IAtlasAudienceChoice = interface
    ['{5C0E8D17-3B94-4A6F-9E21-D7F4A05B6C83}']
    /// <summary>Zeilen der Auswahl: zuerst für alle (leere Gruppe), dann die Gruppen nach Namen.</summary>
    function Rows: TArray<TAtlasCommentGroup>;
    /// <summary>Gewählte Zeile in Rows; ohne Wahl des Benutzers die Vorgabe des Projekts.</summary>
    function Selected: Integer;
    /// <summary>Der Benutzer wählt Zeile AIndex; außerhalb von Rows passiert nichts.</summary>
    procedure Select(AIndex: Integer);
    /// <summary>Für wen der Kommentar geschrieben wird: genau das, was gewählt gezeigt wird.</summary>
    function Audience: TAtlasCommentAudience;
    /// <summary>Weitere Gruppen anbieten (die an gezeigten Kommentaren stehen); die Wahl bleibt.</summary>
    procedure Offer(const AGroups: TArray<TAtlasCommentGroup>);
    /// <summary>Ein Feld zeigt die Auswahl: Gruppen im Hintergrund lesen, wenn sie fehlen, auch nach einem Fehler;
    /// AChanged, sobald sich Rows oder Selected ändert. Ein neuer Aufruf ersetzt AChanged des vorigen.</summary>
    procedure Watch(const AChanged: TProc);
    /// <summary>AChanged aus Watch vergessen; die Wahl bleibt.</summary>
    procedure Unwatch;
    /// <summary>Gelesen, aber der Tracker nennt dem Benutzer keine Gruppen (ihm fehlt das Recht dazu).</summary>
    function NoGroups: Boolean;
    /// <summary>Einstellungen geändert: Ohne Wahl des Benutzers gilt die neue Vorgabe; seine Wahl bleibt.</summary>
    procedure FollowDefault;
    /// <summary>Wahl des Benutzers vergessen: Es gilt wieder die Vorgabe des Projekts.</summary>
    procedure Reset;
    /// <summary>Fenster geschlossen, aber Text steht noch im Feld: Die Wahl gilt nur noch für ihn, bis Release oder bis
    /// der Benutzer neu wählt.</summary>
    procedure Hold;
    /// <summary>Im Feld steht ein Text, der nur für AGroup gedacht ist (Entwurf): AGroup anbieten und wählen, bis
    /// Release oder bis der Benutzer neu wählt. Leer passiert nichts.</summary>
    procedure HoldGroup(const AGroup: TAtlasCommentGroup);
    /// <summary>Der Text aus Hold bzw. HoldGroup ist fort: Hat der Benutzer seither nicht neu gewählt, gilt nach Hold
    /// die Vorgabe, nach HoldGroup wieder die Wahl von davor.</summary>
    procedure Release;
    /// <summary>„Aktualisieren“: Gruppen lesen, wenn sie noch fehlen und ein Feld die Auswahl zeigt.</summary>
    procedure Reload;
    /// <summary>Anderer Zugang (Token): Die Gruppen des alten gelten nicht mehr, auch nicht aus einer laufenden
    /// Abfrage; zeigt ein Feld die Auswahl, werden die des neuen gelesen, sonst beim nächsten Watch. Die Wahl
    /// bleibt.</summary>
    procedure AccessChanged;
  end;

  /// <summary>Neue Auswahl für Kommentare zum Issue mit dieser Kennung bei einem Tracker; nil, wenn er keine
  /// Sichtbarkeit kennt.</summary>
  TAtlasAudienceHook = TFunc<TAtlasTrackerTarget, string, IAtlasAudienceChoice>;

implementation

end.
