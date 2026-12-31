/// <summary>Vertrag des laufenden Programms vor dem Build: Prozesse, Antwort der Rückfrage und was der Teilnehmer vom
/// Host braucht.</summary>
/// <remarks>
/// Laufendes Programm vor dem Build beenden (#551). Der Teilnehmer an den Compile-Ereignissen (…Adapters.Participant)
/// entscheidet und beendet; Prozesse liefert IAtlasRunningProcesses, Debugger der IDE, Rückfrage und Meldung reicht die
/// Shell als TAtlasRunningProgramHost hinein.</remarks>
unit Atlas.IDE.Build.RunningProgram.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils;

type
  /// <summary>Ein laufender Prozess mit vollständigem Pfad seines Programms bzw. der geladenen BPL.</summary>
  TAtlasRunningProcess = record
    Pid: Cardinal;
    /// <summary>Vollständiger Pfad des Programms (bei Packages: Pfad der geladenen BPL).</summary>
    Path: string;
    /// <summary>Name des Prozesses für Hinweise, z. B. "AtlasDemo.exe".</summary>
    Name: string;
    /// <summary>Prozess mit Kennung APid, Pfad APath und Namen AName.</summary>
    class function Create(APid: Cardinal; const APath, AName: string): TAtlasRunningProcess; static;
  end;

  /// <summary>Antwort auf die Rückfrage: weiterlaufen lassen, beenden oder ab jetzt immer beenden.</summary>
  TAtlasRunningPromptChoice = (Keep, Stop, Always);

  /// <summary>Fragt, ob AProgram (gefunden als AProcesses) beendet werden soll.</summary>
  TAtlasRunningProgramAsk = reference to function(const AProgram, AProcesses: string): TAtlasRunningPromptChoice;

  TAtlasRunningProgramHost = record
    /// <summary>Kennungen der Prozesse, die der Debugger der IDE gerade führt.</summary>
    Debugged: TFunc<TArray<Cardinal>>;
    /// <summary>Rückfrage mit Ja, Nein und Immer.</summary>
    Ask: TAtlasRunningProgramAsk;
    /// <summary>Schreibt eine Zeile in die Meldungsansicht (Gruppe Atlas).</summary>
    Message: TProc<string>;
  end;

  /// <summary>Laufende Prozesse des Rechners.</summary>
  IAtlasRunningProcesses = interface
    ['{B2D74F1C-6E08-4A95-8C3B-5F70A1E92D64}']
    /// <summary>Laufende Prozesse mit Pfad des Programms.</summary>
    function Programs: TArray<TAtlasRunningProcess>;
    /// <summary>Prozesse, die AFileName geladen haben; Path ist dann der Pfad des Moduls.</summary>
    function LoadingModule(const AFileName: string): TArray<TAtlasRunningProcess>;
    /// <summary>Prozess beenden (WM_CLOSE, nach AGraceMs TerminateProcess); True, wenn er nicht mehr läuft.</summary>
    function Stop(APid: Cardinal; AGraceMs: Integer): Boolean;
    /// <summary>Kennung der IDE.</summary>
    function OwnPid: Cardinal;
  end;

implementation

{ TAtlasRunningProcess }

class function TAtlasRunningProcess.Create(APid: Cardinal; const APath, AName: string): TAtlasRunningProcess;
begin
  Result.Pid := APid;
  Result.Path := APath;
  Result.Name := AName;
end;

end.
