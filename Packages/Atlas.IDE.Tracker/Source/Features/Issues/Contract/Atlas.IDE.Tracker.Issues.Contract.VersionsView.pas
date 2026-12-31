/// <summary>Vertrag der Versionen zwischen Steuerung und Oberfläche: was Kachel und Board-Abschnitt zeigen und
/// auslösen, dazu der Dialog „Offene Issues verschieben“.</summary>
/// <remarks>
/// Kachel „Versionen“ und Abschnitt im Fenster „Atlas-Board“ zeigen denselben Stand (TAtlasTrackerVersionsView) und
/// melden dieselben Wünsche (IAtlasTrackerVersionsSource). Die Quelle setzt
/// Atlas.IDE.Tracker.Issues.Internals.IdeVersions um,
/// gezeichnet wird in Atlas.IDE.Tracker.Issues.Hosting.VersionRows. Alle Texte des Standes stehen in der Sprache der
/// Oberfläche. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.VersionsView;

interface

uses
  System.Types,
  Atlas.Plugin.Calls.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
{$SCOPEDENUMS ON}
  /// <summary>Was die Ansicht statt oder neben den Zeilen sagt. NoField: Das Projekt hat kein (bzw. nicht das
  /// eingestellte) Versionsfeld; Failed: noch nie geladen und keine Antwort.</summary>
  TAtlasTrackerVersionsStatus = (NoProject, NoTracker, NoField, NoVersions, Loading, Failed, Ready);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Version, fertig zum Zeichnen.</summary>
  TAtlasTrackerVersionRow = record
    /// <summary>Kennung für die Wünsche an die Quelle.</summary>
    Id: string;
    /// <summary>Name der Version bzw. Titel des Meilensteins.</summary>
    Name: string;
    /// <summary>Tag des Releases ohne Uhrzeit; 0 = ohne.</summary>
    ReleaseDate: TDateTime;
    /// <summary>Zahlen; unbekannte zeigt die Ansicht als „–“.</summary>
    Counts: TAtlasTrackerVersionCounts;
    /// <summary>Beschriftung des Befehls „v2.2.0 als veröffentlicht markieren …“ bzw. „Meilenstein v2.2.0 schließen
    /// …“.</summary>
    ReleaseText: string;
    /// <summary>ReleaseText gesperrt: Grund für den Tooltip; '' = frei.</summary>
    ReleaseLocked: string;
    /// <summary>Beschriftung des Befehls „3 offene Issues verschieben …“; '' = kein Befehl (nichts offen oder Zahl
    /// unbekannt).</summary>
    MoveText: string;
    /// <summary>MoveText gesperrt: Grund für den Tooltip; '' = frei.</summary>
    MoveLocked: string;
  end;

  /// <summary>Was Kachel und Abschnitt jetzt zeigen.</summary>
  TAtlasTrackerVersionsView = record
    /// <summary>Zeilen gibt es nur bei Ready.</summary>
    Status: TAtlasTrackerVersionsStatus;
    /// <summary>Versionen oder Meilensteine (Titel, Tooltip, Befehl).</summary>
    Kind: TAtlasTrackerVersionKind;
    /// <summary>Früheste zuerst, höchstens TAtlasTrackerVersionPlan.cMaxVersions.</summary>
    Rows: TArray<TAtlasTrackerVersionRow>;
    /// <summary>Weitere Versionen im Tracker, die nicht gelesen wurden.</summary>
    More: Integer;
    /// <summary>Der Stand ist alt; ErrorText nennt den Grund.</summary>
    Stale: Boolean;
    /// <summary>Zeitpunkt des Standes (UTC); 0 ohne.</summary>
    Fetched: TDateTime;
    /// <summary>Grund der letzten fehlgeschlagenen Abfrage; '' ohne.</summary>
    ErrorText: string;
    /// <summary>Grund fehlender Zahlen als ganzer Satz („Zahlen fehlen: …“); '' = alle da oder kein Zählen
    /// möglich.</summary>
    CountsText: string;
    /// <summary>Eine Abfrage läuft (auch neben einem gezeigten Stand).</summary>
    Loading: Boolean;
    /// <summary>„Verschiebe 50 von 120 …“ anstelle der Befehle; '' ohne laufendes Verschieben.</summary>
    Progress: string;
    /// <summary>„zuordnen …“ möglich.</summary>
    CanAssign: Boolean;
  end;

  /// <summary>Quelle von Kachel und Abschnitt. Shown (IAtlasShownSource): Die Ansicht wird gezeigt, bei Bedarf im
  /// Hintergrund laden. Eine unbekannte Kennung bewirkt nichts.</summary>
  IAtlasTrackerVersionsSource = interface(IAtlasShownSource)
    ['{9070E1FB-B46D-4FBE-9357-23B0B4EF9D25}']
    /// <summary>Was die Ansicht jetzt zeigt.</summary>
    function View: TAtlasTrackerVersionsView;
    /// <summary>Offene Issues der Version AId in „Meine Issues“ zeigen.</summary>
    procedure ShowOpen(const AId: string);
    /// <summary>Kontextmenü der Version AId an APoint (Bildschirm).</summary>
    procedure ShowMenu(const AId: string; const APoint: TPoint);
    /// <summary>Als veröffentlicht markieren bzw. Meilenstein schließen, mit Rückfrage.</summary>
    procedure Release(const AId: string);
    /// <summary>Offene Issues verschieben, mit Liste und Rückfrage.</summary>
    procedure MoveOpen(const AId: string);
    /// <summary>Laufendes Verschieben nach dem aktuellen Block anhalten.</summary>
    procedure CancelMove;
    /// <summary>Alle Versionen des Projekts im Browser.</summary>
    procedure Browse;
    /// <summary>Dem Projekt einen Tracker zuordnen bzw. sein Versionsfeld wählen (Seite Issue-Tracker).</summary>
    procedure AssignProject;
  end;

  /// <summary>Was der Dialog „Offene Issues verschieben“ zeigt.</summary>
  TAtlasTrackerVersionMoveAsk = record
    /// <summary>Versionen oder Meilensteine.</summary>
    Kind: TAtlasTrackerVersionKind;
    /// <summary>Name der Version, deren Issues verschoben werden.</summary>
    Source: string;
    /// <summary>Ziele in Reihenfolge; das erste ist vorgewählt.</summary>
    Targets: TArray<TAtlasTrackerVersion>;
    /// <summary>„ATL-101  Absturz beim …“ je Zeile, in der Reihenfolge der Kennungen.</summary>
    Lines: TArray<string>;
    /// <summary>Weitere offene Issues, die nicht gelesen wurden; TAtlasTrackerVersionCounts.cUnknown = es gibt
    /// weitere, ihre Zahl ist unbekannt.</summary>
    More: Integer;
    /// <summary>Befehl je Ziel als Vorschau; leer = keine Vorschau (GitHub).</summary>
    Commands: TArray<string>;
  end;

  /// <summary>Bestätigte Wahl aus dem Dialog.</summary>
  TAtlasTrackerVersionMoveAnswer = record
    /// <summary>Platz in Targets.</summary>
    Target: Integer;
    /// <summary>Plätze der angehakten Zeilen, aufsteigend.</summary>
    Checked: TArray<Integer>;
  end;

  /// <summary>Dialoge der Versionen.</summary>
  IAtlasTrackerVersionDialogs = interface
    ['{4738BBCE-26B5-43B0-A7CC-AA039A23C6A9}']
    /// <summary>Liste, Ziel und Rückfrage in einem Dialog; False bei Abbruch oder ohne angehaktes Issue.</summary>
    function AskMove(const AAsk: TAtlasTrackerVersionMoveAsk; out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
  end;

implementation

end.
