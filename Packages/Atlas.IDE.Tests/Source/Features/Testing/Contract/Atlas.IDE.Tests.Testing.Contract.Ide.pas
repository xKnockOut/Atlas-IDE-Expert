/// <summary>Was das Feature Testing von der IDE braucht: Projekte, Schreibmarke, Rückfragen, Meldungen und
/// Debugger.</summary>
/// <remarks>
/// Was das Feature Testing von der IDE braucht (#3093): Projekte der Projektgruppe, Schreibmarke des oberen
/// Editors, Rückfragen, Meldungsansicht und Debugger. Die Abläufe des Features (Root) kennen die Open Tools API und
/// die VCL nicht; dahinter steht die IDE (Atlas.IDE.Tests.Testing.Hosting.Ide), die die Shell erzeugt und über
/// TAtlasTestsHost.UseIde bereitstellt. Projekte heißen hier nach ihrer .dproj.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Ide;

interface

uses
  System.SysUtils,
  System.Types;

type
  /// <summary>Wirksame Einstellungen eines Projekts: Konfiguration, Plattform und Zielname (EXE).</summary>
  TAtlasTestProjectInfo = record
    Configuration: string;
    Platform: string;
    Executable: string;
  end;

  /// <summary>Zeitgeber im Hauptthread; lebt, solange jemand ihn hält.</summary>
  IAtlasTestsTicker = interface
    ['{4C7D2A91-6E3B-4F58-A0D4-1B9E5C3F7A62}']
    /// <summary>Zeitgeber starten.</summary>
    procedure Start;
    /// <summary>Zeitgeber anhalten.</summary>
    procedure Stop;
  end;

  IAtlasTestsIde = interface
    ['{8F0B6E3A-2C41-4D7E-9B55-6A1D3C9E7F20}']
    /// <summary>.dproj aller Projekte der Projektgruppe in ihrer Reihenfolge.</summary>
    function GroupProjects: TArray<string>;
    /// <summary>Ist AFileName das Projekt AProject selbst oder eine seiner Dateien?</summary>
    function ProjectContains(const AProject, AFileName: string): Boolean;
    /// <summary>Dateien des offenen Projekts AProject; nil, wenn es nicht offen ist.</summary>
    function ModuleFiles(const AProject: string): TArray<string>;
    /// <summary>Offene Dateien mit ungespeicherten Änderungen.</summary>
    function UnsavedFiles: TArray<string>;
    /// <summary>Konfiguration, Plattform und Zielname des offenen Projekts AProject; False, wenn es nicht offen
    /// ist.</summary>
    function ProjectInfo(const AProject: string; out AInfo: TAtlasTestProjectInfo): Boolean;
    /// <summary>Wert der Option AOption in der Konfiguration AConfiguration von AProject; False ohne Projekt oder
    /// Konfiguration.</summary>
    function ReadOption(const AProject, AConfiguration, AOption: string; out AValue: string): Boolean;
    /// <summary>Setzt die Option und markiert das Projekt geändert; wirft bei Fehler.</summary>
    procedure WriteOption(const AProject, AConfiguration, AOption, AValue: string);
    /// <summary>Eins von AFiles wählen lassen (Palette über AArea, in dieser Reihenfolge, mit APrompt); AChosen
    /// bekommt den Index, ohne Wahl nie.</summary>
    procedure ChooseFile(const AFiles: TArray<string>; const APrompt: string; const AArea: TRect;
      const AChosen: TProc<Integer>);
    /// <summary>Datei und Zeile (0-basiert) der Schreibmarke im oberen Editor; False ohne Editor.</summary>
    function TopEditor(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Datei der aktiven Editoransicht (auch wenn der Fokus außerhalb des Editors liegt); '' ohne.
    /// </summary>
    function ActiveEditorFile: string;
    /// <summary>Ja/Nein-Frage; True bei Ja.</summary>
    function Confirm(const AText: string): Boolean;
    /// <summary>Gibt es die Meldungsansicht?</summary>
    function HasMessageView: Boolean;
    /// <summary>Zeile AText in der Gruppe AGroup der Meldungsansicht.</summary>
    procedure MessageTitle(const AGroup, AText: string);
    /// <summary>Anklickbare Zeile AText des Werkzeugs ATool in der Gruppe AGroup; springt zu AFileName an ALine
    /// und AColumn (1-basiert).</summary>
    procedure MessageJump(const AGroup, AFileName, AText, ATool: string; ALine, AColumn: Integer);
    /// <summary>Meldungsansicht mit der Gruppe AGroup zeigen.</summary>
    procedure ShowMessageView(const AGroup: string);
    /// <summary>Läuft ein Prozess im Debugger?</summary>
    function Debugging: Boolean;
    /// <summary>Hält der laufende Prozess (Haltepunkt, Fehler, Ausnahme)?</summary>
    function ProcessStopped: Boolean;
    /// <summary>Hält den laufenden Prozess an (wie „Programm Pause“), damit der Stapel zeigt, worauf er wartet
    /// (#2397); ohne Prozess nichts.</summary>
    procedure PauseProcess;
    /// <summary>Haltepunkt in AFileName an ALine (1-basiert); nil, wenn dort schon einer steht oder er sich nicht
    /// setzen lässt.</summary>
    function AddBreakpoint(const AFileName: string; ALine: Integer): IInterface;
    /// <summary>Haltepunkt von AddBreakpoint entfernen.</summary>
    procedure RemoveBreakpoint(const ABreakpoint: IInterface);
    /// <summary>AProject zum aktiven Projekt machen, wenn es offen ist.</summary>
    procedure ActivateProject(const AProject: string);
    /// <summary>Projekt AFileName der offenen Gruppe hinzufügen (wird dabei aktiv).</summary>
    procedure OpenProject(const AFileName: string);
    /// <summary>Offenes Projekt AFileName schließen.</summary>
    procedure CloseProject(const AFileName: string);
    /// <summary>Neuer, angehaltener Zeitgeber, der alle AIntervalMs ATick ruft.</summary>
    function NewTicker(AIntervalMs: Cardinal; const ATick: TProc): IAtlasTestsTicker;
  end;

implementation

end.
