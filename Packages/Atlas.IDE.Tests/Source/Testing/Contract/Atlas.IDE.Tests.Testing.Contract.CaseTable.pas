/// <summary>Fälle einer Testmethode als Tabelle: Datentypen und Bearbeitung der Zeilen für Ablauf und
/// Fenster.</summary>
/// <remarks>
/// Fälle einer Testmethode als Tabelle (#2172): Datentypen und Bearbeitung der Zeilen, die Ablauf und Fenster
/// teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.CaseTable;

interface

uses
  System.SysUtils;

type
  TAtlasTestCaseColumn = record
    Name: string;
    TypeName: string;
    /// <summary>integer, float, boolean, text, enum, unknown.</summary>
    Kind: string;
    /// <summary>Erlaubte Namen einer Aufzählung ("Rot,Gruen"); '' sonst.</summary>
    EnumNames: string;
    /// <summary>Kopf der Spalte: "A: Integer" bzw. "A" ohne Typ.</summary>
    function Header: string;
  end;

  TAtlasTestCaseRow = record
    /// <summary>Index der Zeile des Servers; -1 = neu.</summary>
    From: Integer;
    Name: string;
    Values: TArray<string>;
    /// <summary>Zeile des Attributs (0-basiert); -1 bei neuen Zeilen.</summary>
    Line: Integer;
    /// <summary>Fehler der Zeile (Zahl der Werte); '' passt.</summary>
    Problem: string;
    /// <summary>Fehler je Wert; '' passt.</summary>
    Cells: TArray<string>;
    /// <summary>Wert AIndex; '' außerhalb.</summary>
    function Value(AIndex: Integer): string;
    /// <summary>Fehler des Werts AIndex; '' außerhalb.</summary>
    function CellProblem(AIndex: Integer): string;
  end;

  TAtlasTestCaseTable = record
    Uri: string;
    Fixture: string;
    Method: string;
    MethodLine: Integer;
    Editable: Boolean;
    /// <summary>Warum nicht bearbeitbar; sonst ''.</summary>
    Reason: string;
    Columns: TArray<TAtlasTestCaseColumn>;
    Rows: TArray<TAtlasTestCaseRow>;
    /// <summary>Wertespalten der Tabelle: Parameter, mindestens so viele wie die längste Zeile Werte hat.</summary>
    function ValueColumns: Integer;
    /// <summary>Kopf der Wertespalte AIndex (Parameter oder "#4" für überzählige Werte).</summary>
    function Header(AIndex: Integer): string;
  end;

  /// <summary>Antwort auf eine Anfrage mit Zeilen: Fehler je Zeile, Edit (WorkspaceEdit als JSON) oder Grund.
  /// </summary>
  TAtlasTestCaseProposal = record
    Problems: TArray<string>;
    Cells: TArray<TArray<string>>;
    /// <summary>WorkspaceEdit als JSON; '' wenn nicht geschrieben werden kann.</summary>
    EditJson: string;
    Reason: string;
  end;

  /// <summary>Zeilen an den Server schicken; die Antwort kommt mit AGeneration zurück.</summary>
  TAtlasTestCaseRowsProc = reference to procedure(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer);
  /// <summary>Fall der Zeile AFrom (Index im Quelltext) ausführen.</summary>
  TAtlasTestCaseRunProc = reference to procedure(AFrom: Integer);
  /// <summary>Text „Letzter Lauf“ des Falls AFrom; '' ohne Lauf.</summary>
  TAtlasTestCaseLastRunFunc = reference to function(AFrom: Integer): string;

  /// <summary>Wege des Fensters nach außen.</summary>
  TAtlasTestCaseTableHooks = record
    Check: TAtlasTestCaseRowsProc;
    Apply: TAtlasTestCaseRowsProc;
    Run: TAtlasTestCaseRunProc;
    LastRun: TAtlasTestCaseLastRunFunc;
    /// <summary>Zählt Änderungen an den Läufen; ändert sie sich, liest das Fenster „Letzter Lauf“ neu.</summary>
    Version: TFunc<Integer>;
  end;

  /// <summary>Offenes Fenster der Tabelle; Antworten des Servers erreichen es, solange es offen ist.</summary>
  IAtlasTestCaseTableView = interface
    ['{B83DFDEB-F98B-41D9-8927-F793CF66C341}']
    /// <summary>Modal zeigen; ADebugRow ist der Fall (Index im Quelltext), der danach im Debugger laufen soll,
    /// sonst -1.</summary>
    procedure ShowModal(out ADebugRow: Integer);
    /// <summary>Antwort auf Check bzw. Apply mit Nummer AGeneration: Fehler je Zelle übernehmen; ältere
    /// Antworten verwirft das Fenster.</summary>
    procedure ShowProblems(AGeneration: Integer; const AProposal: TAtlasTestCaseProposal);
    /// <summary>Schreiben ist gescheitert: Grund zeigen, Übernehmen wieder freigeben.</summary>
    procedure ShowRefused(const AReason: string);
    /// <summary>Geschrieben: Fenster schließen.</summary>
    procedure Applied;
  end;

  /// <summary>Bearbeitung der Zeilen im Fenster.</summary>
  TAtlasTestCaseRows = record
  public
    /// <summary>Fehler aus AProposal in ARows übernehmen (gleiche Reihenfolge).</summary>
    class procedure TakeProblems(var ARows: TArray<TAtlasTestCaseRow>; const AProposal: TAtlasTestCaseProposal);
      static;
    /// <summary>Wert AIndex der Zeile setzen (auf einer eigenen Kopie der Werte); fehlende Werte davor werden
    /// leer angelegt.</summary>
    class procedure SetValue(var ARow: TAtlasTestCaseRow; AIndex: Integer; const AValue: string); static;
    /// <summary>Neue Zeile mit leeren Werten je Parameter.</summary>
    class function NewRow(const ATable: TAtlasTestCaseTable): TAtlasTestCaseRow; static;
    /// <summary>Zeile AIndex um ADelta verschieben; False, wenn das Ziel außerhalb liegt.</summary>
    class function Move(var ARows: TArray<TAtlasTestCaseRow>; AIndex, ADelta: Integer): Boolean; static;
    /// <summary>Zeile AIndex löschen; False außerhalb oder wenn es die letzte ist.</summary>
    class function Delete(var ARows: TArray<TAtlasTestCaseRow>; AIndex: Integer): Boolean; static;
    /// <summary>Haben die Zeilen einen Fehler?</summary>
    class function HasProblems(const ARows: TArray<TAtlasTestCaseRow>): Boolean; static;
    /// <summary>Unterscheiden sich die Zeilen von denen der Tabelle (Reihenfolge, Name, Werte)?</summary>
    class function Changed(const ATable: TAtlasTestCaseTable; const ARows: TArray<TAtlasTestCaseRow>): Boolean;
      static;
  end;

