/// <summary>Vertrag der Auswahl „Für alle“ bzw. einer Gruppe an einem Kommentarfeld (#2436).</summary>
/// <remarks>
/// Ein Fenster bekommt je Tracker-Projekt eine Auswahl und behält sie, bis es geschlossen wird; das Steuerelement zeigt
/// sie nur an. Beim Senden fragt der Aufrufer Audience. Ohne Auswahl (nil: GitHub) gibt es nichts zu wählen.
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
    /// <summary>Gewählte Zeile in Rows; anfangs die Vorgabe des Projekts.</summary>
    function Selected: Integer;
    /// <summary>Zeile AIndex wählen; außerhalb von Rows passiert nichts.</summary>
    procedure Select(AIndex: Integer);
    /// <summary>Für wen der Kommentar geschrieben wird: genau das, was gewählt gezeigt wird.</summary>
    function Audience: TAtlasCommentAudience;
    /// <summary>Weitere Gruppen anbieten (die an gezeigten Kommentaren stehen); die Wahl bleibt.</summary>
    procedure Offer(const AGroups: TArray<TAtlasCommentGroup>);
    /// <summary>Gruppen beim ersten Aufruf im Hintergrund lesen; AChanged, sobald sich Rows ändert, auch nach Offer.
    /// Ein neuer Aufruf ersetzt AChanged des vorigen.</summary>
    procedure Watch(const AChanged: TProc);
    /// <summary>AChanged aus Watch vergessen; die Wahl bleibt.</summary>
    procedure Unwatch;
    /// <summary>Gelesen, aber der Tracker nennt dem Benutzer keine Gruppen (ihm fehlt das Recht dazu).</summary>
    function NoGroups: Boolean;
  end;

  /// <summary>Neue Auswahl für Kommentare zum Issue mit dieser Kennung bei einem Tracker; nil, wenn er keine
  /// Sichtbarkeit kennt.</summary>
  TAtlasAudienceHook = TFunc<TAtlasTrackerTarget, string, IAtlasAudienceChoice>;

implementation

end.
