/// <summary>Regel write-only-property: Property ohne read.</summary>
/// <remarks>
/// Regel write-only-property aus Rules.Internals.Builtin.Properties (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Properties.WriteOnlyProperty;

interface

uses
  System.SysUtils,
  Rules.Contract;

const
  cWriteOnlyPropertyRuleId = 'write-only-property';

type
  TWriteOnlyPropertyRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Properties.Shapes,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Derived,
  Atlas.Common.Semantics.Attributes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Properties.Shared,
  Atlas.Common.Severity.Contract;

/// <summary>Änderung der Klammertiefe rückwärts gelesen: +1 bei "]" und ")", -1 bei "[" und "(".</summary>
function BackwardDepthStep(const AToken: TPascalToken): Integer;
begin
  Result := 0;
  if AToken.IsSymbol(']') or AToken.IsSymbol(')') then
  begin
    Result := 1;
  end
  else if AToken.IsSymbol('[') or AToken.IsSymbol('(') then
  begin
    Result := -1;
  end;
end;

/// <summary>Text ohne Leerzeichen (Typvergleich).</summary>
function WithoutSpaces(const AText: string): string;
begin
  Result := StringReplace(AText, ' ', '', [rfReplaceAll]);
end;

type
  /// <summary>Ein Lauf von write-only-property über eine Datei.</summary>
  TWriteOnlyScan = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FCache: IRuleDerivedCache;
    FTokens: TArray<TPascalToken>;
    FAllowed: TArray<string>;
    FDeclarations: TArray<TSyntaxNode>;
    function IsAllowed(const AName: string): Boolean;
    /// <summary>Steht am Token AIndex der Name am Anfang eines Attributs (hinter "[" oder ",")?</summary>
    function StartsAttribute(AIndex: Integer): Boolean;
    /// <summary>Geht rückwärts über die Attributgruppe, die bei AIndex mit "]" endet; AIndex steht danach davor.
    /// True, wenn sie ein erlaubtes Attribut nennt.</summary>
    function AllowedInGroup(var AIndex: Integer): Boolean;
    /// <summary>Attribute direkt vor der Property ([Name], [A, B(1)], auch vor class property).</summary>
    function HasAllowedAttribute(AStart: Integer): Boolean;
    /// <summary>Typ (Klasse, Record, Objekt) der Property am Token AStart; nil ohne.</summary>
    function OwnerAt(AStart: Integer): TSyntaxNode;
    /// <summary>Ist AMember ein Feld F&lt;AName&gt; vom Typ ATypeText?</summary>
    function FieldMatches(AMember: TSyntaxNode; const AName, ATypeText: string): Boolean;
    /// <summary>Feld F&lt;Name&gt; mit gleichem Typ im Typ der Property.</summary>
    function FieldFor(AStart: Integer; const AName, ATypeText: string): Boolean;
    procedure CheckProperty(AStart: Integer);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TWriteOnlyScan }
constructor TWriteOnlyScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FCache := TRuleDerived.Open(AContext);
  FTokens := TRuleDerived.ActiveCodeTokens(FCache, AContext);
  FAllowed := TRuleOptions.Strings(AContext.Options, 'allowAttributes', nil);
end;

function TWriteOnlyScan.IsAllowed(const AName: string): Boolean;
var
  mPattern: string;
