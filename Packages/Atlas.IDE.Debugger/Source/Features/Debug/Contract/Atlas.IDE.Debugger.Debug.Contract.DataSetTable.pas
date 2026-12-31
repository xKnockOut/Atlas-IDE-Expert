/// <summary>Datenmenge als Tabelle: Wege, Zustand, Zeilen, Zellen, IAtlasDataSetReader und Logik für das
/// Hosting.</summary>
/// <remarks>
/// Datenmenge als Tabelle (#3024) als Vertrag zwischen Logik und Hosting (#3093): Wege, Zustand der Datenmenge,
/// Zeilen, Zellen und IAtlasDataSetReader. Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.DataSetTable; das Hosting
/// erreicht diese Logik über IAtlasDebugDataSetTableLogic (Atlas.IDE.Debugger.Debug.Hosting.ValuesLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.DataSetTable;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Visualizers;

type
  {$SCOPEDENUMS ON}
  /// <summary>Wie eine Seite gelesen wird.</summary>
  TAtlasDataSetWay = (CurrentOnly, Helper, Cursor);
  /// <summary>debug.evaluateWindow.dataSetTable.moveCursor: Cursor zum Lesen bewegen.</summary>
  TAtlasDataSetMoveCursor = (Never, Ask, Always);
  {$SCOPEDENUMS OFF}

  /// <summary>Setzt AExpression im angehaltenen Programm auf ANewValue (IOTAThread.Modify). AResult: neuer Wert bzw.
  /// Meldung.</summary>
  TAtlasDataSetModify = reference to function(const AExpression, ANewValue: string; out AResult: string): Boolean;

  TAtlasDataSetInfo = record
    /// <summary>Aktive Datenmenge mit Feldern.</summary>
    Valid: Boolean;
    State: string;
    /// <summary>Aktueller Datensatz ab 1; 0 oder kleiner: unbekannt.</summary>
    RecNo: Int64;
    /// <summary>-1: unbekannt.</summary>
    RecordCount: Int64;
    Unidirectional: Boolean;
    /// <summary>AtlasDataSetRows ist im Programm aufrufbar; HelperPrefix ist ihr Präfix ('' oder Unitname mit Punkt).
    /// </summary>
    HasHelper: Boolean;
    HelperPrefix: string;
    Names: TArray<string>;
    Types: TArray<string>;
    /// <summary>Grund, wenn Valid False ist (Text des Debuggers).</summary>
    Problem: string;
    /// <summary>dsEdit, dsInsert und andere Bearbeitungszustände: Bewegen würde speichern.</summary>
    function Editing: Boolean;
    /// <summary>dsEdit/dsInsert auf ARecNo: Ändern schreibt nur in den Bearbeitungspuffer (ohne Edit, Post, Bewegen);
    /// speichern bleibt Sache des Programms.</summary>
    function EditsInBuffer(ARecNo: Int64): Boolean;
    /// <summary>Cursor darf zum Lesen bewegt werden (bekannte Position, nicht unidirektional, nicht im Bearbeiten).
    /// </summary>
    function CanMoveCursor: Boolean;
    /// <summary>Anzahl der Felder der Datenmenge.</summary>
    function FieldCount: Integer;
  end;

  /// <summary>Zelle zum Ändern: Datensatz RecNo (ab 1), Feld Field (ab 0), neuer Wert Value.</summary>
  TAtlasDataSetCell = record
    RecNo: Int64;
    Field: Integer;
    Value: string;
    /// <summary>Zelle des Datensatzes ARecNo im Feld AField (ab 0) mit dem Wert als Text.</summary>
    class function Create(ARecNo: Int64; AField: Integer; const AValue: string): TAtlasDataSetCell; static;
  end;

  TAtlasDataSetRow = record
    /// <summary>Nummer des Datensatzes ab 1.</summary>
    RecNo: Int64;
    Cells: TArray<string>;
    /// <summary>Je Zelle: Wert ist NULL.</summary>
    Nulls: TArray<Boolean>;
  end;

  /// <summary>Liest eine Seite in Schritten; Step bis Done.</summary>
  IAtlasDataSetReader = interface
    ['{83FEE851-351E-456A-8468-32F38CB19522}']
    /// <summary>Ein Schritt; True, wenn fertig.</summary>
    function Step(const AContext: TAtlasVisualizerContext): Boolean;
    /// <summary>Abbrechen: auf dem Cursorweg noch zurückstellen (weitere Schritte), sonst sofort fertig.</summary>
    procedure Cancel;
    /// <summary>Abbrechen und Cursor und Steuerelemente des Programms gleich zurückstellen; danach ist der Leser fertig
    /// und darf freigegeben werden.</summary>
    procedure Abandon(const AContext: TAtlasVisualizerContext);
    /// <summary>Lesezugriff für Rows.</summary>
    function GetRows: TArray<TAtlasDataSetRow>;
    /// <summary>Lesezugriff für Way.</summary>
    function GetWay: TAtlasDataSetWay;
    /// <summary>Lesezugriff für Done.</summary>
    function GetDone: Boolean;
    /// <summary>Lesezugriff für Problem.</summary>
    function GetProblem: string;
    /// <summary>Lesezugriff für AtEnd.</summary>
    function GetAtEnd: Boolean;
    /// <summary>Bisher gelesene Zeilen in der Reihenfolge der Datenmenge.</summary>
    property Rows: TArray<TAtlasDataSetRow> read GetRows;
    /// <summary>Weg, auf dem gelesen wird (Klon oder Cursor des Originals).</summary>
    property Way: TAtlasDataSetWay read GetWay;
    /// <summary>Lesen beendet, fertig oder abgebrochen.</summary>
    property Done: Boolean read GetDone;
    /// <summary>Grund eines Abbruchs; '' ohne.</summary>
    property Problem: string read GetProblem;
    /// <summary>Ende der Datenmenge erreicht (keine weiteren Seiten).</summary>
    property AtEnd: Boolean read GetAtEnd;
  end;

  /// <summary>Logik der Datenmenge als Tabelle für das Hosting.</summary>
  IAtlasDebugDataSetTableLogic = interface
    ['{93DF242A-294A-4DA3-B9A5-1BA76F35A648}']
    /// <summary>Datenmenge AExpression untersuchen.</summary>
    function Probe(const AExpression: string; const AContext: TAtlasVisualizerContext): TAtlasDataSetInfo;
    /// <summary>Weg für eine Seite: Hilfs-Unit, sonst Cursor (wenn erlaubt und AConsented bzw. Always), sonst nur
    /// der aktuelle Datensatz.</summary>
    function WayFor(const AInfo: TAtlasDataSetInfo; AMove: TAtlasDataSetMoveCursor;
      AConsented: Boolean): TAtlasDataSetWay;
    /// <summary>Cursor auf ARecNo setzen (MoveBy); False mit Meldung.</summary>
    function MoveTo(const AExpression: string; const AInfo: TAtlasDataSetInfo; ARecNo: Int64;
      const AContext: TAtlasVisualizerContext; out AMessage: string): Boolean;
    /// <summary>Feld einer Zelle setzen: über die Hilfs-Unit, sonst über den Cursor. False mit Meldung.</summary>
    function EditCell(const AExpression: string; const AInfo: TAtlasDataSetInfo; const ACell: TAtlasDataSetCell;
      const AContext: TAtlasVisualizerContext; const AModify: TAtlasDataSetModify; out AMessage: string): Boolean;
    /// <summary>Zeilen ARows mit den Spalten ANames als CSV bzw. JSON.</summary>
    function ToCsv(const ANames: TArray<string>; const ARows: TArray<TAtlasDataSetRow>): string;
    /// <summary>Zeilen ARows mit den Spalten ANames als CSV bzw. JSON.</summary>
    function ToJson(const ANames: TArray<string>; const ARows: TArray<TAtlasDataSetRow>): string;
    /// <summary>Wert von debug.evaluateWindow.dataSetTable.moveCursor; Unbekanntes gilt als Ask.</summary>
    function MoveCursorOf(const AName: string): TAtlasDataSetMoveCursor;
    /// <summary>Leser einer Seite ab Datensatz AFirst (ab 1) mit höchstens ACount Zeilen.</summary>
    function NewReader(const AExpression: string; const AInfo: TAtlasDataSetInfo; AWay: TAtlasDataSetWay;
      AFirst: Int64; ACount: Integer): IAtlasDataSetReader;
  end;

implementation

uses
  System.StrUtils;

{ TAtlasDataSetInfo }

function TAtlasDataSetInfo.Editing: Boolean;
begin
  Result := MatchText(State, ['dsEdit', 'dsInsert', 'dsSetKey', 'dsCalcFields', 'dsFilter', 'dsNewValue',
    'dsOldValue', 'dsCurValue', 'dsBlockRead', 'dsInternalCalc', 'dsOpening']);
end;

function TAtlasDataSetInfo.EditsInBuffer(ARecNo: Int64): Boolean;
begin
  Result := Valid and MatchText(State, ['dsEdit', 'dsInsert']) and (ARecNo = RecNo);
end;

function TAtlasDataSetInfo.CanMoveCursor: Boolean;
begin
  Result := Valid and (RecNo > 0) and not Unidirectional and not Editing;
end;

function TAtlasDataSetInfo.FieldCount: Integer;
begin
  Result := Length(Names);
end;

{ TAtlasDataSetCell }

class function TAtlasDataSetCell.Create(ARecNo: Int64; AField: Integer; const AValue: string): TAtlasDataSetCell;
begin
  Result.RecNo := ARecNo;
  Result.Field := AField;
  Result.Value := AValue;
end;

end.
