/// <summary>Fehlende Rümpfe aus der Gliederung anlegen: welche Einträge, welcher Bereich und wo danach der Cursor
/// steht.</summary>
/// <remarks>
/// Fehlende Rümpfe aus der Gliederung anlegen (#2577), ohne VCL und Open Tools API: Welche Einträge ein Rumpf
/// fehlt, welcher Bereich die Code-Aktion „Methodenrümpfe erzeugen“ des Servers (Tag class.bodies) genau für sie
/// auslöst, und wo danach der Cursor im ersten neuen Rumpf steht.
/// - Ein Mitglied: der Name der Deklaration (der Server legt nur ihren Rumpf an, Überladungen je Zeile).
/// - Ein Typ: der Name des Typs (der Server legt alle fehlenden Rümpfe des Typs an).
/// - Eine Auswahl: von der ersten bis zur letzten gewählten Deklaration; der Server legt die fehlenden darin an.
///   Liegen dazwischen nicht gewählte ohne Rumpf, zählen sie mit (Nodes nennt alle, die entstehen).
/// Abstrakte Methoden, Methoden von Interfaces und externe Routinen meldet der Server nie als nicht implementiert.
/// </remarks>
unit Atlas.IDE.Editor.Outline.Hosting.BodyPlan;

interface

uses
  Atlas.Plugin.Outline.Contract;

