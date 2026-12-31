/// <summary>Fehlende Rümpfe aus der Gliederung anlegen: welche Einträge, welcher Bereich und wo danach der Cursor
/// steht.</summary>
/// <remarks>
/// Fehlende Rümpfe aus der Gliederung anlegen (#2577), ohne VCL und Open Tools API: Welchen Einträgen ein Rumpf
/// fehlt, welcher Bereich die Code-Aktion „Methodenrümpfe erzeugen“ des Servers (Tag class.bodies) genau für sie
/// auslöst, und wo danach der Cursor im ersten neuen Rumpf steht.
/// - Ein Mitglied: der Name der Deklaration (der Server legt nur ihren Rumpf an, Überladungen je Zeile).
/// - Ein Typ: der Name des Typs (der Server legt alle fehlenden Rümpfe des Typs an).
/// Abstrakte Methoden, Methoden von Interfaces und externe Routinen meldet der Server nie als nicht implementiert.
/// </remarks>
unit Atlas.IDE.Editor.Outline.Internals.BodyPlan;

interface

uses
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Editor.Outline.Contract.Bodies;

type
  /// <summary>Rechnung der fehlenden Rümpfe; ohne Zustand.</summary>
  TAtlasOutlineBodyPlan = class(TInterfacedObject, IAtlasOutlineBodyPlan)
  public
    /// <inheritdoc/>
    function ForMember(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasOutlineBodyRequest;
    /// <inheritdoc/>
    function ForType(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasOutlineBodyRequest;
    /// <inheritdoc/>
    function BodyCursor(AStartLine: Integer; const ANewText: string; out ALine, ACharacter: Integer): Boolean;
    /// <inheritdoc/>
    function FindBody(const ALines: TArray<string>; const AQualified: string; AFromLine: Integer;
      out ALine, ACharacter: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.Lines;

const
  /// <summary>Einzug im Rumpf, wenn die Zeile nach begin leer ist.</summary>
  cBodyIndent = 2;

/// <summary>Leere Anfrage.</summary>
function NoRequest: TAtlasOutlineBodyRequest;
begin
  Result := Default(TAtlasOutlineBodyRequest);
  Result.TypeNode := -1;
end;

/// <summary>Fehlt dem Knoten ANode der Rumpf (Methode oder Routine, vom Server als nicht implementiert
/// gemeldet)?</summary>
function Missing(const ANodes: TAtlasOutlineNodes; ANode: Integer): Boolean;
begin
  Result := (ANode >= 0) and (ANode <= High(ANodes)) and ANodes[ANode].Unimplemented and not ANodes[ANode].Hidden and
    not ANodes[ANode].IsAbstract and (ANodes[ANode].Category in [TAtlasOutlineCategory.Method,
    TAtlasOutlineCategory.Routine]);
end;

/// <summary>Typ von ANode: der Knoten selbst, wenn er ein Typ ist, sonst sein Elterntyp; -1 ohne.</summary>
function TypeOf(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer;
begin
  Result := -1;
  if (ANode < 0) or (ANode > High(ANodes)) then
  begin
    Exit;
  end;
  if ANodes[ANode].Category = TAtlasOutlineCategory.TypeDecl then
  begin
    Exit(ANode);
  end;
  if (ANodes[ANode].Parent >= 0) and (ANodes[ANodes[ANode].Parent].Category = TAtlasOutlineCategory.TypeDecl) then
  begin
    Result := ANodes[ANode].Parent;
  end;
end;

/// <summary>Mitglieder von AType ohne Rumpf in Quelltextreihenfolge; leer ohne Typ.</summary>
function MissingOfType(const ANodes: TAtlasOutlineNodes; AType: Integer):
  TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  if AType < 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(ANodes) do
  begin
    if (ANodes[mIndex].Parent = AType) and Missing(ANodes, mIndex) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

{ TAtlasOutlineBodyPlan }

function TAtlasOutlineBodyPlan.ForMember(const ANodes: TAtlasOutlineNodes; ANode: Integer):
  TAtlasOutlineBodyRequest;
begin
  Result := NoRequest;
  if not Missing(ANodes, ANode) then
  begin
    Exit;
  end;
  Result.Nodes := [ANode];
  Result.StartLine := ANodes[ANode].NameLine;
  Result.StartCharacter := ANodes[ANode].NameCharacter;
  Result.EndLine := Result.StartLine;
  Result.EndCharacter := Result.StartCharacter;
  Result.TypeNode := TypeOf(ANodes, ANode);
end;

function TAtlasOutlineBodyPlan.ForType(const ANodes: TAtlasOutlineNodes; ANode: Integer):
  TAtlasOutlineBodyRequest;
var
  mType: Integer;
begin
  Result := NoRequest;
  mType := TypeOf(ANodes, ANode);
  Result.Nodes := MissingOfType(ANodes, mType);
  if Result.Nodes = nil then
  begin
    Exit;
  end;
  // Name des Typs: Dort liegt keine Deklaration einer Methode, der Server nimmt alle fehlenden des Typs.
  Result.StartLine := ANodes[mType].NameLine;
  Result.StartCharacter := ANodes[mType].NameCharacter;
  Result.EndLine := Result.StartLine;
  Result.EndCharacter := Result.StartCharacter;
  Result.TypeNode := mType;
end;

/// <summary>Stelle hinter dem begin in ALines[ABegin]: nächste Zeile, Einzug wie dort bzw. begin plus zwei.</summary>
procedure AfterBegin(const ALines: TArray<string>; ABegin: Integer; out ALine, ACharacter: Integer);
begin
  ALine := ABegin + 1;
  ACharacter := TTextLines.IndentLength(ALines[ABegin]) + cBodyIndent;
  if (ALine <= High(ALines)) and (Trim(ALines[ALine]) <> '') then
  begin
    ACharacter := TTextLines.IndentLength(ALines[ALine]);
  end;
end;

function TAtlasOutlineBodyPlan.BodyCursor(AStartLine: Integer; const ANewText: string;
  out ALine, ACharacter: Integer): Boolean;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  ALine := -1;
  ACharacter := 0;
  mLines := TTextLines.SplitLines(ANewText);
  for mIndex := 0 to High(mLines) do
  begin
    if SameText(Trim(mLines[mIndex]), 'begin') then
    begin
      AfterBegin(mLines, mIndex, ALine, ACharacter);
      Inc(ALine, AStartLine);
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Beginnt AText mit einem Schlüsselwort, das eine Routine einleitet?</summary>
function StartsWithRoutineWord(const AText: string): Boolean;
const
  cWords: array[0..5] of string = ('procedure ', 'function ', 'constructor ', 'destructor ', 'class ', 'operator ');
var
  mWord: string;
begin
  Result := False;
  for mWord in cWords do
  begin
    if StartsText(mWord, AText) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Kopf einer Routine von AQualified in ALine: Schlüsselwort, dann der Name, dahinter ( ; : oder Ende.
/// </summary>
function IsHeaderOf(const ALine, AQualified: string): Boolean;
var
  mText, mRest: string;
  mPosition: Integer;
begin
  mText := Trim(ALine);
  mPosition := Pos(LowerCase(AQualified), LowerCase(mText));
  Result := False;
  if mPosition <= 1 then
  begin
    Exit;
  end;
  if not StartsWithRoutineWord(mText) then
  begin
    Exit;
  end;
  mRest := TrimLeft(Copy(mText, mPosition + Length(AQualified), MaxInt));
  Result := (mRest = '') or CharInSet(mRest[1], ['(', ';', ':']);
end;

function TAtlasOutlineBodyPlan.FindBody(const ALines: TArray<string>; const AQualified: string;
  AFromLine: Integer; out ALine, ACharacter: Integer): Boolean;
var
  mIndex, mBegin: Integer;
begin
  ALine := -1;
  ACharacter := 0;
  for mIndex := Max(0, AFromLine) to High(ALines) do
  begin
    if not IsHeaderOf(ALines[mIndex], AQualified) then
    begin
      Continue;
    end;
    for mBegin := mIndex + 1 to High(ALines) do
    begin
      if SameText(Trim(ALines[mBegin]), 'begin') then
      begin
        AfterBegin(ALines, mBegin, ALine, ACharacter);
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

end.
