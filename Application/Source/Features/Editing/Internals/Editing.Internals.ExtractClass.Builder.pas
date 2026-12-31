/// <summary>„Klasse herauslösen“: baut den neuen Text der Unit – alte Klasse und Rümpfe ändern, Erzeugen und Freigeben,
/// neue Klasse einfügen.</summary>
/// <remarks>
/// „Klasse herauslösen“ (#2151): den neuen Text der Unit bauen – alte Klasse und Rümpfe ändern,
/// Erzeugen und Freigeben, neue Klasse einfügen (#3096: aus Editing.Internals.ExtractClass gelöst).</remarks>
unit Editing.Internals.ExtractClass.Builder;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.MemberTransfer,
  Editing.Internals.ExtractClass.Types,
  Editing.Internals.ExtractClass.Checks;

type
  /// <summary>Baut aus Klasse und Auswahl den neuen Text der Unit samt neuer Klasse.</summary>
  TClassExtractionBuilder = class(TClassExtractionChecks)
  strict private
    /// <summary>Namen von Parametern und lokalen Namen (auch verschachtelter Routinen) in ABody, die gleichnamige
    /// Mitglieder verdecken.</summary>
    function ShadowNames(ABody: TSyntaxNode): TArray<string>;
    /// <summary>Merkt sich das Mitglied AName als benutzt, wenn es zur Klasse gehört.</summary>
    procedure MarkAccessed(const AName: string);
    function CreationEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
      var AEdits: TArray<TTextEdit>): Boolean;
    /// <summary>Setzt die Freigabe des neuen Felds im Destruktor vor das letzte inherited; nichts, wenn sie schon dort
    /// steht.</summary>
    procedure ReleaseEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
      var AEdits: TArray<TTextEdit>);
    /// <summary>Schreibt Zugriffe auf gewählte Mitglieder im Rumpf von AMember auf das neue Feld um; lokale Namen
    /// verdecken.</summary>
    procedure RewriteBody(AMember: Integer; var AEdits: TArray<TTextEdit>);
    /// <summary>Edit, der den Rumpf von AMember durch den Aufruf der gleichnamigen Methode der neuen Klasse
    /// ersetzt.</summary>
    function ForwardBody(AMember: Integer): TTextEdit;
    /// <summary>Parameternamen von AMember, kommagetrennt in Klammern; '' ohne Parameter.</summary>
    function Arguments(AMember: Integer): string;
    /// <summary>Edits, die Zugriffe von Properties der alten Klasse auf gewanderte Felder umlenken.</summary>
    function AccessorEdits: TArray<TTextEdit>;
    /// <summary>Edits der alten Klasse: gewanderte Mitglieder samt Rumpf entfernen, leer gewordene Abschnitte
    /// weglassen.</summary>
    function OldClassEdits: TArray<TTextEdit>;
    /// <summary>Anweisung, die das neue Feld erzeugt.</summary>
    function Creation: string;
    /// <summary>Anweisung, die das neue Feld nach dem eingestellten Stil freigibt.</summary>
    function Release: string;
    /// <summary>Deklarationen für die alte Klasse (neues Feld, Zugriffsmethoden); Rümpfe dazu in ABodies.</summary>
    function Declarations(out ABodies: TArray<string>): TArray<TTransferDeclaration>;
    /// <summary>Get-/Set-Methoden für die Property AMember, deren Feld wandert; Deklarationen werden an ADeclarations
    /// gehängt.</summary>
    function PropertyBodies(AMember: Integer; var ADeclarations: TArray<TTransferDeclaration>): TArray<string>;
    /// <summary>True, wenn die alte Klasse einen Destruktor mit Rumpf hat.</summary>
    function HasDestructor: Boolean;
    function LifetimeEdits(const AText: string; out AEdits: TArray<TTextEdit>): string;
    /// <summary>Sichtbarkeit von AId in der neuen Klasse: public, wenn umgeschriebene Aufrufer es von außen
    /// erreichen.</summary>
    function FinalVisibility(AId: Integer): TClassVisibility;
    /// <summary>Zeilen der neuen Klassendeklaration, nach Sichtbarkeit gruppiert.</summary>
    function NewClassLines: TArray<string>;
    /// <summary>Text der neuen Klassendeklaration mit Zeilenumbruch der Unit.</summary>
    function NewClassText(ATree: TSyntaxTree): string;
    /// <summary>Rümpfe der neuen Klasse, mit Destruktor, wenn sie Felder freigibt.</summary>
    function NewBodies: TArray<string>;
    /// <summary>Fügt neue Klasse und Rümpfe in AText ein und vermerkt die Zeile in APlan; Grund, wenn sich der Text
    /// nicht lesen lässt.</summary>
    function InsertNewClass(const AText: string; var APlan: TExtractClassPlan): string;
  public
    /// <summary>Neuer Text der Unit für die Auswahl; füllt APlan (Klassenname, Zeilen); Grund statt Text, wenn es
    /// scheitert.</summary>
    function Build(var APlan: TExtractClassPlan): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Pascal.ClassLayout.Edits,
  Atlas.Common.Pascal.Destructors,
  Editing.Internals.ExtractInterface,
  Editing.Internals.ExtractClass.Shared;

