/// <summary>Benennt einen Typparameter in seiner Datei um.</summary>
/// <remarks>
/// Typparameter umbenennen (#2424). Ein Typparameter gilt nur in seiner Datei:
/// - Typ TListe&lt;T&gt;: die Typdeklaration samt Methodenköpfen und jeder Rumpf
///   TListe&lt;T&gt;.Methode;
/// - Methode Suche&lt;U&gt;: der Kopf in der Klasse und der Rumpf TListe&lt;T&gt;.Suche&lt;U&gt;.
/// Gefunden wird über die Token: jeder Bezeichner gleichen Namens ohne Punkt
/// davor im Geltungsbereich, außer in inneren Geltungsbereichen, die den Namen
/// neu vergeben (Methode Suche&lt;T&gt; in TListe&lt;T&gt;). Dazu die ///-Kommentare im
/// Geltungsbereich und direkt darüber, in denen &lt;typeparam&gt;/&lt;typeparamref&gt; den
/// Namen nennen können.</remarks>
unit Atlas.Common.Semantics.TypeParameterRenames;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Typparameter an einer Stelle: Name, Stellen im Code und ///-Kommentare (Token-Indizes) seines
  /// Geltungsbereichs.</summary>
  TTypeParameterScope = record
    Name: string;
    /// <summary>Name des Typs oder der Methode, die ihn vergibt (für Meldungen).</summary>
    Owner: string;
    Ranges: TArray<TTextRange>;
    DocTokens: TArray<Integer>;
    /// <summary>Alle Bezeichner im Geltungsbereich (klein geschrieben, ohne Punkt davor), für die Prüfung auf
    /// gleichnamige.</summary>
    Identifiers: TArray<string>;
  end;

  TTypeParameterRenames = class
  public
    /// <summary>Steht an APosition ein Typparameter (Deklaration oder Verwendung)? Dann AScope mit allen Stellen.
    /// </summary>
    class function Find(ATree: TSyntaxTree; const APosition: TTextPosition;
      out AScope: TTypeParameterScope): Boolean; static;
    /// <summary>Kommt ANewName im Geltungsbereich schon als Bezeichner vor? Dann änderte das Umbenennen die
    /// Bedeutung.</summary>
    class function Collides(const AScope: TTypeParameterScope; const ANewName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TokenCursor;

type
  /// <summary>Wer einen Typparameter vergibt: Typ oder Routinenkopf mit seiner Gruppe in spitzen Klammern.</summary>
  TTypeParameterOwner = record
    Node: TSyntaxNode;
    /// <summary>Gruppe des Typs im Kopf eines Rumpfs (TListe&lt;T&gt;.Add) statt der Methode.</summary>
    TypePart: Boolean;
    /// <summary>Typ- oder Methodenname zum Zusammenführen von Deklaration und Rumpf.</summary>
    Key: string;
    StartOffset: Integer;
    EndOffset: Integer;
    /// <summary>Bereich der Gruppe in spitzen Klammern selbst.</summary>
    GroupStart: Integer;
    GroupEnd: Integer;
  end;

  TOwnerList = TArray<TTypeParameterOwner>;

/// <summary>Index des ersten Tokens ab AOffset, das kein Kommentar und keine Direktive ist; Length ohne.</summary>
function CodeTokenFrom(ATree: TSyntaxTree; AOffset: Integer): Integer;
begin
  Result := 0;
  while (Result <= High(ATree.Tokens)) and ((ATree.Tokens[Result].Offset < AOffset) or
    (ATree.Tokens[Result].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive])) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Steht vor Token AIndex (ohne Kommentare) ein Punkt?</summary>
