/// <summary>Halt ohne Quelltext als Datentypen und Logik: Ort, Fakten, Grund und angebotene Wege.</summary>
/// <remarks>
/// Halt ohne Quelltext (#1031) als Datentypen für Logik und Hosting (#3093): Ort aus dem Aufrufstapel, gesammelte
/// Fakten, Grund und angebotene Wege. Was Atlas daraus ableitet, rechnen Atlas.IDE.Debugger.Debug.Internals.NoSource und
/// .NoSourceFlow; das Hosting erreicht diese Logik über TAtlasDebugNoSourceLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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

  TAtlasNoSourcePlaceParse = reference to function(const AHeader: string): TAtlasNoSourcePlace;

  TAtlasNoSourceDecide = reference to function(const AFacts: TAtlasNoSourceFacts): TAtlasNoSourceReason;

  /// <summary>Auswege zu AReason; AHasOwnFrame: weiter unten im Stapel steht eigener Code; ADebugConfiguration:
  /// das Projekt hat eine Konfiguration „Debug“.</summary>
  TAtlasNoSourceWaysFor = reference to function(AReason: TAtlasNoSourceReason; AHasOwnFrame,
    ADebugConfiguration: Boolean): TAtlasNoSourceWays;

  /// <summary>Schaltet der Quelltext die Debug-Informationen ab ({$D-}, {$DEBUGINFO OFF}, auch in einer Liste
  /// wie {$D-,L-})?</summary>
  TAtlasNoSourceDebugInfoOff = reference to function(const ASource: string): Boolean;

  /// <summary>Unit, DCU und PAS zu APlace in AFolders: die längste Unit, zu der es eine DCU oder PAS gibt.</summary>
  TAtlasNoSourceLocate = reference to procedure(const APlace: TAtlasNoSourcePlace; const AFolders: TArray<string>;
    const AExists: TFunc<string, Boolean>; var AFacts: TAtlasNoSourceFacts);

  /// <summary>Liegt AFileName unter einem der Ordner AFolders?</summary>
  TAtlasNoSourceIsUnder = reference to function(const AFileName: string; const AFolders: TArray<string>): Boolean;

  /// <summary>AList mit AUnit (falls noch nicht enthalten), durch „; “ getrennt.</summary>
  TAtlasNoSourceAddIgnored = reference to function(const AList, AUnit: string): string;

  /// <summary>Halt prüfen: Hilfe an (AEnabled); bei einer Pause mit „Nur eigener Code“ übernimmt #578 die
  /// Schritte, außer Atlas kehrt gerade zum eigenen Code zurück (AReturning).</summary>
  TAtlasNoSourceFlowWatches = reference to function(AEnabled, AReturning, APaused, AJustMyCode: Boolean): Boolean;

  /// <summary>Steht irgendwo im Stapel eigener Code?</summary>
  TAtlasNoSourceFlowHasOwnFrame = reference to function(const AFrames: TAtlasDebugFrames): Boolean;

  /// <summary>„Zurück zum eigenen Code“ weiter: oberster Rahmen fremd, eigener Code darunter und weniger als AMax
  /// Rückkehrschritte (AReturns)?</summary>
  TAtlasNoSourceFlowKeepsReturning = reference to function(const AFrames: TAtlasDebugFrames; AReturns,
    AMax: Integer): Boolean;

  /// <summary>Unit bzw. Modul von AFacts in der Liste AIgnored?</summary>
  TAtlasNoSourceFlowIgnored = reference to function(const AFacts: TAtlasNoSourceFacts; const AIgnored: string): Boolean;

  /// <summary>Name für „Nicht mehr anzeigen“: Unit, sonst Modul; '' ohne beide.</summary>
  TAtlasNoSourceFlowIgnoreName = reference to function(const AFacts: TAtlasNoSourceFacts): string;

  /// <summary>Gesuchte Datei für „Quelltext suchen“: Unit.pas, ohne Unit die Routine.</summary>
  TAtlasNoSourceFlowSourceName = reference to function(const AFacts: TAtlasNoSourceFacts): string;

  /// <summary>AValue, leer der Text AUnknown.</summary>
  TAtlasNoSourceFlowOrUnknown = reference to function(const AValue, AUnknown: string): string;

  /// <summary>Logik für Halte ohne Quelltext für das Hosting.</summary>
  TAtlasDebugNoSourceLogic = record
    ParsePlace: TAtlasNoSourcePlaceParse;
    Decide: TAtlasNoSourceDecide;
    /// <summary>Auswege zu AReason; AHasOwnFrame: weiter unten im Stapel steht eigener Code; ADebugConfiguration:
    /// das Projekt hat eine Konfiguration „Debug“.</summary>
    WaysFor: TAtlasNoSourceWaysFor;
    /// <summary>Schaltet der Quelltext die Debug-Informationen ab ({$D-}, {$DEBUGINFO OFF}, auch in einer Liste
    /// wie {$D-,L-})?</summary>
    DebugInfoOff: TAtlasNoSourceDebugInfoOff;
    /// <summary>Unit, DCU und PAS zu APlace in AFolders: die längste Unit, zu der es eine DCU oder PAS gibt.</summary>
    Locate: TAtlasNoSourceLocate;
    /// <summary>Liegt AFileName unter einem der Ordner AFolders?</summary>
    IsUnder: TAtlasNoSourceIsUnder;
    /// <summary>AList mit AUnit (falls noch nicht enthalten), durch „; “ getrennt.</summary>
    AddIgnored: TAtlasNoSourceAddIgnored;
    /// <summary>Halt prüfen: Hilfe an (AEnabled); bei einer Pause mit „Nur eigener Code“ übernimmt #578 die
    /// Schritte, außer Atlas kehrt gerade zum eigenen Code zurück (AReturning).</summary>
    Watches: TAtlasNoSourceFlowWatches;
    /// <summary>Steht irgendwo im Stapel eigener Code?</summary>
    HasOwnFrame: TAtlasNoSourceFlowHasOwnFrame;
    /// <summary>„Zurück zum eigenen Code“ weiter: oberster Rahmen fremd, eigener Code darunter und weniger als AMax
    /// Rückkehrschritte (AReturns)?</summary>
    KeepsReturning: TAtlasNoSourceFlowKeepsReturning;
    /// <summary>Unit bzw. Modul von AFacts in der Liste AIgnored?</summary>
    Ignored: TAtlasNoSourceFlowIgnored;
    /// <summary>Name für „Nicht mehr anzeigen“: Unit, sonst Modul; '' ohne beide.</summary>
    IgnoreName: TAtlasNoSourceFlowIgnoreName;
    /// <summary>Gesuchte Datei für „Quelltext suchen“: Unit.pas, ohne Unit die Routine.</summary>
    SourceName: TAtlasNoSourceFlowSourceName;
    /// <summary>AValue, leer der Text AUnknown.</summary>
    OrUnknown: TAtlasNoSourceFlowOrUnknown;
  end;

implementation

end.
