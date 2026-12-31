/// <summary>Regel string-length-limit: String-Literal, das an einem Ziel vom Typ string[N] gekürzt wird.</summary>
/// <remarks>
/// Regel string-length-limit aus Rules.Internals.Builtin.Conversions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conversions.StringLengthLimit;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Atlas.Common.Index.Contract;

const
  cStringLengthLimitRuleId = 'string-length-limit';

type
  TStringLengthLimitRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Zeichen eines String-Literals wie im Quelltext ('ab''c'#13 → 5); ALongest ist das längste
    /// Stück in Anführungszeichen. -1, wenn der Text kein einfaches Literal ist (z. B. mehrzeilig).</summary>
    class function LiteralLength(const AText: string; out ALongest: Integer): Integer; static;
    /// <summary>Länge N von string[N] bzw. 255 bei ShortString in einem Typ- oder Signaturtext; 0 sonst.
    /// </summary>
    class function ShortStringLength(const AText: string): Integer; static;
    /// <summary>N, wenn ATypeName im Index ein Alias auf string[N]/ShortString ist; 0 sonst (über alle Units des
    /// Laufs gemerkt).</summary>
    class function IndexAliasLength(const AContext: TRuleContext; const ATypeName: string): Integer; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Rules.Internals.Registry,
  Atlas.Common.Index.NameFacts,
  System.StrUtils,
  System.Generics.Collections,
  Rules.Internals.Derived,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.Builtin.Constants.Types,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conversions.Shared,
  Atlas.Common.Semantics.OrdinalConstants,
  Atlas.Common.Semantics.ConstantValues,
  Atlas.Common.Severity.Contract;

{ TStringLengthLimitRule }
function TStringLengthLimitRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cStringLengthLimitRuleId, TRuleSeverity.Warning,
    cTexts[TConstantsConversionsText.StringTitle].Text);
end;

