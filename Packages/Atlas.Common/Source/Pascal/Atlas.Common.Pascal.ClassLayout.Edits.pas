/// <summary>Änderungen an einer gelesenen Klasse: Mitglieder löschen, Deklarationen einfügen, Vorfahren ersetzen,
/// Rümpfe kopieren und setzen.</summary>
/// <remarks>
/// Änderungen an einer gelesenen Klasse (TClassLayoutData), Teil von Atlas.Common.Pascal.ClassLayout: Mitglied samt
/// Rumpf löschen (eine Feldgruppe behält die übrigen Namen), Deklarationen in einen Abschnitt einfügen (Felder vor
/// die Methoden des Abschnitts, sonst ans Ende; ohne passenden Abschnitt ein neuer vor end), Vorfahrenliste
/// ersetzen, Rumpf mit anderem Klassennamen kopieren und Rümpfe hinter die letzte Methode einer Klasse
/// setzen.</remarks>
unit Atlas.Common.Pascal.ClassLayout.Edits;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout.Shared;

type
  {$SCOPEDENUMS ON}
  TClassEdits = class
  public
    /// <summary>Name eines Abschnitts: strict private, private, …</summary>
    class function VisibilityName(AVisibility: TClassVisibility): string; static;
    /// <summary>Aus dem Wort eines Abschnitts ("strict protected"); Public_ bei Unbekanntem.</summary>
    class function VisibilityOf(const AName: string): TClassVisibility; static;
    /// <summary>Zeilen AFirst..ALast samt Umbruch löschen; dazu eine Leerzeile dahinter, wenn auch davor eine
    /// steht.</summary>
    class function DeleteLines(ALayout: TClassLayoutData; AFirst, ALast: Integer): TTextEdit; static;
    /// <summary>Deklaration von AIndex löschen (Feldgruppe: nur diesen Namen). Mit ABody auch den Rumpf.
    /// </summary>
    class function DeleteMember(ALayout: TClassLayoutData; AIndex: Integer; ABody: Boolean): TArray<TTextEdit>;
      static;
    /// <summary>Mehrere Mitglieder löschen; Namen derselben Feldgruppe werden zusammengefasst. Was sonst auf der Zeile
    /// steht (weitere Mitglieder, Schlüsselwort des Abschnitts, end), bleibt.</summary>
    class function DeleteMembers(ALayout: TClassLayoutData; const AIndexes: TArray<Integer>;
      ABodies: Boolean): TArray<TTextEdit>; static;
    /// <summary>Löschungen der Abschnittsköpfe, deren Mitglieder alle in ARemoved stehen; ein Kopf mit einem
    /// Mitglied auf derselben Zeile bleibt.</summary>
    class function EmptiedSections(ALayout: TClassLayoutData; const ARemoved: TArray<Integer>): TArray<TTextEdit>;
      static;
    /// <summary>ADeclarations (ohne Einrückung, je Eintrag eine oder mehrere Zeilen mit #10) in den Abschnitt
    /// AVisibility von ALayout einfügen. Felder (AFields) kommen vor die erste Methode bzw. Property des letzten
    /// solchen Abschnitts, sonst ans Ende des letzten solchen Abschnitts; ohne einen ein neuer Abschnitt vor dem
    /// ersten Abschnitt höherer Sichtbarkeit bzw. vor end.</summary>
    class function InsertMembers(ALayout: TClassLayoutData; AVisibility: TClassVisibility; AFields: Boolean;
      const ADeclarations: TArray<string>): TTextEdit; static;
    /// <summary>Vorfahrenliste durch AAncestors ersetzen (leer: Liste entfernen).</summary>
    class function SetAncestors(ALayout: TClassLayoutData; const AAncestors: TArray<string>): TTextEdit; static;
    /// <summary>Rumpf von AIndex (samt Doku-Kommentar) mit AClassName statt des Klassennamens im Kopf; '' ohne
    /// Rumpf. Zeilenenden wie die Unit, ohne Umbruch am Ende.</summary>
    class function BodyText(ALayout: TClassLayoutData; AIndex: Integer; const AClassName: string): string; static;
    /// <summary>Zeile, hinter der Rümpfe der Klasse AClassName in ATree stehen: Ende des letzten Rumpfs der
    /// Klasse, sonst Ende der implementation-Deklarationen (vor initialization bzw. end.); -1 ohne
    /// implementation.</summary>
    class function BodiesEnd(ATree: TSyntaxTree; const AClassName: string): Integer; static;
    /// <summary>Rümpfe ABodies (je ein Text, ohne Umbruch am Ende) hinter Zeile ALine einfügen, je durch eine
    /// Leerzeile getrennt.</summary>
    class function InsertBodies(const AText: string; ALine: Integer; const ABodies: TArray<string>): TTextEdit;
      static;
    /// <summary>Den Namen hinter AKeyword (read, write) der Property AIndex durch ANewName ersetzen; False ohne
    /// diesen Spezifizierer.</summary>
    class function ReplaceAccessor(ALayout: TClassLayoutData; AIndex: Integer; const AKeyword, ANewName: string;
      out AEdit: TTextEdit): Boolean; static;
    /// <summary>Text am Anfang der Zeile ALine einfügen.</summary>
    class function InsertBeforeLine(ALine: Integer; const ANewText: string): TTextEdit; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Arrays,
  Atlas.Text.Lines;

