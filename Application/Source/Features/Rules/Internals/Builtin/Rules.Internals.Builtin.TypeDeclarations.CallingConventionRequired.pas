/// <summary>Regel calling-convention-required: Aufrufkonvention passt nicht.</summary>
/// <remarks>
/// Regel calling-convention-required aus Rules.Internals.Builtin.TypeDeclarations (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypeDeclarations.CallingConventionRequired;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.General;

const
  cCallingConventionRequiredRuleId = 'calling-convention-required';

type
  TCallingConventionRequiredRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.TypeDeclarations.Scan,
  Rules.Internals.Builtin.TypeDeclarations.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypeDeclarations.Shared,
  Atlas.Common.Severity.Contract;

{ TCallingConventionRequiredRule }
function TCallingConventionRequiredRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCallingConventionRequiredRuleId, TRuleSeverity.Error,
    cTexts[TTypeDeclarationsText.ConventionTitle].Text);
end;

type
  /// <summary>Ein Lauf von TCallingConventionRequiredRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TCallingConventionRequiredScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FScan: TDeclarationScan;
    function Directive(AHeader: TSyntaxNode; const AName: string): TSyntaxNode;
    function Convention(AHeader: TSyntaxNode): TSyntaxNode;
    function Keyword(AHeader: TSyntaxNode): string;
    function RemoveFix(const AClassName: string; AHeader, AConvention: TSyntaxNode): TArray<TRuleFix>;
    procedure CheckConstructor(AHeader: TSyntaxNode; const AClassName: string);
    function AccessorHeader(AType, AProperty: TSyntaxNode; AClause: Integer; out AArgument: Integer): TSyntaxNode;
    procedure CheckPublishedProperty(AType, AProperty: TSyntaxNode; const AClassName: string);
    procedure CheckClass(AType: TSyntaxNode; const AClassName: string);
    procedure CheckVarargs(AHeader: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode; const AOwner: string);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TCallingConventionRequiredScan }
constructor TCallingConventionRequiredScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TCallingConventionRequiredScan.Directive(AHeader: TSyntaxNode; const AName: string): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AHeader.ChildCount - 1 do
  begin
    if (AHeader[mIndex].Kind = TSyntaxKind.Directive) and SameText(AHeader[mIndex].Name, AName) then
    begin
      Exit(AHeader[mIndex]);
    end;
  end;
end;