/// <summary>Position hinter dem Stück in Anführungszeichen, das an AStart beginnt; ASegment zählt seine Zeichen.
/// 0, wenn es nicht geschlossen wird.</summary>
function QuotedSegmentEnd(const AText: string; AStart: Integer; out ASegment: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  ASegment := 0;
  mIndex := AStart + 1;
  while mIndex <= Length(AText) do
  begin
    if (AText[mIndex] = '''') and ((mIndex = Length(AText)) or (AText[mIndex + 1] <> '''')) then
    begin
      Exit(mIndex + 1);
    end;
    // Verdoppeltes Anführungszeichen: ein Zeichen.
    if AText[mIndex] = '''' then
    begin
      Inc(mIndex);
    end;
    // Ein Zeichen außerhalb der Basisebene ist ein Element, aber zwei UTF-16-Einheiten.
    if (Ord(AText[mIndex]) < $DC00) or (Ord(AText[mIndex]) > $DFFF) then
    begin
      Inc(ASegment);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Position hinter dem Zeichencode (#65, #$41), der an AStart beginnt.</summary>
function CharCodeEnd(const AText: string; AStart: Integer): Integer;
var
  mDigits: TSysCharSet;
begin
  Result := AStart + 1;
  mDigits := ['0'..'9'];
  if (Result <= Length(AText)) and (AText[Result] = '$') then
  begin
    Inc(Result);
    mDigits := ['0'..'9', 'a'..'f', 'A'..'F'];
  end;
  while (Result <= Length(AText)) and CharInSet(AText[Result], mDigits) do
  begin
    Inc(Result);
  end;
end;

class function TStringLengthLimitRule.LiteralLength(const AText: string; out ALongest: Integer): Integer;
var
  mIndex, mSegment: Integer;
begin
  Result := 0;
  ALongest := 0;
  // Mehrzeilige Strings (''' … ''') zählen nicht.
  if AText.StartsWith('''''''') then
  begin
    Exit(-1);
  end;
  mIndex := 1;
  while (mIndex <= Length(AText)) and (Result >= 0) do
  begin
    if AText[mIndex] = '''' then
    begin
      mIndex := QuotedSegmentEnd(AText, mIndex, mSegment);
      Inc(Result, mSegment);
      if mSegment > ALongest then
      begin
        ALongest := mSegment;
      end;
      if mIndex = 0 then
      begin
        Result := -1;
      end;
    end
    else if AText[mIndex] = '#' then
    begin
      mIndex := CharCodeEnd(AText, mIndex);
      Inc(Result);
    end
    else
    begin
      Result := -1;
    end;
  end;
end;

/// <summary>Nennt die Deklaration AText (klein) ShortString als ganzes Wort?</summary>
function NamesShortString(const AText: string): Boolean;
var
  mWord: string;
begin
  Result := False;
  for mWord in DeclarationWords(AText) do
  begin
    if (mWord = 'shortstring') or (mWord = 'system.shortstring') then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Position des ersten Zeichens ab AStart, das kein Leerzeichen und kein Tabulator ist.</summary>
function SkipSpaces(const AText: string; AStart: Integer): Integer;
begin
  Result := AStart;
  while (Result <= Length(AText)) and CharInSet(AText[Result], [' ', #9]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Position von "[" hinter dem ersten ganzen Wort "string", auf das eine eckige Klammer folgt; 0 ohne.
/// </summary>
function FirstStringBracket(const AText: string): Integer;
var
  mStart, mOpen: Integer;
begin
  Result := 0;
  mOpen := Pos('string', AText);
  while (mOpen > 0) and (Result = 0) do
  begin
    mStart := mOpen + Length('string');
    // Ganzes Wort: nicht Teil von "AnsiString" oder "TStringList".
    if (mOpen = 1) or not CharInSet(AText[mOpen - 1], ['a'..'z', '0'..'9', '_', '.']) then
    begin
      mOpen := SkipSpaces(AText, mStart);
      if (mOpen <= Length(AText)) and (AText[mOpen] = '[') then
      begin
        Result := mOpen;
      end;
    end;
    mOpen := PosEx('string', AText, mStart);
  end;
end;

class function TStringLengthLimitRule.ShortStringLength(const AText: string): Integer;
var
  mText: string;
  mOpen, mClose: Integer;
  mValue: Int64;
begin
  Result := 0;
  mText := LowerCase(AText);
  if NamesShortString(mText) then
  begin
    Exit(255);
  end;
  mOpen := FirstStringBracket(mText);
  mClose := 0;
  if mOpen > 0 then
  begin
    mClose := PosEx(']', mText, mOpen);
  end;
  if (mClose > 0) and TOrdinalConstants.Evaluate(Copy(AText, mOpen + 1, mClose - mOpen - 1), nil, mValue) and
    (mValue >= 1) and (mValue <= 255) then
  begin
    Result := Integer(mValue);
  end;
end;

/// <summary>N, wenn ATypeName im Index ein Alias auf string[N]/ShortString ist, auch über weitere Aliase
/// (TShortGuid = TShort39 = string[39]); 0 sonst. Hängt nur vom Index ab und wird über alle Units des Laufs gemerkt
/// (TIndexNameFacts).</summary>
function IndexShortAlias(const AFacts: IIndexNameFacts; const AIndex: ISymbolIndex; const ATypeName: string): Integer;
const
  cMaxAliasDepth = 8;
var
  mFacts: IIndexNameFacts;
  mIndex: ISymbolIndex;
  mName: string;
begin
  mFacts := AFacts;
  mIndex := AIndex;
  mName := ATypeName;
  Result := TIndexNameFacts.Get(mFacts, mIndex, 'shortAlias:' + UpperCase(mName),
    function: Integer
    var
      mLocations: TArray<TSymbolLocation>;
      mPosition, mDepth: Integer;
      mCurrent, mBody, mNext: string;
    begin
      Result := 0;
      if mIndex = nil then
      begin
        Exit;
      end;
      mCurrent := mName;
      for mDepth := 1 to cMaxAliasDepth do
      begin
        mNext := '';
        mLocations := mIndex.FindSymbols(mCurrent);
        for mPosition := 0 to High(mLocations) do
        begin
          if mLocations[mPosition].Symbol.Kind = TIndexSymbolKind.TypeAlias then
          begin
            mBody := TypeBodyOf(mLocations[mPosition].Symbol.Signature);
            Result := TStringLengthLimitRule.ShortStringLength(mBody);
            if Result > 0 then
            begin
              Exit;
            end;
            mBody := Trim(StringReplace(mBody, ';', '', [rfReplaceAll]));
            if IsValidIdent(mBody, True) and not SameText(mBody, mCurrent) then
            begin
              mNext := mBody;
            end;
          end;
        end;
        if mNext = '' then
        begin
          Exit;
        end;
        mCurrent := mNext;
      end;
    end);
end;

class function TStringLengthLimitRule.IndexAliasLength(const AContext: TRuleContext; const ATypeName: string): Integer;
begin
  Result := IndexShortAlias(AContext.NameFacts, AContext.Index, ATypeName);
end;

/// <summary>Gibt es im Index eine Variable, ein Feld oder eine Property AName vom Typ string[N]/ShortString oder
/// einem Alias darauf aus dem Index? Wie IndexShortAlias über alle Units gemerkt; lokale Aliase prüft der Aufrufer.
/// </summary>
function IndexShortVariable(const AFacts: IIndexNameFacts; const AIndex: ISymbolIndex; const AName: string): Boolean;
var
  mFacts: IIndexNameFacts;
  mIndex: ISymbolIndex;
  mName: string;
begin
  mFacts := AFacts;
  mIndex := AIndex;
  mName := AName;
  Result := TIndexNameFacts.Get(mFacts, mIndex, 'shortVariable:' + UpperCase(mName),
    function: Integer
    var
      mLocations: TArray<TSymbolLocation>;
      mPosition: Integer;
      mTypeName: string;
    begin
      Result := 0;
      if mIndex = nil then
      begin
        Exit;
      end;
      mLocations := mIndex.FindSymbols(mName);
      for mPosition := 0 to High(mLocations) do
      begin
        if mLocations[mPosition].Symbol.Kind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
          TIndexSymbolKind.Property_] then
        begin
          mTypeName := mLocations[mPosition].Symbol.TypeName;
          if (TStringLengthLimitRule.ShortStringLength(mLocations[mPosition].Symbol.Signature) > 0) or
            ((mTypeName <> '') and ((TStringLengthLimitRule.ShortStringLength(mTypeName) > 0) or
            (IsValidIdent(mTypeName, True) and (IndexShortAlias(mFacts, mIndex, mTypeName) > 0)))) then
          begin
            Exit(1);
          end;
        end;
      end;
    end) <> 0;
end;

/// <summary>Klammer um einen Ausdruck oder Verkettung mit +: die Länge folgt aus den Operanden.</summary>
function CombinesLength(ANode: TSyntaxNode): Boolean;
begin
  Result := ((ANode.Kind = TSyntaxKind.ParenExpr) and (ANode.ChildCount = 1)) or
    ((ANode.Kind = TSyntaxKind.BinaryExpr) and (ANode.Name = '+') and (ANode.ChildCount = 2));
end;

/// <summary>Gemerkte Länge von ANode in ALengths; -1, wenn sie unbekannt ist.</summary>
function KnownLength(ALengths: TDictionary<TSyntaxNode, Integer>; ANode: TSyntaxNode): Integer;
begin
  if not ALengths.TryGetValue(ANode, Result) then
  begin
    Result := -1;
  end;
end;

/// <summary>Länge der Klammer oder Verkettung ANode aus den Längen der Operanden in ALengths; -1, wenn eine
/// unbekannt ist.</summary>
function CombinedLength(ANode: TSyntaxNode; ALengths: TDictionary<TSyntaxNode, Integer>): Integer;
var
  mLeft, mRight: Integer;
begin
  if ANode.Kind = TSyntaxKind.ParenExpr then
  begin
    Exit(KnownLength(ALengths, ANode[0]));
  end;
  Result := -1;
  mLeft := KnownLength(ALengths, ANode[0]);
  mRight := KnownLength(ALengths, ANode[1]);
  if (mLeft >= 0) and (mRight >= 0) then
  begin
    Result := mLeft + mRight;
  end;
end;

/// <summary>Nächstes Zeichen des Literals ATokenText ab AIndex wie im Quelltext (verdoppeltes
/// Anführungszeichen, Ersatzpaar zusammen); AIndex rückt dahinter. '' bei einem einzelnen Anführungszeichen.
/// </summary>
function NextLiteralChar(const ATokenText: string; var AIndex: Integer): string;
begin
  if ATokenText[AIndex] = '''' then
  begin
    // Nur verdoppelte Anführungszeichen dürfen innen stehen.
    Result := '';
    if (AIndex + 1 < Length(ATokenText)) and (ATokenText[AIndex + 1] = '''') then
    begin
      Result := '''''';
      Inc(AIndex, 2);
    end;
    Exit;
  end;
  Result := ATokenText[AIndex];
  // Ersatzpaar zusammenhalten.
  if (Ord(ATokenText[AIndex]) >= $D800) and (Ord(ATokenText[AIndex]) <= $DBFF) and
    (AIndex + 1 < Length(ATokenText)) then
  begin
    Inc(AIndex);
    Result := Result + ATokenText[AIndex];
  end;
  Inc(AIndex);
end;

const
  cMaxLiteral = 255;
  cMaxResourceString = 4096;
  // Ab Delphi 12 (BDS 23) dürfen Literale länger sein.
  cLongLiteralVersion = 23;

type
  /// <summary>Ein Lauf von TStringLengthLimitRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TStringLengthLimitScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FFileName: string;
    FResolver: TNameResolver;
    FLocalNames, FShortTypes, FSuspects: TDictionary<string, Boolean>;
    FValues: TConstantValues;
    FDeclarations: TObjectDictionary<string, TList<TSyntaxNode>>;
    FTypeBodies: TDictionary<string, TSyntaxNode>;
    FCache: IRuleDerivedCache;
    function NodeText(ANode: TSyntaxNode): string;
    procedure EnsureResolver;
    function BracketLength(ATypeNode: TSyntaxNode): Integer;
    function IsShortTypeNode(ATypeNode: TSyntaxNode): Boolean;
    function ExpressionLength(ANode: TSyntaxNode): Integer;
    function AliasLength(const ATypeName: string): Integer;
    procedure CollectTypes(ARoot: TSyntaxNode);
    procedure CollectLocal(ARoot: TSyntaxNode);
    function Suspect(const AName: string): Boolean;
    procedure AddDeclaration(ANode: TSyntaxNode);
    procedure EnsureDeclarations;
    function LocalTypeBody(const ATypeName: string): TSyntaxNode;
    function TypeNodeLength(ATypeNode: TSyntaxNode): Integer;
    function TypeNameLength(const ATypeName: string; AFrom: TSyntaxNode): Integer;
    function DeclarationTypeNode(const ASymbol: TResolvedSymbol; out AFixable: Boolean): TSyntaxNode;
    procedure ReportTruncated(AValue: TSyntaxNode; ALength, ALimit: Integer; ATypeNode: TSyntaxNode);
    procedure CheckDeclaration(ANode: TSyntaxNode);
    procedure CheckAssignment(ANode: TSyntaxNode);
    procedure CheckResourceStrings(ASection: TSyntaxNode);
    function SplitLiteral(const ATokenText: string): string;
    procedure CheckLongLiterals;
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TStringLengthLimitScan }
constructor TStringLengthLimitScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TStringLengthLimitScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

procedure TStringLengthLimitScan.EnsureResolver;
begin
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  TRuleDerived.EnsurePinnedResolver(FCache, FResolver, FContext, FFileName);
end;

/// <summary>Typknoten string[Ausdruck] aus dem Baum: N über die Konstantenwerte (auch string[Laenge]); 0 bei
/// anderen Typen.</summary>
function TStringLengthLimitScan.BracketLength(ATypeNode: TSyntaxNode): Integer;
var
  mValue: Int64;
begin
  Result := 0;
  if (ATypeNode.Kind <> TSyntaxKind.TypeReference) or not SameText(ATypeNode.Name, 'string') or
    (ATypeNode.ChildCount <> 1) then
  begin
    Exit;
  end;
  EnsureResolver;
  if FValues = nil then
  begin
    FValues := TConstantValues.Create(FContext.Tree, FFileName, FContext.Index, FResolver);
  end;
  if (FValues.Check(ATypeNode[0], mValue) = TOrdinalStatus.Value) and (mValue >= 1) and (mValue <= 255) then
  begin
    Result := Integer(mValue);
  end;
end;

/// <summary>Nennt der Typknoten string[…], ShortString oder einen eigenen Alias darauf?</summary>
function TStringLengthLimitScan.IsShortTypeNode(ATypeNode: TSyntaxNode): Boolean;
begin
  Result := ((ATypeNode.Kind = TSyntaxKind.TypeReference) and SameText(ATypeNode.Name, 'string') and
    (ATypeNode.ChildCount = 1)) or (TStringLengthLimitRule.ShortStringLength(NodeText(ATypeNode)) > 0) or
    FShortTypes.ContainsKey(LowerCase(Trim(NodeText(ATypeNode))));
end;

/// <summary>Zeichen des konstanten String-Ausdrucks ANode (Literale, mit + verkettet); -1 sonst.</summary>
function TStringLengthLimitScan.ExpressionLength(ANode: TSyntaxNode): Integer;
var
  mLongest, mChars: Integer;
  mEntry: TSyntaxPostOrderEntry;
  mPending: TStack<TSyntaxPostOrderEntry>;
  mLengths: TDictionary<TSyntaxNode, Integer>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): Nachordnung, die Operanden zuerst; lange Verkettungen ergeben
  // sehr tiefe Bäume.
  mPending := TStack<TSyntaxPostOrderEntry>.Create;
  mLengths := TDictionary<TSyntaxNode, Integer>.Create;
  try
    mPending.Push(TSyntaxPostOrderEntry.Create(ANode, False));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      if not mEntry.Done then
      begin
        PushPostOrder(mPending, mEntry.Node, CombinesLength(mEntry.Node));
        Continue;
      end;
      mChars := -1;
      if mEntry.Node.Kind = TSyntaxKind.Literal then
      begin
        mChars := TStringLengthLimitRule.LiteralLength(NodeText(mEntry.Node), mLongest);
      end
      else if CombinesLength(mEntry.Node) then
      begin
        mChars := CombinedLength(mEntry.Node, mLengths);
      end;
      mLengths.AddOrSetValue(mEntry.Node, mChars);
    end;
    Result := KnownLength(mLengths, ANode);
  finally
    mLengths.Free;
    mPending.Free;
  end;
end;

/// <summary>Ist ATypeName ein Alias auf string[N]/ShortString (eigene Datei oder Index)? Liefert N.</summary>
function TStringLengthLimitScan.AliasLength(const ATypeName: string): Integer;
begin
  Result := TStringLengthLimitRule.ShortStringLength(ATypeName);
  if (Result > 0) or not IsValidIdent(ATypeName, True) then
  begin
    Exit;
  end;
  if FShortTypes.ContainsKey(LowerCase(ATypeName)) then
  begin
    Exit(1);
  end;
  Result := IndexShortAlias(FContext.NameFacts, FContext.Index, ATypeName);
end;

procedure TStringLengthLimitScan.CollectTypes(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.TypeDecl) and (mNode.ChildCount > 0) and IsShortTypeNode(mNode[0]) then
      begin
        FShortTypes.AddOrSetValue(LowerCase(mNode.Name), True);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TStringLengthLimitScan.CollectLocal(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mName: string;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind in [TSyntaxKind.VarDecl, TSyntaxKind.Field, TSyntaxKind.Parameter, TSyntaxKind.PropertyDecl,
        TSyntaxKind.InlineVar]) and (mNode.ChildCount > 0) and IsShortTypeNode(mNode[0]) then
      begin
        for mName in mNode.Name.Split([',']) do
        begin
          FLocalNames.AddOrSetValue(LowerCase(Trim(mName)), True);
        end;
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TStringLengthLimitScan.Suspect(const AName: string): Boolean;
var
  mKey: string;
  mLocation: TSymbolLocation;
begin
  mKey := LowerCase(AName);
  if (mKey = '') or FLocalNames.ContainsKey(mKey) then
  begin
    Exit(mKey <> '');
  end;
  if FSuspects.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := False;
  // Ohne eigene Aliase der Datei hängt die Antwort nur vom Index ab: über alle Units gemerkt.
  if FShortTypes.Count = 0 then
  begin
    Result := IndexShortVariable(FContext.NameFacts, FContext.Index, AName);
  end
  else if FContext.Index <> nil then
  begin
    for mLocation in FContext.Index.FindSymbols(AName) do
    begin
      if (mLocation.Symbol.Kind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
        TIndexSymbolKind.Property_]) and ((TStringLengthLimitRule.ShortStringLength(mLocation.Symbol.Signature) > 0) or
        ((mLocation.Symbol.TypeName <> '') and (AliasLength(mLocation.Symbol.TypeName) > 0))) then
      begin
        Result := True;
        Break;
      end;
    end;
  end;
  FSuspects.Add(mKey, Result);