{ TClassEdits }

class function TClassEdits.VisibilityName(AVisibility: TClassVisibility): string;
begin
  case AVisibility of
    TClassVisibility.StrictPrivate:
      Result := 'strict private';
    TClassVisibility.Private_:
      Result := 'private';
    TClassVisibility.StrictProtected:
      Result := 'strict protected';
    TClassVisibility.Protected_:
      Result := 'protected';
    TClassVisibility.Published_:
      Result := 'published';
  else
    Result := 'public';
  end;
end;

class function TClassEdits.VisibilityOf(const AName: string): TClassVisibility;
var
  mName: string;
begin
  mName := LowerCase(TTextLines.CollapseSpace(AName));
  if mName = 'strict private' then
  begin
    Result := TClassVisibility.StrictPrivate;
  end
  else if mName = 'private' then
  begin
    Result := TClassVisibility.Private_;
  end
  else if mName = 'strict protected' then
  begin
    Result := TClassVisibility.StrictProtected;
  end
  else if mName = 'protected' then
  begin
    Result := TClassVisibility.Protected_;
  end
  else if mName = 'published' then
  begin
    Result := TClassVisibility.Published_;
  end
  else
  begin
    Result := TClassVisibility.Public_;
  end;
end;

class function TClassEdits.DeleteLines(ALayout: TClassLayoutData; AFirst, ALast: Integer): TTextEdit;
var
  mLines: TArray<string>;
begin
  mLines := ALayout.Lines;
  // Eine Leerzeile dahinter mitnehmen, wenn davor auch eine steht (Rümpfe sind durch Leerzeilen getrennt).
  if (ALast + 1 <= High(mLines)) and (Trim(mLines[ALast + 1]) = '') and (AFirst > 0) and
    (Trim(mLines[AFirst - 1]) = '') then
  begin
    Inc(ALast);
  end;
  Result := TTextEdit.Create(TTextRange.Create(AFirst, 0, ALast + 1, 0), '');
end;

class function TClassEdits.DeleteMember(ALayout: TClassLayoutData; AIndex: Integer;
  ABody: Boolean): TArray<TTextEdit>;
begin
  Result := DeleteMembers(ALayout, [AIndex], ABody);
end;

