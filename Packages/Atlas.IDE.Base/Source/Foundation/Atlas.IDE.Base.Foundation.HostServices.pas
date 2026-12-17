/// <summary>Vertrag zwischen Base und den Modulen: die Dienste von TAtlasIdeHost, die fast jedes Feature
/// braucht.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Modulen (Modulregel 6, #3093): die Dienste von TAtlasIdeHost, die fast jedes
/// Feature braucht, ohne Atlas.IDE.Base.Core.Host einzubinden: Meldungsansicht, Warnung, Diagnoselog, Serversitzung,
/// Serverbefehle und -anfragen im Hintergrund, Felder der Statusleiste und die Projektdatei des aktiven Projekts.
/// Base stellt IAtlasHostServices ab der Unit-Initialisierung in der Registry bereit; die Shell eines Moduls holt
/// es und reicht es ihren Features.
/// Nur Interfaces, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.HostServices;

interface

uses
  System.Types,
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  /// <summary>Stellt Base bereit: Dienste des Hosts für die Features der Module. Nur im Hauptthread.</summary>
  IAtlasHostServices = interface
    ['{9C870705-FCC1-44F7-8A8F-FBBE44E1A403}']
    /// <summary>Zeile in der Meldungsansicht der IDE, Gruppe „Atlas“.</summary>
    procedure Message(const AText: string);
    /// <summary>Warnung: Meldungsansicht und Bericht.</summary>
    procedure Warning(const AText: string);
    /// <summary>Zeile im Diagnoselog des Servers; ohne Server nichts.</summary>
    procedure Log(const AText: string);
    /// <summary>Läuft der Server gerade?</summary>
    function SessionRunning: Boolean;
    /// <summary>Server bei Bedarf starten; False, wenn er nicht startet.</summary>
    function StartSession: Boolean;
    /// <summary>Befehl im Hintergrund an den laufenden Server (der eine geteilte Hintergrundbefehl). ADone läuft im
    /// Hauptthread und nur, solange AScope offen ist; Ausnahmen darin sichert der Aufrufer (TAtlasGuard). False =
    /// nicht gestartet.</summary>
    function RunCommandAsync(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>Wie RunCommandAsync, aber nebenläufig zu anderen Befehlen; startet keinen Server.</summary>
    function RunServerCommandAsync(const AScope: IAtlasModuleScope; const ACommand, AArgumentsJson: string;
      ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>Anfrage AMethod im Hintergrund an den laufenden Server (startet keinen), abbrechbar über
    /// ACancelled. ADone läuft im Hauptthread und nur, solange AScope offen ist. False = nicht gestartet.</summary>
    function RunRequestAsync(const AScope: IAtlasModuleScope; const AMethod, AParamsJson: string;
      ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
    /// <summary>Feld AId im Atlas-Statusfeld mit Hinweis und Klick; leerer Text entfernt es. Das Feature entfernt
    /// sein Feld beim Stoppen, damit Base keinen Klick des Moduls mehr hält (Modulregel 3).</summary>
    procedure SetStatusField(const AId, AText, AHint: string; const AOnClick: TProc<TPoint>);
    /// <summary>Projektdatei (.dproj) des aktiven Projekts; '' ohne Projekt.</summary>
    function CurrentProjectFile: string;
  end;

implementation

end.