function TClassExtractionBuilder.ShadowNames(ABody: TSyntaxNode): TArray<string>;
var
  mNode: TSyntaxNode;
begin
  // Parameter und lokale Namen (auch verschachtelter Routinen) verdecken Mitglieder.
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(ABody) do
  begin
    if mNode.Kind in [TSyntaxKind.Parameter, TSyntaxKind.VarDecl, TSyntaxKind.ConstDecl, TSyntaxKind.InlineVar,
      TSyntaxKind.InlineConst] then
    begin
      Result := Result + SplitNames(mNode.Name);
    end;
  end;
end;

/// <summary>Name hinter Self in Self.X; '' ohne.</summary>
function SelfMember(ANode: TSyntaxNode): string;
begin
  Result := '';
  if (ANode.Kind <> TSyntaxKind.MemberAccess) or (ANode.ChildCount = 0) or not ANode[0].IsIdentifierUse('Self') then
  begin
    Exit;
  end;
  Result := ANode.Name;
  if (Result = '') and (ANode.ChildCount > 1) then
  begin
    Result := ANode[1].Name;
  end;
end;

procedure TClassExtractionBuilder.MarkAccessed(const AName: string);
var
  mId: Integer;
begin
  mId := MemberOfName(AName);
  if (mId >= 0) and not Has(FAccessed, mId) then
  begin
    FAccessed := FAccessed + [mId];
  end;
end;

procedure TClassExtractionBuilder.RewriteBody(AMember: Integer; var AEdits: TArray<TTextEdit>);
var
  mBody, mNode: TSyntaxNode;
  mShadow: TArray<string>;
  mName: string;
begin
  // FOrt wird FTeil.FOrt, Self.FOrt wird FTeil.FOrt; lokale Namen verdecken.
  mBody := FLayout.Members[AMember].Body;
  mShadow := ShadowNames(mBody);
  for mNode in TSyntaxNode.PreOrder(mBody.FindChild(TSyntaxKind.Block)) do
  begin
    mName := SelfMember(mNode);
    if IsFreed(mNode) then
    begin
      Continue;
    end;
    if (mNode.Kind = TSyntaxKind.Identifier) and IsChosenName(mNode.Name, True) and
      mNode.IsIdentifierUse(mNode.Name) and not MatchText(mNode.Name, mShadow) then
    begin
      AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNode.StartPos, mNode.StartPos), FField + '.')];
      MarkAccessed(mNode.Name);
    end
    else if (mName <> '') and IsChosenName(mName, True) then
    begin
      AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(mNode[0].StartPos, mNode[0].EndPos), FField)];
      MarkAccessed(mName);
    end;
  end;
end;

function TClassExtractionBuilder.Arguments(AMember: Integer): string;
var
  mParameters: TSyntaxNode;
  mIndex: Integer;
  mNames: TArray<string>;