/// <summary>Unter AIndexes steht ein Mitglied mit Knoten ANode und Namen AName.</summary>
function IsDropped(ALayout: TClassLayoutData; const AIndexes: TArray<Integer>; ANode: TSyntaxNode;
  const AName: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex in AIndexes do
  begin
    if (ALayout.Members[mIndex].Node = ANode) and SameText(ALayout.Members[mIndex].Name, AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Namen der Feldgruppe von AMember, die nicht unter AIndexes gelöscht werden.</summary>
function RemainingNames(ALayout: TClassLayoutData; const AIndexes: TArray<Integer>;
  const AMember: TClassMember): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AMember.GroupNames do
  begin
    if not IsDropped(ALayout, AIndexes, AMember.Node, mName) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

/// <summary>Deklaration der Feldgruppe von AMember durch die übrigen Namen ARemaining ersetzen.</summary>
function GroupEdit(ALayout: TClassLayoutData; const AMember: TClassMember; const ARemaining: TArray<string>): TTextEdit;
var
  mTable: TLineTable;
  mRange: TTextRange;
begin
  mTable := TLineTable.Build(ALayout.Text);
  mRange := TTextRange.Create(mTable.PositionAt(AMember.Node.StartOffset), mTable.PositionAt(AMember.Node.EndOffset));
  Result := TTextEdit.Create(mRange, string.Join(', ', ARemaining) + ': ' + AMember.TypeName + ';');
end;

/// <summary>Zeilen der Deklaration von AMember löschen; beim einzigen Eintrag eines var-Abschnitts den ganzen
/// Abschnitt samt "class var".</summary>
function DeclarationDelete(const AMember: TClassMember): TTextEdit;
var
  mNode: TSyntaxNode;
  mFirst: Integer;
begin
  mNode := AMember.Node;
  mFirst := AMember.FirstLine;
  if (mNode.Kind = TSyntaxKind.VarDecl) and (mNode.Parent <> nil) and (mNode.Parent.ChildCount = 1) then
  begin
    mFirst := mNode.Parent.StartPos.Line;
  end;
  Result := TTextEdit.Create(TTextRange.Create(mFirst, 0, AMember.LastLine + 1, 0), '');
end;

type
  /// <summary>Was beim Löschen von Mitgliedern auf der ersten und letzten Zeile eines Mitglieds stehen bleibt.
  /// </summary>
  TSharedLine = record
    /// <summary>Vor dem Mitglied: ein bleibendes Mitglied oder das Schlüsselwort des Abschnitts.</summary>
    Before: Boolean;
    /// <summary>Hinter dem Mitglied: ein bleibendes Mitglied oder das end der Klasse.</summary>
    After: Boolean;
  end;

/// <summary>Was neben AMember auf seinen Zeilen bleibt, wenn die Mitglieder AIndexes gelöscht werden.</summary>
function SharedLineOf(ALayout: TClassLayoutData; const AIndexes: TArray<Integer>;
  const AMember: TClassMember): TSharedLine;
var
  mOther: TClassMember;
  mSection: TClassSection;
begin
  Result.Before := False;
  Result.After := ALayout.EndLine = AMember.LastLine;
  for mSection in ALayout.Sections do
  begin
    Result.Before := Result.Before or (mSection.HeadLine = AMember.Node.StartPos.Line);
  end;
  for mOther in ALayout.Members do
  begin
    if (mOther.Node = AMember.Node) or (RemainingNames(ALayout, AIndexes, mOther) = nil) then
    begin
      Continue;
    end;
    if mOther.Node.StartOffset < AMember.Node.StartOffset then
    begin
      Result.Before := Result.Before or (mOther.LastLine = AMember.Node.StartPos.Line);
    end
    else
    begin
      Result.After := Result.After or (mOther.Node.StartPos.Line = AMember.LastLine);
    end;
  end;
end;

/// <summary>Index des ersten Tokens der Deklaration ANode samt "class", "class var" (einziger Eintrag) und Attributen
/// davor auf derselben Zeile.</summary>
function FirstDeclarationToken(const ATokens: TArray<TPascalToken>; ANode: TSyntaxNode): Integer;
var
  mBefore: Integer;
begin
  if (ANode.Kind = TSyntaxKind.VarDecl) and (ANode.Parent <> nil) and (ANode.Parent.ChildCount = 1) then
  begin
    ANode := ANode.Parent;
  end;
  Result := TSyntaxTree.FirstTokenOf(ATokens, ANode.StartOffset);
  mBefore := PreviousCode(ATokens, Result);
  while (mBefore >= 0) and (ATokens[mBefore].StartPos.Line = ANode.StartPos.Line) and
    (ATokens[mBefore].IsKeyword('class') or ATokens[mBefore].IsSymbol(']')) do
  begin
    // Attribut: bis zur öffnenden Klammer.
    while (mBefore > 0) and not ATokens[mBefore].IsKeyword('class') and not ATokens[mBefore].IsSymbol('[') do
    begin
      Dec(mBefore);
    end;
    Result := mBefore;
    mBefore := PreviousCode(ATokens, Result);
  end;
end;

/// <summary>Nur AMember aus seiner Zeile löschen (#4537): Bleibt davor etwas stehen (AShared.Before), samt Leerraum
/// davor, sonst samt Leerraum dahinter.</summary>
function InlineDelete(ALayout: TClassLayoutData; const AMember: TClassMember; const AShared: TSharedLine): TTextEdit;
var
  mTable: TLineTable;
  mText: string;
  mStart, mEnd: Integer;
begin
  mText := ALayout.Text;
  mStart := ALayout.Tree.Tokens[FirstDeclarationToken(ALayout.Tree.Tokens, AMember.Node)].Offset;
  mEnd := AMember.Node.EndOffset;
  if AShared.Before then
  begin
    while (mStart > 0) and CharInSet(mText[mStart], [' ', #9]) do
    begin
      Dec(mStart);
    end;
  end
  else
  begin
    while (mEnd < Length(mText)) and CharInSet(mText[mEnd + 1], [' ', #9]) do
    begin
      Inc(mEnd);
    end;
  end;
  mTable := TLineTable.Build(mText);
  Result := TTextEdit.Create(TTextRange.Create(mTable.PositionAt(mStart), mTable.PositionAt(mEnd)), '');
end;

/// <summary>Löscht AEdit nur Zeilen, die schon ein Eintrag aus AEdits löscht? Berührt es dessen Zeilen, wächst dieser
/// um die übrigen.</summary>
function MergedLines(var AEdits: TArray<TTextEdit>; const AEdit: TTextEdit): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AEdits) do
  begin
    if (AEdits[mIndex].NewText = '') and (AEdits[mIndex].Range.StartPos.Character = 0) and
      (AEdits[mIndex].Range.EndPos.Character = 0) and
      (AEdits[mIndex].Range.StartPos.Line < AEdit.Range.EndPos.Line) and
      (AEdit.Range.StartPos.Line < AEdits[mIndex].Range.EndPos.Line) then
    begin
      AEdits[mIndex].Range := TTextRange.Create(
        Min(AEdits[mIndex].Range.StartPos.Line, AEdit.Range.StartPos.Line), 0,
        Max(AEdits[mIndex].Range.EndPos.Line, AEdit.Range.EndPos.Line), 0);
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TClassEdits.DeleteMembers(ALayout: TClassLayoutData; const AIndexes: TArray<Integer>;
  ABodies: Boolean): TArray<TTextEdit>;
var
  mIndex: Integer;
  mMember: TClassMember;
  mRemaining: TArray<string>;
  mDone: TArray<TSyntaxNode>;
  mShared: TSharedLine;
begin
  Result := nil;
  mDone := nil;
  for mIndex in AIndexes do
  begin
    mMember := ALayout.Members[mIndex];
    if TSyntaxNodes.Contains(mDone, mMember.Node) then
    begin
      Continue;
    end;
    mDone := mDone + [mMember.Node];
    mRemaining := RemainingNames(ALayout, AIndexes, mMember);
    if mRemaining <> nil then
    begin
      // Übrige Namen der Gruppe behalten.
      Result := Result + [GroupEdit(ALayout, mMember, mRemaining)];
      Continue;
    end;
    mShared := SharedLineOf(ALayout, AIndexes, mMember);
    if mShared.Before or mShared.After then
    begin
      Result := Result + [InlineDelete(ALayout, mMember, mShared)];
    end
    else if not MergedLines(Result, DeclarationDelete(mMember)) then
    begin
      Result := Result + [DeclarationDelete(mMember)];
    end;
    if ABodies and (mMember.Body <> nil) then
    begin
      Result := Result + [DeleteLines(ALayout, mMember.BodyFirstLine, mMember.BodyLastLine)];
    end;
  end;
end;

/// <summary>Zeilen von ADeclarations mit der Einrückung der Mitglieder und den Zeilenenden der Unit.</summary>
function IndentedBody(ALayout: TClassLayoutData; const ADeclarations: TArray<string>): string;
var
  mItem, mPart: string;
begin
  Result := '';
  for mItem in ADeclarations do
  begin
    for mPart in mItem.Split([#10]) do
    begin
      Result := Result + ALayout.MemberIndent + TrimRight(mPart) + ALayout.LineBreak;
    end;
  end;
end;

/// <summary>Letzter Abschnitt mit Sichtbarkeit AVisibility (ohne Schlüsselwort nur public); -1 ohne.</summary>
function SectionIndex(ALayout: TClassLayoutData; AVisibility: TClassVisibility): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ALayout.Sections) do
  begin
    if (ALayout.Sections[mIndex].Visibility = AVisibility) and
      ((ALayout.Sections[mIndex].HeadLine >= 0) or (AVisibility = TClassVisibility.Public_)) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Zeile eines neuen Abschnitts in der Reihenfolge der Sichtbarkeit: vor dem ersten mit höherer, sonst
/// vor end.</summary>
function NewSectionLine(ALayout: TClassLayoutData; AVisibility: TClassVisibility): Integer;
var
  mIndex: Integer;
begin
  Result := ALayout.EndLine;
  for mIndex := High(ALayout.Sections) downto 0 do
  begin
    if (ALayout.Sections[mIndex].HeadLine >= 0) and (ALayout.Sections[mIndex].Visibility > AVisibility) then
    begin
      Result := ALayout.Sections[mIndex].HeadLine;
    end;
  end;
end;

/// <summary>Erste Zeile der ersten Methode bzw. Property des Abschnitts; -1 ohne.</summary>
function FirstRoutineLine(ALayout: TClassLayoutData; const ASection: TClassSection): Integer;
var
  mIndex: Integer;
begin
  for mIndex in ASection.Members do
  begin
    if ALayout.Members[mIndex].IsMethod or (ALayout.Members[mIndex].Kind = TClassMemberKind.Property_) then
    begin
      Exit(ALayout.Members[mIndex].FirstLine);
    end;
  end;
  Result := -1;
end;

/// <summary>Zeile, vor der neue Mitglieder in ASection kommen: Felder (AFields) vor die erste Methode bzw.
/// Property, sonst hinter das letzte Mitglied bzw. die Kopfzeile des Abschnitts.</summary>
function SectionInsertLine(ALayout: TClassLayoutData; const ASection: TClassSection; AFields: Boolean): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if AFields then
  begin
    Result := FirstRoutineLine(ALayout, ASection);
  end;
  if Result >= 0 then
  begin
    Exit;
  end;
  Result := ASection.HeadLine;
  if Result < 0 then
  begin
    Result := ALayout.HeaderLine;
  end;
  for mIndex in ASection.Members do
  begin
    if ALayout.Members[mIndex].LastLine > Result then
    begin
      Result := ALayout.Members[mIndex].LastLine;
    end;
  end;
  Inc(Result);
end;

/// <summary>Stehen alle Werte aus AItems in AList?</summary>
function ContainsAll(const AItems, AList: TArray<Integer>): Boolean;
var
  mItem: Integer;
begin
  for mItem in AItems do
  begin
    if not TTextArrays.ContainsInteger(AList, mItem) then
    begin
      Exit(False);
    end;
  end;
  Result := True;
end;

/// <summary>Steht hinter dem Schlüsselwort von ASection auf derselben Zeile ein Mitglied?</summary>
function HeadIsShared(ALayout: TClassLayoutData; const ASection: TClassSection): Boolean;
var
  mIndex: Integer;
begin
  for mIndex in ASection.Members do
  begin
    if ALayout.Members[mIndex].Node.StartPos.Line = ASection.HeadLine then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TClassEdits.EmptiedSections(ALayout: TClassLayoutData;
  const ARemoved: TArray<Integer>): TArray<TTextEdit>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(ALayout.Sections) do
  begin
    if (ALayout.Sections[mIndex].HeadLine >= 0) and (ALayout.Sections[mIndex].Members <> nil) and
      ContainsAll(ALayout.Sections[mIndex].Members, ARemoved) and
      not HeadIsShared(ALayout, ALayout.Sections[mIndex]) then
    begin
      Result := Result + [TTextEdit.Create(TTextRange.Create(ALayout.Sections[mIndex].HeadLine, 0,
        ALayout.Sections[mIndex].HeadLine + 1, 0), '')];
    end;
  end;
end;

class function TClassEdits.InsertMembers(ALayout: TClassLayoutData; AVisibility: TClassVisibility; AFields: Boolean;
  const ADeclarations: TArray<string>): TTextEdit;
var
  mBody: string;
  mFound: Integer;
begin
  mBody := IndentedBody(ALayout, ADeclarations);
  mFound := SectionIndex(ALayout, AVisibility);
  if mFound < 0 then
  begin
    Result := InsertBeforeLine(NewSectionLine(ALayout, AVisibility), ALayout.Indent + VisibilityName(AVisibility) +
      ALayout.LineBreak + mBody);
  end
  else
  begin
    Result := InsertBeforeLine(SectionInsertLine(ALayout, ALayout.Sections[mFound], AFields), mBody);
  end;
end;

class function TClassEdits.SetAncestors(ALayout: TClassLayoutData; const AAncestors: TArray<string>): TTextEdit;
var
  mTable: TLineTable;
  mList: string;
begin
  mTable := TLineTable.Build(ALayout.Text);
  mList := '';
  if AAncestors <> nil then
  begin
    mList := '(' + string.Join(', ', AAncestors) + ')';
  end;
  if ALayout.HeritageOpen >= 0 then
  begin
    Result := TTextEdit.Create(TTextRange.Create(mTable.PositionAt(ALayout.HeritageOpen),
      mTable.PositionAt(ALayout.HeritageClose + 1)), mList);
  end
  else
  begin
    Result := TTextEdit.Create(TTextRange.Create(mTable.PositionAt(ALayout.HeritageInsert),
      mTable.PositionAt(ALayout.HeritageInsert)), mList);
  end;
end;

class function TClassEdits.BodyText(ALayout: TClassLayoutData; AIndex: Integer; const AClassName: string): string;
var
  mMember: TClassMember;
  mText: string;
  mOffset, mStart, mIndex: Integer;
  mTable: TLineTable;
  mTokens: TArray<TPascalToken>;
begin
  mMember := ALayout.Members[AIndex];
  if mMember.Body = nil then
  begin
    Exit('');
  end;
  mTable := TLineTable.Build(ALayout.Text);
  mStart := mTable.LineStart(mMember.BodyFirstLine);
  mText := Copy(ALayout.Text, mStart + 1, mMember.Body.EndOffset - mStart);
  // Klassenname im Kopf ersetzen: erster Bezeichner mit dem Namen der Klasse (Typparameter bleiben).
  mTokens := ALayout.Tree.Tokens;
  for mIndex := TokenIndexAt(mTokens, mMember.Body.StartOffset) to High(mTokens) do
  begin
    if mTokens[mIndex].IsSymbol('(') or mTokens[mIndex].IsSymbol(';') then
    begin
      Break;
    end;
    if (mTokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(mTokens[mIndex].Text, ALayout.Name) then
    begin
      mOffset := mTokens[mIndex].Offset - mStart;
      mText := Copy(mText, 1, mOffset) + AClassName + Copy(mText, mOffset + Length(mTokens[mIndex].Text) + 1, MaxInt);
      Break;
    end;
  end;
  Result := mText;
end;

class function TClassEdits.BodiesEnd(ATree: TSyntaxTree; const AClassName: string): Integer;
var
  mLast: Integer;
  mImplementation_: TSyntaxNode;
  mIndex: Integer;
begin
  mLast := -1;
  mImplementation_ := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.ImplementationSection then
      begin
        mImplementation_ := ANode;
      end;
      Result := ANode.Kind <> TSyntaxKind.RoutineDecl;
      if not Result and StartsText(AClassName + '.', ANode.Name) and (ANode.EndPos.Line > mLast) then
      begin
        mLast := ANode.EndPos.Line;
      end;
    end);
  if mLast >= 0 then
  begin
    Exit(mLast);
  end;
  if mImplementation_ = nil then
  begin
    Exit(-1);
  end;
  // Hinter die letzte Deklaration der implementation, sonst hinter "implementation" bzw. dessen uses.
  Result := mImplementation_.StartPos.Line;
  for mIndex := 0 to mImplementation_.ChildCount - 1 do
  begin
    if mImplementation_[mIndex].EndPos.Line > Result then
    begin
      Result := mImplementation_[mIndex].EndPos.Line;
    end;
  end;
end;

class function TClassEdits.InsertBodies(const AText: string; ALine: Integer;
  const ABodies: TArray<string>): TTextEdit;
var
  mLineBreak, mBody, mNewText: string;
begin
  mLineBreak := TTextLines.LineBreakOf(AText);
  mNewText := '';
  for mBody in ABodies do
  begin
    mNewText := mNewText + mLineBreak + mBody + mLineBreak;
  end;
  Result := InsertBeforeLine(ALine + 1, mNewText);
end;

class function TClassEdits.ReplaceAccessor(ALayout: TClassLayoutData; AIndex: Integer; const AKeyword,
  ANewName: string; out AEdit: TTextEdit): Boolean;
var
  mNode, mTypeRef: TSyntaxNode;
  mTokens: TArray<TPascalToken>;
  mIndex, mStart, mNext: Integer;
begin
  mNode := ALayout.Members[AIndex].Node;
  mStart := mNode.StartOffset;
  mTypeRef := mNode.FindChild(TSyntaxKind.TypeReference);
  if mTypeRef <> nil then
  begin
    mStart := mTypeRef.EndOffset;
  end;
  mTokens := ALayout.Tree.Tokens;
  mIndex := TokenIndexAt(mTokens, mStart);
  while (mIndex <= High(mTokens)) and (mTokens[mIndex].Offset < mNode.EndOffset) and not mTokens[mIndex].IsSymbol(';') do
  begin
    if (mTokens[mIndex].Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
      SameText(mTokens[mIndex].Text, AKeyword) then
    begin
      mNext := mIndex + 1;
      while (mNext <= High(mTokens)) and IsTrivia(mTokens[mNext]) do
      begin
        Inc(mNext);
      end;
      if (mNext > High(mTokens)) or (mTokens[mNext].Kind <> TPascalTokenKind.Identifier) then
      begin
        Exit(False);
      end;
      AEdit := TTextEdit.Create(TTextRange.Create(mTokens[mNext].StartPos, mTokens[mNext].EndPos), ANewName);
      Exit(True);
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

class function TClassEdits.InsertBeforeLine(ALine: Integer; const ANewText: string): TTextEdit;
begin
  Result := TTextEdit.Create(TTextRange.Create(ALine, 0, ALine, 0), ANewText);
end;

end.
