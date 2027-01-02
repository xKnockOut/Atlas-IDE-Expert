/// <summary>Vertrag zwischen Modulen: Abfragen des Issue-Trackers auflisten, ausführen und Treffer öffnen.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#3807, Modulregeln 6 und 9): Der Tracker kennt Verbindungen, benannte Abfragen
/// (issues.queries) und gespeicherte Suchen und stellt dafür über seinen Scope IAtlasIssueQueries bereit. Die
/// Willkommensseite zeigt damit eigene Kacheln mit den Treffern einer Abfrage und bietet im Dialog die Abfragen zur
/// Auswahl an. Fehlt der Tracker, gibt es keinen Anbieter; die Kachel zeigt dann einen Hinweis. Nur Typen und
/// Interfaces, kein Code; alle Aufrufe und Rückrufe im Hauptthread der IDE.</remarks>
unit Atlas.IDE.Base.Foundation.IssueQueries;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Benannte Abfrage aus issues.queries oder gespeicherte Suche des Trackers (YouTrack, #2439).</summary>
  TAtlasIssueQueryKind = (Named, Saved);

  /// <summary>Ergebnis einer Abfrage: geladen, Tracker nicht eingerichtet, Zugang fehlt oder abgelehnt, Abfrage gibt
  /// es nicht mehr, anderer Fehler (Netz, Zeitlimit, Server).</summary>
  TAtlasIssueQueryOutcome = (Loaded, NotConfigured, Unauthorized, NotFound, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Verbindung zum Tracker zur Auswahl.</summary>
  TAtlasIssueQueryConnection = record
    /// <summary>Name aus issues.connections.</summary>
    Name: string;
    /// <summary>Anzeigename des Anbieters ("YouTrack", "GitHub").</summary>
    Provider: string;
  end;

  /// <summary>Eine Abfrage zur Auswahl und als Teil der Anfrage.</summary>
  TAtlasIssueQueryRef = record
    /// <summary>Art der Abfrage.</summary>
    Kind: TAtlasIssueQueryKind;
    /// <summary>Kennung der gespeicherten Suche im Tracker; '' bei benannten Abfragen.</summary>
    Id: string;
    /// <summary>Name der Abfrage bzw. der gespeicherten Suche.</summary>
    Name: string;
    /// <summary>Name der Verbindung; '' = Tracker des Delphi-Projekts.</summary>
    Connection: string;
    /// <summary>Besitzer einer gespeicherten Suche zur Anzeige ("mine", Name); '' ohne.</summary>
    Owner: string;
  end;

  /// <summary>Anfrage: Abfrage, Delphi-Projekt und Zahl der Treffer.</summary>
  TAtlasIssueQueryRequest = record
    /// <summary>Auszuführende Abfrage.</summary>
    Query: TAtlasIssueQueryRef;
    /// <summary>Aktives Delphi-Projekt (.dproj); bestimmt den Tracker, wenn Query.Connection leer ist.</summary>
    Project: string;
    /// <summary>So viele Treffer liefern; gezählt wird bis zur Grenze des Trackers (Total, More).</summary>
    MaxItems: Integer;
  end;

  /// <summary>Ein Treffer.</summary>
  TAtlasIssueQueryItem = record
    /// <summary>Kennung wie im Tracker ("ATL-412", "#753").</summary>
    Key: string;
    /// <summary>Titel.</summary>
    Title: string;
    /// <summary>Status zur Anzeige; '' unbekannt.</summary>
    State: string;
  end;

  /// <summary>Antwort auf eine Anfrage.</summary>
  TAtlasIssueQueryResult = record
    /// <summary>Ergebnis; nur bei Loaded gelten Items, Total und More.</summary>
    Outcome: TAtlasIssueQueryOutcome;
    /// <summary>Die ersten Treffer, höchstens MaxItems.</summary>
    Items: TArray<TAtlasIssueQueryItem>;
    /// <summary>Zahl der Treffer, soweit gezählt.</summary>
    Total: Integer;
    /// <summary>Es gibt mehr als Total Treffer.</summary>
    More: Boolean;
    /// <summary>Fertiger Fehlertext in der Sprache der Oberfläche; '' bei Loaded.</summary>
    ErrorText: string;
  end;

  /// <summary>Rückruf mit der Antwort, im Hauptthread.</summary>
  TAtlasIssueQueryDone = reference to procedure(const AResult: TAtlasIssueQueryResult);
  /// <summary>Rückruf mit den Abfragen einer Verbindung, im Hauptthread.</summary>
  TAtlasIssueQueryListDone = reference to procedure(const AQueries: TArray<TAtlasIssueQueryRef>);

  /// <summary>Stellt der Tracker bereit: Abfragen auflisten und ausführen.</summary>
  IAtlasIssueQueries = interface
    ['{7C1D94F0-52E8-4B6A-9E37-D08A6B2C5F13}']
    /// <summary>Eingerichtete Verbindungen in ihrer Reihenfolge.</summary>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <summary>Benannte Abfragen, die für AConnection gelten ('' = alle), ohne Netz.</summary>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <summary>Gespeicherte Suchen des Trackers der Verbindung AConnection im Hintergrund holen. Ergebnis wie Load;
    /// 0: Der Tracker kennt keine (GitHub) oder es fehlt ein Zugang, ADone kommt dann nie.</summary>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
    /// <summary>ARequest im Hintergrund ausführen; Ergebnis ist die Nummer der Anfrage für Cancel, größer 0. ADone
    /// kommt genau einmal und erst nach der Rückkehr dieser Methode, auch bei einem Fehler, aber nicht mehr nach
    /// Cancel oder nach dem Abmelden des Trackers. Mehrere Anfragen laufen nacheinander.</summary>
    function Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
    /// <summary>Anfrage ARun verwerfen; ihr Rückruf kommt nicht mehr. Unbekannte und fertige Nummern: nichts.
    /// </summary>
    procedure Cancel(ARun: Integer);
    /// <summary>Vorschau des Issues AKey aus der Antwort auf ARequest zeigen (ohne Vorschau im Browser).</summary>
    procedure Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
    /// <summary>Kennzeichen dessen, was ARequest nach den jetzigen Einstellungen fragt (Tracker, Tracker-Projekt, Text
    /// der Abfrage), ohne Netz. Ein anderes heißt: Gemerkte Treffer gehören zu einer anderen Frage. Ein Hash ohne
    /// Zugangsdaten, darf in einer Datei stehen; '' nach dem Abmelden des Trackers.</summary>
    function Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
    /// <summary>Änderungsnummer der Zugänge: Nach jedem gespeicherten Token eine andere, gilt nur bis zum Ende der
    /// Sitzung. Eine gescheiterte Anfrage lohnt sich dann wieder. 0 nach dem Abmelden des Trackers.</summary>
    function AccessNumber: Integer;
  end;

implementation

end.
