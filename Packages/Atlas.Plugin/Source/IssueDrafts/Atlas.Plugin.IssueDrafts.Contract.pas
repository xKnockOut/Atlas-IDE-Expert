/// <summary>Angaben für ein Fehler-Issue aus einer Exception, einem Absturz- oder einem Leckbericht; nur
/// Typen.</summary>
/// <remarks>
/// Angaben für ein Fehler-Issue (#2643) ohne VCL und Open Tools API: was der Debugger über den Fehler weiß
/// (Exception bzw. Leck, Stapel, Stand des Programms). Titel und Text baut der Tracker daraus mit
/// Atlas.Text.IssueDraft; Versionen, Benutzer- und Rechnernamen und die Adresse des Repositorys ergänzt er selbst.
/// Das Interface zwischen den Modulen steht in Atlas.IDE.Base.Foundation.IssueDrafts. Nur Typen, kein Code.</remarks>
unit Atlas.Plugin.IssueDrafts.Contract;

interface

type
  /// <summary>Ein Rahmen des Aufrufstapels.</summary>
  TAtlasIssueDraftFrame = record
    /// <summary>Adresse; 0 = unbekannt.</summary>
    Address: UInt64;
    /// <summary>Modul („Kunden.exe“); '' unbekannt.</summary>
    Module: string;
    UnitName: string;
    Routine: string;
    /// <summary>Quelldatei mit Pfad; '' unbekannt.</summary>
    FileName: string;
    /// <summary>Zeile ab 1; 0 = unbekannt.</summary>
    Line: Integer;
    /// <summary>Gehört der Rahmen zum eigenen Code?</summary>
    Own: Boolean;
  end;

  /// <summary>Exception oder Leck mit Stapel.</summary>
  TAtlasIssueDraftSource = record
    /// <summary>Projekt (.dproj), zu dem der Fehler gehört; '' = das aktive.</summary>
    Project: string;
    ExceptionClass: string;
    ExceptionMessage: string;
    /// <summary>Name des geleakten Blocks (Klasse, String, Größe); '' bei einer Exception.</summary>
    LeakName: string;
    /// <summary>Anzahl gleichartiger Lecks; 0 bei einer Exception.</summary>
    LeakCount: Integer;
    /// <summary>Voller Stapel, oberster Rahmen zuerst.</summary>
    Frames: TArray<TAtlasIssueDraftFrame>;
    /// <summary>Stand des letzten lokalen Builds; '' unbekannt (dann gilt die Arbeitskopie). Ein eingefügter Bericht
    /// kann von einem anderen Stand stammen.</summary>
    Platform: string;
    Branch: string;
    Commit: string;
    /// <summary>Der Build enthielt nicht eingecheckte Änderungen: Zeilen passen nicht zu Commit.</summary>
    Dirty: Boolean;
  end;

implementation

end.
