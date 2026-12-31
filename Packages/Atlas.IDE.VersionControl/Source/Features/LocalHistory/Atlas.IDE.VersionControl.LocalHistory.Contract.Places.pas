/// <summary>Vertrag zum Ort des lokalen Verlaufs: was die IDE über ein Projekt weiß und was daraus folgt.</summary>
unit Atlas.IDE.VersionControl.LocalHistory.Contract.Places;

interface

type
  /// <summary>Was die IDE über ein geöffnetes Projekt weiß.</summary>
  TAtlasLocalHistoryProject = record
    /// <summary>Projektdatei mit vollem Pfad.</summary>
    FileName: string;
    /// <summary>Aktive Plattform.</summary>
    Platform: string;
    /// <summary>Aktive Konfiguration.</summary>
    Configuration: string;
    /// <summary>Ausgabeordner wie in den Projektoptionen, mit $(…) und relativ zum Projekt.</summary>
    Outputs: TArray<string>;
  end;

  /// <summary>Rechnet den Ort des Verlaufs aus.</summary>
  IAtlasLocalHistoryPlaces = interface
    ['{B1E09A46-5C7D-4382-86FA-29D4C0E7135B}']
    /// <summary>Ordner des Verlaufs zum aktiven Projekt AProject mit der gespeicherten Projektgruppe AGroup und der
    /// Wurzel der Arbeitskopie AWorkingCopy (beide '' ohne); '' ohne Projekt.</summary>
    function RootOf(const AProject, AGroup, AWorkingCopy: string): string;
    /// <summary>Liegt AFileName in oder unter AFolder?</summary>
    function Contains(const AFolder, AFileName: string): Boolean;
    /// <summary>Ausgabeordner der Projekte AProjects mit vollem Pfad, jeder einmal; Werte mit unbekannten Variablen
    /// fallen weg.</summary>
    function OutputFolders(const AProjects: TArray<TAtlasLocalHistoryProject>): TArray<string>;
    /// <summary>Dateien, die eine Marke mitnimmt: die Projektgruppe AGroup ('' ohne) und je Projekt aus AProjects die
    /// Projektdatei mit ihrem Quelltext; ob es sie gibt, prüft die Ablage.</summary>
    function ProjectFiles(const AGroup: string; const AProjects: TArray<string>): TArray<string>;
    /// <summary>Masken aus der Einstellung vcs.localHistory.exclude.</summary>
    function Masks(const AText: string): TArray<string>;
  end;

implementation

end.
