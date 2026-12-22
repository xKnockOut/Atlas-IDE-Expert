/// <summary>Contract der Arbeitssitzung je Branch: Stand der offenen Dateien, Ablage und was der Benutzer davon
/// erfährt.</summary>
/// <remarks>
/// Arbeitssitzung je Branch (#513). Die Typen gehen zwischen Ablauf (Sessions.Flow), Ablage (Providers.Store),
/// Editor und Hinweis (Hosting) hin und her. Zeilen und Spalten zählen ab 1 wie in der Open Tools API.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Contract;

interface

type
  /// <summary>Eine offene Datei der Sitzung.</summary>
  TAtlasBranchSessionFile = record
    /// <summary>Vollständiger Name der Datei.</summary>
    FileName: string;
    /// <summary>Cursorzeile ab 1.</summary>
    Line: Integer;
    /// <summary>Cursorspalte ab 1.</summary>
    Column: Integer;
    /// <summary>Oberste sichtbare Zeile ab 1.</summary>
    TopLine: Integer;
    /// <summary>Erste Zeilen (ab 1) der gefalteten Bereiche.</summary>
    Folds: TArray<Integer>;
  end;

  /// <summary>Dateien der Sitzung in der Reihenfolge der Reiter.</summary>
  TAtlasBranchSessionFiles = TArray<TAtlasBranchSessionFile>;

  /// <summary>Sitzung eines Paars aus Projektgruppe und Branch.</summary>
  TAtlasBranchSession = record
    /// <summary>Datei der Projektgruppe, ohne Gruppe die des Projekts.</summary>
    ProjectGroup: string;
    /// <summary>Branch, zu dem die Sitzung gehört.</summary>
    Branch: string;
    /// <summary>Offene Dateien in der Reihenfolge der Reiter.</summary>
    Files: TAtlasBranchSessionFiles;
    /// <summary>Datei im Vordergrund; '' ohne.</summary>
    ActiveFile: string;
  end;

{$SCOPEDENUMS ON}

  /// <summary>Was dagegen spricht, eine offene Datei zu schließen.</summary>
  TAtlasBranchOpenState = (
    /// <summary>Sie oder ihr Formular hat ungespeicherte Änderungen.</summary>
    Modified,
    /// <summary>Quelltext eines Projekts oder Projektdatei: Schließen beträfe das ganze Projekt.</summary>
    Project,
    /// <summary>Sie lag noch nie auf der Platte: Ihr Inhalt ginge verloren.</summary>
    NeverSaved);

  /// <summary>Alles, was dagegen spricht, eine offene Datei zu schließen.</summary>
  TAtlasBranchOpenStates = set of TAtlasBranchOpenState;

  /// <summary>Eine jetzt offene Datei.</summary>
  TAtlasBranchOpenFile = record
    /// <summary>Vollständiger Name der Datei.</summary>
    FileName: string;
    /// <summary>Was dagegen spricht, sie zu schließen; leer, wenn nichts.</summary>
    State: TAtlasBranchOpenStates;
  end;

  /// <summary>Was der Benutzer erfährt.</summary>
  TAtlasBranchSessionNewsKind = (
    /// <summary>Für den neuen Branch liegt eine Sitzung bereit: wiederherstellen?</summary>
    Offer,
    /// <summary>Der Befehl hat die Sitzung gespeichert.</summary>
    Saved,
    /// <summary>Der Befehl konnte die Sitzung nicht speichern.</summary>
    NotSaved,
    /// <summary>Die Sitzung ist wiederhergestellt.</summary>
    Restored,
    /// <summary>Kein Branch bekannt: kein Projekt, keine Arbeitskopie oder losgelöster HEAD.</summary>
    NoBranch,
    /// <summary>Keine Datei offen: Es gibt nichts zu speichern.</summary>
    NothingOpen,
    /// <summary>Für den Branch liegt keine Sitzung vor oder keine ihrer Dateien lässt sich öffnen.</summary>
    NoSession);

{$SCOPEDENUMS OFF}

  /// <summary>Eine Nachricht an den Benutzer.</summary>
  TAtlasBranchSessionNews = record
    /// <summary>Worum es geht.</summary>
    Kind: TAtlasBranchSessionNewsKind;
    /// <summary>Betroffener Branch; '' ohne.</summary>
    Branch: string;
    /// <summary>Zahl der Dateien.</summary>
    Files: Integer;
    /// <summary>Dateien der Sitzung, die es nicht mehr gibt oder die sich nicht öffnen lassen.</summary>
    Missing: Integer;
  end;

  /// <summary>Ablage der Sitzungen, eine je Paar aus Projektgruppe und Branch.</summary>
  IAtlasBranchSessionStore = interface
    ['{7D3B5E60-2C1F-4A8B-9E47-5F0A6C1D8B32}']
    /// <summary>Sitzung von AProjectGroup und ABranch; False, wenn keine lesbare vorliegt.</summary>
    function Load(const AProjectGroup, ABranch: string; out ASession: TAtlasBranchSession): Boolean;
    /// <summary>Speichert ASession unter ihrer Projektgruppe und ihrem Branch; False, wenn das scheitert (Einzelheiten
    /// stehen im Protokoll).</summary>
    function Save(const ASession: TAtlasBranchSession): Boolean;
    /// <summary>Branch, auf dem AProjectGroup zuletzt zu sehen war; '' ohne.</summary>
    function LastBranch(const AProjectGroup: string): string;
    /// <summary>Merkt ABranch als den Branch, auf dem AProjectGroup zuletzt zu sehen war; '' vergisst ihn. Scheitert
    /// das, steht es im Protokoll.</summary>
    procedure Remember(const AProjectGroup, ABranch: string);
  end;

implementation

end.