function TCallingConventionRequiredScan.Convention(AHeader: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AHeader.ChildCount - 1 do
  begin
    if (AHeader[mIndex].Kind = TSyntaxKind.Directive) and MatchText(AHeader[mIndex].Name, cForeignConventions) then
    begin
      Exit(AHeader[mIndex]);
    end;
  end;
end;

function TCallingConventionRequiredScan.Keyword(AHeader: TSyntaxNode): string;
var
  mIndex: Integer;
begin
  mIndex := NextCode(FScan.Tokens, FScan.FirstToken(AHeader));
  Result := '';
  if mIndex < Length(FScan.Tokens) then
  begin
    Result := LowerCase(FScan.Tokens[mIndex].Text);
  end;
end;

/// <summary>Korrektur: Konvention an AHeader und am Rumpf der Datei entfernen.</summary>
function TCallingConventionRequiredScan.RemoveFix(const AClassName: string; AHeader,
  AConvention: TSyntaxNode): TArray<TRuleFix>;
var
  mEdits: TArray<TTextEdit>;
  mBody, mOther: TSyntaxNode;
begin
  mEdits := [FScan.DirectiveRemoval(AConvention)];
  mBody := MethodBody(FContext.Tree, AClassName, AHeader.Name);
  if mBody <> nil then
  begin
    mBody := mBody.FindChild(TSyntaxKind.RoutineHeader);
  end;
  if mBody <> nil then
  begin
    mOther := Directive(mBody, AConvention.Name);
    if mOther <> nil then
    begin
      mEdits := mEdits + [FScan.DirectiveRemoval(mOther)];
    end;
  end;
  Result := [TRuleFix.Create(cTexts[TTypeDeclarationsText.RemoveName].Fmt([AConvention.Name]), mEdits)];
end;

// Konstruktoren und Destruktoren mit fremder Konvention: E2236.
procedure TCallingConventionRequiredScan.CheckConstructor(AHeader: TSyntaxNode; const AClassName: string);
var
  mFound: TSyntaxNode;
begin
  mFound := Convention(AHeader);
  if mFound <> nil then
  begin
    FReport.Add(FScan.FirstRange(mFound), cTexts[TTypeDeclarationsText.CtorRegister].Fmt([mFound.Name]),
      TRuleConfidence.High, RemoveFix(AClassName, AHeader, mFound));
  end;
end;

/// <summary>Methodenkopf hinter der Klausel read/write AClause einer Property von AType, nil ohne.</summary>
function TCallingConventionRequiredScan.AccessorHeader(AType, AProperty: TSyntaxNode; AClause: Integer;
  out AArgument: Integer): TSyntaxNode;
begin
  Result := nil;
  AArgument := FScan.ClauseArgument(AProperty, AClause);
  if MatchText(FScan.Tokens[AClause].Text, ['read', 'write']) and (AArgument < FScan.ClauseEnd(AProperty)) and
    (FScan.Tokens[AArgument].Kind = TPascalTokenKind.Identifier) then
  begin
    Result := UniqueMethodHeader(AType, FScan.Tokens[AArgument].Text);
  end;
end;

// Getter und Setter einer published-Property mit fremder Konvention: E2270.
procedure TCallingConventionRequiredScan.CheckPublishedProperty(AType, AProperty: TSyntaxNode;
  const AClassName: string);
var
  mClause, mArgument: Integer;
  mHeader, mFound: TSyntaxNode;
  mKind: string;
begin
  for mClause in FScan.ClauseWords(AProperty) do
  begin
    mHeader := AccessorHeader(AType, AProperty, mClause, mArgument);
    mFound := nil;
    if mHeader <> nil then
    begin
      mFound := Convention(mHeader);
    end;
    if mFound = nil then
    begin
      Continue;
    end;
    mKind := 'Setter';
    if SameText(FScan.Tokens[mClause].Text, 'read') then
    begin
      mKind := 'Getter';
    end;
    FReport.Add(FScan.TokenRange(mArgument), cTexts[TTypeDeclarationsText.PublishedRegister].Fmt([mKind,
      FScan.Tokens[mArgument].Text, AProperty.Name, mFound.Name]),
      TRuleConfidence.High, RemoveFix(AClassName, mHeader, mFound));
  end;
end;

procedure TCallingConventionRequiredScan.CheckClass(AType: TSyntaxNode; const AClassName: string);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mPublished: Boolean;
begin
  mPublished := False;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if mChild.Kind = TSyntaxKind.Visibility then
    begin
      mPublished := mChild.Name = 'published';
    end
    else if not FScan.Unconditional(mChild) then
    begin
      Continue;
    end
    else if (mChild.Kind = TSyntaxKind.RoutineHeader) and MatchText(Keyword(mChild), ['constructor', 'destructor']) then
    begin
      CheckConstructor(mChild, AClassName);
    end
    else if (mChild.Kind = TSyntaxKind.PropertyDecl) and mPublished then
    begin
      CheckPublishedProperty(AType, mChild, AClassName);
    end;
  end;
end;

procedure TCallingConventionRequiredScan.CheckVarargs(AHeader: TSyntaxNode);
var
  mVarargs, mFound: TSyntaxNode;
  mCode: string;
  mEdit: TTextEdit;
  mPosition: TTextPosition;
begin
  mVarargs := Directive(AHeader, 'varargs');
  if (mVarargs = nil) or not FScan.Unconditional(AHeader) then
  begin
    Exit;
  end;
  // Ohne external: dcc meldet E2277 unter Win32 auch mit cdecl; Win64 übersetzt es (Cm.E2277, #1380).
  if Directive(AHeader, 'external') = nil then
  begin
    if FContext.Tree.Platform = 'Win32' then
    begin
      FReport.Add(FScan.FirstRange(mVarargs), cTexts[TTypeDeclarationsText.VarargsWin32].Text, TRuleConfidence.High);
    end;
    Exit;
  end;
  if Directive(AHeader, 'cdecl') <> nil then
  begin
    Exit;
  end;
  mCode := 'E2277';
  mFound := Convention(AHeader);
  if mFound = nil then
  begin
    mFound := Directive(AHeader, 'register');
  end;
  if mFound <> nil then
  begin
    mEdit := TTextEdit.Create(FScan.FirstRange(mFound), 'cdecl');
  end
  else
  begin
    mPosition := FScan.FirstRange(mVarargs).StartPos;
    mEdit := TTextEdit.Create(TTextRange.Create(mPosition, mPosition), 'cdecl; ');
  end;
  FReport.Add(FScan.FirstRange(mVarargs), cTexts[TTypeDeclarationsText.VarargsCdecl].Fmt([mCode]),
    TRuleConfidence.High, [TRuleFix.Create(cTexts[TTypeDeclarationsText.SetCdecl].Text, [mEdit])]);
end;

// Iterativ (tiefe Bäume sprengen den Stapel nicht).
procedure TCallingConventionRequiredScan.Visit(ARoot: TSyntaxNode; const AOwner: string);
var
  mPending: TStack<TSyntaxNode>;
  mPendingOwner: TStack<string>;
  mNode: TSyntaxNode;
  mIndex: Integer;
  mName: string;
begin
  mPending := TStack<TSyntaxNode>.Create;
  mPendingOwner := TStack<string>.Create;
  try
    mPending.Push(ARoot);
    mPendingOwner.Push(AOwner);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      mName := NestedTypeName(mPendingOwner.Pop, mNode);
      if mNode.Kind = TSyntaxKind.ClassType then
      begin
        CheckClass(mNode, mName);
      end;
      if mNode.Kind = TSyntaxKind.RoutineHeader then
      begin
        CheckVarargs(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].Kind in cDeclarationKinds + [TSyntaxKind.RoutineDecl, TSyntaxKind.RoutineHeader,
          TSyntaxKind.RecordType, TSyntaxKind.ObjectType, TSyntaxKind.HelperType] then
        begin
          mPending.Push(mNode[mIndex]);
          mPendingOwner.Push(mName);
        end;
      end;
    end;
  finally
    mPendingOwner.Free;
    mPending.Free;
  end;
end;

procedure TCallingConventionRequiredScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FScan := TDeclarationScan.Create(FContext);
  try
    Visit(FContext.Tree.Root, '');
  finally
    FScan.Free;
  end;
end;

procedure TCallingConventionRequiredRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCallingConventionRequiredScan;
begin
  mScan := TCallingConventionRequiredScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
