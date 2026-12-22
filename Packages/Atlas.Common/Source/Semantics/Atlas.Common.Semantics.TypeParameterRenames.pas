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
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Semantics.TypeParameterOwners;

/// <summary>Verdeckt ein innerer Vergeber aus AOthers den Typparameter von AOwner an AOffset?</summary>
function Hidden(const AOwner: TTypeParameterOwner; const AOthers: TTypeParameterOwnerList; AOffset: Integer): Boolean;
var
  mOther: TTypeParameterOwner;
begin
  for mOther in AOthers do
  begin
    if mOther.Contains(AOffset) and AOwner.IsHiddenBy(mOther) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Gehört AOffset zum Geltungsbereich der Familie AFamily? Die Gruppen selbst entscheiden zuerst, dann
/// verdecken innere Vergeber aus AOthers.</summary>
function InScope(const AFamily, AOthers: TTypeParameterOwnerList; AOffset: Integer): Boolean;
var
  mOwner: TTypeParameterOwner;
begin
  for mOwner in AFamily do
  begin
    if mOwner.InGroup(AOffset) then
    begin
      Exit(True);
    end;
  end;
  for mOwner in AOthers do
  begin
    if mOwner.InGroup(AOffset) then
    begin
      Exit(False);
    end;
  end;
  for mOwner in AFamily do
  begin
    if mOwner.Contains(AOffset) and not Hidden(mOwner, AOthers, AOffset) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Ist AOther ein innerer Vergeber eines Mitglieds von AFamily?</summary>
function InnerOfAny(const AOther: TTypeParameterOwner; const AFamily: TTypeParameterOwnerList): Boolean;
var
  mOwner: TTypeParameterOwner;
begin
  for mOwner in AFamily do
  begin
    if mOwner.IsHiddenBy(AOther) then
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
  mIndex := NextCode(ATree.Tokens, ATree.FirstTokenFrom(AOffset)) - 1;
  while (mIndex >= 0) and IsTrivia(ATree.Tokens[mIndex]) do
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
procedure Collect(ATree: TSyntaxTree; const AFamily, AOthers: TTypeParameterOwnerList; var AScope: TTypeParameterScope);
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
    else if (mToken.Kind = TPascalTokenKind.Identifier) and not AfterDot(ATree.Tokens, mIndex) then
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
  mTable: TTypeParameterOwners;
  mOwners, mFamily, mOthers: TTypeParameterOwnerList;
  mOwner: TTypeParameterOwner;
begin
  AScope := Default(TTypeParameterScope);
  mIndex := IdentifierAt(ATree.Tokens, APosition);
  if (mIndex < 0) or AfterDot(ATree.Tokens, mIndex) then
  begin
    Exit(False);
  end;
  AScope.Name := TPascalLexer.PlainName(ATree.Tokens[mIndex].Text);
  mTable := TTypeParameterOwners.Create(ATree);
  try
    mOwners := mTable.OwnersOf(AScope.Name);
  finally
    mTable.Free;
  end;
  mTarget := TTypeParameterOwners.IndexAt(mOwners, ATree.Tokens[mIndex].Offset);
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
    if mOwner.SameOwner(mOwners[mTarget]) then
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
