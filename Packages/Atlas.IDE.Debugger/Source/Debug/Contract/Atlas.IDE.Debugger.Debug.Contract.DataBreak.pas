/// <summary>Anhalten bei Datenzugriff als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// Anhalten bei Datenzugriff (#870) als Datentypen und Verträge für Logik und Hosting (#3093). Stellen lesen, Klassen
/// wählen, Werte auswerten und entscheiden rechnen Atlas.IDE.Debugger.Debug.DataBreak und
/// Atlas.IDE.Debugger.Debug.DataBreakWatch; das Hosting erreicht das über TAtlasDataBreakLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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
    /// <summary>Hielt das Programm an AFileName/ALine neu (nicht nur noch dort)?</summary>
    function StoppedAnew(const AFileName: string; ALine: Integer; ANow: UInt64): Boolean;
  end;

  /// <summary>Klassen aus der Einstellung debug.dataBreaks.classes; unbekannte ohne Art in ASkipped.</summary>
  TAtlasDataClassesOf = reference to function(const AText: string;
    out ASkipped: TArray<string>): TArray<TAtlasDataClass>;
  /// <summary>Argumente für den Befehl: Projekt-URI und Klassen.</summary>
  TAtlasDataArguments = reference to function(const AProjectUri: string;
    const AClasses: TArray<TAtlasDataClass>): string;
  /// <summary>Antwort des Servers lesen; False bei fremdem Format.</summary>
  TAtlasDataReadAnswer = reference to function(AJson: TJSONValue; out AAnswer: TAtlasDataAnswer): Boolean;
  /// <summary>Zahl der Stellen der Art AKind.</summary>
  TAtlasDataCountOf = reference to function(const ASites: TArray<TAtlasDataSite>; AKind: TAtlasDataKind): Integer;
  /// <summary>Haltestellen der Stellen mit einer Art aus AKinds.</summary>
  TAtlasDataLocations = reference to function(const ASites: TArray<TAtlasDataSite>;
    AKinds: TAtlasDataKinds): TArray<TAtlasDataLocation>;
  /// <summary>Haltestelle an AFileName/ALine; -1 ohne.</summary>
  TAtlasDataLocationAt = reference to function(const ALocations: TArray<TAtlasDataLocation>;
    const AFileName: string; ALine: Integer): Integer;
  /// <summary>Text einer Stelle mit ihren Werten (Detail, Protokollzeile).</summary>
  TAtlasDataSiteText = reference to function(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues;
    const ANotEvaluated: string): string;
  /// <summary>Entscheidung an der Haltestelle ALocation.</summary>
  TAtlasDataJudge = reference to function(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
    const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
    const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict;

  /// <summary>Logik von „Anhalten bei Datenzugriff“ für das Hosting.</summary>
  TAtlasDataBreakLogic = record
    ClassesOf: TAtlasDataClassesOf;
    Arguments: TAtlasDataArguments;
    ReadAnswer: TAtlasDataReadAnswer;
    CountOf: TAtlasDataCountOf;
    Locations: TAtlasDataLocations;
    LocationAt: TAtlasDataLocationAt;
    /// <summary>„Kunde.pas:43 · TfrmKunde.Speichern · qryKunde.ExecSQL“.</summary>
    Place: TFunc<TAtlasDataSite, string>;
    Detail: TAtlasDataSiteText;
    LogLine: TAtlasDataSiteText;
    Judge: TAtlasDataJudge;
    /// <summary>Neue, ruhende Beobachtung.</summary>
    NewWatch: TFunc<IAtlasDataWatch>;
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
