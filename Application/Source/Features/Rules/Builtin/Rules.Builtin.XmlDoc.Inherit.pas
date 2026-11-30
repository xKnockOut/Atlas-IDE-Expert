unit Rules.Builtin.XmlDoc.Inherit;

// xmldoc-inheritdoc (#2427, Gruppe Stil und Metriken): Ein ///-Block an einer
// Überschreibung (override, Property ohne Typ), an einer Methode, die eine
// Interface-Methode umsetzt, oder an einem Typ mit Vorfahrtyp wiederholt die
// Doku des Vorfahren. Mit <inheritdoc/> zeigt der Hover denselben Text und
// bleibt gleich, wenn sich die Vorlage ändert.
//
// Den Vorfahren bestimmt TDocLoader.InheritedDoc wie die Auflösung von
// <inheritdoc/> im Hover: überschriebenes Mitglied im nächsten Vorfahren, sonst
// implementierte Interfaces; ohne override nur Interfaces. Gemeldet wird, wenn
// eigener Block und Vorfahr dieselben Abschnitte haben und jeder inhaltlich
// gleich ist (Leerraum egal). Mit partial auch, wenn nur einige gleich sind;
// die Korrektur ersetzt dann die gleichen Abschnitte durch <inheritdoc/>.
// Überladungen, Vorfahren ohne Quelltext und Blöcke mit <inheritdoc/> bleiben
// still: lieber übersehen als falsch melden.

interface

uses
  Rules.Contract,
  Rules.Registry;

const
  cXmlDocInheritRuleId = 'xmldoc-inheritdoc';

type
  TXmlDocInheritRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

procedure RegisterXmlDocInheritRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.XmlDoc,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.DocLoader,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Atlas.Text.Lines,
  Rules.Builtin.XmlDoc.Blocks,
  Rules.Builtin.XmlDoc.Scanner,
  Rules.Derived,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TXmlDocInheritText = (Title, Repeats, RepeatsSections, ReplaceBlock, ReplaceSections);

const
  cTexts: array[TXmlDocInheritText] of TAtlasText = (
    (De: 'XMLDoc wiederholt die Doku des Vorfahren'; En: 'XMLDoc repeats the documentation of the ancestor'),
    (De: 'Die Doku von %s wiederholt die von %s. Mit <inheritdoc/> bleibt sie gleich, wenn sich die Vorlage ändert.';
     En: 'The documentation of %s repeats that of %s. With <inheritdoc/> it stays the same when the original ' +
       'changes.'),
    (De: 'Die Doku von %s wiederholt Abschnitte von %s (%s). Mit <inheritdoc/> bleiben sie gleich, wenn sich die ' +
       'Vorlage ändert.';
     En: 'The documentation of %s repeats sections of %s (%s). With <inheritdoc/> they stay the same when the ' +
       'original changes.'),
    (De: 'Doku durch <inheritdoc/> ersetzen'; En: 'Replace the documentation with <inheritdoc/>'),
    (De: 'Gleiche Abschnitte durch <inheritdoc/> ersetzen'; En: 'Replace equal sections with <inheritdoc/>'));

{$SCOPEDENUMS OFF}

type
  TXmlDocInheritCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCache: IRuleDerivedCache;
    FTokens: TArray<TPascalToken>;
    FLines: TArray<string>;
    FLineBreak: string;
    FPartial: Boolean;
    FDeclarations: TDictionary<Integer, TSyntaxNode>;
    FResolver: TNameResolver;
    FUnit: TUnitIndex;
    FLoader: TDocLoader;
    /// <summary>Text einer Datei für den Loader: die geprüfte aus dem Kontext, andere über ReadFile.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function DeclarationAfter(const ABlock: TDocBlock): TSyntaxNode;
    /// <summary>Doku, die &lt;inheritdoc/&gt; an ADeclaration erben würde; False ohne (oder bei Überladungen).
    /// </summary>
    function BaseOf(ADeclaration: TSyntaxNode; out ABase: TXmlDoc; out ASourceName: string): Boolean;
    function DeclarationRange(ANode: TSyntaxNode): TTextRange;
    /// <summary>Ganzen Block durch eine Zeile &lt;inheritdoc/&gt; ersetzen.</summary>
    function BlockFix(const ABlock: TDocBlock): TRuleFix;
    /// <summary>Abschnitte AEqual (Indizes in AOwn) entfernen und &lt;inheritdoc/&gt; voranstellen; False, wenn
    /// ein Abschnitt seine Zeilen nicht allein füllt.</summary>
    function SectionsFix(const ABlock: TDocBlock; const AOwn: TXmlDoc; const AEqual: TArray<Integer>;
      out AFix: TRuleFix): Boolean;
    procedure CheckBlock(const ABlock: TDocBlock);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

