/// <summary>„Alias auflösen“: ersetzt die Verwendungen eines Alias durch den Typausdruck und entfernt den Alias, wenn
/// keine bleibt.</summary>
/// <remarks>
/// „Alias auflösen“ (#681): ersetzt die Verwendungen eines Alias X = Y durch Y, wo Delphi den Typausdruck annimmt,
/// und entfernt den Alias, wenn keine Verwendung bleibt.</remarks>
unit Editing.Internals.TypeAlias.Inlining;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Editing.Internals.TypeAlias.Shared;

/// <summary>Arbeit von TTypeAlias.InlineTarget.</summary>
function InlineTargetCore(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out ATarget: TInlineAliasTarget; out AReason: string): Boolean;

/// <summary>Arbeit von TTypeAlias.InlineAlias.</summary>
function InlineAliasCore(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup; out AResult: TTypeAliasResult;
  out AReason: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses,
  Editing.Internals.TypeAlias.Texts,
  Editing.Internals.TypeAlias.Names,
  Atlas.Common.Pascal.SyntaxNodes;

const
  /// <summary>Stellen, an denen ein Typausdruck ohne Typnamen stehen darf.</summary>
  cAnonymousContexts = [TSyntaxKind.Field, TSyntaxKind.VarDecl, TSyntaxKind.InlineVar, TSyntaxKind.ConstDecl,
    TSyntaxKind.InlineConst, TSyntaxKind.TypeDecl, TSyntaxKind.ArrayType];

/// <summary>Typdeklaration um AOffset; nil ohne.</summary>
function AliasDecl(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
begin
  Result := TSyntaxNodes.DeepestAt(ATree.Root, AOffset);
  while (Result <> nil) and (Result.Kind <> TSyntaxKind.TypeDecl) do
  begin
    Result := Result.Parent;
  end;
end;

/// <summary>Letzter Typausdruck unter der Typdeklaration ADecl; nil ohne.</summary>
function AliasExpression(ADecl: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ADecl.ChildCount - 1 do
  begin
    if ADecl[mIndex].Kind in TTypeAliasNames.cTypeKinds then
    begin
      Result := ADecl[mIndex];
    end;
  end;
end;

/// <summary>X = type Y: steht "type" zwischen Name und Ausdruck?</summary>
function IsDistinctType(ATree: TSyntaxTree; ADecl, AExpression: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := ATree.FirstTokenFrom(ADecl.StartOffset + 1) to High(ATree.Tokens) do
  begin
    if (ATree.Tokens[mIndex].Offset > ADecl.StartOffset) and (ATree.Tokens[mIndex].Offset < AExpression.StartOffset)
      and ATree.Tokens[mIndex].IsKeyword('type') then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Grund, warum ADecl an AOffset kein auflösbarer Alias X = Y ist; '' wenn er es ist.</summary>
function AliasIssue(ATree: TSyntaxTree; ADecl: TSyntaxNode; AOffset: Integer): string;
var
  mExpression: TSyntaxNode;
begin
  if (ADecl = nil) or (AOffset >= ADecl.StartOffset + Length(ADecl.Name)) then
  begin
    Exit(cTexts[TEditingTypeAliasText.ThereIsNoTypeAlias].Text);
  end;
  if ADecl.FindChild(TSyntaxKind.GenericParams) <> nil then
  begin
    Exit(cTexts[TEditingTypeAliasText.IsGeneric].Fmt([ADecl.Name]));
  end;
  mExpression := AliasExpression(ADecl);
  Result := '';
  if (mExpression = nil) or (ADecl.ChildCount <> 1) then
  begin
    Result := cTexts[TEditingTypeAliasText.IsNotAnAlias].Fmt([ADecl.Name]);
  end
  // X = type Y: eigener Typ.
  else if IsDistinctType(ATree, ADecl, mExpression) then
  begin
    Result := cTexts[TEditingTypeAliasText.TypeIsADistinctType].Fmt([ADecl.Name]);
  end;
end;

function InlineTargetCore(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  out ATarget: TInlineAliasTarget; out AReason: string): Boolean;
var
  mDecl, mExpression: TSyntaxNode;
  mOffset: Integer;
begin
  ATarget := Default(TInlineAliasTarget);
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit(Fail(cTexts[TEditingTypeAliasText.NoTree].Text, AReason));
  end;
  mOffset := TLineTable.Build(AText).OffsetAt(APosition);
  mDecl := AliasDecl(ATree, mOffset);
  AReason := AliasIssue(ATree, mDecl, mOffset);
  Result := AReason = '';
  if Result then
  begin
    mExpression := AliasExpression(mDecl);
    ATarget.Name := mDecl.Name;
    ATarget.TypeText := NodeText(AText, mExpression);
    ATarget.Kind := mExpression.Kind;
    ATarget.NamePosition := mDecl.StartPos;
  end;
end;

/// <summary>Der Knoten, den eine Verwendung an AOffset ersetzt: TypeReference, Bezeichner oder qualifizierter
/// Zugriff Unit.X; ATypePosition: an der Stelle steht ein Typ (kein Ausdruck).</summary>
function UseNode(ATree: TSyntaxTree; AOffset: Integer; out ATypePosition: Boolean): TSyntaxNode;
begin
  Result := TSyntaxNodes.DeepestAt(ATree.Root, AOffset);
  ATypePosition := False;
  while (Result <> nil) and not (Result.Kind in [TSyntaxKind.TypeReference, TSyntaxKind.Identifier,
    TSyntaxKind.MemberAccess]) do
  begin
    Result := Result.Parent;
  end;
  if Result = nil then
  begin
    Exit;
  end;
  ATypePosition := Result.Kind = TSyntaxKind.TypeReference;
  // Unit.X als Ausdruck liefert TSyntaxNodes.DeepestAt als MemberAccess selbst, X.Create dagegen den Bezeichner
  // X darin.
end;

type
  /// <summary>Arbeitsstand von TTypeAlias.InlineAlias: Deklaration Decl des Alias Target, Units seiner Typen, ob
  /// andere Units sie sehen (Hidden), behaltene Verwendungen Kept, Änderungen und Ergebnis Outcome.</summary>
  TInlining = record
    Declaring: TTypeAliasSource;
    Lookup: TTypeAliasLookup;
    Target: TInlineAliasTarget;
    Lines: TLineTable;
    Decl: TSyntaxNode;
    Named: Boolean;
    Hidden: Boolean;
    Units: TArray<string>;
    Kept: Integer;
    Changes: TArray<TFileChange>;
    PreviewLines: TArray<string>;
    Outcome: TTypeAliasResult;
    class function Create(const ADeclaring: TTypeAliasSource; const ALookup: TTypeAliasLookup;
      const ATarget: TInlineAliasTarget): TInlining; static;
    procedure CollectUnits;
    function IsDeclarationName(AOffset: Integer): Boolean;
    function Replaceable(AUse: TSyntaxNode; ATypePosition: Boolean): Boolean;
    function ReplaceUses(const ASource: TTypeAliasSource; AOwn: Boolean; var AChange: TFileChange): Integer;
    function UsesIssue(const ASource: TTypeAliasSource; AFirstSite: Integer; var AChange: TFileChange): string;
    function SourceIssue(const ASource: TTypeAliasSource): string;
    function OwnChangeIndex: Integer;
    procedure RemoveAlias;
    function ChangesIssue(const AOthers: TArray<TTypeAliasSource>): string;
    function PreviewText(const AResult: TTypeAliasResult): string;
  end;

{ TInlining }

class function TInlining.Create(const ADeclaring: TTypeAliasSource; const ALookup: TTypeAliasLookup;
  const ATarget: TInlineAliasTarget): TInlining;
begin
  Result := Default(TInlining);
  Result.Declaring := ADeclaring;
  Result.Lookup := ALookup;
  Result.Target := ATarget;
  Result.Lines := TLineTable.Build(ADeclaring.Text);
  Result.Decl := AliasDecl(ADeclaring.Tree, Result.Lines.OffsetAt(ATarget.NamePosition));
  Result.Named := Result.Decl[0].Kind = TSyntaxKind.TypeReference;
  Result.CollectUnits;
end;

/// <summary>Units der Typen im Ausdruck, für andere Units; Typen aus dem implementation-Teil sehen sie nicht.
/// </summary>
procedure TInlining.CollectUnits;
var
  mNameNode: TSyntaxNode;
  mUnitName: string;
  mImplementation: Boolean;
begin
  Units := nil;
  Hidden := not InInterface(Decl);
  for mNameNode in NamesIn(Decl[0]) do
  begin
    mUnitName := '';
    mImplementation := False;
    if Assigned(Lookup.UnitOf) then
    begin
      mUnitName := Lookup.UnitOf(Declaring.Tree, Declaring.FileName, mNameNode, mImplementation);
    end;
    Hidden := Hidden or mImplementation;
    if (mUnitName <> '') and (IndexText(mUnitName, Units) < 0) then
    begin
      Units := Units + [mUnitName];
    end;
  end;
end;

/// <summary>Steht AOffset im Namen der Alias-Deklaration selbst?</summary>
function TInlining.IsDeclarationName(AOffset: Integer): Boolean;
begin
  Result := (AOffset >= Decl.StartOffset) and (AOffset < Decl.StartOffset + Length(Decl.Name));
end;

/// <summary>Lässt sich die Verwendung AUse ersetzen? Ohne Typnamen nimmt Delphi den Ausdruck nur in Deklarationen von
/// Feldern, Variablen, Konstanten und Typen an, nicht in Parametern, Ergebnissen, Properties, Typargumenten und
/// Ausdrücken.</summary>
function TInlining.Replaceable(AUse: TSyntaxNode; ATypePosition: Boolean): Boolean;
begin
  Result := (AUse <> nil) and (Named or ATypePosition and (AUse.Parent <> nil) and
    (AUse.Parent.Kind in cAnonymousContexts));
end;

/// <summary>Ersetzt die Verwendungen in ASource (AOwn: die Datei des Alias) durch den Ausdruck; Anfang der ersten
/// Stelle (im interface-Teil bevorzugt), -1 ohne.</summary>
function TInlining.ReplaceUses(const ASource: TTypeAliasSource; AOwn: Boolean; var AChange: TFileChange): Integer;
var
  mLines: TLineTable;
  mOffset, mStart, mStop: Integer;
  mUse: TSyntaxNode;
  mTypePosition: Boolean;
begin
  Result := -1;
  mLines := TLineTable.Build(ASource.Text);
  for mOffset in ASource.Offsets do
  begin
    if AOwn and IsDeclarationName(mOffset) then
    begin
      Continue;
    end;
    mUse := UseNode(ASource.Tree, mOffset, mTypePosition);
    if not Replaceable(mUse, mTypePosition) then
    begin
      Inc(Kept);
      Continue;
    end;
    mStart := mUse.StartOffset;
    mStop := mUse.EndOffset;
    if mUse.Kind = TSyntaxKind.TypeReference then
    begin
      mStop := mUse.StartOffset + Length(mUse.Name);
    end;
    AChange.Edits := AChange.Edits + [Edit(mLines, mStart, mStop, Target.TypeText)];
    PreviewLines := PreviewLines + [Where(ASource.FileName, mLines.PositionAt(mStart).Line)];
    Inc(Outcome.Places);
    if (Result < 0) or InInterface(mUse) and not InInterface(TSyntaxNodes.DeepestAt(ASource.Tree.Root, Result)) then
    begin
      Result := mStart;
    end;
  end;
end;

/// <summary>Fehlende uses für die Typen des Ausdrucks in ASource, vor AFirstSite; Grund, wenn eine sich nicht
/// ergänzen lässt.</summary>
function TInlining.UsesIssue(const ASource: TTypeAliasSource; AFirstSite: Integer; var AChange: TFileChange): string;
var
  mUnitName, mLineBreak: string;
  mUsesEdit: TTextEdit;
begin
  Result := '';
  mLineBreak := TTextLines.LineBreakOf(ASource.Text);
  for mUnitName in Units do
  begin
    if SameText(mUnitName, TPascalUses.OwnName(ASource.Tree.Tokens)) or
      TPascalUses.IsUsed(TPascalUses.UsedUnits(ASource.Tree.Tokens), mUnitName, nil) then
    begin
      Continue;
    end;
    if not TPascalUsesEdits.AddUnit(ASource.Tree.Tokens, AFirstSite, mUnitName, mLineBreak, mUsesEdit) then
    begin
      Exit(cTexts[TEditingTypeAliasText.UsesForCannotBeAdded].Fmt([ExtractFileName(ASource.FileName), mUnitName]));
    end;
    AChange.Edits := AChange.Edits + [mUsesEdit];
  end;
end;

/// <summary>Änderungen an ASource; andere Units behalten alle Verwendungen, wenn sie die Typen nicht sehen.</summary>
function TInlining.SourceIssue(const ASource: TTypeAliasSource): string;
var
  mOwn: Boolean;
  mChange: TFileChange;
  mFirstSite: Integer;
begin
  Result := '';
  mOwn := TPathKeys.Same(ASource.FileName, Declaring.FileName);
  if (ASource.Tree = nil) or (ASource.Offsets = nil) then
  begin
    Exit;
  end;
  if not mOwn and Hidden then
  begin
    Inc(Kept, Length(ASource.Offsets));
    Exit;
  end;
  mChange := FileChange(ASource);
  mFirstSite := ReplaceUses(ASource, mOwn, mChange);
  if not mOwn and (mFirstSite >= 0) then
  begin
    Result := UsesIssue(ASource, mFirstSite, mChange);
  end;
  if (Result = '') and (mChange.Edits <> nil) then
  begin
    Changes := Changes + [mChange];
  end;
end;

/// <summary>Index der Änderung an der Datei des Alias; legt sie an, wenn es sie noch nicht gibt.</summary>
function TInlining.OwnChangeIndex: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Changes) do
  begin
    if TPathKeys.Same(Changes[mIndex].FileName, Declaring.FileName) then
    begin
      Result := mIndex;
    end;
  end;
  if Result < 0 then
  begin
    Changes := Changes + [FileChange(Declaring)];
    Result := High(Changes);
  end;
end;

/// <summary>Entfernt den Alias, mit seinem type-Abschnitt, wenn er der einzige war.</summary>
procedure TInlining.RemoveAlias;
var
  mSection: TSyntaxNode;
  mStart, mStop, mIndex: Integer;
begin
  mSection := Decl.Parent;
  if (mSection <> nil) and (mSection.Kind = TSyntaxKind.TypeSection) and (mSection.ChildCount = 1) then
  begin
    mStart := Lines.LineStart(mSection.StartPos.Line);
    mStop := Lines.LineStart(mSection.EndPos.Line + 1);
  end
  else
  begin
    mStart := Lines.LineStart(Decl.StartPos.Line);
    mStop := Lines.LineStart(Decl.EndPos.Line + 1);
  end;
  if Decl.EndPos.Line + 1 >= Lines.LineCount then
  begin
    mStop := Length(Declaring.Text);
  end;
  mIndex := OwnChangeIndex;
  Changes[mIndex].Edits := Changes[mIndex].Edits + [Edit(Lines, mStart, mStop, '')];
end;

/// <summary>Ersetzt in ADeclaring und AOthers; ohne verbliebene Verwendung fällt der Alias weg. Grund, wenn uses
  /// fehlen oder keine Verwendung ersetzbar ist.</summary>
function TInlining.ChangesIssue(const AOthers: TArray<TTypeAliasSource>): string;
var
  mSources: TArray<TTypeAliasSource>;
  mSource: TTypeAliasSource;
begin
  mSources := TArray<TTypeAliasSource>.Create(Declaring) + AOthers;
  for mSource in mSources do
  begin
    Result := SourceIssue(mSource);
    if Result <> '' then
    begin
      Exit;
    end;
  end;
  if Kept = 0 then
  begin
    RemoveAlias;
  end
  else
  begin
    Outcome.Warnings := Outcome.Warnings + [cTexts[TEditingTypeAliasText.UsesKeepParameterResultProperty].Fmt([Kept,
      Target.Name])];
  end;
  Result := '';
  if (Outcome.Places = 0) and (Kept > 0) then
  begin
    Result := cTexts[TEditingTypeAliasText.NoUseOfCanBe].Fmt([Target.Name]);
  end
  else if Outcome.Places = 0 then
  begin
    Outcome.Warnings := Outcome.Warnings + [cTexts[TEditingTypeAliasText.IsNotUsedAnywhere].Fmt([Target.Name])];
  end;
end;

function TInlining.PreviewText(const AResult: TTypeAliasResult): string;
begin
  Result := cTexts[TEditingTypeAliasText.IsReplacedByPlacesIn].Fmt([Target.Name, Target.TypeText,
    AResult.Places, Length(AResult.Files)]);
  if Kept = 0 then
  begin
    Result := Result + cTexts[TEditingTypeAliasText.TheAliasIsRemoved].Text;
  end
  else
  begin
    Result := Result + '.';
  end;
  if PreviewLines <> nil then
  begin
    Result := Result + sLineBreak + string.Join(sLineBreak, PreviewLines);
  end;
end;

function InlineAliasCore(const ADeclaring: TTypeAliasSource; const AOthers: TArray<TTypeAliasSource>;
  const APosition: TTextPosition; const ALookup: TTypeAliasLookup; out AResult: TTypeAliasResult;
  out AReason: string): Boolean;
var
  mTarget: TInlineAliasTarget;
  mInlining: TInlining;
begin
  Result := False;
  AResult := Default(TTypeAliasResult);
  if not InlineTargetCore(ADeclaring.Text, ADeclaring.Tree, APosition, mTarget, AReason) then
  begin
    Exit;
  end;
  mInlining := TInlining.Create(ADeclaring, ALookup, mTarget);
  AReason := mInlining.ChangesIssue(AOthers);
  AResult := mInlining.Outcome;
  if (AReason = '') and Finish(mInlining.Changes, AResult, AReason) then
  begin
    AResult.Preview := mInlining.PreviewText(AResult);
    Result := True;
  end;
end;

end.
