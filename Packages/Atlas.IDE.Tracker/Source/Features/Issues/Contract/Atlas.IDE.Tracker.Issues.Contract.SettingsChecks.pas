/// <summary>Vertrag der laufenden Prüfungen auf der Seite Issue-Tracker: im Hintergrund, mit gemerktem Ergebnis.</summary>
/// <remarks>
/// „Verbindung prüfen“ (#1260), „Testen“ einer Abfrage (#1263) und „Werte vom Tracker laden“ (#1266). Regeln und Texte
/// dazu hat IAtlasTrackerSettingsPlan.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.SettingsChecks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet;

type
  /// <summary>Prüfungen der Seite Issue-Tracker: eine Abfrage je Klick im Hintergrund, Ergebnis je Server bis Release.
  /// Alle Aufrufe im Hauptthread.</summary>
  IAtlasTrackerSettingsChecks = interface
    ['{3F9B7C52-6E18-4D0A-B1C7-52A9E4F08D36}']
    /// <summary>Zustand ohne Netz: ohne Token „fehlt“, sonst das Ergebnis der letzten Prüfung oder „gespeichert“.
    /// </summary>
    function State(const AAccess: IAtlasTrackerAccess;
      const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus;
    /// <summary>Nach „Token hinterlegen …“ oder Entfernen: Ergebnis der letzten Prüfung verwerfen.</summary>
    procedure Forget(const AConnection: TAtlasTrackerConnection);
    /// <summary>„Verbindung prüfen“ im Hintergrund; ADone danach im Hauptthread.</summary>
    procedure Check(const AAccess: IAtlasTrackerAccess; const AConnection: TAtlasTrackerConnection;
      const ADone: TProc);
    /// <summary>„Testen“ einer Abfrage im Hintergrund; ADone danach im Hauptthread.</summary>
    procedure TestQuery(const AAccess: IAtlasTrackerAccess; const AConnection: TAtlasTrackerConnection;
      const ATarget: TAtlasTrackerTarget; const ADone: TAtlasQueryTestDone);
    /// <summary>„Werte vom Tracker laden“ für ATarget im Hintergrund; ADone danach im Hauptthread mit den Werten und
    /// dem Grund eines Fehlers ('' = geladen). AProject: GitHub-Projekt für die Optionen des Statusfeldes (#2134).
    /// </summary>
    procedure LoadValues(const AAccess: IAtlasTrackerAccess; const AProviderName: string;
      const ATarget: TAtlasTrackerTarget; const AStateField, AProject: string;
      const ADone: TProc<TAtlasTrackerValueSet, string>);
    /// <summary>Beim Abmelden: auf laufende Prüfungen warten, Ergebnisse freigeben. Danach kommt nichts mehr an.
    /// </summary>
    procedure Release;
  end;

implementation

end.