begin
  mNames := nil;
  mParameters := FLayout.Members[AMember].Body.FindChild(TSyntaxKind.RoutineHeader);
  if mParameters <> nil then
  begin
    mParameters := mParameters.FindChild(TSyntaxKind.Parameters);
  end;
  if mParameters <> nil then
  begin
    for mIndex := 0 to mParameters.ChildCount - 1 do
    begin
      if mParameters[mIndex].Kind = TSyntaxKind.Parameter then
      begin
        mNames := mNames + SplitNames(mParameters[mIndex].Name);
      end;
    end;
  end;
  Result := '';
  if mNames <> nil then
  begin
    Result := '(' + string.Join(', ', mNames) + ')';
  end;
end;

function TClassExtractionBuilder.ForwardBody(AMember: Integer): TTextEdit;
var
  mBody, mHeader: TSyntaxNode;
  mIndent, mCall, mText: string;
begin
  // Kopf bleibt, der Rumpf ruft die gleichnamige Methode der neuen Klasse.
  mBody := FLayout.Members[AMember].Body;
  mHeader := mBody.FindChild(TSyntaxKind.RoutineHeader);
  mIndent := TTextLines.IndentOf(FLayout.Lines[mBody.StartPos.Line]);
  mText := Copy(FLayout.Text, mBody.StartOffset + 1, mHeader.EndOffset - mBody.StartOffset);
  if not mText.EndsWith(';') then
  begin
    mText := mText + ';';
  end;
  mCall := FField + '.' + FLayout.Members[AMember].Name + Arguments(AMember);
  if FLayout.Members[AMember].IsFunction then
  begin
    mCall := 'Result := ' + mCall;
  end;
  mText := mText + FBreak + mIndent + 'begin' + FBreak + mIndent + '  ' + mCall + ';' + FBreak + mIndent + 'end';
  if Copy(FLayout.Text, mBody.EndOffset, 1) = ';' then
  begin
    mText := mText + ';';
  end;
  Result := TTextEdit.Create(TTextRange.Create(mBody.StartPos, mBody.EndPos), mText);
  if not Has(FAccessed, AMember) then
  begin
    FAccessed := FAccessed + [AMember];
  end;
end;

function TClassExtractionBuilder.AccessorEdits: TArray<TTextEdit>;
var
  mId, mField: Integer;
  mMember: TClassMember;
  mEdit: TTextEdit;
begin
  Result := nil;
  for mId in FAccessorProperties do
  begin
    mMember := FLayout.Members[mId];
    mField := MemberOfName(mMember.ReadAccessor);
    if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) and
      TClassEdits.ReplaceAccessor(FLayout, mId, 'read', 'Get' + mMember.Name, mEdit) then
    begin
      Result := Result + [mEdit];
      FAccessed := FAccessed + [mField];
    end;
    mField := MemberOfName(mMember.WriteAccessor);
    if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) and
      TClassEdits.ReplaceAccessor(FLayout, mId, 'write', 'Set' + mMember.Name, mEdit) then
    begin
      Result := Result + [mEdit];
      FAccessed := FAccessed + [mField];
    end;
  end;
end;

function TClassExtractionBuilder.OldClassEdits: TArray<TTextEdit>;
var
  mIndex, mId: Integer;
  mRef: TStatementRef;
begin
  // Was ganz wandert, verschwindet samt Rumpf; Abschnitte, die dabei leer werden, fallen weg.
  Result := TClassEdits.DeleteMembers(FLayout, Moving, True) + TMemberTransfer.EmptiedSections(FLayout, Moving);
  for mId in FForwarded do
  begin
    if FLayout.Members[mId].Kind = TClassMemberKind.Method then
    begin
      Result := Result + [ForwardBody(mId)];
    end;
  end;
  Result := Result + AccessorEdits;
  for mRef in FFrees do
  begin
    Result := Result + [TClassEdits.DeleteLines(FLayout, mRef.Node.StartPos.Line, mRef.Node.EndPos.Line)];
  end;
  for mIndex := 0 to High(FLayout.Members) do
  begin
    if not Has(FChosen, mIndex) and (FLayout.Members[mIndex].Body <> nil) then
    begin
      RewriteBody(mIndex, Result);
    end;
  end;