end;

/// <summary>Merkt die Deklaration ANode unter jedem ihrer Namen (A, B: Integer).</summary>
procedure TStringLengthLimitScan.AddDeclaration(ANode: TSyntaxNode);
var
  mName, mKey: string;
  mNodes: TList<TSyntaxNode>;
begin
  for mName in ANode.Name.Split([',']) do
  begin
    mKey := LowerCase(Trim(mName));
    if not FDeclarations.TryGetValue(mKey, mNodes) then
    begin
      mNodes := TList<TSyntaxNode>.Create;
      FDeclarations.Add(mKey, mNodes);
    end;
    mNodes.Add(ANode);
  end;
end;

/// <summary>Einmal je Datei: Typdeklarationen und Deklarationen mit Typ nach Namen, in Baumreihenfolge. Vorher
/// durchsuchte jede verdächtige Zuweisung den ganzen Baum (Zuweisungen × Knoten, Sekunden bei großen Units).
/// </summary>
procedure TStringLengthLimitScan.EnsureDeclarations;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  if FDeclarations <> nil then
  begin
    Exit;
  end;
  FDeclarations := TObjectDictionary<string, TList<TSyntaxNode>>.Create([doOwnsValues]);
  FTypeBodies := TDictionary<string, TSyntaxNode>.Create;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); Vorordnung wie die frühere Suche, damit der erste Treffer
  // gleich bleibt.
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(FContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.TypeDecl) and (mNode.ChildCount > 0) and
        not FTypeBodies.ContainsKey(LowerCase(mNode.Name)) then
      begin
        FTypeBodies.Add(LowerCase(mNode.Name), mNode[0]);
      end;
      if (mNode.Kind in [TSyntaxKind.VarDecl, TSyntaxKind.InlineVar, TSyntaxKind.ConstDecl, TSyntaxKind.Field,
        TSyntaxKind.Parameter]) and (mNode.ChildCount > 0) then
      begin
        AddDeclaration(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Typknoten hinter "=" der Typdeklaration ATypeName in dieser Datei; nil sonst.</summary>
function TStringLengthLimitScan.LocalTypeBody(const ATypeName: string): TSyntaxNode;
begin
  EnsureDeclarations;
  if not FTypeBodies.TryGetValue(LowerCase(ATypeName), Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>N des Typknotens ATypeNode (string[N], ShortString oder Alias darauf); 0 sonst.</summary>
function TStringLengthLimitScan.TypeNodeLength(ATypeNode: TSyntaxNode): Integer;
begin
  Result := BracketLength(ATypeNode);
  if Result = 0 then
  begin
    Result := TStringLengthLimitRule.ShortStringLength(NodeText(ATypeNode));
  end;
  if (Result = 0) and (ATypeNode.Kind = TSyntaxKind.TypeReference) then
  begin
    Result := TypeNameLength(Trim(NodeText(ATypeNode)), ATypeNode);
  end;
end;

/// <summary>N des Alias ATypeName: eigener Alias aus dem Baum (auch string[Laenge]), sonst aus der Signatur
/// im Index; 0 sonst. AFrom verhindert, dass ein Knoten sich selbst auswertet.</summary>
function TStringLengthLimitScan.TypeNameLength(const ATypeName: string; AFrom: TSyntaxNode): Integer;
var
  mBody: TSyntaxNode;
begin
  Result := 0;
  if FShortTypes.ContainsKey(LowerCase(ATypeName)) then
  begin
    mBody := LocalTypeBody(ATypeName);
    if (mBody <> nil) and (mBody <> AFrom) then
    begin
      Result := TypeNodeLength(mBody);
    end;
  end
  else
  begin
    Result := AliasLength(ATypeName);
  end;
end;

/// <summary>Typknoten der Deklaration von ASymbol in dieser Datei; nil, wenn sie woanders steht. AFixable:
/// einzelne Variable, Inline-Variable oder typisierte Konstante (keine Record-Felder, deren Größe zählen kann,
/// keine Parameter).</summary>
function TStringLengthLimitScan.DeclarationTypeNode(const ASymbol: TResolvedSymbol; out AFixable: Boolean): TSyntaxNode;
var
  mNodes: TList<TSyntaxNode>;
  mNode: TSyntaxNode;
begin
  Result := nil;
  AFixable := False;
  if not ((ASymbol.FileName = '') or TPathKeys.Same(ASymbol.FileName, FFileName) or
    SameText(ExtractFileName(ASymbol.FileName), ExtractFileName(FFileName))) then
  begin
    Exit;
  end;
  EnsureDeclarations;
  if not FDeclarations.TryGetValue(LowerCase(ASymbol.Name), mNodes) then
  begin
    Exit;
  end;
  for mNode in mNodes do
  begin
    if (mNode.StartPos.Line <= ASymbol.SelectionRange.StartPos.Line) and
      (mNode.EndPos.Line >= ASymbol.SelectionRange.StartPos.Line) then
    begin
      Result := mNode[0];
      AFixable := (mNode.Kind in [TSyntaxKind.VarDecl, TSyntaxKind.InlineVar, TSyntaxKind.ConstDecl]) and
        (Pos(',', mNode.Name) = 0) and (Result.Kind = TSyntaxKind.TypeReference);
      Exit;
    end;
  end;
end;

procedure TStringLengthLimitScan.ReportTruncated(AValue: TSyntaxNode; ALength, ALimit: Integer; ATypeNode: TSyntaxNode);
var
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  if ATypeNode <> nil then
  begin
    mFixes := [TRuleFix.Create(cTexts[TConstantsConversionsText.DeclareString].Text,
      [TTextEdit.Create(TTextRange.Create(ATypeNode.StartPos,
      ATypeNode.EndPos), 'string')])];
  end;
  FReport.Add(TTextRange.Create(AValue.StartPos, AValue.EndPos),
    cTexts[TConstantsConversionsText.Truncated].Fmt([ALength, ALimit]), TRuleConfidence.High, mFixes);
end;

/// <summary>Typisierte Konstante oder initialisierte Variable: const K: string[8] = '…'.</summary>
procedure TStringLengthLimitScan.CheckDeclaration(ANode: TSyntaxNode);
var
  mLimit, mChars: Integer;
  mTypeNode: TSyntaxNode;
begin
  if ANode.ChildCount <> 2 then
  begin
    Exit;
  end;
  mChars := ExpressionLength(ANode[1]);
  if mChars <= 0 then
  begin
    Exit;
  end;
  mLimit := TypeNodeLength(ANode[0]);
  if (mLimit = 0) or (mChars <= mLimit) then
  begin
    Exit;
  end;
  mTypeNode := nil;
  if (Pos(',', ANode.Name) = 0) and (ANode[0].Kind = TSyntaxKind.TypeReference) then
  begin
    mTypeNode := ANode[0];
  end;
  ReportTruncated(ANode[1], mChars, mLimit, mTypeNode);
end;

procedure TStringLengthLimitScan.CheckAssignment(ANode: TSyntaxNode);
var
  mSymbol, mTypeInfo: TResolvedSymbol;
  mTypeFound, mFixable: Boolean;
  mLimit, mChars: Integer;
  mTypeNode: TSyntaxNode;
begin
  if (ANode.ChildCount <> 2) or not (ANode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) or
    not Suspect(ANode[0].Name) then
  begin
    Exit;
  end;
  mChars := ExpressionLength(ANode[1]);
  if mChars <= 0 then
  begin
    Exit;
  end;
  EnsureResolver;
  if not FResolver.NodeType(FContext.Tree, FFileName, ANode[0], mSymbol, mTypeInfo, mTypeFound) or
    not (mSymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field, TIndexSymbolKind.Property_]) then
  begin
    Exit;
  end;
  // Deklaration in dieser Datei: Länge aus dem Baum (auch string[Laenge]); sonst aus der Signatur.
  mTypeNode := DeclarationTypeNode(mSymbol, mFixable);
  if mTypeNode <> nil then
  begin
    mLimit := TypeNodeLength(mTypeNode);
  end
  else
  begin
    mLimit := TStringLengthLimitRule.ShortStringLength(Copy(mSymbol.Signature, Pos(':', mSymbol.Signature) + 1,
      MaxInt));
    if (mLimit = 0) and (mSymbol.TypeName <> '') then
    begin
      mLimit := TypeNameLength(mSymbol.TypeName, nil);
    end;
  end;
  if (mLimit = 0) or (mChars <= mLimit) then
  begin
    Exit;
  end;
  if mFixable and (ANode[0].Kind = TSyntaxKind.Identifier) then
  begin
    ReportTruncated(ANode[1], mChars, mLimit, mTypeNode);
  end
  else
  begin
    ReportTruncated(ANode[1], mChars, mLimit, nil);
  end;
end;

procedure TStringLengthLimitScan.CheckResourceStrings(ASection: TSyntaxNode);
var
  mIndex, mChars: Integer;
  mDecl: TSyntaxNode;
begin
  for mIndex := 0 to ASection.ChildCount - 1 do
  begin
    mDecl := ASection[mIndex];
    if (mDecl.Kind <> TSyntaxKind.ConstDecl) or (mDecl.ChildCount = 0) then
    begin
      Continue;
    end;
    mChars := ExpressionLength(mDecl[mDecl.ChildCount - 1]);
    if mChars > cMaxResourceString then
    begin
      FReport.AddWithSeverity(TTextRange.Create(mDecl[mDecl.ChildCount - 1].StartPos,
        mDecl[mDecl.ChildCount - 1].EndPos),
          cTexts[TConstantsConversionsText.ResourceTooLong].Fmt([mDecl.Name, mChars,
          cMaxResourceString]), TRuleSeverity.Error, nil);
    end;
  end;
end;

/// <summary>Teilt das Literal ATokenText in Stücke zu höchstens MaxLiteral Zeichen ('…' + '…'); '' wenn es
/// nicht nur aus einem Stück in Anführungszeichen besteht.</summary>
function TStringLengthLimitScan.SplitLiteral(const ATokenText: string): string;
var
  mIndex, mCount: Integer;
  mPart, mChar: string;
begin
  Result := '';
  if (Length(ATokenText) < 2) or (ATokenText[1] <> '''') or (ATokenText[Length(ATokenText)] <> '''') then
  begin
    Exit;
  end;
  mPart := '';
  mCount := 0;
  mIndex := 2;
  while mIndex < Length(ATokenText) do
  begin
    if mCount = cMaxLiteral then
    begin
      Result := Result + '''' + mPart + ''' + ';
      mPart := '';
      mCount := 0;
    end;
    mChar := NextLiteralChar(ATokenText, mIndex);
    if mChar = '' then
    begin
      Exit('');
    end;
    mPart := mPart + mChar;
    Inc(mCount);
  end;
  Result := Result + '''' + mPart + '''';
end;

procedure TStringLengthLimitScan.CheckLongLiterals;
var
  mToken: TPascalToken;
  mLongest, mMajor: Integer;
  mSplit: string;
  mFixes: TArray<TRuleFix>;
begin
  mMajor := StrToIntDef(Copy(FContext.DelphiVersion, 1, Pos('.', FContext.DelphiVersion + '.') - 1), 0);
  if (mMajor <= 0) or (mMajor >= cLongLiteralVersion) then
  begin
    Exit;
  end;
  for mToken in FContext.Tree.Tokens do
  begin
    if (mToken.Kind = TPascalTokenKind.StringLiteral) and (Length(mToken.Text) > cMaxLiteral) and
      (TStringLengthLimitRule.LiteralLength(mToken.Text, mLongest) >= 0) and (mLongest > cMaxLiteral) then
    begin
      mFixes := nil;
      mSplit := SplitLiteral(mToken.Text);
      if mSplit <> '' then
      begin
        mFixes := [TRuleFix.Create(cTexts[TConstantsConversionsText.SplitLiteral].Text,
          [TTextEdit.Create(TTextRange.Create(mToken.StartPos,
          mToken.EndPos), mSplit)])];
      end;
      FReport.AddWithSeverity(TTextRange.Create(mToken.StartPos, mToken.EndPos),
        cTexts[TConstantsConversionsText.LiteralTooLong].Fmt(
        [mLongest, cMaxLiteral]), TRuleSeverity.Error, mFixes);
    end;
  end;
end;

procedure TStringLengthLimitScan.Visit(ARoot: TSyntaxNode);
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      case mNode.Kind of
        TSyntaxKind.AssignStatement:
          CheckAssignment(mNode);
        TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl, TSyntaxKind.InlineVar:
          CheckDeclaration(mNode);
        TSyntaxKind.ConstSection:
          if SameText(mNode.Name, 'resourcestring') then
          begin
            CheckResourceStrings(mNode);
          end;
      else
        // Übrige Werte bewusst ohne Wirkung.
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TStringLengthLimitScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FFileName := FContext.ResolverFileName;
  FResolver := nil;
  FValues := nil;
  FDeclarations := nil;
  FTypeBodies := nil;
  FLocalNames := TDictionary<string, Boolean>.Create;
  FShortTypes := TDictionary<string, Boolean>.Create;
  FSuspects := TDictionary<string, Boolean>.Create;
  try
    CollectTypes(FContext.Tree.Root);
    CollectLocal(FContext.Tree.Root);
    Visit(FContext.Tree.Root);
    CheckLongLiterals;
  finally
    FValues.Free;
    if FResolver <> nil then
    begin
      FResolver.UnpinTree;
    end;
    FTypeBodies.Free;
    FDeclarations.Free;
    FSuspects.Free;
    FShortTypes.Free;
    FLocalNames.Free;
  end;
end;

procedure TStringLengthLimitRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TStringLengthLimitScan;
begin
  mScan := TStringLengthLimitScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
