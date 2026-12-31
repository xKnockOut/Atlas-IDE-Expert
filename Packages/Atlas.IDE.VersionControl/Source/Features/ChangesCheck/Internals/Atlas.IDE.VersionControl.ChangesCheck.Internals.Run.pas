/// <summary>Zustand einer Prüfung der Änderungen (#2585): Lauf mit dem geprüften Stand und was der Hintergrund las.
/// </summary>
unit Atlas.IDE.VersionControl.ChangesCheck.Internals.Run;

interface

uses
  Atlas.IDE.VersionControl.ChangesCheck.Contract;

type
  /// <summary>Eine Prüfung mit dem Stand der Dateien, für den sie gilt.</summary>
  TAtlasChangesCheckRun = record
    /// <summary>Geprüftes Projekt.</summary>
    Project: string;
    /// <summary>Aktives Projekt beim Start; beim Kontextmenü nicht immer dasselbe.</summary>
    Active: string;
    /// <summary>Auf Befehl gestartet: zeigt das Ergebnisfenster und meldet auch, wenn nichts zu prüfen war.</summary>
    ByCommand: Boolean;
    /// <summary>Ein Commit-Dialog wartet: Befunde kommen als Hinweis.</summary>
    ForCommit: Boolean;
    /// <summary>Hat nach „expired“ schon einmal von vorn begonnen.</summary>
    Restarted: Boolean;
    /// <summary>Eine Anfrage ist unterwegs.</summary>
    Pending: Boolean;
    /// <summary>Beginn der ersten Scheibe; spätere Schreibzeiten gehören nicht mehr zum geprüften Stand.</summary>
    StartedUtc: TDateTime;
    /// <summary>Ungespeicherte Puffer beim Beginn.</summary>
    Edits: string;
    /// <summary>Marke der Arbeitskopie beim Beginn; gilt erst mit MarkerKnown.</summary>
    Marker: string;
    MarkerKnown: Boolean;
    /// <summary>Größe und Zeit der Dateien nach der Prüfung; '' noch nicht gelesen.</summary>
    Stamp: string;
    /// <summary>Seit dem Beginn hat sich etwas geändert.</summary>
    Stale: Boolean;
    /// <summary>Seit wann der Ablauf wartet und wann er wieder fragt (Uhr des Rechners).</summary>
    WaitingSince: UInt64;
    RetryAt: UInt64;
    /// <summary>Anfrage nach der Scheibe, auf die der Ablauf wartet.</summary>
    Request: TAtlasChangesCheckRequest;
    /// <summary>Ergebnis bis jetzt.</summary>
    Result: TAtlasChangesCheckResult;
  end;

  /// <summary>Was der Hintergrund gelesen hat.</summary>
  TAtlasChangesCheckLook = record
    /// <summary>Marke der Arbeitskopie.</summary>
    Marker: string;
    /// <summary>Größe und Zeit der Dateien des Ergebnisses.</summary>
    Stamp: string;
    /// <summary>Eine davon wurde nach dem Beginn der Prüfung geschrieben.</summary>
    Written: Boolean;
  end;

implementation

end.
