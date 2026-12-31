/// <summary>Vertrag der Startprofile: der Ablauf und was er von der IDE braucht.</summary>
/// <remarks>
/// #575, #764. Umgesetzt in …Providers.Coordinator; Projekte, Startoptionen und Fenster der
/// IDE reicht die Shell hinein. Aufgaben beim Start stehen in …Contract.Launch, der Dialog „Startprofile bearbeiten“
/// (#2300) in …Contract.Edit.</remarks>
unit Atlas.IDE.Build.StartProfiles.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Build.StartProfiles.Contract.Edit,
  Atlas.IDE.Build.StartProfiles.Contract.Launch;

type
  /// <summary>Aktives Projekt der IDE; FileName '' = keins.</summary>
  TAtlasStartProject = record
    FileName: string;
    Configuration: string;
    Platform: string;
  end;

  TAtlasStartActiveProject = reference to function: TAtlasStartProject;
  /// <summary>Geöffnetes Projekt zu AFileName (AOpened in der Schreibweise der IDE); False, wenn es nicht offen ist.
  /// </summary>
  TAtlasStartOpenProject = reference to function(const AFileName: string; out AOpened: string): Boolean;
  /// <summary>„Start“ (ADebugger) bzw. „Ohne Debugger starten“ für das aktive Projekt; False mit Grund.</summary>
  TAtlasStartExecute = reference to function(ADebugger: Boolean; out AReason: string): Boolean;
  /// <summary>Namen abfragen; False bei Abbruch.</summary>
  TAtlasStartAskName = reference to function(const ATitle, APrompt: string; var AName: string): Boolean;
  /// <summary>Namen der Projektaufgaben von AProject (before und after wählbar); leer ohne Aufgaben.</summary>
  TAtlasStartTaskNames = reference to function(const AProject: string): TArray<string>;
  /// <summary>Dialog „Startprofile bearbeiten“ (#2300) für AModel zeigen; ATexts sind seine Texte,
  /// AProjectName ist der Name der Projektdatei.</summary>
  TAtlasStartEditShow = reference to function(const AModel: IAtlasStartEditModel;
    const ATexts: TAtlasStartEditDialogTexts; const AProjectName: string): TAtlasStartEditOutcome;
  /// <summary>Auswahlfenster mit ACommands zeigen; AOnPick bekommt die Kennung des gewählten Eintrags.</summary>
  TAtlasStartShowPicker = reference to procedure(const ACommands: TArray<TAtlasCommand>;
    const AOnPick: TProc<string>);
  /// <summary>Text und Tooltip des Statusfelds; AText '' = kein Feld.</summary>
  TAtlasStartProfileStatusProc = reference to procedure(const AText, AHint: string);

  /// <summary>Ablauf der Startprofile; nur im Hauptthread.</summary>
  IAtlasStartProfiles = interface
    ['{D84B1E6F-7C25-4A0D-93F8-6E1B5A2C0F97}']
    /// <summary>Feature StartProfiles an: gleich prüfen und das Statusfeld melden.</summary>
    procedure Start;
    /// <summary>Feature aus: Statusfeld leeren; Profile, Auswahl und Start bleiben nutzbar (#764).</summary>
    procedure Stop;
    /// <summary>Ist das Feature gestartet?</summary>
    function Started: Boolean;
    /// <summary>Takt des Zeitgebers (nur nach Start).</summary>
    procedure Tick;
    /// <summary>Statusfeld neu melden (nach Einstellungsänderungen).</summary>
    procedure Refresh;
    /// <summary>Namen der Profile für AProject (.dproj) ohne offenes Projekt: aus .atlas (wenn die Projektdatei an
    /// ist), dann die persönlichen (Willkommensseite #764).</summary>
    function ProfileNames(const AProject: string): TArray<string>;
    /// <summary>Aktives Profil von AProject; '' ohne.</summary>
    function ActiveName(const AProject: string): string;
    /// <summary>Plan für den Start von AProject mit seinem aktiven Profil; ATarget liefert die Ausgabedatei des
    /// Projekts und wird nur mit Profil gefragt. False ohne aktives Profil.</summary>
    function PlanOf(const AProject: string; const ATarget: TFunc<string>; out APlan: TAtlasStartPlan): Boolean;
    /// <summary>Für #764: Profil setzen, AProject zum aktiven Projekt machen und „Start“ (ADebugger) bzw. „Ohne
    /// Debugger starten“ der IDE auslösen. Das Projekt muss geöffnet sein.</summary>
    function Run(const AProject, AName: string; ADebugger: Boolean; out AReason: string): Boolean;
    /// <summary>Auswahl für das aktive Projekt öffnen (Befehl und Statusfeld).</summary>
    procedure ShowPicker;
    /// <summary>Empfänger für Text und Tooltip des Statusfelds; nil = keiner. Meldet sofort, wenn das Feature
    /// läuft.</summary>
    procedure SetStatusHandler(const AValue: TAtlasStartProfileStatusProc);
  end;

implementation

end.