implementation

{ Methoden }

function TAtlasTestCaseColumn.Header: string;
begin
  Result := Name;
  if TypeName <> '' then
  begin
    Result := Result + ': ' + TypeName;
  end;
end;

function TAtlasTestCaseRow.Value(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(Values)) then
  begin
    Result := Values[AIndex];
  end;
end;

function TAtlasTestCaseRow.CellProblem(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex >= 0) and (AIndex <= High(Cells)) then
  begin
    Result := Cells[AIndex];
  end;
end;

function TAtlasTestCaseTable.ValueColumns: Integer;
var
  mRow: TAtlasTestCaseRow;
begin
  Result := Length(Columns);
  for mRow in Rows do
  begin
    if Length(mRow.Values) > Result then
    begin
      Result := Length(mRow.Values);
    end;
  end;
end;

function TAtlasTestCaseTable.Header(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex <= High(Columns)) then
  begin
    Result := Columns[AIndex].Header;
  end
  else
  begin
    Result := '#' + IntToStr(AIndex + 1);
  end;
end;

{ TAtlasTestCaseRows }

class procedure TAtlasTestCaseRows.TakeProblems(var ARows: TArray<TAtlasTestCaseRow>;
  const AProposal: TAtlasTestCaseProposal);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ARows) do
  begin
    ARows[mIndex].Problem := '';
    ARows[mIndex].Cells := nil;
    if mIndex <= High(AProposal.Problems) then
    begin
      ARows[mIndex].Problem := AProposal.Problems[mIndex];
      ARows[mIndex].Cells := AProposal.Cells[mIndex];
    end;
  end;