end;

function TClassExtractionBuilder.Creation: string;
begin
  Result := FField + ' := ' + FName + '.Create;';
end;

function TClassExtractionBuilder.Release: string;
begin
  Result := TPascalDestructors.Statement(FField, FRequest.FreeStyle);
end;

function TClassExtractionBuilder.HasDestructor: Boolean;
var
  mMember: TClassMember;
begin
  for mMember in FLayout.Members do
  begin
    if IsLifetimeMember(mMember, TClassMemberKind.Destructor_) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.PropertyBodies(AMember: Integer;
  var ADeclarations: TArray<TTransferDeclaration>): TArray<string>;
var
  mMember: TClassMember;
  mField: Integer;
  mHead: string;
begin
  Result := nil;
  mMember := FLayout.Members[AMember];
  mField := MemberOfName(mMember.ReadAccessor);
  if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) then
  begin
    mHead := 'function %sGet' + mMember.Name + ': ' + mMember.TypeName + ';';
    ADeclarations := ADeclarations + [TTransferDeclaration.Create(Format(mHead, ['']), TClassVisibility.Private_,
      False)];
    Result := Result + [Format(mHead, [FLayout.Name + '.']) + FBreak + 'begin' + FBreak + '  Result := ' + FField +
      '.' + mMember.ReadAccessor + ';' + FBreak + 'end;'];
  end;
  mField := MemberOfName(mMember.WriteAccessor);
  if (mField >= 0) and IsFieldKind(FLayout.Members[mField]) then
  begin
    mHead := 'procedure %sSet' + mMember.Name + '(const AValue: ' + mMember.TypeName + ');';
    ADeclarations := ADeclarations + [TTransferDeclaration.Create(Format(mHead, ['']), TClassVisibility.Private_,
      False)];
    Result := Result + [Format(mHead, [FLayout.Name + '.']) + FBreak + 'begin' + FBreak + '  ' + FField + '.' +
      mMember.WriteAccessor + ' := AValue;' + FBreak + 'end;'];
  end;
end;

function TClassExtractionBuilder.Declarations(out ABodies: TArray<string>): TArray<TTransferDeclaration>;
var
  mId: Integer;
begin
  Result := TArray<TTransferDeclaration>.Create(TTransferDeclaration.Create(FField + ': ' + FName + ';',
    TClassVisibility.Private_, True));
  if FAccessor <> '' then
  begin
    Result := Result + [TTransferDeclaration.Create('property ' + FAccessor + ': ' + FName + ' read ' + FField + ';',
      TClassVisibility.Public_, False)];
  end;
  ABodies := nil;
  for mId in FAccessorProperties do
  begin
    ABodies := ABodies + PropertyBodies(mId, Result);
  end;
  // Ohne Konstruktor: Create bei einer Klasse ohne Vorfahren, sonst AfterConstruction (der geerbte Konstruktor
  // kann Parameter haben, ein eigener Create ohne sie würde ihn verdecken).
  if not HasConstructor then
  begin
    if not NeedsAfterConstruction then
    begin
      Result := Result + [TTransferDeclaration.Create('constructor Create;', TClassVisibility.Public_, False)];
      ABodies := ABodies + ['constructor ' + FLayout.Name + '.Create;' + FBreak + 'begin' + FBreak +
        '  inherited Create;' + FBreak + '  ' + Creation + FBreak + 'end;'];
    end
    else
    begin
      Result := Result + [TTransferDeclaration.Create('procedure AfterConstruction; override;',
        TClassVisibility.Public_, False)];
      ABodies := ABodies + ['procedure ' + FLayout.Name + '.AfterConstruction;' + FBreak + 'begin' + FBreak +
        '  inherited;' + FBreak + '  ' + Creation + FBreak + 'end;'];
    end;
  end;
  if not HasDestructor then
  begin
    Result := Result + [TTransferDeclaration.Create('destructor Destroy; override;', TClassVisibility.Public_, False)];
    ABodies := ABodies + ['destructor ' + FLayout.Name + '.Destroy;' + FBreak + 'begin' + FBreak + '  ' + Release +
      FBreak + '  inherited;' + FBreak + 'end;'];
  end;
