/// <summary>Rückgabewerte eigener Funktionen als Vertrag: beobachtete Funktion, Ergebnis, Ablauf und Logik; Zeilen ab
/// 0.</summary>
/// <remarks>
/// Rückgabewerte nach dem Verlassen eigener Funktionen (#844) als Vertrag zwischen Logik und Hosting (#3093):
/// beobachtete Funktion, Ergebnis, Halt, Ablauf und die Interfaces IAtlasReturnValues und IAtlasReturnFlow. Umgesetzt
/// in Atlas.IDE.Debugger.Debug.Internals.ReturnValues und .ReturnFlow; das Hosting erreicht diese Logik über
/// TAtlasDebugReturnValuesLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic). Zeilen ab 0.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ReturnValues;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.StepInto;

type
  /// <summary>Funktion, deren Ergebnis Atlas an ihrer end-Zeile abholt.</summary>
  TAtlasReturnWatch = record
    /// <summary>Name ohne Klasse, etwa BerechneNetto.</summary>
    Name: string;
    FileName: string;
    /// <summary>Zeile des abschließenden end (ab 0).</summary>
    EndLine: Integer;
  end;

  /// <summary>Ein abgeholtes Ergebnis.</summary>
  TAtlasReturnEntry = record
    Name: string;
    /// <summary>Anzeigetext des Ergebnisses (auch der Ersatz, wenn es nicht auswertbar war).</summary>
    Value: string;
    FileName: string;
    EndLine: Integer;
    Time: TDateTime;
  end;

  /// <summary>Text der Datei AFileName (Editor oder Platte); False ohne.</summary>
  TAtlasReturnSource = reference to function(const AFileName: string; out AText: string): Boolean;
  /// <summary>Gehört AFileName zum eigenen Code?</summary>
  TAtlasReturnOwnFile = reference to function(const AFileName: string): Boolean;

  {$SCOPEDENUMS ON}
  TAtlasReturnMode = (StepOver, RunUntilReturn);
  TAtlasReturnPhase = (Idle, Stepping, Evaluating, Returning);
  /// <summary>Was mit einem Halt geschieht: Pass (Ablauf vorbei, der Halt gehört dem Benutzer), Evaluate (Result
  /// auswerten, dann Returned), Return („Bis zur Rückkehr“), Resume (weiterlaufen), StepOver („Gesamte Routine“).
  /// </summary>
  TAtlasReturnAction = (Pass, Evaluate, Return, Resume, StepOver);
  {$SCOPEDENUMS OFF}

  /// <summary>Ort und Tiefe eines Halts; Depth &lt; 0 = unbekannt.</summary>
  TAtlasReturnStop = record
    FileName: string;
    Line: Integer;
    Depth: Integer;
    /// <summary>Halt in AFileName an ALine bei Stapeltiefe ADepth.</summary>
    class function Create(const AFileName: string; ALine, ADepth: Integer): TAtlasReturnStop; static;
  end;

  /// <summary>Verlauf und Anzeige der abgeholten Ergebnisse.</summary>
  IAtlasReturnValues = interface
    ['{A67AB793-D2C0-4531-B937-85176ED250CE}']
    /// <summary>Neue Sitzung: Verlauf und Anzeige verwerfen.</summary>
    procedure Clear;
    /// <summary>Ein Schritt beginnt: Die Anzeige des vorigen verschwindet, der Verlauf bleibt.</summary>
    procedure BeginStep;
    /// <summary>Ergebnis AValue von AWatch abgeholt (zur Zeit ATime): in den Verlauf und zur Anzeige.</summary>
    procedure Add(const AWatch: TAtlasReturnWatch; const AValue: string; ATime: TDateTime);
    /// <summary>Schritt zu Ende: Die Ergebnisse stehen am Ende der Zeile ALine von AFileName. Ergebnis: Steht jetzt
    /// etwas da?</summary>
    function Show(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Weitergelaufen bzw. Sitzung beendet: nichts mehr am Zeilenende, der Verlauf bleibt.</summary>
    procedure Hide;
    /// <summary>Text am Ende der Zeile ALine (ab 0) von AFileName; '' ohne.</summary>
    function LineText(const AFileName: string; ALine: Integer): string;
    /// <summary>Datei und Zeile der Anzeige; False ohne Anzeige.</summary>
    function Shown(out AFileName: string; out ALine: Integer): Boolean;
    /// <summary>Ergebnisse, das jüngste zuerst.</summary>
    function Entries: TArray<TAtlasReturnEntry>;
  end;

  /// <summary>Ablauf beim Abholen: Aktion je Halt.</summary>
  IAtlasReturnFlow = interface
    ['{2EDC6C6C-9DF5-4E10-A89A-2570366847B1}']
    /// <summary>Schritt AMode beginnt am Halt AOrigin (Tiefe bekannt) mit AWatches.</summary>
    procedure Start(AMode: TAtlasReturnMode; const AOrigin: TAtlasReturnStop;
      const AWatches: TArray<TAtlasReturnWatch>);
    /// <summary>Halt AStop eines laufenden Ablaufs; Pass ohne Ablauf.</summary>
    function Stopped(const AStop: TAtlasReturnStop): TAtlasReturnAction;
    /// <summary>Result von Current ausgewertet (auch wenn es nicht ging): Return.</summary>
    function Returned: TAtlasReturnAction;
    /// <summary>Ablauf abbrechen (Sitzung zu Ende, Exception, Fehler).</summary>
    procedure Cancel;
    /// <summary>Läuft ein Ablauf (nach Start, vor Ende oder Cancel)?</summary>
    function Active: Boolean;
    /// <summary>Lesezugriff für Mode.</summary>
    function GetMode: TAtlasReturnMode;
    /// <summary>Lesezugriff für Origin.</summary>
    function GetOrigin: TAtlasReturnStop;
    /// <summary>Lesezugriff für Current.</summary>
    function GetCurrent: TAtlasReturnWatch;
    /// <summary>Art des laufenden Schritts.</summary>
    property Mode: TAtlasReturnMode read GetMode;
    /// <summary>Halt, an dem der Ablauf begann.</summary>
    property Origin: TAtlasReturnStop read GetOrigin;
    /// <summary>Funktion, deren Result gerade auszuwerten ist (Phase Evaluating).</summary>
    property Current: TAtlasReturnWatch read GetCurrent;
  end;

  /// <summary>Neuer, leerer Verlauf.</summary>
  TAtlasReturnValuesFactory = reference to function: IAtlasReturnValues;
  /// <summary>Neuer Ablauf ohne Schritt.</summary>
  TAtlasReturnFlowFactory = reference to function: IAtlasReturnFlow;
  /// <summary>Funktion, deren Anweisungsteil (begin bis end) ALine (ab 0) in AText enthält, auch eine lokale;
  /// False außerhalb jeder Funktion und in Prozeduren.</summary>
  TAtlasReturnFunctionAt = reference to function(const AText, AFileName: string; ALine: Integer;
    out AWatch: TAtlasReturnWatch): Boolean;
  /// <summary>Beobachtete Funktionen der Aufrufe in AAnswer: Ziele im eigenen Code (AOwnFile), deren Rumpf eine
  /// Funktion ist; Text über ASource.</summary>
  TAtlasReturnWatches = reference to function(const AAnswer: TAtlasStepAnswer; const ASource: TAtlasReturnSource;
    const AOwnFile: TAtlasReturnOwnFile): TArray<TAtlasReturnWatch>;
  /// <summary>Zeile im Verlauf: „BerechneNetto = 109,16   Preise.pas 42   14:03:12“ (Zeile ab 1).</summary>
  TAtlasReturnHistoryLine = reference to function(const AEntry: TAtlasReturnEntry): string;

  /// <summary>Logik der Rückgabewerte für das Hosting.</summary>
  TAtlasDebugReturnValuesLogic = record
    NewValues: TAtlasReturnValuesFactory;
    NewFlow: TAtlasReturnFlowFactory;
    FunctionAt: TAtlasReturnFunctionAt;
    Watches: TAtlasReturnWatches;
    HistoryLine: TAtlasReturnHistoryLine;
  end;

implementation

{ TAtlasReturnStop }

class function TAtlasReturnStop.Create(const AFileName: string; ALine, ADepth: Integer): TAtlasReturnStop;
begin
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Depth := ADepth;
end;

end.
