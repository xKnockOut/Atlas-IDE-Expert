/// <summary>Regel dispinterface-invalid: dispinterface-Deklaration unzulässig.</summary>
/// <remarks>
/// Regel dispinterface-invalid aus Rules.Internals.Builtin.TypeDeclarations (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.TypeDeclarations.DispinterfaceInvalid;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.General;

const
  cDispinterfaceInvalidRuleId = 'dispinterface-invalid';

type
  TDispinterfaceInvalidRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Index.Contract,
  Atlas.Text.Lines,
  Rules.Internals.Builtin.TypeDeclarations.Scan,
  Rules.Internals.Builtin.TypeDeclarations.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.TypeDeclarations.Shared,
  Atlas.Common.Severity.Contract;

const
  // Direktiven, die an Methoden eines dispinterface sicher nicht erlaubt sind (E2230). Erlaubt sind dispid und die
  // Hinweise; overload und übrige Wörter bleiben ungeprüft still (#1328: nie strenger als dcc).
  cDispForbiddenDirectives: array[0..15] of string = ('register', 'pascal', 'cdecl', 'stdcall', 'safecall', 'winapi',
    'virtual', 'dynamic', 'abstract', 'override', 'reintroduce', 'message', 'static', 'final', 'inline', 'varargs');

{ TDispinterfaceInvalidRule }
function TDispinterfaceInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDispinterfaceInvalidRuleId, TRuleSeverity.Error,
    cTexts[TTypeDeclarationsText.DispTitle].Text);
end;

type
  /// <summary>Ein Lauf von TDispinterfaceInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame Zustand der
  /// Prüfschritte.</summary>
  TDispinterfaceInvalidScan = class
  private
    /// <summary>Geprüfte Datei mit Baum, Text und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Befunde entgegen.</summary>
    FReport: IRuleReport;
    /// <summary>Token und Bedingungen der Deklarationen der Datei.</summary>
    FScan: TDeclarationScan;
    /// <summary>Vorfahr in Klammern (E2228) und fehlende GUID (E2229). AKeyword ist das Token dispinterface.</summary>
    procedure CheckHeader(ADeclaration: TSyntaxNode; AKeyword: Integer);
    /// <summary>Direktiven an Methoden eines dispinterface: E2230.</summary>
    procedure CheckMethod(AHeader: TSyntaxNode);
    /// <summary>read und write an Properties eines dispinterface: E2231.</summary>
    procedure CheckProperty(AProperty: TSyntaxNode);
    /// <summary>Prüft Methoden und Properties des Rumpfs AType, soweit sie unbedingt übersetzt werden.</summary>
    procedure CheckMembers(AType: TSyntaxNode);
    /// <summary>Prüft die Typdeklaration ADecl, wenn sie ein dispinterface ist.</summary>
    procedure CheckDecl(ADecl: TSyntaxNode);
    /// <summary>Prüft alle Typdeklarationen ab ARoot; iterativ (tiefe Bäume sprengen den Stapel nicht).</summary>
    procedure Visit(ARoot: TSyntaxNode);
  public
    /// <summary>Übernimmt die Eingaben und legt die Hilfsobjekte an.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Gibt die eigenen Hilfsobjekte frei.</summary>
    destructor Destroy; override;
    /// <summary>Prüft die ganze Datei und meldet die Treffer.</summary>
    procedure Run;
  end;

{ TDispinterfaceInvalidScan }

constructor TDispinterfaceInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FScan := TDeclarationScan.Create(AContext);
end;

destructor TDispinterfaceInvalidScan.Destroy;
begin
  FScan.Free;
  inherited;
end;

procedure TDispinterfaceInvalidScan.CheckHeader(ADeclaration: TSyntaxNode; AKeyword: Integer);
var
  mHeaderEnd, mNext, mClose: Integer;
  mIndent: string;