begin
  for mPattern in FAllowed do
  begin
    if SameText(TAttributes.ShortName(AName), TAttributes.ShortName(mPattern)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TWriteOnlyScan.StartsAttribute(AIndex: Integer): Boolean;
begin
  Result := (FTokens[AIndex].Kind = TPascalTokenKind.Identifier) and (AIndex > 0) and
    (FTokens[AIndex - 1].IsSymbol('[') or FTokens[AIndex - 1].IsSymbol(','));
end;

function TWriteOnlyScan.AllowedInGroup(var AIndex: Integer): Boolean;
var
  mDepth: Integer;
begin
  Result := False;
  mDepth := 0;
  while not Result and (AIndex >= 0) do
  begin
    mDepth := mDepth + BackwardDepthStep(FTokens[AIndex]);
    // Name am Anfang eines Attributs: hinter "[" oder "," auf Tiefe 1.
    Result := (mDepth = 1) and StartsAttribute(AIndex) and IsAllowed(FTokens[AIndex].Text);
    Dec(AIndex);
    if mDepth = 0 then
    begin
      Break;
    end;
  end;
end;

function TWriteOnlyScan.HasAllowedAttribute(AStart: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  mIndex := AStart - 1;
  if (mIndex >= 0) and IsWord(FTokens[mIndex], 'class') then
  begin
    Dec(mIndex);
  end;
  while not Result and (mIndex >= 0) and FTokens[mIndex].IsSymbol(']') do
  begin
    Result := AllowedInGroup(mIndex);
  end;
end;

function TWriteOnlyScan.OwnerAt(AStart: Integer): TSyntaxNode;
var
  mDeclaration: TSyntaxNode;
begin
  Result := nil;
  for mDeclaration in FDeclarations do
  begin
    if (mDeclaration.StartOffset <= FTokens[AStart].Offset) and (mDeclaration.EndOffset > FTokens[AStart].Offset) then
    begin
      Result := mDeclaration.Parent;
    end;
  end;
  if (Result <> nil) and not (Result.Kind in [TSyntaxKind.ClassType, TSyntaxKind.RecordType,
    TSyntaxKind.ObjectType]) then
  begin
    Result := nil;
  end;
end;

function TWriteOnlyScan.FieldMatches(AMember: TSyntaxNode; const AName, ATypeText: string): Boolean;
var
  mName, mTypeText: string;
begin
  Result := False;
  if (AMember.Kind <> TSyntaxKind.Field) or (AMember.ChildCount = 0) then
  begin
    Exit;
  end;
  mTypeText := Trim(Copy(FContext.Text, AMember[0].StartOffset + 1, AMember[0].EndOffset - AMember[0].StartOffset));
  for mName in AMember.Name.Split([',']) do
  begin
    if SameText(Trim(mName), 'F' + AName) and SameText(WithoutSpaces(mTypeText), WithoutSpaces(ATypeText)) then
    begin
      Exit(True);
    end;
  end;
end;

function TWriteOnlyScan.FieldFor(AStart: Integer; const AName, ATypeText: string): Boolean;
var
  mOwner: TSyntaxNode;
  mIndex: Integer;
begin
  Result := False;
  mOwner := OwnerAt(AStart);
  if mOwner = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mOwner.ChildCount - 1 do
  begin
    if FieldMatches(mOwner[mIndex], AName, ATypeText) then
    begin
      Exit(True);
    end;
  end;
end;

procedure TWriteOnlyScan.CheckProperty(AStart: Integer);
var
  mShape: TPropertyShape;
  mAccessor, mWriter: TPropertyAccessor;
  mHasRead, mHasWrite: Boolean;
  mName: string;
  mFixes: TArray<TRuleFix>;
  mAt: TTextPosition;
begin
  // Ohne Typ wird eine geerbte Property neu veröffentlicht; ihr read kommt vom Vorfahren.
  if not ParseProperty(FContext.Text, FTokens, AStart, mShape) or (mShape.TypeText = '') then
  begin
    Exit;
  end;
  mHasRead := False;
  mHasWrite := False;
  mWriter := Default(TPropertyAccessor);
  for mAccessor in mShape.Accessors do
  begin
    if mAccessor.IsWrite then
    begin
      mHasWrite := True;
      mWriter := mAccessor;
    end
    else
    begin
      mHasRead := True;
    end;
  end;
  if mHasRead or not mHasWrite or HasAllowedAttribute(AStart) then
  begin
    Exit;
  end;
  mName := FTokens[AStart + 1].Text;
  mFixes := nil;
  if FieldFor(AStart, mName, mShape.TypeText) then
  begin
    // Vor dem Wort write einfügen.
    mAt := FTokens[mWriter.First - 1].StartPos;
    mFixes := [TRuleFix.Create(cTexts[TPropertiesText.AddRead].Fmt([mName]),
      [TTextEdit.Create(TTextRange.Create(mAt, mAt), Format('read F%s ', [mName]))])];
  end;
  FReport.Add(TTextRange.Create(FTokens[AStart + 1].StartPos, FTokens[AStart + 1].EndPos),
    cTexts[TPropertiesText.NoRead].Fmt([mName]), TRuleConfidence.High, mFixes);
end;

procedure TWriteOnlyScan.Run;
var
  mIndex: Integer;
  mFound: TArray<TSyntaxNode>;
begin
  mFound := nil;
  FContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      if ANode.Kind = TSyntaxKind.PropertyDecl then
      begin
        mFound := mFound + [ANode];
      end;
      Result := True;
    end);
  FDeclarations := mFound;
  for mIndex := 0 to High(FTokens) - 1 do
  begin
    if IsWord(FTokens[mIndex], 'property') then
    begin
      CheckProperty(mIndex);
    end;
  end;
end;

{ TWriteOnlyPropertyRule }
function TWriteOnlyPropertyRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cWriteOnlyPropertyRuleId, TRuleSeverity.Hint,
    cTexts[TPropertiesText.WriteOnlyTitle].Text);
end;

procedure TWriteOnlyPropertyRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TWriteOnlyScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TWriteOnlyScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
