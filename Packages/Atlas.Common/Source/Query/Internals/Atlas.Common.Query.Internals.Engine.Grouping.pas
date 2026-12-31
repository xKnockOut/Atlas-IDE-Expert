/// <summary>Setzt group by der Code-Abfragen um (#3924): je Feldwert eine Zeile mit Anzahl und Beispiel.</summary>
/// <remarks>
/// group by der Code-Abfragen (#3924): fasst die Treffer nach dem Wert eines Felds zusammen. Je Wert bleibt eine
/// Zeile mit dem Wert, der Anzahl (count) und einem Beispiel (example). Rows nimmt dafür die erste Zeile der Gruppe in
/// der übergebenen Reihenfolge (die Auswertung sortiert vorher nach Unit und Zeile). Complete ruft die Auswertung erst
/// nach dem Sortieren und Kürzen auf, nur für die Gruppen im Ergebnis: Dort kann ein besseres Beispiel gewinnen (bei
/// usages getestete Routine ohne Befunde), und die Wahl kostet je Zeile eine Prüfung der Datei. Bei usages ist das
/// Beispiel die Fundstelle aus der Spalte example, sonst der qualifizierte Name des Elements. Stelle, Unit und Pfad der
/// Gruppenzeile sind die des Beispiels, damit das Fenster und find-Werkzeuge dorthin springen.</remarks>
unit Atlas.Common.Query.Internals.Engine.Grouping;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Query.Contract;

type
  /// <summary>Eigenschaft einer Zeile bei der Wahl des Beispiels.</summary>
  TQueryGroupTest = reference to function(const ARow: TQueryRow): Boolean;

  /// <summary>Wie Complete eine Gruppenzeile ergänzt; Default = Beispiel aus der ersten Zeile, ohne Stellen.</summary>
  TQueryGroupOptions = record
    /// <summary>Zeilen, die als Beispiel bevorzugt sind (getestete Routine); nil = keine.</summary>
    Preferred: TQueryGroupTest;
    /// <summary>Zeilen, die sich als Beispiel eignen (ohne Befunde); darf teuer sein, gefragt wird der Reihe nach nur
    /// bis zur ersten passenden. nil = die erste Zeile bleibt das Beispiel.</summary>
    Clean: TQueryGroupTest;
    /// <summary>Höchstzahl der mitgelieferten Stellen je Gruppe (TQueryRow.Members); 0 = keine.</summary>
    Members: Integer;
  end;

  /// <summary>Gruppen der Zeilen einer Abfrage nach dem Wert eines Felds.</summary>
  TQueryGroups = class
  public const
    cCountColumn = 'count';
    cExampleColumn = 'example';
    /// <summary>Aus so vielen Zeilen am Anfang der Gruppe wählt Complete das Beispiel.</summary>
    cExampleCandidates = 50;
    /// <summary>So viele Dateien prüft die Wahl der Beispiele höchstens auf Befunde, über alle Gruppen: Jede Prüfung
    /// ist ein Lauf der Regeln.</summary>
    cExampleFiles = 50;
    /// <summary>Für so viele Routinen sucht die Wahl der Beispiele höchstens Aufrufer in Testunits.</summary>
    cExampleRoutines = 100;
    /// <summary>So viele Stellen (Members) trägt eine Antwort höchstens, über alle Gruppen: Das Fenster liest sie im
    /// Hauptthread.</summary>
    cMaxMembers = 10000;
  private
    FRows: TArray<TQueryRow>;
    FColumns: TArray<string>;
    FGroupColumn: Integer;
    /// <summary>Spalte example der Zeilen; -1 ohne.</summary>
    FExampleColumn: Integer;
    /// <summary>Gruppe je Wert (Kleinschrift).</summary>
    FSlots: TDictionary<string, Integer>;
    /// <summary>Zeilen je Gruppe in ihrer Reihenfolge.</summary>
    FMembers: TObjectList<TList<Integer>>;
    /// <summary>Wert der Gruppe zu ARow in Kleinschrift; AColumn ist seine Spalte.</summary>
    class function KeyOf(const ARow: TQueryRow; AColumn: Integer): string; static;
    /// <summary>Text von ARow als Beispiel: Spalte example, ohne sie der qualifizierte Name.</summary>
    function ExampleOf(const ARow: TQueryRow): string;
    /// <summary>Gruppenzeile mit dem Beispiel AExample der Gruppe AMembers.</summary>
    function GroupRow(const AExample: TQueryRow; const AMembers: TList<Integer>): TQueryRow;
    /// <summary>Beispiel der Gruppe AMembers nach AOptions: die erste bevorzugte geeignete Zeile, sonst die erste
    /// geeignete, sonst die erste bevorzugte, sonst die erste.</summary>
    function BestMember(const AMembers: TList<Integer>; const AOptions: TQueryGroupOptions): Integer;
    /// <summary>Die ersten ALimit Zeilen AMembers als Stellen der Gruppe; nil bei ALimit 0.</summary>
    function MembersOf(const AMembers: TList<Integer>; ALimit: Integer): TArray<TQueryMember>;
  public
    /// <summary>Gruppiert ARows (Spalten AColumns) nach der Spalte AField ohne Groß-/Kleinschreibung.</summary>
    constructor Create(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>; const AField: string);
    /// <summary>Gibt die Gruppen frei.</summary>
    destructor Destroy; override;
    /// <summary>Eine Zeile je Wert in Reihenfolge des ersten Auftretens, Beispiel ist die erste Zeile der Gruppe.
    /// </summary>
    function Rows: TArray<TQueryRow>;
    /// <summary>Wählt das Beispiel der Gruppenzeile ARow (aus Rows) nach AOptions und ergänzt ihre Stellen.</summary>
    procedure Complete(var ARow: TQueryRow; const AOptions: TQueryGroupOptions);
    /// <summary>Stellen je Gruppe für die Gruppenzeilen ARows: AWanted, so oft halbiert, bis alle Gruppen zusammen
    /// höchstens cMaxMembers Stellen haben (mindestens eine je Gruppe, damit jede aufklappt).</summary>
    class function MembersPerGroup(const ARows: TArray<TQueryRow>; AWanted: Integer): Integer; static;
    /// <summary>Spalten der Gruppenzeilen: Feld, count und example.</summary>
    property Columns: TArray<string> read FColumns;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