end;

class procedure TAtlasTestCaseRows.SetValue(var ARow: TAtlasTestCaseRow; AIndex: Integer; const AValue: string);
begin
  if AIndex < 0 then
  begin
    Exit;
  end;
  // Dynamische Arrays teilen sich beim Zuweisen: erst eine eigene Kopie, sonst ändert sich die Zeile der Tabelle mit.
  ARow.Values := Copy(ARow.Values);
  if AIndex > High(ARow.Values) then
  begin
    SetLength(ARow.Values, AIndex + 1);
  end;
  ARow.Values[AIndex] := AValue;
end;

class function TAtlasTestCaseRows.NewRow(const ATable: TAtlasTestCaseTable): TAtlasTestCaseRow;
begin
  Result := Default(TAtlasTestCaseRow);
  Result.From := -1;
  Result.Line := -1;
  SetLength(Result.Values, Length(ATable.Columns));
end;

class function TAtlasTestCaseRows.Move(var ARows: TArray<TAtlasTestCaseRow>; AIndex, ADelta: Integer): Boolean;
var
  mTarget: Integer;
  mRow: TAtlasTestCaseRow;
begin
  mTarget := AIndex + ADelta;
  Result := (AIndex >= 0) and (AIndex <= High(ARows)) and (mTarget >= 0) and (mTarget <= High(ARows)) and
    (ADelta <> 0);
  if Result then
  begin
    mRow := ARows[AIndex];
    System.Delete(ARows, AIndex, 1);
    System.Insert(mRow, ARows, mTarget);
  end;
end;

class function TAtlasTestCaseRows.Delete(var ARows: TArray<TAtlasTestCaseRow>; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex <= High(ARows)) and (Length(ARows) > 1);
  if Result then
  begin
    System.Delete(ARows, AIndex, 1);
  end;
end;

class function TAtlasTestCaseRows.HasProblems(const ARows: TArray<TAtlasTestCaseRow>): Boolean;
var
  mRow: TAtlasTestCaseRow;
  mCell: string;
begin
  for mRow in ARows do
  begin
    if mRow.Problem <> '' then
    begin
      Exit(True);
    end;
    for mCell in mRow.Cells do
    begin
      if mCell <> '' then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

/// <summary>Gleiche Werte in gleicher Reihenfolge?</summary>
function SameValues(const AOne, ATwo: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AOne) = Length(ATwo);
  for mIndex := 0 to High(AOne) do
  begin
    Result := Result and (AOne[mIndex] = ATwo[mIndex]);
  end;
end;

class function TAtlasTestCaseRows.Changed(const ATable: TAtlasTestCaseTable;
  const ARows: TArray<TAtlasTestCaseRow>): Boolean;
var
  mIndex: Integer;
begin
  if Length(ARows) <> Length(ATable.Rows) then
  begin
    Exit(True);
  end;
  for mIndex := 0 to High(ARows) do
  begin
    if (ARows[mIndex].From <> mIndex) or (ARows[mIndex].Name <> ATable.Rows[mIndex].Name) or
      not SameValues(ARows[mIndex].Values, ATable.Rows[mIndex].Values) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
