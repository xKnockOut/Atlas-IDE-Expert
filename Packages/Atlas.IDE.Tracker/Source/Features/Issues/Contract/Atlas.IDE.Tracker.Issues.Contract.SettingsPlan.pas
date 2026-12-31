/// <summary>Vertrag der Prüfungen auf der Seite Issue-Tracker: Verbindung, Werte und Testabfrage.</summary>
/// <remarks>
/// Regeln hinter „Verbindung prüfen“, „Werte vom Tracker laden“ und „Testen“ (#1260, #1263, #1266), ohne VCL und Open
/// Tools API. Die Oberfläche bringt Hintergrundthread, Zugang und Protokoll mit.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SettingsPlan;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Prüfen, laden und testen samt Zustand und Protokollzeilen; ohne eigenen Zustand.</summary>
  IAtlasTrackerSettingsPlan = interface
    ['{70A5A7C3-17BC-4A0B-AE52-D4799A0452AD}']
    /// <summary>Schlüssel des Prüfergebnisses einer Verbindung zu ATarget (Anmeldeziel klein).</summary>
    function StateKey(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Stand für die Liste: ohne Token (AHasToken False) „fehlt“, sonst das gemerkte Ergebnis (AKnown,
    /// AKnownStatus) oder „gespeichert“.</summary>
    function StateOf(AHasToken, AKnown: Boolean; const AKnownStatus: TAtlasTrackerTokenStatus):
      TAtlasTrackerTokenStatus;
    /// <summary>Ziel für „Werte vom Tracker laden“: ATeam (Tracker der .atlas, ATeamConfigured), wenn er derselbe
    /// Anbieter und Server wie ATarget ist (GitHub braucht owner/repo); sonst ATarget.</summary>
    function ValuesTarget(const ATarget: TAtlasTrackerTarget; ATeamConfigured: Boolean;
      const ATeam: TAtlasTrackerTarget): TAtlasTrackerTarget;
    /// <summary>Tracker, bei dem zu AQuery gefragt wird („Testen“, Hilfe beim Tippen): der ihrer Verbindung, ohne
    /// Angabe der ersten in AConnections; False ohne passende Verbindung.</summary>
    function QueryTarget(const AConnections: TArray<TAtlasTrackerConnection>; const AQuery: TAtlasTrackerQuery;
      out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Name der Verbindung aus der .atlas: Dateiname des Projekts AProject ohne Endung.</summary>
    function TeamName(const AProject: string): string;
    /// <summary>Verbindung prüfen: ohne ATransport (kein Token) „fehlt“, sonst eine Anfrage. Im Hintergrund.</summary>
    function CheckConnection(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; ANow: TDateTime): TAtlasTrackerTokenStatus;
    /// <summary>„Werte vom Tracker laden“: Zustände, Felder und Projekte zu ATarget; AStateField leer = Vorgabe.
    /// AProject: GitHub-Projekt für die Optionen des Statusfeldes (#2134). Im Hintergrund.</summary>
    function LoadValues(const AWriter: IAtlasTrackerWriter; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; const AStateField, AProject: string): TAtlasTrackerValueSet;
    /// <summary>„Testen“ der Abfrage in ATarget; ohne ATransport „kein Token“ und kein Netz. Im Hintergrund.</summary>
    function TestQuery(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport): TAtlasTrackerQueryTestResult;
    /// <summary>Grund, warum AResult gescheitert ist, für die Anzeige; '' = gelungen.</summary>
    function ErrorText(const AResult: TAtlasTrackerWriteResult): string;
    /// <summary>Protokollzeile nach der Prüfung einer Verbindung mit Ergebnis AState.</summary>
    function CheckedLog(AState: TAtlasTrackerTokenState): string;
    /// <summary>Protokollzeile nach dem Laden der Werte: Fehler AError und Anzahl AStates der Zustände.</summary>
    function ValuesLog(AError: TAtlasCiFetchError; AStates: Integer): string;
    /// <summary>Protokollzeile nach der Testabfrage beim Anbieter AProvider mit Ergebnis AOutcome.</summary>
    function QueryLog(const AProvider: string; AOutcome: TAtlasTrackerQueryOutcome): string;
  end;

implementation

end.