constructor TQueryGroups.Create(const AColumns: TArray<string>; const ARows: TArray<TQueryRow>; const AField: string);
var
  mSlot, mIndex: Integer;
  mKey: string;
begin
  inherited Create;
  FRows := ARows;
  FGroupColumn := IndexText(AField, AColumns);
  FExampleColumn := IndexText(cExampleColumn, AColumns);
  FColumns := [AColumns[FGroupColumn], cCountColumn, cExampleColumn];
  FSlots := TDictionary<string, Integer>.Create;
  FMembers := TObjectList<TList<Integer>>.Create(True);
  for mIndex := 0 to High(ARows) do
  begin
    mKey := KeyOf(ARows[mIndex], FGroupColumn);
    if not FSlots.TryGetValue(mKey, mSlot) then
    begin
      mSlot := FMembers.Add(TList<Integer>.Create);
      FSlots.Add(mKey, mSlot);
    end;
    FMembers[mSlot].Add(mIndex);
  end;
end;

destructor TQueryGroups.Destroy;
begin
  FMembers.Free;
  FSlots.Free;
  inherited Destroy;
end;

class function TQueryGroups.KeyOf(const ARow: TQueryRow; AColumn: Integer): string;
begin
  Result := LowerCase(TQueryResult.CellText(ARow, AColumn));
end;