end;

/// <summary>Einfügen am Anfang von ALine mit der Einrückung von AIndentLine.</summary>
function LineInsert(ALayout: TClassLayout; ALine, AIndentLine: Integer; const AExtra, AStatement: string): TTextEdit;
begin
  Result := TClassEdits.InsertBeforeLine(ALine, TTextLines.IndentOf(ALayout.Lines[AIndentLine]) + AExtra +
    AStatement + ALayout.LineBreak);
end;

/// <summary>Erzeugen in jedem Konstruktor hinter inherited, Freigeben vor inherited im Destruktor; nur die schon
/// vorhandenen (neue tragen es schon).</summary>
function TClassExtractionBuilder.CreationEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
  var AEdits: TArray<TTextEdit>): Boolean;
var
  mAt: Integer;
begin
  Result := IsLifetimeMember(ALayout.Members[AMember], TClassMemberKind.Constructor_);
  if not Result or ContainsText(ALayout.TextOf(ABlock), Creation) or not CreationIndex(AMember, ABlock, mAt) then
  begin
    Exit;
  end;
  if mAt < 0 then
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock[0].StartPos.Line, ABlock[0].StartPos.Line, '', Creation)];
  end
  else
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock[mAt].EndPos.Line + 1, ABlock[mAt].StartPos.Line, '', Creation)];
  end;
end;

procedure TClassExtractionBuilder.ReleaseEdit(ALayout: TClassLayout; AMember: Integer; ABlock: TSyntaxNode;
  var AEdits: TArray<TTextEdit>);
var
  mAt: Integer;
begin
  if not IsLifetimeMember(ALayout.Members[AMember], TClassMemberKind.Destructor_) or
    ContainsText(ALayout.TextOf(ABlock), Release) then
  begin
    Exit;
  end;
  // Vor das letzte inherited, ohne eines vor end.
  mAt := ABlock.ChildCount;
  while (mAt > 0) and not IsInheritedStatement(ABlock[mAt - 1]) do
  begin
    Dec(mAt);
  end;
  if mAt = 0 then
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock.EndPos.Line, ABlock.StartPos.Line, '  ', Release)];
  end
  else
  begin
    AEdits := AEdits + [LineInsert(ALayout, ABlock[mAt - 1].StartPos.Line, ABlock[mAt - 1].StartPos.Line, '',
      Release)];
  end;
end;

/// <summary>Erzeugen in jedem Konstruktor hinter inherited, Freigeben vor inherited im Destruktor; nur die schon
/// vorhandenen (neue tragen es schon).</summary>
function TClassExtractionBuilder.LifetimeEdits(const AText: string; out AEdits: TArray<TTextEdit>): string;
var
  mLayout, mOld: TClassLayout;
  mTree: TSyntaxTree;
  mIndex: Integer;
  mBlock: TSyntaxNode;
begin
  AEdits := nil;
  mLayout := TMemberTransfer.ParseLayout(AText, FLayout.Name, mTree);
  if mLayout = nil then
  begin
    Exit(cTexts[TEditingExtractClassText.ClassUnreadable].Text);
  end;
  // CreationIndex liest die Mitglieder aus FLayout: für die Dauer auf den neuen Stand.
  mOld := FLayout;
  try
    FLayout := mLayout;
    for mIndex := 0 to High(mLayout.Members) do
    begin
      mBlock := mLayout.Members[mIndex].BodyBlock;
      if (mBlock <> nil) and (mBlock.ChildCount > 0) and not CreationEdit(mLayout, mIndex, mBlock, AEdits) then
      begin
        ReleaseEdit(mLayout, mIndex, mBlock, AEdits);
      end;
    end;
  finally
    FLayout := mOld;
    mLayout.Free;
    mTree.Free;
  end;
  Result := '';
end;

