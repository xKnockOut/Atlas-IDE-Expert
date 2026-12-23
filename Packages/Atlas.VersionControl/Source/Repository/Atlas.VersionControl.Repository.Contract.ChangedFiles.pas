/// <summary>Geänderte Dateien der Arbeitskopie gegenüber einem früheren Stand, für Git und SVN gleich.</summary>
/// <remarks>
/// Für den Vergleich eines Branchs mit seinem Abzweigpunkt (#2055), ohne VCL und Open Tools API. Anders als
/// IAtlasVersionControl.Changes (gegenüber dem letzten Commit) und ChangesIn (ein Commit) zählt hier alles, was
/// seit dem Stand dazugekommen ist: Commits, nicht übernommene Änderungen und unversionierte Dateien.</remarks>
unit Atlas.VersionControl.Repository.Contract.ChangedFiles;

interface

uses
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Geänderte Dateien seit einem Stand (#2055). Git und SVN bieten diese Schnittstelle zusätzlich zu
  /// IAtlasVersionControl (Supports). Jede Methode startet Prozesse: nur aus einem Hintergrund-Thread aufrufen, mit
  /// Zeitlimit.</summary>
  IAtlasVcsChangedFiles = interface
    ['{3E8B51C7-94AD-4F0B-A6D2-7C15E02F9B48}']
    /// <summary>Dateien, die sich zwischen ARevision (TAtlasVcsBaseStand.Revision; '' = letzter Stand der
    /// Arbeitskopie) und der Arbeitskopie unterscheiden, dazu die unversionierten. Git erkennt Umbenennungen; SVN
    /// nennt eine umbenannte Datei entfernt und neu. Submodule, Externals und Ordner können darunter sein.
    /// In einem Gesamt-Checkout von SVN zählt nur der Branch-Ordner des gefragten Ordners.</summary>
    function ChangesSince(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <summary>Früherer Name der Datei AFileName, wenn sie zwischen AOldRevision ('' = letzter Stand der
    /// Arbeitskopie) und ANewRevision ('' = Arbeitskopie) umbenannt wurde; sonst ''. SVN kennt nur entfernt und neu:
    /// immer ''.</summary>
    function RenamedFrom(const AFileName, AOldRevision, ANewRevision: string; out AOldName: string): TAtlasVcsOutcome;
  end;

implementation

end.
