/// <summary>Anhalten bei Datenzugriff als Datentypen, Verträge und Logik für das Hosting (#870, #3093).</summary>
/// <remarks>
/// Stellen lesen, Klassen wählen, Werte auswerten und entscheiden rechnen Atlas.IDE.Debugger.Debug.Internals.DataBreak
/// und Atlas.IDE.Debugger.Debug.Internals.DataBreakWatch; das Hosting erreicht das über IAtlasDataBreakLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.DataBreak;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.BreakLocations;

const
  /// <summary>Befehl des Servers für die Zugriffsstellen.</summary>
  cAtlasDataBreakCommand = 'atlas.server.dataAccessSites';
  /// <summary>Ab so vielen Haltepunkten weist Atlas auf die Laufzeit hin.</summary>
  cAtlasDataBreakManyBreakpoints = 200;

type
  {$SCOPEDENUMS ON}
  TAtlasDataKind = (Sql, Http);
  /// <summary>Was beim Halt mit passendem Text geschieht: anhalten mit Leiste oder nur protokollieren.</summary>
  TAtlasDataMode = (Stop, Log);
  /// <summary>Ergebnis an einer Haltestelle: still weiter, anhalten oder protokollieren und weiter.</summary>
  TAtlasDataOutcome = (Continue, Stop, Log);
  {$SCOPEDENUMS OFF}

  TAtlasDataKinds = set of TAtlasDataKind;

  TAtlasDataClass = record
    Name: string;
    Kind: TAtlasDataKind;
    Methods: TArray<string>;
    /// <summary>Text (SQL bzw. URL) ohne Argument, mit %R für den Empfänger.</summary>
    TextExpression: string;
    /// <summary>Methoden, deren erstes Argument der Text ist; leer = keine.</summary>
    TextArgumentMethods: TArray<string>;
    /// <summary>HTTP-Methode, wenn sie nicht im Namen des Aufrufs steht (TRESTRequest).</summary>
    MethodExpression: string;
    /// <summary>SQL-Parameter: Anzahl, Name und Wert (%I = Index); leer = keine.</summary>
    ParamCountExpression: string;
    ParamNameExpression: string;
    ParamValueExpression: string;
  end;

  TAtlasDataSite = record
    FileName: string;
    /// <summary>Zeile (ab 0) des Methodennamens.</summary>
    Line: Integer;
    /// <summary>Zeile (ab 0) des Haltepunkts.</summary>
    BreakLine: Integer;
    WatchedClass: string;
    Kind: TAtlasDataKind;
    Method: string;
    Receiver: string;
    ReceiverType: string;
    Arguments: TArray<string>;
    Routine: string;
  end;

  TAtlasDataAnswer = record
    Sites: TArray<TAtlasDataSite>;
    Unresolved: Integer;
  end;

  /// <summary>Haltestelle: Datei, Zeile und die Stellen (Indizes in Items) dieser Zeile.</summary>
  TAtlasDataLocation = TAtlasBreakLocation;

  TAtlasDataChoice = record
    Kinds: TAtlasDataKinds;
    SqlPattern: string;
    /// <summary>„POST */api/auftrag*“; Methoden vorn sind wahlweise.</summary>
    HttpPattern: string;
    IgnoreCase: Boolean;
    Mode: TAtlasDataMode;
    /// <summary>Vorgabe der Auswahl, wie der Dialog sie beim ersten Öffnen zeigt.</summary>
    class function Defaults: TAtlasDataChoice; static;
  end;

  /// <summary>Was Atlas an einer Stelle ausgewertet hat.</summary>
  TAtlasDataValues = record
    /// <summary>Text auswertbar? Sonst gilt die Stelle als Treffer (lieber einmal zu oft anhalten).</summary>
    Evaluated: Boolean;
    /// <summary>SQL-Text bzw. URL.</summary>
    Text: string;
    /// <summary>HTTP-Methode in Großbuchstaben.</summary>
    HttpMethod: string;
    /// <summary>SQL-Parameter als „Name=Wert“.</summary>
    Params: TArray<string>;
  end;

  /// <summary>Wertet AExpression im angehaltenen Programm aus; False bei Fehler.</summary>
  TAtlasDataEvaluate = reference to function(const AExpression: string; out AValue: string): Boolean;

  TAtlasDataVerdict = record
    Outcome: TAtlasDataOutcome;
    /// <summary>Stelle (Index in den Stellen der Antwort), -1 ohne.</summary>
    Site: Integer;
    Values: TAtlasDataValues;
  end;

  /// <summary>Beobachtung einer Datenzugriffs-Sitzung: wo das Programm zuletzt stand und ob es seither lief.</summary>
  IAtlasDataWatch = interface
    ['{C3E05B97-1D4A-4E68-A2F9-8B6D0E3C1A52}']
    /// <summary>Läuft die Beobachtung?</summary>
    function Active: Boolean;
    /// <summary>Datei des letzten Halts bzw. Weiterlaufens.</summary>
    function LastFile: string;
    /// <summary>Zeile (ab 0) des letzten Halts bzw. Weiterlaufens.</summary>
    function LastLine: Integer;
    /// <summary>Beobachtung beginnt; das Programm steht nicht oder an AFileName/ALine (ALine -1: läuft).</summary>
    procedure Start(const AFileName: string; ALine: Integer);
    /// <summary>Atlas lässt das Programm an AFileName/ALine zur Zeit ANow weiterlaufen.</summary>
    procedure Resumed(const AFileName: string; ALine: Integer; ANow: UInt64);
    /// <summary>Programm steht an AFileName/ALine und bleibt dort, bis es wieder läuft.</summary>
    procedure Held(const AFileName: string; ALine: Integer);
    /// <summary>Programm läuft.</summary>
    procedure Running;
    /// <summary>Der Benutzer löst zur Zeit ANow einen Schritt aus (F7, F8, Umschalt+F7, Umschalt+F8).</summary>
    procedure Stepped(ANow: UInt64);
    /// <summary>Hielt das Programm an AFileName/ALine neu (nicht nur noch dort)? Ein neuer Halt beendet den Schritt aus
    /// Stepped.</summary>
    function StoppedAnew(const AFileName: string; ALine: Integer; ANow: UInt64): Boolean;
    /// <summary>Darf Atlas das Programm am neuen Halt weiterlaufen lassen? Nicht nach einem Schritt des Benutzers und
    /// nicht an seinem eigenen Haltepunkt (AUserBreakpoint).</summary>
    function MayResume(AUserBreakpoint: Boolean): Boolean;
  end;

  /// <summary>Logik von „Anhalten bei Datenzugriff“ für das Hosting.</summary>
  IAtlasDataBreakLogic = interface
    ['{628C7DDD-BB49-4DB4-95EB-4B60EFB1F120}']
    /// <summary>Klassen aus der Einstellung debug.dataBreaks.classes; unbekannte ohne Art in ASkipped.</summary>
    function ClassesOf(const AText: string; out ASkipped: TArray<string>): TArray<TAtlasDataClass>;
    /// <summary>Argumente für den Befehl: Projekt-URI und Klassen.</summary>
    function Arguments(const AProjectUri: string; const AClasses: TArray<TAtlasDataClass>): string;
    /// <summary>Antwort des Servers lesen; False bei fremdem Format.</summary>
    function ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasDataAnswer): Boolean;
    /// <summary>Zahl der Stellen der Art AKind.</summary>
    function CountOf(const ASites: TArray<TAtlasDataSite>; AKind: TAtlasDataKind): Integer;
    /// <summary>Haltestellen der Stellen mit einer Art aus AKinds.</summary>
    function Locations(const ASites: TArray<TAtlasDataSite>; AKinds: TAtlasDataKinds): TArray<TAtlasDataLocation>;
    /// <summary>Haltestelle an AFileName/ALine; -1 ohne.</summary>
    function LocationAt(const ALocations: TArray<TAtlasDataLocation>; const AFileName: string; ALine: Integer): Integer;
    /// <summary>„Kunde.pas:43 · TfrmKunde.Speichern · qryKunde.ExecSQL“.</summary>
    function Place(AValue: TAtlasDataSite): string;
    /// <summary>Text einer Stelle mit ihren Werten (Detail, Protokollzeile).</summary>
    function Detail(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues; const ANotEvaluated: string): string;
    /// <summary>Text einer Stelle mit ihren Werten (Detail, Protokollzeile).</summary>
    function LogLine(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues; const ANotEvaluated: string): string;
    /// <summary>Entscheidung an der Haltestelle ALocation.</summary>
    function Judge(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
      const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
      const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict;
    /// <summary>Neue, ruhende Beobachtung.</summary>
    function NewWatch: IAtlasDataWatch;
  end;

implementation

{ TAtlasDataChoice }

class function TAtlasDataChoice.Defaults: TAtlasDataChoice;
begin
  Result := Default(TAtlasDataChoice);
  Result.Kinds := [TAtlasDataKind.Sql, TAtlasDataKind.Http];
  Result.IgnoreCase := True;
  Result.Mode := TAtlasDataMode.Stop;
end;

end.
