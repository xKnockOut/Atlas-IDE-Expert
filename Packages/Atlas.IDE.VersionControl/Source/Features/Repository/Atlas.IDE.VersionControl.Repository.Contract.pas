/// <summary>Vertrag zum Dienst der Versionsverwaltung: was die Shell einsetzt und wie sie ihn startet und
/// anhält.</summary>
unit Atlas.IDE.VersionControl.Repository.Contract;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Zeigt eine Zeile in der Meldungsansicht.</summary>
  TAtlasIdeVcsMessage = TProc<string>;
  /// <summary>Umsetzung für AFolder; ATimeoutMs = 0: Vorgabe-Zeitlimit.</summary>
  TAtlasIdeVcsOpen = reference to function(const AFolder: string; AProvider: TAtlasVcsProvider;
    const ARunner: IAtlasVcsRunner; ATimeoutMs: Cardinal): IAtlasVersionControl;
  /// <summary>Beobachtet den Prozess AProcess (Handle gehört danach dem Beobachter) und ruft AClosed im Hauptthread,
  /// sobald er endet.</summary>
  TAtlasIdeVcsWatchLogin = reference to procedure(AProcess: THandle; const AClosed: TProc);

  /// <summary>Was die Kompositionswurzel aus dem Kern einsetzt (Prozessläufer, Auswahl, Meldung).</summary>
  TAtlasIdeVcsBackend = record
    /// <summary>Neuer Prozessläufer; ACancelled = nil: ohne Abbruch.</summary>
    NewRunner: TFunc<TFunc<Boolean>, IAtlasVcsRunner>;
    Open: TAtlasIdeVcsOpen;
    /// <summary>Setzt (oder mit nil löscht) die Meldung „git bzw. svn fehlt“.</summary>
    SetToolMissing: TProc<TProc<TAtlasVcsKind>>;
    /// <summary>Gilt die .atlas des Projekts (Einstellung TeamFile)? Nur im Hauptthread.</summary>
    TeamFileWanted: TFunc<Boolean>;
    /// <summary>Offene Konsole von „Anmelden …“ beobachten (#1287).</summary>
    WatchLogin: TAtlasIdeVcsWatchLogin;
  end;

  /// <summary>Beginn und Ende des Dienstes. Den Dienst selbst stellt IAtlasVcsService von Base bereit.</summary>
  IAtlasVcsEngine = interface
    ['{A6D49C03-58B7-4E1F-9270-3FE1C5B8D264}']
    /// <summary>Beim Laden: AMessage zeigt eine Zeile in der Meldungsansicht (Hauptthread).</summary>
    procedure Start(const AMessage: TAtlasIdeVcsMessage; const ABackend: TAtlasIdeVcsBackend);
    /// <summary>Beim Entladen: laufende Aufrufe abbrechen, keine Ergebnisse mehr zustellen.</summary>
    procedure Stop;
    /// <summary>Das größere aus AMinimumMs und TimeoutMs: für Aufrufe, die länger dauern dürfen (Branch anlegen,
    /// Pull, #765).</summary>
    function AtLeast(AMinimumMs: Cardinal): Cardinal;
  end;

implementation

end.
