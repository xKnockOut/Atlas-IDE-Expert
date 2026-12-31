/// <summary>Halt ohne Quelltext als Datentypen und Logik: Ort, Fakten, Grund und angebotene Wege.</summary>
/// <remarks>
/// Halt ohne Quelltext (#869) als Datentypen für Logik und Hosting (#3093): Ort aus dem Aufrufstapel, gesammelte
/// Fakten, Grund und angebotene Wege. Was Atlas daraus ableitet, rechnen Atlas.IDE.Debugger.Debug.Internals.NoSource,
/// .NoSourceFiles und .NoSourceFlow; das Hosting erreicht diese Logik über IAtlasDebugNoSourceLogic
/// (TAtlasDebugNoSourceSlot in Atlas.IDE.Debugger.Debug.Hosting.StopsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.NoSource;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

{$SCOPEDENUMS ON}

type

  TAtlasNoSourceReason = (DebugDcusOff, NoDebugInfo, DcuOnly, NotInSearchPath, SystemCode);

  TAtlasNoSourceWay = (EnableDebugDcus, ReturnToOwnCode, FindSource, KeepCpu);

  TAtlasNoSourceWays = set of TAtlasNoSourceWay;

  /// <summary>Ort ohne Quelltext aus der Kopfzeile eines Rahmens.</summary>
  TAtlasNoSourcePlace = record
    /// <summary>Adresse ohne Doppelpunkt ("76F3A2B0"); '' ohne.</summary>
    Address: string;
    /// <summary>Erster Teil vor dem Punkt, wenn die Zeile mit einer Adresse beginnt ("KERNELBASE"); '' sonst.
    /// </summary>
    Module: string;
    /// <summary>Routine ohne Parameter und Versatz ("System.SysUtils.FormatFloat").</summary>
    Routine: string;
  end;

  TAtlasNoSourceFacts = record
    Place: TAtlasNoSourcePlace;
    /// <summary>Gefundene Unit (aus UnitCandidates); '' ohne.</summary>
    UnitName: string;
    DcuPath: string;
    PasPath: string;
    /// <summary>Modul liegt im Windows-Ordner (System32 usw.).</summary>
    SystemModule: Boolean;
    /// <summary>DCU stammt aus der Bibliothek von Delphi (RTL, VCL …).</summary>
    LibraryUnit: Boolean;
    /// <summary>DCC_DebugDCUs beim Start.</summary>
    DebugDcus: Boolean;
    /// <summary>Quelltext schaltet die Debug-Informationen ab ({$D-}).</summary>
    DebugInfoOff: Boolean;
  end;

  /// <summary>Logik für Halte ohne Quelltext für das Hosting.</summary>
  IAtlasDebugNoSourceLogic = interface
    ['{BB90868E-4FF8-4025-98C3-86E5B7DD714B}']
    /// <summary>Liest Adresse, Modul und Routine aus der Kopfzeile des obersten Rahmens.</summary>
    function ParsePlace(const AHeader: string): TAtlasNoSourcePlace;
    /// <summary>Grund, warum der Quelltext fehlt (Systemcode, ohne Debug-Infos, Datei nicht gefunden …).</summary>
    function Decide(const AFacts: TAtlasNoSourceFacts): TAtlasNoSourceReason;
    /// <summary>Auswege zu AReason; AHasOwnFrame: weiter unten im Stapel steht eigener Code; ADebugConfiguration:
    /// das Programm lief mit der Konfiguration „Debug“ an.</summary>
    function WaysFor(AReason: TAtlasNoSourceReason; AHasOwnFrame, ADebugConfiguration: Boolean): TAtlasNoSourceWays;
    /// <summary>Liegt das Modul AModule (ohne Endung) im Windows-Ordner (System32, SysWOW64)?</summary>
    function IsSystemModule(const AModule: string): Boolean;
    /// <summary>Schaltet der Quelltext in AFileName die Debug-Informationen ab ({$D-}, {$DEBUGINFO OFF}, auch in einer
    /// Liste wie {$D-,L-})? False auch, wenn die Datei fehlt, nicht lesbar oder sehr groß ist.</summary>
    function SourceDebugInfoOff(const AFileName: string): Boolean;
    /// <summary>Unit, DCU und PAS zu APlace in AFolders: die längste Unit, zu der es eine DCU oder PAS gibt.</summary>
    procedure Locate(const APlace: TAtlasNoSourcePlace; const AFolders: TArray<string>;
      const AExists: TFunc<string, Boolean>; var AFacts: TAtlasNoSourceFacts);
    /// <summary>Liegt AFileName unter einem der Ordner AFolders?</summary>
    function IsUnder(const AFileName: string; const AFolders: TArray<string>): Boolean;
    /// <summary>AList mit AUnit (falls noch nicht enthalten), durch „; “ getrennt.</summary>
    function AddIgnored(const AList, AUnit: string): string;
    /// <summary>Halt prüfen: Hilfe an (AEnabled); bei einer Pause mit „Nur eigener Code“ übernimmt #578 die
    /// Schritte, außer Atlas kehrt gerade zum eigenen Code zurück (AReturning).</summary>
    function Watches(AEnabled, AReturning, APaused, AJustMyCode: Boolean): Boolean;
    /// <summary>Steht irgendwo im Stapel eigener Code?</summary>
    function HasOwnFrame(const AFrames: TAtlasDebugFrames): Boolean;
    /// <summary>„Zurück zum eigenen Code“ weiter: oberster Rahmen fremd, eigener Code darunter und weniger als AMax
    /// Rückkehrschritte (AReturns)?</summary>
    function KeepsReturning(const AFrames: TAtlasDebugFrames; AReturns, AMax: Integer): Boolean;
    /// <summary>Unit bzw. Modul von AFacts in der Liste AIgnored?</summary>
    function Ignored(const AFacts: TAtlasNoSourceFacts; const AIgnored: string): Boolean;
    /// <summary>Name für „Nicht mehr anzeigen“: Unit, sonst Modul; '' ohne beide.</summary>
    function IgnoreName(const AFacts: TAtlasNoSourceFacts): string;
    /// <summary>Gesuchte Datei für „Quelltext suchen“: Unit.pas, ohne Unit die Routine.</summary>
    function SourceName(const AFacts: TAtlasNoSourceFacts): string;
    /// <summary>AValue, leer der Text AUnknown.</summary>
    function OrUnknown(const AValue, AUnknown: string): string;
  end;

implementation

end.