function TClassExtractionBuilder.FinalVisibility(AId: Integer): TClassVisibility;
begin
  Result := FLayout.Members[AId].Visibility;
  // Umgeschriebene Aufrufer erreichen das Mitglied über die Property von außen: public.
  if FRequest.RewriteCallers and SeenFromOutside(FLayout, AId) and not Has(FForwarded, AId) then
  begin
    Exit(TClassVisibility.Public_);
  end;
  // Was die alte Klasse weiter erreicht, muss sie sehen: strict nie, aus einer anderen Unit nur public.
  if Has(FAccessed, AId) and ((Result in [TClassVisibility.StrictPrivate, TClassVisibility.StrictProtected]) or
    not FRequest.SameUnit) then
  begin
    Result := TClassVisibility.Public_;
  end;
end;

function TClassExtractionBuilder.NewClassLines: TArray<string>;
var
  mLines: array[TClassVisibility] of TArray<string>;
  mVisibility: TClassVisibility;
  mPass, mId: Integer;
begin
  for mVisibility := Low(TClassVisibility) to High(TClassVisibility) do
  begin
    mLines[mVisibility] := nil;
  end;
  // Je Abschnitt Felder vor Methoden und Properties, in Reihenfolge der alten Klasse.
  for mPass := 0 to 1 do
  begin
    for mId := 0 to High(FLayout.Members) do
    begin
      if Has(FChosen, mId) and (IsFieldKind(FLayout.Members[mId]) = (mPass = 0)) then
      begin
        mVisibility := FinalVisibility(mId);
        mLines[mVisibility] := mLines[mVisibility] + TMemberTransfer.MemberLines(FLayout, mId);
      end;
    end;
  end;
  if FFrees <> nil then
  begin
    mLines[TClassVisibility.Public_] := mLines[TClassVisibility.Public_] +
      [FLayout.MemberIndent + 'destructor Destroy; override;'];
  end;
  Result := TArray<string>.Create(FLayout.Indent + FName + ' = class');
  for mVisibility := Low(TClassVisibility) to High(TClassVisibility) do
  begin
    if mLines[mVisibility] <> nil then
    begin
      Result := Result + [FLayout.Indent + TClassEdits.VisibilityName(mVisibility)] + mLines[mVisibility];
    end;
  end;
  Result := Result + [FLayout.Indent + 'end;'];
end;

/// <summary>Kommt AName in den Zeilen als Wort vor?</summary>
function HasWord(const ALines: TArray<string>; const AName: string): Boolean;
var
  mLine: string;
  mPosition: Integer;
begin
  for mLine in ALines do
  begin
    mPosition := Pos(LowerCase(AName), LowerCase(mLine));
    while mPosition > 0 do
    begin
      if ((mPosition = 1) or not IsIdentifier('A' + mLine[mPosition - 1])) and
        ((mPosition + Length(AName) > Length(mLine)) or not IsIdentifier('A' + mLine[mPosition + Length(AName)])) then
      begin
        Exit(True);
      end;
      mPosition := PosEx(LowerCase(AName), LowerCase(mLine), mPosition + 1);
    end;
  end;
  Result := False;
end;

/// <summary>Ist ALayout schon vor seiner Kopfzeile (vorwärts) deklariert?</summary>
function HasForward(ATree: TSyntaxTree; ALayout: TClassLayout): Boolean;
var
  mNode: TSyntaxNode;
begin
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if (mNode.Kind = TSyntaxKind.TypeDecl) and SameText(mNode.Name, ALayout.Name) and
      (mNode.StartPos.Line < ALayout.HeaderLine) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TClassExtractionBuilder.NewClassText(ATree: TSyntaxTree): string;
var
  mLines: TArray<string>;
begin
  mLines := NewClassLines;
  Result := string.Join(FBreak, mLines) + FBreak;
  if FRequest.SameUnit then
  begin
    Result := Result + FBreak;
  end;
  // Nennt die neue Klasse die alte (etwa als Parametertyp), braucht diese eine Vorwärtsdeklaration.
  FLeadLines := 0;
  if HasWord(Copy(mLines, 1, MaxInt), FLayout.Name) and not HasForward(ATree, FLayout) then
  begin
    Result := FLayout.Indent + FLayout.Name + ' = class;' + FBreak + FBreak + Result;
    FLeadLines := 2;
  end;
