/// <summary>Vertrag des Bau-Zwillings: die Auslöser (build.twin.trigger).</summary>
unit Atlas.IDE.Build.Twin.Contract.Triggers;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Jobs;

type
  /// <summary>Was die Auslöser von außen brauchen.</summary>
  TAtlasTwinTriggersHost = record
    /// <summary>Einstellung build.twin.trigger.</summary>
    Trigger: TFunc<string>;
    /// <summary>Gruppe oder Projekt, das der Zwilling jetzt bauen würde; '' ohne.</summary>
    Project: TFunc<string>;
    /// <summary>Läuft in der eigenen IDE ein Build oder der Debugger?</summary>
    Busy: TFunc<Boolean>;
    /// <summary>Millisekunden seit der letzten Eingabe; 0, wenn unbekannt.</summary>
    IdleMs: TFunc<Cardinal>;
    /// <summary>Öffnet die Arbeitskopie eines Ordners.</summary>
    OpenCopy: TFunc<string, IAtlasVersionControl>;
    /// <summary>Startet die Frage nach Branch und Revision im Hintergrund.</summary>
    Background: TAtlasTwinBackground;
  end;

  /// <summary>Entscheidet im Takt, ob ein neuer Stand einen Lauf auslöst. Nur im Hauptthread.</summary>
  IAtlasTwinTriggers = interface
    ['{7D83F1A6-52CE-4B09-96E4-0B7C2D5A9E1F}']
    /// <summary>Eine Datei wurde gespeichert (Auslöser idle).</summary>
    procedure FileSaved;
    /// <summary>Takt: Löst der Stand der IDE nach der Einstellung einen Lauf aus, beginnt AFlow ihn (bzw. neu).
    /// </summary>
    procedure Poll(const AFlow: IAtlasTwinFlow);
    /// <summary>Startet einen Lauf von AFlow auf Wunsch des Benutzers; False, wenn er nicht startet. Der Stand gilt
    /// danach auch den Auslösern als gebaut, außer die Vorbereitung des Laufs scheitert.</summary>
    function Start(const AFlow: IAtlasTwinFlow): Boolean;
  end;

implementation

end.