function AfterDot(ATree: TSyntaxTree; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AIndex - 1;
  while (mIndex >= 0) and (ATree.Tokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex >= 0) and ATree.Tokens[mIndex].IsSymbol('.');
end;

/// <summary>Nennt die Gruppe AGroup den Typparameter AName?</summary>
function Declares(AGroup: TSyntaxNode; const AName: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AGroup.ChildCount - 1 do
  begin
    if SameText(TPascalLexer.PlainName(AGroup[mIndex].Name), AName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Vergeber zur Gruppe AGroup: Typ, Methode in der Klasse oder Kopf eines Rumpfs.</summary>
function OwnerOf(ATree: TSyntaxTree; AGroup: TSyntaxNode): TTypeParameterOwner;
var
  mNode, mScope: TSyntaxNode;
  mNext: Integer;
begin
  mNode := AGroup.Parent;
  Result := Default(TTypeParameterOwner);
  Result.Node := mNode;
  mScope := mNode;
  if mNode.Kind = TSyntaxKind.TypeDecl then
  begin
    Result.TypePart := True;
    Result.Key := mNode.EnclosingTypeName;
  end
  else
  begin
    // Rumpf: Kopf und Block gehören zur Routine.
    if (mNode.Parent <> nil) and (mNode.Parent.Kind = TSyntaxKind.RoutineDecl) then
    begin
      mScope := mNode.Parent;
    end;
    mNext := CodeTokenFrom(ATree, AGroup.EndOffset);
    Result.TypePart := (mNext <= High(ATree.Tokens)) and ATree.Tokens[mNext].IsSymbol('.');
    if Result.TypePart then
    begin
      // TListe<T>.Add: der Typ vor dem letzten Punkt.
      Result.Key := Copy(mNode.Name, 1, LastDelimiter('.', mNode.Name) - 1);
    end
    else if Pos('.', mNode.Name) > 0 then
    begin
      Result.Key := mNode.Name;
    end
    else
    begin
      Result.Key := IfThen(mNode.EnclosingTypeName = '', mNode.Name, mNode.EnclosingTypeName + '.' + mNode.Name);
    end;
  end;
  Result.StartOffset := mScope.StartOffset;
  Result.EndOffset := mScope.EndOffset;
  Result.GroupStart := AGroup.StartOffset;
  Result.GroupEnd := AGroup.EndOffset;
end;

/// <summary>Alle Vergeber des Namens AName in ATree.</summary>
function OwnersOf(ATree: TSyntaxTree; const AName: string): TOwnerList;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if (mNode.Kind = TSyntaxKind.GenericParams) and (mNode.Parent <> nil) and Declares(mNode, AName) then
    begin
      Result := Result + [OwnerOf(ATree, mNode)];
    end;
  end;
end;

function Contains(const AOwner: TTypeParameterOwner; AOffset: Integer): Boolean;
begin
  Result := (AOffset >= AOwner.StartOffset) and (AOffset < AOwner.EndOffset);
end;

/// <summary>Innerster Vergeber um AOffset; -1 ohne.</summary>
function InnermostAt(const AOwners: TOwnerList; AOffset: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(AOwners) do
  begin
    if Contains(AOwners[mIndex], AOffset) and ((Result < 0) or
      (AOwners[mIndex].EndOffset - AOwners[mIndex].StartOffset < AOwners[Result].EndOffset -
      AOwners[Result].StartOffset)) then
    begin
      Result := mIndex;
    end;
  end;
end;

function InGroup(const AOwner: TTypeParameterOwner; AOffset: Integer): Boolean;
begin
  Result := (AOffset >= AOwner.GroupStart) and (AOffset < AOwner.GroupEnd);
end;

/// <summary>Liegt AOther in AOwner und verdeckt dort dessen Typparameter? Bei gleichem Bereich (Rumpf
/// TListe&lt;T&gt;.Wandle&lt;T&gt;) verdeckt die Gruppe der Methode die des Typs.</summary>
function IsInner(const AOther, AOwner: TTypeParameterOwner): Boolean;
begin
  Result := (AOther.StartOffset >= AOwner.StartOffset) and (AOther.EndOffset <= AOwner.EndOffset) and
    ((AOther.StartOffset <> AOwner.StartOffset) or (AOther.EndOffset <> AOwner.EndOffset) or
    (AOwner.TypePart and not AOther.TypePart));
end;

/// <summary>Verdeckt ein innerer Vergeber aus AOthers den Typparameter von AOwner an AOffset?</summary>
function Hidden(const AOwner: TTypeParameterOwner; const AOthers: TOwnerList; AOffset: Integer): Boolean;
var
  mOther: TTypeParameterOwner;
begin
  for mOther in AOthers do
  begin
    if Contains(mOther, AOffset) and IsInner(mOther, AOwner) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Gehört AOffset zum Geltungsbereich der Familie AFamily? Die Gruppen selbst entscheiden zuerst, dann
/// verdecken innere Vergeber aus AOthers.</summary>
function InScope(const AFamily, AOthers: TOwnerList; AOffset: Integer): Boolean;
var
  mOwner: TTypeParameterOwner;
begin
  for mOwner in AFamily do
  begin
    if InGroup(mOwner, AOffset) then
    begin
      Exit(True);
    end;
  end;
  for mOwner in AOthers do
  begin
    if InGroup(mOwner, AOffset) then
    begin
      Exit(False);
    end;
  end;
  for mOwner in AFamily do
  begin
    if Contains(mOwner, AOffset) and not Hidden(mOwner, AOthers, AOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ist AOther ein innerer Vergeber eines Mitglieds von AFamily?</summary>
function InnerOfAny(const AOther: TTypeParameterOwner; const AFamily: TOwnerList): Boolean;
var
  mOwner: TTypeParameterOwner;
begin
  for mOwner in AFamily do
  begin
    if IsInner(AOther, mOwner) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ist Token AIndex ein ///-Kommentar?</summary>
function IsDocComment(ATree: TSyntaxTree; AIndex: Integer): Boolean;
begin
  Result := (ATree.Tokens[AIndex].Kind = TPascalTokenKind.Comment) and StartsStr('///', ATree.Tokens[AIndex].Text);
end;

/// <summary>Index der ///-Kommentare direkt über AOffset (ohne Code dazwischen).</summary>
function DocAbove(ATree: TSyntaxTree; AOffset: Integer): TArray<Integer>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := CodeTokenFrom(ATree, AOffset) - 1;
  while (mIndex >= 0) and (ATree.Tokens[mIndex].Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) do
  begin
    if IsDocComment(ATree, mIndex) then
    begin
      Result := Result + [mIndex];
    end;
    Dec(mIndex);
  end;
end;

/// <summary>AIndex an AList anhängen, wenn noch nicht darin.</summary>
procedure AddOnce(var AList: TArray<Integer>; AIndex: Integer);
var
  mIndex: Integer;
begin
  for mIndex in AList do
  begin
    if mIndex = AIndex then
    begin
      Exit;
    end;
  end;
  AList := AList + [AIndex];
end;

function IsIn(const AList: TArray<Integer>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  for mIndex in AList do
  begin
    if mIndex = AIndex then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Stellen, Kommentare und Bezeichner der Familie AFamily in AScope; die ///-Blöcke über inneren
/// Vergebern (AOthers) gehören nicht dazu.</summary>
procedure Collect(ATree: TSyntaxTree; const AFamily, AOthers: TOwnerList; var AScope: TTypeParameterScope);
var
  mIndex, mDoc: Integer;
  mOwner: TTypeParameterOwner;
  mExcluded: TArray<Integer>;
  mToken: TPascalToken;
begin
  mExcluded := nil;
  for mOwner in AOthers do
  begin
    if InnerOfAny(mOwner, AFamily) then
    begin
      mExcluded := mExcluded + DocAbove(ATree, mOwner.StartOffset);
    end;
  end;
  for mOwner in AFamily do
  begin
    for mDoc in DocAbove(ATree, mOwner.StartOffset) do
    begin
      if not IsIn(mExcluded, mDoc) then
      begin
        AddOnce(AScope.DocTokens, mDoc);
      end;
    end;
  end;
  for mIndex := 0 to High(ATree.Tokens) do
  begin
    mToken := ATree.Tokens[mIndex];
    if not InScope(AFamily, AOthers, mToken.Offset) then
    begin
      Continue;
    end;
    if IsDocComment(ATree, mIndex) then
    begin
      if not IsIn(mExcluded, mIndex) then
      begin
        AddOnce(AScope.DocTokens, mIndex);
      end;
    end
    else if (mToken.Kind = TPascalTokenKind.Identifier) and not AfterDot(ATree, mIndex) then
    begin
      AScope.Identifiers := AScope.Identifiers + [LowerCase(TPascalLexer.PlainName(mToken.Text))];
      if SameText(TPascalLexer.PlainName(mToken.Text), AScope.Name) then
      begin
        AScope.Ranges := AScope.Ranges + [TTextRange.Create(mToken.StartPos, mToken.EndPos)];
      end;
    end;
  end;
end;

{ TTypeParameterRenames }

class function TTypeParameterRenames.Find(ATree: TSyntaxTree; const APosition: TTextPosition;
  out AScope: TTypeParameterScope): Boolean;
var
  mIndex, mTarget: Integer;
  mOwners, mFamily, mOthers: TOwnerList;
  mOwner: TTypeParameterOwner;
begin
  AScope := Default(TTypeParameterScope);
  mIndex := IdentifierAt(ATree.Tokens, APosition);
  if (mIndex < 0) or AfterDot(ATree, mIndex) then
  begin
    Exit(False);
  end;
  AScope.Name := TPascalLexer.PlainName(ATree.Tokens[mIndex].Text);
  mOwners := OwnersOf(ATree, AScope.Name);
  mTarget := InnermostAt(mOwners, ATree.Tokens[mIndex].Offset);
  if mTarget < 0 then
  begin
    Exit(False);
  end;
  AScope.Owner := mOwners[mTarget].Key;
  // Familie: gleicher Typ (Typ und Rümpfe) bzw. gleiche Methode (Kopf und Rumpf); die übrigen Vergeber des Namens
  // innerhalb der Familie verdecken ihn.
  mFamily := nil;
  mOthers := nil;
  for mOwner in mOwners do
  begin
    if (mOwner.TypePart = mOwners[mTarget].TypePart) and SameText(mOwner.Key, mOwners[mTarget].Key) then
    begin
      mFamily := mFamily + [mOwner];
    end
    else
    begin
      mOthers := mOthers + [mOwner];
    end;
  end;
  Collect(ATree, mFamily, mOthers, AScope);
  Result := AScope.Ranges <> nil;
end;

class function TTypeParameterRenames.Collides(const AScope: TTypeParameterScope; const ANewName: string): Boolean;
begin
  Result := not SameText(AScope.Name, ANewName) and (IndexStr(LowerCase(ANewName), AScope.Identifiers) >= 0);
end;

end.
