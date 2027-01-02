/// <summary>„Gezielt hineinspringen“ als Vertrag: Antwort des Servers, Aufrufe, Ziele, Zeilen, Sprung und
/// Logik.</summary>
/// <remarks>
/// Gezielt hineinspringen (#836) als Vertrag für Logik und Hosting (#3093): Antwort des Servers, Aufrufe, Ziele, Zeilen
/// der Liste, der laufende Sprung und die Logik IAtlasDebugStepIntoLogic. Gerechnet wird in
/// Atlas.IDE.Debugger.Debug.Internals.StepInto und .StepIntoJump; das Hosting erreicht sie über
/// TAtlasDebugLogic.RunLogic.StepInto.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.StepInto;

interface

uses
  System.JSON;

const
  /// <summary>Befehl des Servers: Aufrufe der Zeile mit ihren Zielen.</summary>
  cAtlasStepIntoCommand = 'atlas.server.stepTargets';
  /// <summary>Höchste Ziffer zum Wählen einer Zeile.</summary>
  cAtlasStepMaxDigit = 9;

type
  {$SCOPEDENUMS ON}
  TAtlasStepKind = (Call, Constructor_, Getter, Setter, Inherited_);
  /// <summary>Warum eine Zeile nicht wählbar ist.</summary>
  TAtlasStepUnavailable = (None, NoSource, Library_);
  {$SCOPEDENUMS OFF}

  TAtlasStepTarget = record
    Container: string;
    Name: string;
    FileName: string;
    /// <summary>Zeile des begin (ab 0).</summary>
    Line: Integer;
  end;

  TAtlasStepCall = record
    Name: string;
    Container: string;
    Kind: TAtlasStepKind;
    Text: string;
    Receiver: string;
    ReceiverSimple: Boolean;
    ReceiverInterface: Boolean;
    IsVirtual: Boolean;
    DeclFile: string;
    DeclLine: Integer;
    Targets: TArray<TAtlasStepTarget>;
  end;

  TAtlasStepAnswer = record
    Line: Integer;
    FollowLine: Integer;
    Calls: TArray<TAtlasStepCall>;
  end;

  TAtlasStepRow = record
    /// <summary>Index in TAtlasStepAnswer.Calls.</summary>
    Call: Integer;
    /// <summary>TKunde.GetName bzw. Format.</summary>
    Caption: string;
    Kind: TAtlasStepKind;
    /// <summary>Kunden.pas:42 (Haltepunkt bzw. Deklaration); '' ohne.</summary>
    Location: string;
    HasTarget: Boolean;
    Target: TAtlasStepTarget;
    Unavailable: TAtlasStepUnavailable;
    /// <summary>Eine von mehreren Überschreibungen, weil der Laufzeittyp unbekannt blieb.</summary>
    Candidate: Boolean;
    /// <summary>Lässt sich die Zeile wählen (Ziel mit Quelltext)?</summary>
    function Available: Boolean;
  end;

  TAtlasStepEvaluate = reference to function(const AExpression: string; out AValue: string): Boolean;

  TAtlasStepCanBreak = reference to function(const AFileName: string): Boolean;

  {$SCOPEDENUMS ON}
  TAtlasStepOffer = (StepInto, Nothing, List);

  TAtlasStepKey = (None, Accept, Cancel, Up, Down, Digit);

  TAtlasStepArrival = (NotYet, AtTarget, NotCalled, Elsewhere, Other);

  {$SCOPEDENUMS OFF}

  TAtlasStepJump = record
    Running: Boolean;
    SeenRunning: Boolean;
    /// <summary>StopCount der Sitzung beim Start des Sprungs.</summary>
    StartStop: Integer;
    /// <summary>StopCount der Sitzung jetzt; weicht er von StartStop ab, ist das Programm gelaufen, auch wenn der
    /// Takt es nie laufen sah.</summary>
    Stop: Integer;
    StartFile: string;
    StartLine: Integer;
    Caption: string;
    Target: TAtlasStepTarget;
    /// <summary>Folgeanweisung (ab 0) in der Datei des Starts; -1 ohne.</summary>
    FollowLine: Integer;
  end;

  /// <summary>Logik von „Gezielt hineinspringen“ für das Hosting.</summary>
  IAtlasDebugStepIntoLogic = interface
    ['{3DA37C0E-8E2E-4036-9DE3-1FC89C0D2885}']
    /// <summary>Argumente des Befehls für Datei (URI) und Zeile (ab 0).</summary>
    function Arguments(const AUri: string; ALine: Integer): string;
    /// <summary>Antwort des Servers lesen; False bei unlesbarer Antwort.</summary>
    function ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasStepAnswer): Boolean;
    /// <summary>Zeilen der Liste zur Antwort.</summary>
    function Rows(const AAnswer: TAtlasStepAnswer; const AEvaluate: TAtlasStepEvaluate;
      const ACanBreak: TAtlasStepCanBreak): TArray<TAtlasStepRow>;
    /// <summary>Nächste wählbare Zeile ab AFrom in Richtung ADelta (±1); -1 ohne.</summary>
    function NextAvailable(const ARows: TArray<TAtlasStepRow>; AFrom, ADelta: Integer): Integer;
    /// <summary>Zeile zur Ziffer ADigit; -1 ohne.</summary>
    function DigitRow(const ARows: TArray<TAtlasStepRow>; ADigit: Integer): Integer;
    /// <summary>Liegt AFileName unter ARoot (Bibliothek)?</summary>
    function IsLibraryFile(const AFileName, ARoot: string): Boolean;
    /// <summary>Was die Zeilen anbieten: gewöhnliches Step Into, nichts oder die Liste.</summary>
    function Offer(const ARows: TArray<TAtlasStepRow>): TAtlasStepOffer;
    /// <summary>Taste der Liste; ADigit bei Ziffern.</summary>
    function KeyOf(AKey: Word; out ADigit: Integer): TAtlasStepKey;
    /// <summary>Kann Zeile AIndex gewählt werden?</summary>
    function CanAccept(const ARows: TArray<TAtlasStepRow>; AIndex: Integer): Boolean;
    /// <summary>Wert der Option „Debug-DCUs verwenden“ eingeschaltet?</summary>
    function DebugDcus(const AValue: string): Boolean;
    /// <summary>Zweiter Haltepunkt auf der Folgeanweisung von AFileName nötig?</summary>
    function NeedsFollowBreak(const AJump: TAtlasStepJump; const AFileName: string): Boolean;
    /// <summary>Halt an AFileName/ALine während des Sprungs.</summary>
    function Arrival(const AJump: TAtlasStepJump; const AFileName: string; ALine: Integer; const AStartFile: string;
      AStopped: Boolean): TAtlasStepArrival;
  end;

implementation

{ TAtlasStepRow }

function TAtlasStepRow.Available: Boolean;
begin
  Result := HasTarget and (Unavailable = TAtlasStepUnavailable.None);
end;

end.
