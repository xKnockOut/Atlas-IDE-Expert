/// <summary>Verträge der Aufgaben nach dem Speichern: Vorgemerktes, Dienste der Shell und der Ablauf.</summary>
/// <remarks>
/// Den Ablauf (#2299) setzt Atlas.IDE.Build.Tasks.Providers.SaveRuns um; die Shell reicht Schalter, Uhr, Aufgaben und
/// Start im TAtlasTaskSaveHost herein.</remarks>
unit Atlas.IDE.Build.Tasks.Contract.Saves;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract;

type
  /// <summary>Eine vorgemerkte Aufgabe: Name, Projekt (.dproj, '' ohne) und die gespeicherten Dateien, die auf ihre
  /// Masken passten, in der Reihenfolge des Speicherns.</summary>
  TAtlasTaskSaveStart = record
    Project: string;
    Name: string;
    Files: TArray<string>;
  end;

  TAtlasTaskSaveStarts = TArray<TAtlasTaskSaveStart>;

  /// <summary>Aufgaben des aktiven Projekts (nach dem Laden); AProject: dessen .dproj, AGroup: die geöffnete
  /// .groupproj, die es enthält, sonst ''.</summary>
  TAtlasTaskSaveTasksFunc = reference to function(out AProject, AGroup: string): TAtlasTaskDefinitions;
  /// <summary>AStart starten (mit dem Auslöser „nach Speichern von …“); False mit Grund.</summary>
  TAtlasTaskSaveRunFunc = reference to function(const AStart: TAtlasTaskSaveStart; out AReason: string): Boolean;

  /// <summary>Was IAtlasTaskSaveRuns von der IDE und vom Läufer braucht; setzt die Shell.</summary>
  TAtlasTaskSaveHost = record
    /// <summary>Gelten Aufgaben nach dem Speichern (taskRunner.enabled und taskRunner.runOnSave)?</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Läuft ein Build, der Debugger oder eine Compilerprüfung? Fehlt die Funktion, gilt nichts als
    /// laufend.</summary>
    Blocked: TFunc<Boolean>;
    /// <summary>Uhr in Millisekunden (die Shell setzt TThread.GetTickCount64, Tests eine eigene); ohne sie läuft
    /// nichts an, weil nie Zeit vergeht.</summary>
    Clock: TFunc<UInt64>;
    Tasks: TAtlasTaskSaveTasksFunc;
    Run: TAtlasTaskSaveRunFunc;
    /// <summary>Grund, warum eine Aufgabe nicht startete, leise in die Meldungsansicht.</summary>
    Say: TProc<string>;
  end;

  /// <summary>Aufgaben nach dem Speichern: merkt gespeicherte Dateien vor und startet die fälligen Aufgaben. Nur im
  /// Hauptthread.</summary>
  IAtlasTaskSaveRuns = interface
    ['{A2C95D07-61F8-4E3B-8B19-7D50C3E4F682}']
    /// <summary>AFileName wurde in der IDE gespeichert: Aufgaben mit runOn "save" des aktiven Projekts, deren Masken
    /// passen, vormerken. Startet nichts selbst.</summary>
    procedure FileSaved(const AFileName: string);
    /// <summary>Takt der Shell (alle 500 ms): vorgemerkte Aufgaben starten, sobald das letzte Speichern
    /// lange genug zurückliegt und nichts blockiert. Ist der Schalter aus, wird das Vorgemerkte verworfen.</summary>
    procedure Poll;
    /// <summary>Vorgemerktes verwerfen („Alle Aufgaben abbrechen“).</summary>
    procedure Discard;
  end;

implementation

end.