begin
  mHeaderEnd := AKeyword;
  mNext := NextCode(FScan.Tokens, AKeyword + 1);
  if (mNext < Length(FScan.Tokens)) and FScan.Tokens[mNext].IsSymbol('(') then
  begin
    mClose := MatchingParen(FScan.Tokens, mNext);
    if mClose < 0 then
    begin
      Exit;
    end;
    FReport.Add(TTextRange.Create(FScan.Tokens[mNext].StartPos, FScan.Tokens[mClose].EndPos),
      cTexts[TTypeDeclarationsText.DispAncestor].Text, TRuleConfidence.High,
      [TRuleFix.Create(cTexts[TTypeDeclarationsText.RemoveAncestor].Text,
        [TTextEdit.Create(TTextRange.Create(FScan.Tokens[AKeyword].EndPos,
        FScan.Tokens[mClose].EndPos), '')])]);
    mHeaderEnd := mClose;
    mNext := NextCode(FScan.Tokens, mClose + 1);
  end;
  // Kurzform "D = dispinterface(I);" hat keinen Rumpf; dazu ist nichts belegt.
  if (mNext >= Length(FScan.Tokens)) or FScan.Tokens[mNext].IsSymbol('[') or FScan.Tokens[mNext].IsSymbol(';') then
  begin
    Exit;
  end;
  mIndent := TTextLines.IndentOf(FContext.Text, FScan.Tokens[FScan.FirstToken(ADeclaration)].StartPos.Line);
  FReport.Add(FScan.FirstRange(ADeclaration), cTexts[TTypeDeclarationsText.DispGuid].Fmt(
    [ADeclaration.Name]), TRuleConfidence.High, [TRuleFix.Create(cTexts[TTypeDeclarationsText.InsertGuid].Text,
    [TTextEdit.Create(TTextRange.Create(FScan.Tokens[mHeaderEnd].EndPos, FScan.Tokens[mHeaderEnd].EndPos),
      TTextLines.LineBreakOf(FContext.Text) + mIndent + '  ' + GuidLine)])]);
end;

procedure TDispinterfaceInvalidScan.CheckMethod(AHeader: TSyntaxNode);
var
  mInner: Integer;
  mDirective: TSyntaxNode;
begin
  for mInner := 0 to AHeader.ChildCount - 1 do
  begin
    mDirective := AHeader[mInner];
    if (mDirective.Kind = TSyntaxKind.Directive) and MatchText(mDirective.Name, cDispForbiddenDirectives) then
    begin
      FReport.Add(FScan.FirstRange(mDirective),
        cTexts[TTypeDeclarationsText.DispMethodDirective].Fmt([mDirective.Name]), TRuleConfidence.High,
        [TRuleFix.Create(cTexts[TTypeDeclarationsText.RemoveName].Fmt([mDirective.Name]),
          [FScan.DirectiveRemoval(mDirective)])]);
    end;
  end;
end;

procedure TDispinterfaceInvalidScan.CheckProperty(AProperty: TSyntaxNode);
var
  mInner: Integer;
  mWord: string;
begin
  for mInner in FScan.ClauseWords(AProperty) do
  begin
    mWord := LowerCase(FScan.Tokens[mInner].Text);
    if (mWord = 'read') or (mWord = 'write') then
    begin
      FReport.Add(FScan.TokenRange(mInner), cTexts[TTypeDeclarationsText.DispDirective].Fmt([mWord]),
        TRuleConfidence.High);
    end;
  end;
end;

procedure TDispinterfaceInvalidScan.CheckMembers(AType: TSyntaxNode);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if not FScan.Unconditional(mChild) then
    begin
      Continue;
    end;
    if mChild.Kind = TSyntaxKind.RoutineHeader then
    begin
      CheckMethod(mChild);
    end
    else if mChild.Kind = TSyntaxKind.PropertyDecl then
    begin
      CheckProperty(mChild);
    end;
  end;
end;

procedure TDispinterfaceInvalidScan.CheckDecl(ADecl: TSyntaxNode);
var
  mBody: TSyntaxNode;
  mKeyword: Integer;
begin
  mBody := ADecl.FindChild(TSyntaxKind.InterfaceType);
  if mBody = nil then
  begin
    Exit;
  end;
  mKeyword := FScan.DispKeyword(mBody);
  if mKeyword < 0 then
  begin
    Exit;
  end;
  if FScan.Unconditional(ADecl) then
  begin
    CheckHeader(ADecl, mKeyword);
  end;
  CheckMembers(mBody);
end;

procedure TDispinterfaceInvalidScan.Visit(ARoot: TSyntaxNode);
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.TypeDecl then
      begin
        CheckDecl(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        if mNode[mIndex].Kind in cDeclarationKinds then
        begin
          mPending.Push(mNode[mIndex]);
        end;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TDispinterfaceInvalidScan.Run;
begin
  Visit(FContext.Tree.Root);
end;

{ TDispinterfaceInvalidRule }

procedure TDispinterfaceInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDispinterfaceInvalidScan;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mScan := TDispinterfaceInvalidScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

end.
