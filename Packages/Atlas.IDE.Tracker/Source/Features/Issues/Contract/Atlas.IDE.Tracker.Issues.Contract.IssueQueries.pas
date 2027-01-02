/// <summary>Was der Vertrag „Abfragen des Issue-Trackers“ (Base) vom Tracker braucht.</summary>
/// <remarks>
/// Abfragen für eigene Kacheln der Willkommensseite (#3807): was der Vertrag Atlas.IDE.Base.Foundation.IssueQueries
/// vom Tracker braucht. Umgesetzt in Atlas.IDE.Tracker.Issues.Internals.IssueQueries, für Base erfüllt von
/// Atlas.IDE.Tracker.Adapters.IssueQueries.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.IssueQueries;

interface

uses
  Atlas.IDE.Base.Foundation.IssueQueries;

type
  /// <summary>Abfragen des Trackers, wie das Feature Issues sie anbietet; Regeln wie bei IAtlasIssueQueries.
  /// </summary>
  IAtlasTrackerIssueQueries = interface
    ['{E4B7A1C3-06D9-4F52-8B7E-3A95C2F01D68}']
    /// <summary>Eingerichtete Verbindungen in ihrer Reihenfolge.</summary>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <summary>Benannte Abfragen, die für AConnection gelten ('' = alle), ohne Netz.</summary>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <summary>Gespeicherte Suchen von AConnection im Hintergrund holen; 0, wenn es keine gibt.</summary>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
    /// <summary>ARequest im Hintergrund ausführen; Nummer für Cancel, größer 0.</summary>
    function Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
    /// <summary>Anfrage ARun verwerfen; ihr Rückruf kommt nicht mehr.</summary>
    procedure Cancel(ARun: Integer);
    /// <summary>Issue AKey aus der Antwort auf ARequest zeigen.</summary>
    procedure Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
    /// <summary>Kennzeichen dessen, was ARequest jetzt fragt, ohne Netz und Zugangsdaten; '' nach dem Abmelden.
    /// </summary>
    function Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
    /// <summary>Änderungsnummer der Zugänge; 0 nach dem Abmelden.</summary>
    function AccessNumber: Integer;
  end;

implementation

end.
