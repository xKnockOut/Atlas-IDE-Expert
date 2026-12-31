/// <summary>Vertrag zum Dienst der Versionsverwaltung: was die Shell einsetzt und wie sie ihn startet und
/// anhält.</summary>
unit Atlas.IDE.VersionControl.Repository.Contract;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Contract.VersionControl;

type
  /// <summary>Zeigt eine Zeile in der Meldungsansicht.</summary>
  TAtlasIdeVcsMessage = TProc<string>;
  /// <summary>Umsetzung für AFolder; ATimeoutMs = 0: Vorgabe-Zeitlimit.</summary>
  TAtlasIdeVcsOpen = reference to function(const AFolder: string; AProvider: TAtlasVcsProvider;
    const ARunner: IAtlasVcsRunner; ATimeoutMs: Cardinal): IAtlasVersionControl;
  /// <summary>Startet ACommandLine sichtbar in AFolder und ruft AClosed im Hauptthread, sobald die Konsole zu ist.
  /// False, wenn sie nicht startet.</summary>
  TAtlasIdeVcsOpenLogin = reference to function(const ACommandLine, AFolder: string; const AClosed: TProc): Boolean;

  /// <summary>Was die Kompositionswurzel aus dem Kern einsetzt (Prozessläufer, Auswahl, Meldung).</summary>
  TAtlasIdeVcsBackend = record
    /// <summary>Neuer Prozessläufer; ACancelled = nil: ohne Abbruch.</summary>
    NewRunner: TFunc<TFunc<Boolean>, IAtlasVcsRunner>;
    Open: TAtlasIdeVcsOpen;
    /// <summary>Setzt (oder mit nil löscht) die Meldung „git bzw. svn fehlt“.</summary>
    SetToolMissing: TProc<TProc<TAtlasVcsKind>>;
    /// <summary>Gilt die .atlas des Projekts (Einstellung TeamFile)? Nur im Hauptthread.</summary>
    TeamFileWanted: TFunc<Boolean>;
    /// <summary>Konsole von „Anmelden …“ öffnen und beobachten (#1287).</summary>
    OpenLogin: TAtlasIdeVcsOpenLogin;
    /// <summary>Globale Einstellungsdatei (%APPDATA%\Atlas\settings.json); aus jedem Thread.</summary>
    SettingsFile: TFunc<string>;
  end;

  /// <summary>Dienst der Versionsverwaltung, einmal je Modul: Zustand, Beginn und Ende. Base und andere Module
  /// erreichen ihn als IAtlasVcsService.</summary>
  IAtlasVcsEngine = interface
    ['{0F4B7A92-D1C3-4E68-A5B0-7C29E8D6134F}']
    /// <summary>Beim Laden: AMessage zeigt eine Zeile in der Meldungsansicht (Hauptthread).</summary>
    procedure Start(const AMessage: TAtlasIdeVcsMessage);
    /// <summary>Beim Entladen: laufende Aufrufe abbrechen, keine Ergebnisse mehr zustellen.</summary>
    procedure Stop;
    /// <summary>Eine Zeile in der Meldungsansicht (#1288, Fortschritt beim Anlegen eines Branchs); aus jedem
    /// Thread, gezeigt im Hauptthread, nach Stop wirkungslos.</summary>
    procedure Report(const AText: string);
    /// <summary>Wirksamer Wert von vcs.provider.</summary>
    function Provider: TAtlasVcsProvider;
    /// <summary>Zeitlimit je Aufruf aus vcs.timeoutSeconds (#1285) in Millisekunden.</summary>
    function TimeoutMs: Cardinal;
    /// <summary>Das größere aus AMinimumMs und TimeoutMs: für Aufrufe, die länger dauern dürfen (Branch anlegen,
    /// Pull, #765).</summary>
    function AtLeast(AMinimumMs: Cardinal): Cardinal;
    /// <summary>Settings.json neu lesen, auch wenn sich der Zeitstempel nicht geändert hat (nach dem Speichern der
    /// Optionsseite).</summary>
    procedure Reload;
    /// <summary>Umsetzung für AFolder (z. B. Ordner des Projekts); leer, wenn abgeschaltet oder ohne Arbeitskopie; nil
    /// vor dem ersten Start. ATimeoutMs: Zeitlimit je Aufruf (Willkommensseite: 1 s, #592), 0 = vcs.timeoutSeconds.
    /// </summary>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <summary>Hauptbranch für AProjectFile (.dproj) aus .atlas bzw. vcs.projects; '' = raten.</summary>
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    /// <summary>Persönliche Zeilen aus vcs.projects (settings.json).</summary>
    function Projects: TArray<TAtlasVcsProjectMapping>;
    /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; nach Stop wirkungslos. False, wenn nichts
    /// gestartet wurde (vor Start, nach Stop): Dann kommt ADone nie.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Fundort von git bzw. svn für den eingetragenen, noch nicht gespeicherten Pfad APath (#1285), nur
    /// Dateiprüfung; darf im Hauptthread laufen.</summary>
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    /// <summary>„Prüfen“ (#1285): git --version bzw. svn --version --quiet im Hintergrund, ADone im Hauptthread.
    /// False, wenn nichts gestartet wurde.</summary>
    function CheckTool(AKind: TAtlasVcsKind; const APath: string;
      const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    /// <summary>Stand für das Projekt AProjectFile (.groupproj bzw. .dproj; Arbeitskopie seines Ordners) im
    /// Hintergrund, ADone im Hauptthread (#1285, „Aktuelles Projekt“). Ohne Projekt, ohne Arbeitskopie oder
    /// abgeschaltet kommt ADone sofort. False, wenn nichts gestartet wurde.
    /// Für das aktive Projekt AProjectFile (.dproj) in der geöffneten .groupproj AGroupFile (leer ohne): Art
    /// und Hauptbranch nach vcs.projects und .atlas (#1286); ProjectFile im Ergebnis ist die Gruppe, sonst die
    /// .dproj.</summary>
    function QueryProject(const AProjectFile, AGroupFile: string;
      const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    /// <summary>Zugang zum Server für die Arbeitskopie von AFolder prüfen (#1287): einmal im Hintergrund,
    /// Zeitgrenze 10 s, ohne Rückfrage; ADone im Hauptthread, das Ergebnis merkt sich die Sitzung. Ohne
    /// Arbeitskopie kommt ADone sofort. False, wenn nichts gestartet wurde.</summary>
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    /// <summary>Letztes Ergebnis von CheckServer für AFolder in dieser Sitzung; State Unknown ohne.</summary>
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    /// <summary>„Anmelden …“ (#1287): sichtbare Konsole im Wurzelordner mit git fetch &lt;Remote&gt; bzw. svn info
    /// ^/, damit Git Credential Manager bzw. svn fragen und speichern; AClosed im Hauptthread, sobald man das
    /// Fenster schließt. False, wenn nichts gestartet wurde.</summary>
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

implementation

end.
