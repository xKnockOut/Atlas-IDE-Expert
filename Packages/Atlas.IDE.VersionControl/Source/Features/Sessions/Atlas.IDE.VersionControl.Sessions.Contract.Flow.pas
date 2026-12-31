/// <summary>Contract zum Ablauf der Arbeitssitzung je Branch: Einstellung, Zugänge, Ablauf und
/// Entscheidungen.</summary>
unit Atlas.IDE.VersionControl.Sessions.Contract.Flow;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Sessions.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Wert von vcs.sessionPerBranch.</summary>
  TAtlasBranchSessionMode = (
    /// <summary>Aus: Atlas verhält sich wie ohne die Funktion.</summary>
    Off,
    /// <summary>Beim Wechsel fragen, ob die Sitzung wiederhergestellt wird (Vorgabe).</summary>
    Ask,
    /// <summary>Beim Wechsel ohne Rückfrage wiederherstellen.</summary>
    Auto);
{$SCOPEDENUMS OFF}

  /// <summary>Gibt es AFileName (im neuen Branch)?</summary>
  TAtlasBranchSessionFileExists = reference to function(const AFileName: string): Boolean;

  /// <summary>Was der Ablauf von außen braucht.</summary>
  TAtlasBranchSessionServices = record
    /// <summary>Ablage der Sitzungen.</summary>
    Store: IAtlasBranchSessionStore;
    /// <summary>Jetziger Wert von vcs.sessionPerBranch.</summary>
    Mode: TFunc<TAtlasBranchSessionMode>;
    /// <summary>Offene Dateien und die aktive; Projektgruppe und Branch trägt der Ablauf ein.</summary>
    Capture: TFunc<TAtlasBranchSession>;
    /// <summary>Wie Capture nach einem Branch-Wechsel: Dateien, die er entfernt hat, gehören nicht mehr
    /// dazu.</summary>
    Arrived: TFunc<TAtlasBranchSession>;
    /// <summary>Bittet darum, OpenWaiting aufzurufen, sobald die IDE Ruhe hat.</summary>
    AwaitQuiet: TProc;
    /// <summary>Öffnet die Dateien der Sitzung im Editor; liefert, wie viele offen sind.</summary>
    Restore: TFunc<TAtlasBranchSession, Integer>;
    /// <summary>Lässt sich die Datei öffnen?</summary>
    Exists: TAtlasBranchSessionFileExists;
    /// <summary>Nachricht an den Benutzer.</summary>
    Tell: TProc<TAtlasBranchSessionNews>;
  end;

  /// <summary>Zustand der Arbeitssitzung der geöffneten Projektgruppe. Nur im Hauptthread.</summary>
  IAtlasBranchSessionFlow = interface
    ['{2C94B7E1-6D03-4F58-A1B9-80E5D72C3F46}']
    /// <summary>Vor der Frage nach dem Branch: nimmt den Stand des Editors auf. Eine andere Projektgruppe AGroup
    /// speichert zuerst die Sitzung der bisherigen; '' heißt kein Projekt.</summary>
    procedure Look(const AGroup: string);
    /// <summary>Antwort zur Projektgruppe AGroup: der Branch ABranch, '' bei losgelöstem HEAD oder ohne Arbeitskopie
    /// (AHasRepository = False). Antworten zu einer anderen Projektgruppe zählen nicht.</summary>
    procedure Found(const AGroup: string; AHasRepository: Boolean; const ABranch: string);
    /// <summary>Projekt geschlossen oder Funktion angehalten: speichert den bestätigten Stand und vergisst
    /// alles.</summary>
    procedure Leave;
    /// <summary>Befehl „Sitzung speichern“: speichert den jetzigen Stand für den jetzigen Branch.</summary>
    procedure SaveNow;
    /// <summary>Befehl „Sitzung wiederherstellen“ und Ja auf das Angebot: merkt die Sitzung des jetzigen Branchs zum
    /// Öffnen vor.</summary>
    procedure RestoreNow;
    /// <summary>Die IDE hat Ruhe: öffnet die vorgemerkte Sitzung und sagt es; ohne eine passiert nichts.</summary>
    procedure OpenWaiting;
    /// <summary>Jetziger Branch; '' ohne.</summary>
    function Branch: string;
  end;

  /// <summary>Entscheidungen, die die Shell zu den Sitzungen braucht.</summary>
  IAtlasBranchSessionPlan = interface
    ['{F07A3D58-1E92-4BC6-95D4-6B8C20E1A973}']
    /// <summary>off, ask, auto (ohne Groß-/Kleinschreibung, Leerraum außen egal); sonst Ask.</summary>
    function ModeOf(const AText: string): TAtlasBranchSessionMode;
    /// <summary>Wert von vcs.sessionPerBranch zu AMode; Umkehrung von ModeOf.</summary>
    function TextOf(AMode: TAtlasBranchSessionMode): string;
    /// <summary>Dateien aus AOpen, die das Wiederherstellen von ASession schließt: nicht in der Sitzung, und nichts
    /// spricht dagegen (TAtlasBranchOpenFile.State). Sonst sammelten sich die Reiter aller Branches.</summary>
    function Obsolete(const AOpen: TArray<TAtlasBranchOpenFile>;
      const ASession: TAtlasBranchSession): TArray<string>;
  end;

implementation

end.