end;

function TClassExtractionBuilder.NewBodies: TArray<string>;
var
  mId: Integer;
  mRef: TStatementRef;
  mText: string;
begin
  Result := nil;
  if FFrees <> nil then
  begin
    mText := 'destructor ' + FName + '.Destroy;' + FBreak + 'begin' + FBreak;
    for mRef in FFrees do
    begin
      mText := mText + FLayout.LinesText(mRef.Node.StartPos.Line, mRef.Node.EndPos.Line);
    end;
    Result := Result + [mText + '  inherited;' + FBreak + 'end;'];
  end;
  for mId := 0 to High(FLayout.Members) do
  begin
    if Has(FChosen, mId) and (FLayout.Members[mId].Body <> nil) then
    begin
      Result := Result + [TClassEdits.BodyText(FLayout, mId, FName)];
    end;
  end;
end;

function TClassExtractionBuilder.InsertNewClass(const AText: string; var APlan: TExtractClassPlan): string;
var
  mNext: TClassLayout;
  mTree: TSyntaxTree;
  mEdits: TArray<TTextEdit>;
  mClass: string;
  mBodies: TArray<string>;
  mLine: Integer;
begin
  mNext := TMemberTransfer.ParseLayout(AText, FLayout.Name, mTree);
  if mNext = nil then
  begin
    Exit(cTexts[TEditingExtractClassText.ClassUnreadable].Text);
  end;
  try
    mClass := NewClassText(mTree);
    mEdits := [TClassEdits.InsertBeforeLine(mNext.FirstLine, mClass)];
    APlan.NewLine := mNext.FirstLine + FLeadLines;
    mBodies := NewBodies;
    Result := '';
    mLine := mNext.FirstBodyLine;
    if mBodies = nil then
    begin
      // Keine Rümpfe.
    end
    else if mLine >= 0 then
    begin
      mEdits := mEdits + [TClassEdits.InsertBeforeLine(mLine, string.Join(FBreak + FBreak, mBodies) + FBreak +
        FBreak)];
    end
    else
    begin
      mLine := TClassEdits.BodiesEnd(mTree, FLayout.Name);
      if mLine < 0 then
      begin
        Exit(cTexts[TEditingExtractClassText.NoImplementation].Text);
      end;
      mEdits := mEdits + [TClassEdits.InsertBodies(AText, mLine, mBodies)];
    end;
    APlan.Text := TTextChanges.Apply(AText, mEdits);
  finally
    mNext.Free;
    mTree.Free;
  end;
end;

function TClassExtractionBuilder.Build(var APlan: TExtractClassPlan): string;
var
  mText: string;
  mDeclarations: TArray<TTransferDeclaration>;
  mBodies: TArray<string>;
  mEdits: TArray<TTextEdit>;
  mId: Integer;
begin
  APlan.ClassName := FLayout.Name;
  APlan.NewName := FName;
  APlan.FieldName := FField;
  APlan.Accessor := FAccessor;
  FAccessed := nil;
  for mId := 0 to High(FLayout.Members) do
  begin
    if Has(Moving, mId) then
    begin
      APlan.Moved := APlan.Moved + [FLayout.Members[mId].Name];
    end
    else if Has(FForwarded, mId) then
    begin
      APlan.Forwarded := APlan.Forwarded + [FLayout.Members[mId].Name];
    end;
  end;
  // Schritt 1: alte Klasse und Rümpfe; Schritt 2: Feld und neue Mitglieder; Schritt 3: Erzeugen und Freigeben;
  // Schritt 4: neue Klasse und ihre Rümpfe.
  mText := TTextChanges.Apply(FLayout.Text, OldClassEdits);
  mDeclarations := Declarations(mBodies);
  if not TMemberTransfer.InsertInto(mText, FLayout.Name, mDeclarations, mBodies, Result) then
  begin
    Exit;
  end;
  Result := LifetimeEdits(mText, mEdits);
  if Result = '' then
  begin
    mText := TTextChanges.Apply(mText, mEdits);
    Result := InsertNewClass(mText, APlan);
  end;
end;

end.