/// <summary>Leerraum zusammengefasst und außen entfernt.</summary>
function Normalized(const AText: string): string;
var
  mChar: Char;
  mSpace: Boolean;
begin
  Result := '';
  mSpace := False;
  for mChar in AText do
  begin
    if CharInSet(mChar, [' ', #9, #10, #13]) then
    begin
      mSpace := Result <> '';
      Continue;
    end;
    if mSpace then
    begin
      Result := Result + ' ';
      mSpace := False;
    end;
    Result := Result + mChar;
  end;
end;

function IsNamedKind(AKind: TXmlDocSectionKind): Boolean;
begin
  Result := AKind in [TXmlDocSectionKind.Param, TXmlDocSectionKind.TypeParam, TXmlDocSectionKind.Exception];
end;

/// <summary>Abschnitt zu ASection in ADoc (bei Parametern und Exceptions gleichen Namens); -1 ohne.</summary>
function Counterpart(const ADoc: TXmlDoc; const ASection: TXmlDocSection): Integer;
begin
  if IsNamedKind(ASection.Kind) then
  begin
    Result := ADoc.IndexOf(ASection.Kind, ASection.Name);
  end
  else
  begin
    Result := ADoc.IndexOf(ASection.Kind);
  end;
end;

/// <summary>Indizes der Abschnitte von AOwn, die in ABase inhaltlich gleich vorkommen.</summary>
function EqualSections(const AOwn, ABase: TXmlDoc): TArray<Integer>;
var
  mIndex, mOther: Integer;
begin
  Result := nil;
  for mIndex := 0 to High(AOwn.Sections) do
  begin
    mOther := Counterpart(ABase, AOwn.Sections[mIndex]);
    if (mOther >= 0) and (Normalized(AOwn.Sections[mIndex].Text) = Normalized(ABase.Sections[mOther].Text)) then
    begin
      Result := Result + [mIndex];
    end;
  end;
end;

function SectionLabel(const ASection: TXmlDocSection): string;
begin
  Result := TXmlDoc.SectionName(ASection.Kind);
  if IsNamedKind(ASection.Kind) and (ASection.Name <> '') then
  begin
    Result := Result + ' ' + ASection.Name;
  end;
end;

function SectionLabels(const ADoc: TXmlDoc; const AIndices: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex in AIndices do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + SectionLabel(ADoc.Sections[mIndex]);
  end;
end;

/// <summary>Abschnitt, den das Element der obersten Ebene AElement bildet; False bei anderem Tag.</summary>
function ElementSection(const AElement: TDocElement; out AKind: TXmlDocSectionKind; out AName: string): Boolean;
var
  mAttribute: TDocAttribute;
begin
  Result := (AElement.Depth = 0) and TXmlDoc.TryParseSectionName(LowerCase(AElement.Name), AKind);
  AName := '';
  if not Result then
  begin
    Exit;
  end;
  if (AKind = TXmlDocSectionKind.Exception) and AElement.Attribute('cref', mAttribute) then
  begin
    AName := TXmlDoc.NormalizeCref(mAttribute.Value);
  end
  else if IsNamedKind(AKind) and AElement.Attribute('name', mAttribute) then
  begin
    AName := Trim(mAttribute.Value);
  end;
end;

/// <summary>Gehört das Element zu einem der Abschnitte AEqual von AOwn?</summary>
function IsEqualElement(const AElement: TDocElement; const AOwn: TXmlDoc; const AEqual: TArray<Integer>): Boolean;
var
  mKind: TXmlDocSectionKind;
  mName: string;
  mIndex: Integer;
begin
  Result := False;
  if not ElementSection(AElement, mKind, mName) then
  begin
    Exit;
  end;
  for mIndex in AEqual do
  begin
    if (AOwn.Sections[mIndex].Kind = mKind) and (not IsNamedKind(mKind) or
      SameText(AOwn.Sections[mIndex].Name, mName)) then
    begin
      Exit(True);
    end;
  end;
end;

{ TXmlDocInheritCheck }

constructor TXmlDocInheritCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FCache := TRuleDerived.Open(AContext);
  FTokens := AContext.Tree.Tokens;
  FLines := TTextLines.SplitLines(AContext.Text);
  FLineBreak := TTextLines.LineBreakOf(AContext.Text);
  FPartial := TRuleOptions.Bool(AContext.Options, 'partial', False);
  FDeclarations := TDictionary<Integer, TSyntaxNode>.Create;
end;

destructor TXmlDocInheritCheck.Destroy;
begin
  FLoader.Free;
  FDeclarations.Free;
  inherited;
end;

function TXmlDocInheritCheck.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mData: TBytes;
begin
  AText := '';
  if SameText(AFileName, FContext.ResolverFileName) then
  begin
    AText := FContext.Text;
    Exit(True);
  end;
  Result := Assigned(FContext.ReadFile) and FContext.ReadFile(AFileName, mData);
  if not Result then
  begin
    Exit;
  end;
  try
    AText := TEncoding.UTF8.GetString(mData);
  except
    // Kein UTF-8 (Delphi wirft EEncodingError): Datei ohne Doku lesen wäre geraten.
    on EEncodingError do
    begin
      Result := False;
    end;
  end;
end;

function TXmlDocInheritCheck.DeclarationAfter(const ABlock: TDocBlock): TSyntaxNode;
var
  mToken: Integer;
begin
  Result := nil;
  mToken := DeclarationToken(FTokens, ABlock.LastToken);
  if mToken >= 0 then
  begin
    FDeclarations.TryGetValue(FTokens[mToken].Offset, Result);
  end;
end;

function TXmlDocInheritCheck.BaseOf(ADeclaration: TSyntaxNode; out ABase: TXmlDoc; out ASourceName: string): Boolean;
var
  mOwner, mOwn, mSource: TResolvedSymbol;
  mName: string;
  mClassBases: Boolean;
begin
  Result := False;
  ABase := Default(TXmlDoc);
  ASourceName := '';
  // Rümpfe im implementation-Teil (TFoo.Bar) dokumentiert die Deklaration.
  if Pos('.', ADeclaration.Name) > 0 then
  begin
    Exit;
  end;
  if ADeclaration.Kind = TSyntaxKind.TypeDecl then
  begin
    // Nur Typen mit Vorfahren; Aliase und Aufzählungen erben keine Doku.
    if (ADeclaration.FindChild(TSyntaxKind.ClassType) = nil) and
      (ADeclaration.FindChild(TSyntaxKind.InterfaceType) = nil) and
      (ADeclaration.FindChild(TSyntaxKind.ObjectType) = nil) then
    begin
      Exit;
    end;
    mName := '';
    mClassBases := True;
  end
  else
  begin
    mName := ADeclaration.Name;
    // Property ohne Typ veröffentlicht eine geerbte neu.
    mClassBases := Overrides(ADeclaration) or ((ADeclaration.Kind = TSyntaxKind.PropertyDecl) and
      (ADeclaration.FindChild(TSyntaxKind.TypeReference) = nil));
  end;
  if (ContainerOf(ADeclaration) = '') or not FResolver.ResolveTypeFrom(FUnit, ContainerOf(ADeclaration), mOwner) then
  begin
    Exit;
  end;
  if (mName <> '') and (not FResolver.DeclaredMember(mOwner, mName, mOwn) or (Length(mOwn.Overloads) > 0)) then
  begin
    Exit;
  end;
  ABase := FLoader.InheritedDoc(mOwner, mName, mClassBases, mSource);
  Result := not ABase.IsEmpty and (Length(mSource.Overloads) = 0);
  if mSource.Container <> '' then
  begin
    ASourceName := mSource.Container + '.' + mSource.Name;
  end
  else
  begin
    ASourceName := mSource.Name;
  end;
end;

function TXmlDocInheritCheck.DeclarationRange(ANode: TSyntaxNode): TTextRange;
var
  mFirst, mLast: Integer;
begin
  mFirst := TokenExactly(FTokens, ANode.StartOffset);
  if (mFirst >= 0) and NameRange(FTokens, mFirst, mFirst, mLast) then
  begin
    Result := TTextRange.Create(FTokens[mFirst].StartPos, FTokens[mLast].EndPos);
  end
  else
  begin
    Result := TTextRange.Create(ANode.StartPos, ANode.StartPos);
  end;
end;

function TXmlDocInheritCheck.BlockFix(const ABlock: TDocBlock): TRuleFix;
begin
  Result := TRuleFix.Create(cTexts[TXmlDocInheritText.ReplaceBlock].Text, [TTextEdit.Create(TTextRange.Create(
    ABlock.Lines[0], 0, ABlock.Lines[High(ABlock.Lines)] + 1, 0), ABlock.Indent + '/// <inheritdoc/>' + FLineBreak)]);
end;

function TXmlDocInheritCheck.SectionsFix(const ABlock: TDocBlock; const AOwn: TXmlDoc;
  const AEqual: TArray<Integer>; out AFix: TRuleFix): Boolean;
var
  mScanner: TDocScanner;
  mElement: TDocElement;
  mRemoved: TArray<Boolean>;
  mRow: Integer;
  mText: string;
begin
  SetLength(mRemoved, Length(ABlock.Lines));
  mScanner := TDocScanner.Create(ABlock.Xml);
  try
    mScanner.Scan;
    if mScanner.Broken then
    begin
      Exit(False);
    end;
    for mElement in mScanner.Elements do
    begin
      if not IsEqualElement(mElement, AOwn, AEqual) then
      begin
        Continue;
      end;
      if not ABlock.OwnsLines(mElement.Start, mElement.Stop) then
      begin
        Exit(False);
      end;
      for mRow := ABlock.RowOf(mElement.Start) to ABlock.RowOf(mElement.Stop) do
      begin
        mRemoved[mRow] := True;
      end;
    end;
  finally
    mScanner.Free;
  end;
  mText := ABlock.Indent + '/// <inheritdoc/>' + FLineBreak;
  for mRow := 0 to High(ABlock.Lines) do
  begin
    if not mRemoved[mRow] then
    begin
      mText := mText + FLines[ABlock.Lines[mRow]] + FLineBreak;
    end;
  end;
  AFix := TRuleFix.Create(cTexts[TXmlDocInheritText.ReplaceSections].Text, [TTextEdit.Create(TTextRange.Create(
    ABlock.Lines[0], 0, ABlock.Lines[High(ABlock.Lines)] + 1, 0), mText)]);
  Result := True;
end;

procedure TXmlDocInheritCheck.CheckBlock(const ABlock: TDocBlock);
var
  mDeclaration: TSyntaxNode;
  mOwn, mBase: TXmlDoc;
  mSourceName: string;
  mEqual: TArray<Integer>;
  mFix: TRuleFix;
begin
  mDeclaration := DeclarationAfter(ABlock);
  if (mDeclaration = nil) or not (mDeclaration.Kind in [TSyntaxKind.RoutineHeader, TSyntaxKind.PropertyDecl,
    TSyntaxKind.TypeDecl]) then
  begin
    Exit;
  end;
  mOwn := TXmlDoc.Parse(ABlock.Xml);
  if mOwn.InheritDoc or (Length(mOwn.Sections) = 0) or not BaseOf(mDeclaration, mBase, mSourceName) then
  begin
    Exit;
  end;
  mEqual := EqualSections(mOwn, mBase);
  if (Length(mEqual) = Length(mOwn.Sections)) and (Length(mBase.Sections) = Length(mOwn.Sections)) then
  begin
    FReport.Add(DeclarationRange(mDeclaration), cTexts[TXmlDocInheritText.Repeats].Fmt([mDeclaration.Name,
      mSourceName]), [BlockFix(ABlock)]);
  end
  else if FPartial and (Length(mEqual) > 0) then
  begin
    if SectionsFix(ABlock, mOwn, mEqual, mFix) then
    begin
      FReport.Add(DeclarationRange(mDeclaration), cTexts[TXmlDocInheritText.RepeatsSections].Fmt(
        [mDeclaration.Name, mSourceName, SectionLabels(mOwn, mEqual)]), [mFix]);
    end
    else
    begin
      FReport.Add(DeclarationRange(mDeclaration), cTexts[TXmlDocInheritText.RepeatsSections].Fmt(
        [mDeclaration.Name, mSourceName, SectionLabels(mOwn, mEqual)]));
    end;
  end;
end;

procedure TXmlDocInheritCheck.Run;
var
  mBlock: TDocBlock;
begin
  if FContext.Index = nil then
  begin
    Exit;
  end;
  CollectDeclarations(FContext.Tree.Root, FDeclarations);
  FResolver := TRuleDerived.Resolver(FCache, FContext);
  // Mit Dateinamen: Der Loader liest die Doku der eigenen Unit über ReadText.
  FResolver.PinTree(FContext.Tree, FContext.ResolverFileName);
  try
    FUnit := FResolver.ExtractedUnit(FContext.Tree, FContext.ResolverFileName);
    FLoader := TDocLoader.Create(FResolver, ReadText);
    for mBlock in DocBlocks(FTokens, FLines) do
    begin
      CheckBlock(mBlock);
    end;
  finally
    FResolver.UnpinTree;
  end;
end;

{ TXmlDocInheritRule }

function TXmlDocInheritRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cXmlDocInheritRuleId, TRuleSeverity.Hint, cTexts[TXmlDocInheritText.Title].Text);
end;

procedure TXmlDocInheritRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TXmlDocInheritCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TXmlDocInheritCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

procedure RegisterXmlDocInheritRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TXmlDocInheritRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.XmlDoc.Inherit', cTexts);

end.
