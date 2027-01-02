/// <summary>Bringt den Klammerwert einer Tabelle array[TTyp] of … auf die Elemente des Typs.</summary>
/// <remarks>
/// Klammerwert einer Tabelle array[TTyp] of … auf die Elemente des Typs bringen (#667), Teil von
/// Atlas.Common.Pascal.EnumTables (TEnumTables.Repair): Welcher Eintrag zu welchem Element gehört, verraten
/// Texte, Bezeichner und Kommentare mit dem Elementnamen; dazwischen zählt die Reihenfolge. Fehlende Einträge
/// kommen an ihre Stelle, überzählige fallen weg; reicht das nicht für eine sichere Stelle, ist das Ergebnis als
/// geschätzt markiert.</remarks>
unit Atlas.Common.Pascal.EnumTables.Repair;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.EnumTables.Shared;

/// <summary>Bringt den Klammerwert AValue auf ANames; False, wenn nichts fehlt und nichts zu viel ist oder
/// es nicht geht. ATree für resourcestring-Tabellen (neuer Eintrag im Abschnitt des Nachbarn).</summary>
function RepairEnumTable(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode;
  const ANames: TArray<string>; const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  Atlas.Common.Documents.Contract,
  Atlas.Text.Lines,
  Atlas.Common.Pascal.ResourceStrings;

type
  /// <summary>Ein Kommentar zwischen zwei Einträgen.</summary>
  TGapComment = record
    Text: string;
    /// <summary>Gehört zum Eintrag davor (False: zum Eintrag danach).</summary>
    ToPrevious: Boolean;
    IsLine: Boolean;
  end;

  /// <summary>Text zwischen zwei Einträgen [Start, Stop); HasPrevious/HasNext: gibt es die Einträge davor und
  /// danach.</summary>
  TGap = record
    Start: Integer;
    Stop: Integer;
    HasPrevious: Boolean;
    HasNext: Boolean;
    class function Create(AStart, AStop: Integer; AHasPrevious, AHasNext: Boolean): TGap; static;
    /// <summary>Gehört der Kommentar, der bei ACommentStop endet, zum vorigen Eintrag? Vor dem Komma ja,
    /// dahinter nur, wenn ein Zeilenumbruch vor dem nächsten Eintrag folgt (Zeilenkommentar hinter "'New',").
    /// </summary>
    function ToPrevious(const AText: string; ACommentStop: Integer; AAfterComma: Boolean): Boolean;
  end;

{ TGap }

class function TGap.Create(AStart, AStop: Integer; AHasPrevious, AHasNext: Boolean): TGap;
begin
  Result.Start := AStart;
  Result.Stop := AStop;
  Result.HasPrevious := AHasPrevious;
  Result.HasNext := AHasNext;
end;

function TGap.ToPrevious(const AText: string; ACommentStop: Integer; AAfterComma: Boolean): Boolean;
var
  mTail: string;
begin
  if not HasNext then
  begin
    Result := True;
  end
  else if not HasPrevious then
  begin
    Result := False;
  end
  else if not AAfterComma then
  begin
    Result := True;
  end
  else
  begin
    mTail := Copy(AText, ACommentStop + 1, Stop - ACommentStop);
    Result := (Pos(#10, mTail) > 0) or (Pos(#13, mTail) > 0);
  end;
end;

/// <summary>Ende des geschlossenen Kommentars: Position des Schlusszeichens plus AExtra; AStop ohne.</summary>
function ClosedEnd(APosition, AExtra, AStop: Integer): Integer;
begin
  Result := AStop;
  if APosition > 0 then
  begin
    Result := APosition + AExtra;
  end;
end;

/// <summary>Ende des Kommentars, der an AIndex (0-basiert) beginnt, höchstens AStop; -1 ohne Kommentar.</summary>
function CommentEnd(const AText: string; AIndex, AStop: Integer; out AIsLine: Boolean): Integer;
begin
  AIsLine := False;
  Result := -1;
  if AText[AIndex + 1] = '{' then
  begin
    Result := ClosedEnd(PosEx('}', AText, AIndex + 2), 0, AStop);
  end
  else if (AText[AIndex + 1] = '(') and (AIndex + 1 < AStop) and (AText[AIndex + 2] = '*') then
  begin
    Result := ClosedEnd(PosEx('*)', AText, AIndex + 3), 1, AStop);
  end
  else if (AText[AIndex + 1] = '/') and (AIndex + 1 < AStop) and (AText[AIndex + 2] = '/') then
  begin
    Result := AIndex + 1;
    while (Result < AStop) and not CharInSet(AText[Result + 1], [#13, #10]) do
    begin
      Inc(Result);
    end;
    AIsLine := True;
  end;
  if Result > AStop then
  begin
    Result := AStop;
  end;
end;

/// <summary>Kommentare in der Lücke AGap; AComma: Stelle des Kommatas darin, -1 ohne.</summary>
function GapComments(const AText: string; const AGap: TGap; out AComma: Integer): TArray<TGapComment>;
var
  mIndex, mStop: Integer;
  mComment: TGapComment;
begin
  Result := nil;
  AComma := -1;
  mIndex := AGap.Start;
  while mIndex < AGap.Stop do
  begin
    mComment := Default(TGapComment);
    mStop := CommentEnd(AText, mIndex, AGap.Stop, mComment.IsLine);
    if AText[mIndex + 1] = ',' then
    begin
      AComma := mIndex;
      Inc(mIndex);
    end
    else if mStop < 0 then
    begin
      Inc(mIndex);
    end
    else
    begin
      mComment.Text := Copy(AText, mIndex + 1, mStop - mIndex);
      mComment.ToPrevious := AGap.ToPrevious(AText, mStop, AComma >= 0);
      Result := Result + [mComment];
      mIndex := mStop;
    end;
  end;
end;

/// <summary>Buchstabe, Ziffer oder Unterstrich an AIndex (False außerhalb von AText).</summary>
function IsNamePartAt(const AText: string; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 1) and (AIndex <= Length(AText)) and (AText[AIndex].IsLetterOrDigit or (AText[AIndex] = '_'));
end;

function HasWord(const AText, AWord: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := Pos(LowerCase(AWord), LowerCase(AText));
  while mIndex > 0 do
  begin
    if not IsNamePartAt(AText, mIndex - 1) and not IsNamePartAt(AText, mIndex + Length(AWord)) then
    begin
      Exit(True);
    end;
    mIndex := PosEx(LowerCase(AWord), LowerCase(AText), mIndex + 1);
  end;
  Result := False;
end;

function LiteralText(ANode: TSyntaxNode; out AValue: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Literal) and (Length(ANode.Name) >= 2) and (ANode.Name[1] = '''') and
    (ANode.Name[Length(ANode.Name)] = '''');
  if Result then
  begin
    AValue := StringReplace(Copy(ANode.Name, 2, Length(ANode.Name) - 2), '''''', '''', [rfReplaceAll]);
  end;
end;

/// <summary>Element, dessen Name in einem der Kommentare steht; -1 ohne.</summary>
function CommentMatch(const AComments, ANames: TArray<string>): Integer;
var
  mComment: string;
  mIndex: Integer;
begin
  for mComment in AComments do
  begin
    for mIndex := 0 to High(ANames) do
    begin
      if HasWord(mComment, ANames[mIndex]) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
  Result := -1;
end;

/// <summary>Element mit dem Namen oder Text AValue; -1 ohne.</summary>
function NameOrTextIndex(const AValue: string; const ANames, ATexts: TArray<string>): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ANames) do
  begin
    if SameText(AValue, ATexts[mIndex]) or SameText(AValue, ANames[mIndex]) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Element zu einem Text im Eintrag selbst oder in einem Record (A: 'Neu'; B: 1); -1 ohne.</summary>
function LiteralMatch(AEntry: TSyntaxNode; const ANames, ATexts: TArray<string>): Integer;
var
  mCandidates: TArray<TSyntaxNode>;
  mCandidate: TSyntaxNode;
  mIndex: Integer;
  mValue: string;
begin
  mCandidates := [AEntry];
  if AEntry.Kind = TSyntaxKind.ParenExpr then
  begin
    for mIndex := 0 to AEntry.ChildCount - 1 do
    begin
      mCandidates := mCandidates + [AEntry[mIndex]];
    end;
  end;
  Result := -1;
  for mCandidate in mCandidates do
  begin
    if (Result < 0) and LiteralText(mCandidate, mValue) then
    begin
      Result := NameOrTextIndex(Trim(mValue), ANames, ATexts);
    end;
  end;
end;

/// <summary>Bezeichner im Eintrag: @SOrderStatePaid, osPaid; '' ohne.</summary>
function IdentifierOf(AEntry: TSyntaxNode): string;
begin
  Result := '';
  if (AEntry.Kind = TSyntaxKind.AddressOf) and (AEntry.ChildCount = 1) and
    (AEntry[0].Kind = TSyntaxKind.Identifier) then
  begin
    Result := AEntry[0].Name;
  end
  else if AEntry.Kind = TSyntaxKind.Identifier then
  begin
    Result := AEntry.Name;
  end;
end;

/// <summary>Element namens AIdentifier, sonst das mit dem längsten Namensrest (ohne APrefix) am Ende von
/// AIdentifier; -1 ohne.</summary>
function IdentifierMatch(const AIdentifier: string; const ANames: TArray<string>; const APrefix: string): Integer;
var
  mIndex, mBestLength: Integer;
  mRest: string;
begin
  Result := -1;
  if AIdentifier = '' then
  begin
    Exit;
  end;
  mBestLength := 0;
  for mIndex := 0 to High(ANames) do
  begin
    if SameText(AIdentifier, ANames[mIndex]) then
    begin
      Exit(mIndex);
    end;
    mRest := Copy(ANames[mIndex], Length(APrefix) + 1, MaxInt);
    if (mRest <> '') and EndsText(mRest, AIdentifier) and (Length(mRest) > mBestLength) then
    begin
      Result := mIndex;
      mBestLength := Length(mRest);
    end;
  end;
end;

/// <summary>Element, zu dem der Eintrag AEntry passt; -1 ohne. AStrong: über einen Kommentar.</summary>
function MatchOf(AEntry: TSyntaxNode; const AComments: TArray<string>; const ANames, ATexts: TArray<string>;
  const APrefix: string; out AStrong: Boolean): Integer;
begin
  Result := CommentMatch(AComments, ANames);
  AStrong := Result >= 0;
  if Result < 0 then
  begin
    Result := LiteralMatch(AEntry, ANames, ATexts);
  end;
  if Result < 0 then
  begin
    Result := IdentifierMatch(IdentifierOf(AEntry), ANames, APrefix);
  end;
end;

/// <summary>Zuordnung Eintrag → Element, nur aufsteigend (längste aufsteigende Folge), sonst -1.</summary>
function Increasing(const AMatches: TArray<Integer>): TArray<Integer>;
var
  mLength_, mIndex, mEarlier, mBest: Integer;
  mLengths, mPrevious: TArray<Integer>;
begin
  mLength_ := Length(AMatches);
  SetLength(Result, mLength_);
  SetLength(mLengths, mLength_);
  SetLength(mPrevious, mLength_);
  mBest := -1;
  for mIndex := 0 to mLength_ - 1 do
  begin
    Result[mIndex] := -1;
    mLengths[mIndex] := 0;
    mPrevious[mIndex] := -1;
    if AMatches[mIndex] < 0 then
    begin
      Continue;
    end;
    mLengths[mIndex] := 1;
    for mEarlier := 0 to mIndex - 1 do
    begin
      if (AMatches[mEarlier] >= 0) and (AMatches[mEarlier] < AMatches[mIndex]) and
        (mLengths[mEarlier] + 1 > mLengths[mIndex]) then
      begin
        mLengths[mIndex] := mLengths[mEarlier] + 1;
        mPrevious[mIndex] := mEarlier;
      end;
    end;
    if (mBest < 0) or (mLengths[mIndex] > mLengths[mBest]) then
    begin
      mBest := mIndex;
    end;
  end;
  while mBest >= 0 do
  begin
    Result[mBest] := AMatches[mBest];
    mBest := mPrevious[mBest];
  end;
end;

/// <summary>Beginnt der Eintrag an AOffset seine Zeile?</summary>
function StartsLine(const AText: string; AOffset: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AOffset;
  while (mIndex > 0) and CharInSet(AText[mIndex], [' ', #9]) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex = 0) or CharInSet(AText[mIndex], [#13, #10]);
end;

/// <summary>resourcestring-Deklaration namens AName in ATree; nil ohne.</summary>
function ResourceDecl(ATree: TSyntaxTree; const AName: string): TSyntaxNode;
begin
  Result := nil;
  if ATree = nil then
  begin
    Exit;
  end;
  Result := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      if (ANode.Kind = TSyntaxKind.ConstDecl) and SameText(ANode.Name, AName) and (ANode.Parent <> nil) and
        SameText(ANode.Parent.Name, 'resourcestring') then
      begin
        Exit(TSyntaxSearchStep.Found);
      end;
      if ANode.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl] then
      begin
        Exit(TSyntaxSearchStep.Skip);
      end;
      Result := TSyntaxSearchStep.Descend;
    end);
end;

/// <summary>Texte der Elemente, wie DisplayText sie bildet.</summary>
function DisplayTexts(const ANames: TArray<string>; const APrefix: string): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in ANames do
  begin
    Result := Result + [TEnumTableNames.DisplayText(mName, APrefix)];
  end;
end;

/// <summary>Ist einer der Kommentare ein Zeilenkommentar?</summary>
function HasLineComment(const AComments: TArray<string>): Boolean;
var
  mComment: string;
begin
  Result := False;
  for mComment in AComments do
  begin
    Result := Result or StartsStr('//', mComment);
  end;
end;

/// <summary>Ist das Element von AMatches[AEntry] schon einem früheren Eintrag zugeordnet?</summary>
function UsedBefore(const AMatches: TArray<Integer>; AEntry: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := 0 to AEntry - 1 do
  begin
    Result := Result or ((AMatches[AEntry] >= 0) and (AMatches[mIndex] = AMatches[AEntry]));
  end;
end;

/// <summary>Nächster zugeordneter Eintrag hinter AEntry; Length(AAligned) ohne.</summary>
function NextAligned(const AAligned: TArray<Integer>; AEntry: Integer): Integer;
begin
  Result := AEntry + 1;
  while (Result <= High(AAligned)) and (AAligned[Result] < 0) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Steht jeder Eintrag außer dem ersten am Anfang seiner Zeile (mindestens zwei Einträge)?</summary>
function IsMultiLine(const AText: string; AValue: TSyntaxNode): Boolean;
var
  mEntry: Integer;
begin
  Result := AValue.ChildCount >= 2;
  for mEntry := 1 to AValue.ChildCount - 1 do
  begin
    Result := Result and StartsLine(AText, AValue[mEntry].StartOffset);
  end;
end;

type
  /// <summary>Ein neuer resourcestring hinter dem des Nachbarn; mehrere an derselben Stelle gesammelt, damit sie
  /// in Reihenfolge stehen.</summary>
  TPendingResource = record
    Offset: Integer;
    Text: string;
  end;

  /// <summary>Bringt den Klammerwert einer Tabelle auf die Elemente (TEnumTables.Repair).</summary>
  TTableRepairer = class
  strict private
    FText: string;
    FTree: TSyntaxTree;
    FValue: TSyntaxNode;
    FNames: TArray<string>;
    FValues: TEnumTableValues;
    FLines: TLineTable;
    FCount: Integer;
    FPrefix: string;
    FLineBreak: string;
    FIndent: string;
    FLineComments: Boolean;
    FMultiLine: Boolean;
    FTaken: TArray<string>;
    FResources: TArray<TPendingResource>;
    FRepair: TEnumTableRepair;
    function Entries(AIndex: Integer): TSyntaxNode;
    function At(AOffset: Integer): TTextPosition;
    procedure AddEdit(AStart, AStop: Integer; const ANewText: string);
    procedure AddResource(AOffset: Integer; const ANewText: string);
    function ResourceValue(const AName: string; ANeighbor: Integer): string;
    function ValueFor(const AName: string; ANeighbor: Integer): string;
    function WithComment(const AEntry, AName: string): string;
    procedure InsertInline(AAfter: Integer; const ANew: TArray<string>);
    procedure InsertBefore(AEntry: Integer; const ANew, ANewNames: TArray<string>);
    procedure InsertFirst(const ANew, ANewNames: TArray<string>);
    procedure InsertLast(AAfter: Integer; const ANew, ANewNames: TArray<string>);
    /// <summary>Fügt die Werte ANew nach dem Eintrag AAfter (-1: vor dem ersten) ein.</summary>
    procedure Insert(AAfter: Integer; const ANew, ANewNames: TArray<string>);
    procedure RemoveAtEnd(AFirst, ALast: Integer);
    /// <summary>Entfernt die Einträge AFirst..ALast.</summary>
    procedure Remove(AFirst, ALast: Integer);
    function GapAt(AGap: Integer): TGap;
    function EntryComments: TArray<TArray<string>>;
    function Matches(const AComments: TArray<TArray<string>>): TArray<Integer>;
    procedure AddMissing(AFirstName, ALastName, AAfter, ANextEntry: Integer);
    procedure RepairGap(APreviousName, APreviousEntry, ANextName, ANextEntry: Integer);
    procedure RepairGaps(const AAligned: TArray<Integer>);
  public
    constructor Create(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode; const ANames: TArray<string>;
      const AValues: TEnumTableValues);
    function Run(out ARepair: TEnumTableRepair): Boolean;
  end;

{ TTableRepairer }

constructor TTableRepairer.Create(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode;
  const ANames: TArray<string>; const AValues: TEnumTableValues);
begin
  inherited Create;
  FText := AText;
  FTree := ATree;
  FValue := AValue;
  FNames := ANames;
  FValues := AValues;
  FCount := AValue.ChildCount;
end;

function TTableRepairer.Entries(AIndex: Integer): TSyntaxNode;
begin
  Result := FValue[AIndex];
end;

function TTableRepairer.At(AOffset: Integer): TTextPosition;
begin
  Result := FLines.PositionAt(AOffset);
end;

procedure TTableRepairer.AddEdit(AStart, AStop: Integer; const ANewText: string);
begin
  FRepair.Edits := FRepair.Edits + [TTextEdit.Create(TTextRange.Create(At(AStart), At(AStop)), ANewText)];
end;

procedure TTableRepairer.AddResource(AOffset: Integer; const ANewText: string);
var
  mItem: Integer;
  mResource: TPendingResource;
begin
  for mItem := 0 to High(FResources) do
  begin
    if FResources[mItem].Offset = AOffset then
    begin
      FResources[mItem].Text := FResources[mItem].Text + ANewText;
      Exit;
    end;
  end;
  mResource.Offset := AOffset;
  mResource.Text := ANewText;
  FResources := FResources + [mResource];
end;

function TTableRepairer.ResourceValue(const AName: string; ANeighbor: Integer): string;
var
  mNode: TSyntaxNode;
  mName: string;
begin
  // Neuer resourcestring hinter dem des Nachbarn; ohne ihn ein nil-Platzhalter.
  mNode := nil;
  if (ANeighbor >= 0) and (Entries(ANeighbor).Kind = TSyntaxKind.AddressOf) and (Entries(ANeighbor).ChildCount = 1) then
  begin
    mNode := ResourceDecl(FTree, Entries(ANeighbor)[0].Name);
  end;
  if mNode = nil then
  begin
    Exit('nil {TODO ' + AName + '}');
  end;
  if FTaken = nil then
  begin
    FTaken := DeclaredNames(FTree);
  end;
  mName := TResourceStrings.UniqueName(TEnumTableNames.ResourceName(FValues.IndexType, AName, FPrefix), FTaken);
  FTaken := FTaken + [mName];
  AddResource(FLines.LineContentEnd(At(mNode.EndOffset).Line), FLineBreak +
    TTextLines.IndentOf(FText, At(mNode.StartOffset).Line) + mName + ' = ' +
    QuotedStr(TEnumTableNames.DisplayText(AName, FPrefix)) + ';');
  Result := '@' + mName;
end;

function TTableRepairer.ValueFor(const AName: string; ANeighbor: Integer): string;
var
  mTodo: string;
begin
  mTodo := ' {TODO ' + AName + '}';
  case FValues.Element of
    TEnumTableElement.Text:
      Result := QuotedStr(TEnumTableNames.DisplayText(AName, FPrefix));
    TEnumTableElement.Number:
      Result := '0' + mTodo;
    TEnumTableElement.Float:
      Result := '0.0' + mTodo;
    TEnumTableElement.Boolean_:
      Result := 'False' + mTodo;
    TEnumTableElement.Char_:
      Result := '#0' + mTodo;
    TEnumTableElement.Pointer_:
      Result := 'nil' + mTodo;
    TEnumTableElement.Enum:
      Result := 'Low(' + FValues.ElementType + ')' + mTodo;
    TEnumTableElement.ResourceString_:
      Result := ResourceValue(AName, ANeighbor);
  else
    // Kopie des Nachbarn als Muster (Records, eigene Typen).
    Result := 'Default' + mTodo;
    if ANeighbor >= 0 then
    begin
      Result := Copy(FText, Entries(ANeighbor).StartOffset + 1, Entries(ANeighbor).EndOffset -
        Entries(ANeighbor).StartOffset) + mTodo;
    end;
  end;
end;

function TTableRepairer.WithComment(const AEntry, AName: string): string;
begin
  Result := AEntry;
  if FLineComments and FMultiLine then
  begin
    Result := Result + ' // ' + AName;
  end;
end;

procedure TTableRepairer.InsertInline(AAfter: Integer; const ANew: TArray<string>);
begin
  if AAfter >= 0 then
  begin
    AddEdit(Entries(AAfter).EndOffset, Entries(AAfter).EndOffset, ', ' + string.Join(', ', ANew));
  end
  else
  begin
    AddEdit(Entries(0).StartOffset, Entries(0).StartOffset, string.Join(', ', ANew) + ', ');
  end;
end;

procedure TTableRepairer.InsertBefore(AEntry: Integer; const ANew, ANewNames: TArray<string>);
var
  mItem, mStart: Integer;
  mText: string;
begin
  // Vor die Zeile des Eintrags AEntry.
  mText := '';
  for mItem := 0 to High(ANew) do
  begin
    mText := mText + FIndent + WithComment(ANew[mItem] + ',', ANewNames[mItem]) + FLineBreak;
  end;
  mStart := FLines.LineStart(At(Entries(AEntry).StartOffset).Line);
  AddEdit(mStart, mStart, mText);
end;

procedure TTableRepairer.InsertFirst(const ANew, ANewNames: TArray<string>);
var
  mItem, mStart: Integer;
  mText: string;
begin
  mText := '';
  for mItem := 0 to High(ANew) do
  begin
    mText := mText + WithComment(ANew[mItem] + ',', ANewNames[mItem]) + FLineBreak + FIndent;
  end;
  if StartsLine(FText, Entries(0).StartOffset) then
  begin
    mStart := FLines.LineStart(At(Entries(0).StartOffset).Line);
    AddEdit(mStart, mStart, FIndent + Copy(mText, 1, Length(mText) - Length(FIndent)));
  end
  else
  begin
    AddEdit(Entries(0).StartOffset, Entries(0).StartOffset, mText);
  end;
end;

procedure TTableRepairer.InsertLast(AAfter: Integer; const ANew, ANewNames: TArray<string>);
var
  mItem, mEnd, mLineEnd: Integer;
  mText, mClose: string;
begin
  // Hinter den letzten Eintrag: Komma an ihn, neue Zeilen dahinter.
  mEnd := Entries(AAfter).EndOffset;
  mLineEnd := FLines.LineContentEnd(At(mEnd).Line);
  mText := '';
  if FValue.EndOffset - 1 < mLineEnd then
  begin
    for mItem := 0 to High(ANew) do
    begin
      mText := mText + ',' + FLineBreak + FIndent + ANew[mItem];
    end;
    AddEdit(mEnd, mEnd, mText);
    Exit;
  end;
  for mItem := 0 to High(ANew) do
  begin
    mClose := '';
    if mItem < High(ANew) then
    begin
      mClose := ',';
    end;
    mText := mText + FLineBreak + FIndent + WithComment(ANew[mItem] + mClose, ANewNames[mItem]);
  end;
  // Ein Eintrag an derselben Stelle: Reihenfolge gleicher Stellen ist nicht festgelegt.
  if mLineEnd = mEnd then
  begin
    AddEdit(mLineEnd, mLineEnd, ',' + mText);
  end
  else
  begin
    AddEdit(mEnd, mEnd, ',');
    AddEdit(mLineEnd, mLineEnd, mText);
  end;
end;

procedure TTableRepairer.Insert(AAfter: Integer; const ANew, ANewNames: TArray<string>);
begin
  if not FMultiLine then
  begin
    InsertInline(AAfter, ANew);
  end
  else if (AAfter >= 0) and (AAfter < FCount - 1) then
  begin
    InsertBefore(AAfter + 1, ANew, ANewNames);
  end
  else if AAfter < 0 then
  begin
    InsertFirst(ANew, ANewNames);
  end
  else
  begin
    InsertLast(AAfter, ANew, ANewNames);
  end;
end;

procedure TTableRepairer.RemoveAtEnd(AFirst, ALast: Integer);
var
  mComma: Integer;
begin
  // Am Ende: das Komma hinter dem vorigen Eintrag fällt mit weg.
  GapComments(FText, TGap.Create(Entries(AFirst - 1).EndOffset, Entries(AFirst).StartOffset, True, True), mComma);
  if not FMultiLine or (mComma < 0) then
  begin
    AddEdit(Entries(AFirst - 1).EndOffset, Entries(ALast).EndOffset, '');
    Exit;
  end;
  AddEdit(mComma, mComma + 1, '');
  if (FValue.EndOffset - 1) < FLines.LineContentEnd(At(Entries(ALast).EndOffset).Line) then
  begin
    AddEdit(Entries(AFirst).StartOffset, FValue.EndOffset - 1, '');
  end
  else
  begin
    AddEdit(FLines.LineContentEnd(At(Entries(AFirst).StartOffset).Line - 1),
      FLines.LineContentEnd(At(Entries(ALast).EndOffset).Line), '');
  end;
end;

procedure TTableRepairer.Remove(AFirst, ALast: Integer);
var
  mItem: Integer;
begin
  for mItem := AFirst to ALast do
  begin
    FRepair.Removed := FRepair.Removed + [Copy(FText, Entries(mItem).StartOffset + 1, Entries(mItem).EndOffset -
      Entries(mItem).StartOffset)];
  end;
  if ALast >= FCount - 1 then
  begin
    RemoveAtEnd(AFirst, ALast);
  end
  else if FMultiLine and StartsLine(FText, Entries(AFirst).StartOffset) then
  begin
    AddEdit(FLines.LineStart(At(Entries(AFirst).StartOffset).Line),
      FLines.LineStart(At(Entries(ALast + 1).StartOffset).Line), '');
  end
  else
  begin
    AddEdit(Entries(AFirst).StartOffset, Entries(ALast + 1).StartOffset, '');
  end;
end;

function TTableRepairer.GapAt(AGap: Integer): TGap;
begin
  if AGap = 0 then
  begin
    Result := TGap.Create(FValue.StartOffset + 1, Entries(0).StartOffset, False, True);
  end
  else if AGap = FCount then
  begin
    Result := TGap.Create(Entries(FCount - 1).EndOffset, FValue.EndOffset - 1, True, False);
  end
  else
  begin
    Result := TGap.Create(Entries(AGap - 1).EndOffset, Entries(AGap).StartOffset, True, True);
  end;
end;

function TTableRepairer.EntryComments: TArray<TArray<string>>;
var
  mGap, mComma: Integer;
  mComment: TGapComment;
begin
  Result := nil;
  SetLength(Result, FCount);
  for mGap := 0 to FCount do
  begin
    for mComment in GapComments(FText, GapAt(mGap), mComma) do
    begin
      if mComment.ToPrevious then
      begin
        Result[mGap - 1] := Result[mGap - 1] + [mComment.Text];
      end
      else
      begin
        Result[mGap] := Result[mGap] + [mComment.Text];
      end;
    end;
  end;
end;

function TTableRepairer.Matches(const AComments: TArray<TArray<string>>): TArray<Integer>;
var
  mTexts: TArray<string>;
  mEntry: Integer;
  mStrong: Boolean;
begin
  mTexts := DisplayTexts(FNames, FPrefix);
  SetLength(Result, FCount);
  for mEntry := 0 to FCount - 1 do
  begin
    Result[mEntry] := MatchOf(Entries(mEntry), AComments[mEntry], FNames, mTexts, FPrefix, mStrong);
    FLineComments := FLineComments or (mStrong and HasLineComment(AComments[mEntry]));
    // Jedes Element nur einmal.
    if UsedBefore(Result, mEntry) then
    begin
      Result[mEntry] := -1;
    end;
  end;
end;

procedure TTableRepairer.AddMissing(AFirstName, ALastName, AAfter, ANextEntry: Integer);
var
  mIndex, mNeighbor: Integer;
  mValues, mNames: TArray<string>;
begin
  mNeighbor := AAfter;
  if AAfter < 0 then
  begin
    mNeighbor := ANextEntry;
  end;
  mValues := nil;
  mNames := nil;
  for mIndex := AFirstName to ALastName do
  begin
    mValues := mValues + [ValueFor(FNames[mIndex], mNeighbor)];
    mNames := mNames + [FNames[mIndex]];
  end;
  FRepair.Added := FRepair.Added + mNames;
  Insert(AAfter, mValues, mNames);
end;

procedure TTableRepairer.RepairGap(APreviousName, APreviousEntry, ANextName, ANextEntry: Integer);
var
  mKept, mMissing: Integer;
begin
  mKept := ANextEntry - APreviousEntry - 1;
  mMissing := ANextName - APreviousName - 1;
  if (mKept > 0) and (mMissing > 0) and (mKept <> mMissing) then
  begin
    FRepair.Uncertain := True;
  end;
  if mMissing > mKept then
  begin
    AddMissing(APreviousName + 1 + mKept, ANextName - 1, APreviousEntry + mKept, ANextEntry);
  end
  else if mKept > mMissing then
  begin
    Remove(APreviousEntry + 1 + mMissing, ANextEntry - 1);
  end;
end;

procedure TTableRepairer.RepairGaps(const AAligned: TArray<Integer>);
var
  mPreviousName, mPreviousEntry, mNextName, mNextEntry: Integer;
begin
  // Lücken zwischen zugeordneten Einträgen: der Reihe nach, Rest einfügen bzw. entfernen.
  mPreviousName := -1;
  mPreviousEntry := -1;
  while mPreviousEntry < FCount do
  begin
    mNextEntry := NextAligned(AAligned, mPreviousEntry);
    mNextName := Length(FNames);
    if mNextEntry < FCount then
    begin
      mNextName := AAligned[mNextEntry];
    end;
    RepairGap(mPreviousName, mPreviousEntry, mNextName, mNextEntry);
    mPreviousName := mNextName;
    mPreviousEntry := mNextEntry;
  end;
end;

function TTableRepairer.Run(out ARepair: TEnumTableRepair): Boolean;
var
  mAligned: TArray<Integer>;
  mResource: TPendingResource;
begin
  FRepair := Default(TEnumTableRepair);
  FRepair.IndexType := FValues.IndexType;
  Result := (FValue.Kind = TSyntaxKind.ParenExpr) and (FCount > 0) and (FNames <> nil);
  if Result then
  begin
    FLines := TLineTable.Build(FText);
    FLineBreak := TTextLines.LineBreakOf(FText);
    FPrefix := TEnumTableNames.CommonPrefix(FNames);
    mAligned := Increasing(Matches(EntryComments));
    FMultiLine := IsMultiLine(FText, FValue);
    FIndent := '';
    if FMultiLine then
    begin
      FIndent := TTextLines.IndentOf(FText, At(Entries(1).StartOffset).Line);
    end;
    RepairGaps(mAligned);
    for mResource in FResources do
    begin
      AddEdit(mResource.Offset, mResource.Offset, mResource.Text);
    end;
    Result := FRepair.Edits <> nil;
  end;
  ARepair := FRepair;
end;

function RepairEnumTable(const AText: string; ATree: TSyntaxTree; AValue: TSyntaxNode;
  const ANames: TArray<string>; const AValues: TEnumTableValues; out ARepair: TEnumTableRepair): Boolean;
var
  mRepairer: TTableRepairer;
begin
  mRepairer := TTableRepairer.Create(AText, ATree, AValue, ANames, AValues);
  try
    Result := mRepairer.Run(ARepair);
  finally
    mRepairer.Free;
  end;
end;

end.