type
  /// <summary>Anfrage für die Code-Aktion: Knoten, deren Rumpf entsteht, und der Bereich (0-basiert).</summary>
  TAtlasOutlineBodyRequest = record
    Nodes: TArray<Integer>;
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    /// <summary>Typ, dem die Rümpfe gehören; -1 ohne.</summary>
    TypeNode: Integer;
    /// <summary>Ohne Einträge, also nichts anzulegen?</summary>
    function IsEmpty: Boolean;
  end;

  TAtlasOutlineBodyPlan = class
  public
    /// <summary>Fehlt dem Knoten ANode der Rumpf (Methode oder Routine, vom Server als nicht implementiert
    /// gemeldet)?</summary>
    class function Missing(const ANodes: TAtlasOutlineNodes; ANode: Integer): Boolean; static;
    /// <summary>Typ von ANode: der Knoten selbst, wenn er ein Typ ist, sonst sein Elterntyp; -1 ohne.</summary>
    class function TypeOf(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer; static;
    /// <summary>Mitglieder von AType ohne Rumpf in Quelltextreihenfolge; leer ohne Typ.</summary>
    class function MissingOfType(const ANodes: TAtlasOutlineNodes; AType: Integer): TArray<Integer>; static;
    /// <summary>Nur der Rumpf von ANode; leer, wenn ihm keiner fehlt.</summary>
    class function ForMember(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasOutlineBodyRequest; static;
    /// <summary>Alle fehlenden Rümpfe des Typs von ANode; leer, wenn keiner fehlt.</summary>
    class function ForType(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasOutlineBodyRequest; static;
    /// <summary>Fehlende Rümpfe der gewählten Knoten AItems (ein Typ: dessen Mitglieder); leer, wenn keinem einer
    /// fehlt oder die Auswahl mehrere Typen umfasst.</summary>
    class function ForSelection(const ANodes: TAtlasOutlineNodes; const AItems: TArray<Integer>):
      TAtlasOutlineBodyRequest; static;
    /// <summary>Stelle im ersten neuen Rumpf: Zeile nach dem ersten „begin“ in ANewText, eingefügt ab Zeile
    /// AStartLine (0-basiert); Zeichen: Einzug dieser Zeile, leer der von „begin“ plus zwei. False ohne begin.
    /// </summary>
    class function BodyCursor(AStartLine: Integer; const ANewText: string; out ALine, ACharacter: Integer): Boolean;
      static;
    /// <summary>Stelle im Rumpf von AQualified (TTyp.Name) in ALines: Zeile nach dem „begin“, das dem Kopf folgt;
    /// mit AFromLine ab dieser Zeile gesucht. False ohne Treffer.</summary>
    class function FindBody(const ALines: TArray<string>; const AQualified: string; AFromLine: Integer;
      out ALine, ACharacter: Integer): Boolean; static;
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

{ TAtlasOutlineBodyRequest }

function TAtlasOutlineBodyRequest.IsEmpty: Boolean;
begin
  Result := Nodes = nil;
end;

/// <summary>Leere Anfrage.</summary>
function NoRequest: TAtlasOutlineBodyRequest;
begin
  Result := Default(TAtlasOutlineBodyRequest);
  Result.TypeNode := -1;
end;

{ TAtlasOutlineBodyPlan }

class function TAtlasOutlineBodyPlan.Missing(const ANodes: TAtlasOutlineNodes; ANode: Integer): Boolean;
begin
  Result := (ANode >= 0) and (ANode <= High(ANodes)) and ANodes[ANode].Unimplemented and not ANodes[ANode].Hidden and
    not ANodes[ANode].IsAbstract and (ANodes[ANode].Category in [TAtlasOutlineCategory.Method,
    TAtlasOutlineCategory.Routine]);
end;

class function TAtlasOutlineBodyPlan.TypeOf(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer;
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

class function TAtlasOutlineBodyPlan.MissingOfType(const ANodes: TAtlasOutlineNodes; AType: Integer):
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

/// <summary>Anfrage für AItems mit dem Bereich von der ersten bis zur letzten Namenszeile.</summary>
function Spanning(const ANodes: TAtlasOutlineNodes; const AItems: TArray<Integer>; AType: Integer):
  TAtlasOutlineBodyRequest;
var
  mItem, mFirst, mLast: Integer;
begin
  Result := NoRequest;
  if AItems = nil then
  begin
    Exit;
  end;
  mFirst := AItems[0];
  mLast := AItems[0];
  for mItem in AItems do
  begin
    if ANodes[mItem].NameLine < ANodes[mFirst].NameLine then
    begin
      mFirst := mItem;
    end;
    if ANodes[mItem].NameLine > ANodes[mLast].NameLine then
    begin
      mLast := mItem;
    end;
  end;
  Result.StartLine := ANodes[mFirst].NameLine;
  Result.StartCharacter := ANodes[mFirst].NameCharacter;
  Result.EndLine := ANodes[mLast].NameLine;
  Result.EndCharacter := ANodes[mLast].NameCharacter + Length(ANodes[mLast].Name);
  Result.TypeNode := AType;
  // Alle fehlenden im Bereich entstehen, auch nicht gewählte dazwischen.
  for mItem in TAtlasOutlineBodyPlan.MissingOfType(ANodes, AType) do
  begin
    if (ANodes[mItem].NameLine >= Result.StartLine) and (ANodes[mItem].NameLine <= Result.EndLine) then
    begin
      Result.Nodes := Result.Nodes + [mItem];
    end;
  end;
end;

class function TAtlasOutlineBodyPlan.ForMember(const ANodes: TAtlasOutlineNodes; ANode: Integer):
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

class function TAtlasOutlineBodyPlan.ForType(const ANodes: TAtlasOutlineNodes; ANode: Integer):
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

/// <summary>Ein gewählter Eintrag: Typ → alle fehlenden des Typs, sonst das Mitglied.</summary>
function ForSingle(const ANodes: TAtlasOutlineNodes; AItem: Integer): TAtlasOutlineBodyRequest;
begin
  if (AItem >= 0) and (AItem <= High(ANodes)) and (ANodes[AItem].Category = TAtlasOutlineCategory.TypeDecl) then
  begin
    Result := TAtlasOutlineBodyPlan.ForType(ANodes, AItem);
  end
  else
  begin
    Result := TAtlasOutlineBodyPlan.ForMember(ANodes, AItem);
  end;
end;

class function TAtlasOutlineBodyPlan.ForSelection(const ANodes: TAtlasOutlineNodes; const AItems: TArray<Integer>):
  TAtlasOutlineBodyRequest;
var
  mItem, mType: Integer;
  mMissing: TArray<Integer>;
begin
  if Length(AItems) = 1 then
  begin
    Exit(ForSingle(ANodes, AItems[0]));
  end;
  Result := NoRequest;
  mType := -1;
  mMissing := nil;
  for mItem in AItems do
  begin
    if (mType >= 0) and (TypeOf(ANodes, mItem) <> mType) then
    begin
      Exit;
    end;
    mType := TypeOf(ANodes, mItem);
    if Missing(ANodes, mItem) then
    begin
      mMissing := mMissing + [mItem];
    end;
  end;
  if Length(mMissing) = 1 then
  begin
    Exit(ForMember(ANodes, mMissing[0]));
  end;
  if (mMissing <> nil) and (Length(mMissing) = Length(MissingOfType(ANodes, mType))) then
  begin
    Exit(ForType(ANodes, mType));
  end;
  Result := Spanning(ANodes, mMissing, mType);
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

/// <summary>Zeilen von AText; CRLF, CR und LF trennen.</summary>
function LinesOf(const AText: string): TArray<string>;
begin
  Result := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
end;

class function TAtlasOutlineBodyPlan.BodyCursor(AStartLine: Integer; const ANewText: string;
  out ALine, ACharacter: Integer): Boolean;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  ALine := -1;
  ACharacter := 0;
  mLines := LinesOf(ANewText);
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

class function TAtlasOutlineBodyPlan.FindBody(const ALines: TArray<string>; const AQualified: string;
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