function TQueryGroups.ExampleOf(const ARow: TQueryRow): string;
begin
  if FExampleColumn >= 0 then
  begin
    Result := TQueryResult.CellText(ARow, FExampleColumn);
  end
  else
  begin
    Result := ARow.QualifiedName;
  end;
end;

function TQueryGroups.GroupRow(const AExample: TQueryRow; const AMembers: TList<Integer>): TQueryRow;
begin
  Result := AExample;
  Result.Name := TQueryResult.CellText(AExample, FGroupColumn);
  Result.Container := '';
  Result.Values := [AExample.Values[FGroupColumn], TQueryValue.OfNumber(AMembers.Count),
    TQueryValue.OfText(ExampleOf(AExample))];
end;

function TQueryGroups.BestMember(const AMembers: TList<Integer>; const AOptions: TQueryGroupOptions): Integer;
var
  mIndex, mPreferred: Integer;
  mOthers: TArray<Integer>;
begin
  Result := AMembers[0];
  if not Assigned(AOptions.Clean) then
  begin
    Exit;
  end;
  mPreferred := -1;
  mOthers := nil;
  for mIndex := 0 to Min(AMembers.Count, cExampleCandidates) - 1 do
  begin
    if not Assigned(AOptions.Preferred) or not AOptions.Preferred(FRows[AMembers[mIndex]]) then
    begin
      mOthers := mOthers + [AMembers[mIndex]];
    end
    else if AOptions.Clean(FRows[AMembers[mIndex]]) then
    begin
      Exit(AMembers[mIndex]);
    end
    else if mPreferred < 0 then
    begin
      mPreferred := AMembers[mIndex];
    end;
  end;
  for mIndex in mOthers do
  begin
    if AOptions.Clean(FRows[mIndex]) then
    begin
      Exit(mIndex);
    end;
  end;
  if mPreferred >= 0 then
  begin
    Result := mPreferred;
  end;
end;

function TQueryGroups.MembersOf(const AMembers: TList<Integer>; ALimit: Integer): TArray<TQueryMember>;
var
  mIndex: Integer;
  mRow: TQueryRow;
begin
  Result := nil;
  SetLength(Result, Min(ALimit, AMembers.Count));
  for mIndex := 0 to High(Result) do
  begin
    mRow := FRows[AMembers[mIndex]];
    Result[mIndex].FileName := mRow.FileName;
    Result[mIndex].Path := mRow.Path;
    Result[mIndex].Range := mRow.Range;
    Result[mIndex].Text := ExampleOf(mRow);
  end;
end;

class function TQueryGroups.MembersPerGroup(const ARows: TArray<TQueryRow>; AWanted: Integer): Integer;

  function Total(ALimit: Integer): Int64;
  var
    mRow: TQueryRow;
  begin
    Result := 0;
    for mRow in ARows do
    begin
      // Zweite Spalte einer Gruppenzeile ist die Anzahl.
      Inc(Result, Min(ALimit, mRow.Values[1].Number));
    end;
  end;

begin
  Result := AWanted;
  while (Result > 1) and (Total(Result) > cMaxMembers) do
  begin
    Result := Result div 2;
  end;
end;

function TQueryGroups.Rows: TArray<TQueryRow>;
var
  mSlot: Integer;
begin
  Result := nil;
  SetLength(Result, FMembers.Count);
  for mSlot := 0 to FMembers.Count - 1 do
  begin
    Result[mSlot] := GroupRow(FRows[FMembers[mSlot][0]], FMembers[mSlot]);
  end;
end;

procedure TQueryGroups.Complete(var ARow: TQueryRow; const AOptions: TQueryGroupOptions);
var
  mMembers: TList<Integer>;
begin
  // Erste Spalte einer Gruppenzeile ist der Wert der Gruppe.
  mMembers := FMembers[FSlots[KeyOf(ARow, 0)]];
  ARow := GroupRow(FRows[BestMember(mMembers, AOptions)], mMembers);
  ARow.Members := MembersOf(mMembers, AOptions.Members);
end;

end.
