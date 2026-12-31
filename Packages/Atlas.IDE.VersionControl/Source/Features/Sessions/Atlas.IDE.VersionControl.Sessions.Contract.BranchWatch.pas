/// <summary>Contract zur Beobachtung des Branchs für die Arbeitssitzung (#513): Zugänge und Takt.</summary>
unit Atlas.IDE.VersionControl.Sessions.Contract.BranchWatch;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasBranchWatchRun = reference to function(const AWork, ADone: TProc): Boolean;
  /// <summary>Antwort zur Projektgruppe AGroup: Branch ABranch, '' ohne; AHasRepository: Gibt es eine
  /// Arbeitskopie?</summary>
  TAtlasBranchWatchFound = reference to procedure(const AGroup: string; AHasRepository: Boolean;
    const ABranch: string);

  /// <summary>Zugänge der Beobachtung zur IDE, zur Versionsverwaltung und zum Ablauf.</summary>
  TAtlasBranchWatchServices = record
    /// <summary>Datei der geöffneten Projektgruppe bzw. des Projekts; '' ohne.</summary>
    Group: TFunc<string>;
    /// <summary>Versionsverwaltung zu einem Ordner; nil, solange der Dienst noch nicht läuft.</summary>
    VcsFor: TFunc<string, IAtlasVersionControl>;
    /// <summary>Läuft im Hintergrund.</summary>
    Run: TAtlasBranchWatchRun;
    /// <summary>Vor jeder Frage: Stand des Editors zur Projektgruppe aufnehmen.</summary>
    Look: TProc<string>;
    /// <summary>Antwort auf die Frage.</summary>
    Found: TAtlasBranchWatchFound;
  end;

  /// <summary>Beobachtet den Branch der geöffneten Projektgruppe. Nur im Hauptthread.</summary>
  IAtlasBranchSessionWatch = interface
    ['{4B8E1F72-93CA-4D05-B6A8-17D2E50C9F34}']
    /// <summary>Ein Takt.</summary>
    procedure Tick;
    /// <summary>Die Einstellungen der Versionsverwaltung haben sich geändert: Der nächste Takt sucht die Arbeitskopie
    /// der Projektgruppe neu. Die Projektgruppe selbst bleibt, der Ablauf behält seinen Stand.</summary>
    procedure Reset;
  end;

implementation

end.
