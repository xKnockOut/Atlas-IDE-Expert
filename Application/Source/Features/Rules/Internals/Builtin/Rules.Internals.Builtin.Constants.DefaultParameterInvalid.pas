/// <summary>Regel default-parameter-invalid: Standardwert eines Parameters, den der Compiler ablehnt.</summary>
/// <remarks>
/// Regel default-parameter-invalid aus Rules.Internals.Builtin.Constants (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Constants.DefaultParameterInvalid;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.Constants.TypedConstants;

const
  cDefaultParameterInvalidRuleId = 'default-parameter-invalid';

type
  TDefaultParameterInvalidRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.StrUtils,
  System.Generics.Collections,
  Rules.Internals.Derived,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Constants.Shared,
  Atlas.Common.Severity.Contract;

{ TDefaultParameterInvalidRule }
function TDefaultParameterInvalidRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDefaultParameterInvalidRuleId, TRuleSeverity.Error,
    cTexts[TConstantsText.DefaultTitle].Text);
end;

/// <summary>Hat der Parameter einen Standardwert? Kinder sind Typ und Wert; ohne Typ gibt es keinen Wert.</summary>
function HasDefault(AParameter: TSyntaxNode): Boolean;
begin
  // Nicht über die Zahl der Kinder: Attribute wie in "const [ref] A: TPunkt" sind auch Kinder des Parameters.
  Result := TRoutineSignatures.ParameterDefault(AParameter) <> nil;
end;

type
  /// <summary>Ein Lauf von TDefaultParameterInvalidRule über eine Unit: Kontext, Bericht und der gemeinsame
  /// Zustand der Prüfschritte. Check legt ihn an und ruft Run.</summary>
  TDefaultParameterInvalidScan = record
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    FFileName: string;
    FResolver: TNameResolver;
    FCache: IRuleDerivedCache;
    function NodeText(ANode: TSyntaxNode): string;
    function NodeRange(ANode: TSyntaxNode): TTextRange;
    function TypeAndDefault(AParameter: TSyntaxNode): string;
    function ModifierText(AParameter: TSyntaxNode): string;
    function QualifiedRoutine(AParameters: TSyntaxNode): string;
    function NamesKey(AParameters: TSyntaxNode): string;
    function FindPaired(ANode, AParameters: TSyntaxNode; const AName, AKey: string): TSyntaxNode;
    function PairedParameters(AParameters: TSyntaxNode): TSyntaxNode;
    function Reordered(AParameters: TSyntaxNode; const ADefaults: string): string;
    function ListRange(AParameters: TSyntaxNode; out ARange: TTextRange): Boolean;
    function MoveFix(AParameters: TSyntaxNode; out AFix: TRuleFix): Boolean;
    procedure EnsureResolver;
    function ParameterType(ATypeNode: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
    function NoDefaultType(const AType: TResolvedSymbol): Boolean;
    function AttributePrefix(AParameter: TSyntaxNode): string;
    function SeparateDeclarations(AParameter: TSyntaxNode; const ANames: TArray<string>): string;
    procedure CheckDefaultType(AParameter: TSyntaxNode);
    procedure CheckDefaultParameter(AParameter: TSyntaxNode);
    procedure ReportMissingDefault(AParameters, AParameter: TSyntaxNode; AWithFix: Boolean);
    procedure CheckParameters(AParameters: TSyntaxNode);
    procedure Visit(ARoot: TSyntaxNode);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    procedure Run;
  end;

{ TDefaultParameterInvalidScan }
constructor TDefaultParameterInvalidScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  FContext := AContext;
  FReport := AReport;
end;

function TDefaultParameterInvalidScan.NodeText(ANode: TSyntaxNode): string;
begin
  Result := Copy(FContext.Text, ANode.StartOffset + 1, ANode.EndOffset - ANode.StartOffset);
end;

function TDefaultParameterInvalidScan.NodeRange(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, ANode.EndPos);
end;

/// <summary>Text des Parameters ab dem Typ ("Integer = 0") und der Modifizierer davor.</summary>
function TDefaultParameterInvalidScan.TypeAndDefault(AParameter: TSyntaxNode): string;
var
  mType: TSyntaxNode;
begin
  mType := TRoutineSignatures.ParameterType(AParameter);
  Result := Copy(FContext.Text, mType.StartOffset + 1, AParameter.EndOffset - mType.StartOffset);
end;

function TDefaultParameterInvalidScan.ModifierText(AParameter: TSyntaxNode): string;
begin
  case AParameter.Modifier of
    TParameterModifier.ConstParam:
      Result := 'const ';
    TParameterModifier.VarParam:
      Result := 'var ';
    TParameterModifier.OutParam:
      Result := 'out ';
    TParameterModifier.ConstRefParam:
      Result := 'constref ';
  else
    Result := '';
  end;
end;

/// <summary>Name der Routine mit Klasse (TKunde.Senden); '' bei Prozedurtypen.</summary>
function TDefaultParameterInvalidScan.QualifiedRoutine(AParameters: TSyntaxNode): string;
var
  mHeader, mNode: TSyntaxNode;
begin
  Result := '';
  mHeader := AParameters.Parent;
  if (mHeader = nil) or (mHeader.Kind <> TSyntaxKind.RoutineHeader) then
  begin
    Exit;
  end;
  Result := mHeader.Name;
  mNode := mHeader.Parent;
  while (mNode <> nil) and not (mNode.Kind in [TSyntaxKind.TypeDecl, TSyntaxKind.RoutineDecl,
    TSyntaxKind.ImplementationSection]) do
  begin
    mNode := mNode.Parent;
  end;
  if (mNode <> nil) and (mNode.Kind = TSyntaxKind.TypeDecl) then
  begin
    Result := mNode.Name + '.' + Result;
  end;
end;

function TDefaultParameterInvalidScan.NamesKey(AParameters: TSyntaxNode): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    if AParameters[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      Result := Result + LowerCase(AParameters[mIndex].Name) + ';';
    end;
  end;
end;

function TDefaultParameterInvalidScan.FindPaired(ANode, AParameters: TSyntaxNode; const AName,
  AKey: string): TSyntaxNode;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ANode);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if (mNode.Kind = TSyntaxKind.Parameters) and (mNode <> AParameters) and
        SameText(QualifiedRoutine(mNode), AName) and (NamesKey(mNode) = AKey) then
      begin
        Exit(mNode);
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

/// <summary>Der zugehörige Kopf in derselben Datei: Deklaration zur Implementierung und umgekehrt.</summary>
function TDefaultParameterInvalidScan.PairedParameters(AParameters: TSyntaxNode): TSyntaxNode;
var
  mName: string;
begin
  Result := nil;
  mName := QualifiedRoutine(AParameters);
  if mName <> '' then
  begin
    Result := FindPaired(FContext.Tree.Root, AParameters, mName, NamesKey(AParameters));
  end;
end;

/// <summary>Parameterliste mit den Parametern ohne Standardwert zuerst; die Standardwerte stehen nur in
/// ADefaults (Parameter mit Wert in der Liste, die sie trägt), damit der zugehörige Kopf mitzieht.</summary>
function TDefaultParameterInvalidScan.Reordered(AParameters: TSyntaxNode; const ADefaults: string): string;
var
  mIndex: Integer;
  mParameter: TSyntaxNode;
  mFront, mBack: TArray<string>;
begin
  mFront := nil;
  mBack := nil;
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    mParameter := AParameters[mIndex];
    if mParameter.Kind <> TSyntaxKind.Parameter then
    begin
      Continue;
    end;
    if Pos(';' + LowerCase(mParameter.Name) + ';', ADefaults) > 0 then
    begin
      mBack := mBack + [NodeText(mParameter)];
    end
    else
    begin
      mFront := mFront + [NodeText(mParameter)];
    end;
  end;
  Result := string.Join('; ', mFront + mBack);
end;

function TDefaultParameterInvalidScan.ListRange(AParameters: TSyntaxNode; out ARange: TTextRange): Boolean;
var
  mIndex: Integer;
  mFirst, mLast: TSyntaxNode;
begin
  mFirst := nil;
  mLast := nil;
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    if AParameters[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      if mFirst = nil then
      begin
        mFirst := AParameters[mIndex];
      end;
      mLast := AParameters[mIndex];
    end;
  end;
  Result := mFirst <> nil;
  if Result then
  begin
    ARange := TTextRange.Create(mFirst.StartPos, mLast.EndPos);
  end;
end;

function TDefaultParameterInvalidScan.MoveFix(AParameters: TSyntaxNode; out AFix: TRuleFix): Boolean;
var
  mDefaults: string;
  mIndex: Integer;
  mRange: TTextRange;
  mPaired: TSyntaxNode;
  mEdits: TArray<TTextEdit>;
begin
  // Parameter einzeln und ohne Kommentare dazwischen, sonst lieber keine Korrektur.
  Result := False;
  mDefaults := ';';
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    if AParameters[mIndex].Kind = TSyntaxKind.Parameter then
    begin
      if Pos(',', AParameters[mIndex].Name) > 0 then
      begin
        Exit;
      end;
      if HasDefault(AParameters[mIndex]) then
      begin
        mDefaults := mDefaults + LowerCase(AParameters[mIndex].Name) + ';';
      end;
    end
    else
    begin
      Exit;
    end;
  end;
  if not ListRange(AParameters, mRange) then
  begin
    Exit;
  end;
  mEdits := [TTextEdit.Create(mRange, Reordered(AParameters, mDefaults))];
  mPaired := PairedParameters(AParameters);
  if (mPaired <> nil) and ListRange(mPaired, mRange) then
  begin
    mEdits := mEdits + [TTextEdit.Create(mRange, Reordered(mPaired, mDefaults))];
  end;
  AFix := TRuleFix.Create(cTexts[TConstantsText.MoveDefaults].Text, mEdits);
  Result := True;
end;

procedure TDefaultParameterInvalidScan.EnsureResolver;
begin
  // Erst hier die Namensauflösung: Die meisten Dateien haben keinen Standardwert mit eigenem Typ.
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  TRuleDerived.EnsurePinnedResolver(FCache, FResolver, FContext, FFileName);
end;

/// <summary>Typ eines Parameters mit Standardwert; eingebaute einfache Typen (string, Integer …) brauchen
/// keine Auflösung.</summary>
function TDefaultParameterInvalidScan.ParameterType(ATypeNode: TSyntaxNode; out AType: TResolvedSymbol): Boolean;
var
  mName: string;
  mChain: TResolvedSymbol;
begin
  Result := False;
  mName := LowerCase(ATypeNode.Name);
  if (ATypeNode.Kind <> TSyntaxKind.TypeReference) or (ATypeNode.ChildCount > 0) or (Pos('<', mName) > 0) or
    (IndexText(mName, ['string', 'unicodestring', 'ansistring', 'widestring', 'shortstring', 'integer',
    'cardinal', 'int64', 'uint64', 'nativeint', 'nativeuint', 'byte', 'word', 'smallint', 'shortint',
    'longint', 'longword', 'boolean', 'char', 'ansichar', 'widechar', 'double', 'single', 'extended',
    'currency', 'real', 'pointer', 'pchar', 'tobject', 'tclass', 'variant', 'tdatetime']) >= 0) then
  begin
    Exit;
  end;
  EnsureResolver;
  // THash.TVersion: der ganze Name, nicht nur sein erster Teil (der umschließende Record, Alcinoe.Cipher).
  if Pos('.', mName) > 0 then
  begin
    mChain := FResolver.ResolveChain(FContext.Tree, FFileName, ATypeNode.Name.Split(['.']), ATypeNode.StartOffset);
    Result := mChain.Found and FResolver.TypeOf(mChain, AType) and AType.Found;
    Exit;
  end;
  AType := FResolver.ResolveType(FContext.Tree, FFileName, ATypeNode.StartPos);
  Result := AType.Found;
end;

/// <summary>Records und statische Arrays haben keine Standardwerte (E2268).</summary>
function TDefaultParameterInvalidScan.NoDefaultType(const AType: TResolvedSymbol): Boolean;
begin
  Result := (AType.SymbolKind = TIndexSymbolKind.RecordType) or
    ((AType.SymbolKind = TIndexSymbolKind.TypeAlias) and
    (Pos('array[', LowerCase(StringReplace(AType.Signature, ' ', '', [rfReplaceAll]))) > 0));
end;

/// <summary>Attribute des Parameters mit Leerzeichen dahinter ("[ref] "); '' ohne.</summary>
function TDefaultParameterInvalidScan.AttributePrefix(AParameter: TSyntaxNode): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to AParameter.ChildCount - 1 do
  begin
    if AParameter[mIndex].Kind = TSyntaxKind.Attribute then
    begin
      Result := Result + NodeText(AParameter[mIndex]) + ' ';
    end;
  end;
end;

/// <summary>A, B: Integer = 0 wird A: Integer = 0; B: Integer = 0.</summary>
function TDefaultParameterInvalidScan.SeparateDeclarations(AParameter: TSyntaxNode;
  const ANames: TArray<string>): string;
var
  mName: string;
begin
  Result := '';
  for mName in ANames do
  begin
    if Result <> '' then
    begin
      Result := Result + '; ';
    end;
    Result := Result + ModifierText(AParameter) + AttributePrefix(AParameter) + Trim(mName) + ': ' +
      TypeAndDefault(AParameter);
  end;
end;

/// <summary>Typ ohne Standardwerte: Record oder statisches Array (E2268). Mengen jeder Größe nimmt dcc als
/// Standardwert an (E2146 kommt mit Delphi 13 nicht).</summary>
procedure TDefaultParameterInvalidScan.CheckDefaultType(AParameter: TSyntaxNode);
var
  mType: TResolvedSymbol;
  mTypeNode: TSyntaxNode;
begin
  mTypeNode := TRoutineSignatures.ParameterType(AParameter);
  if (mTypeNode = nil) or not ParameterType(mTypeNode, mType) then
  begin
    Exit;
  end;
  if NoDefaultType(mType) then
  begin
    FReport.Add(NodeRange(AParameter), cTexts[TConstantsText.NoDefaultType].Fmt([mTypeNode.Name]),
      TRuleConfidence.High);
  end;
end;

/// <summary>Parameter mit Standardwert: mehrere Namen (E2237), var/out (E2239) und unzulässiger Typ.</summary>
procedure TDefaultParameterInvalidScan.CheckDefaultParameter(AParameter: TSyntaxNode);
var
  mNames: TArray<string>;
begin
  mNames := AParameter.Name.Split([',']);
  if Length(mNames) > 1 then
  begin
    FReport.Add(NodeRange(AParameter), cTexts[TConstantsText.SingleDecl].Fmt([StringReplace(AParameter.Name, ',',
      ', ', [rfReplaceAll])]),
      TRuleConfidence.High, [TRuleFix.Create(cTexts[TConstantsText.DeclareSingle].Text,
      [TTextEdit.Create(NodeRange(AParameter), SeparateDeclarations(AParameter, mNames))])]);
  end;
  if AParameter.Modifier in [TParameterModifier.VarParam, TParameterModifier.OutParam] then
  begin
    FReport.Add(NodeRange(AParameter), cTexts[TConstantsText.VarDefault].Fmt([AParameter.Name,
      Trim(ModifierText(AParameter))]), TRuleConfidence.High);
  end
  else
  begin
    CheckDefaultType(AParameter);
  end;
end;

/// <summary>Parameter ohne Standardwert nach einem mit (E2238); AWithFix hängt die Korrektur an.</summary>
procedure TDefaultParameterInvalidScan.ReportMissingDefault(AParameters, AParameter: TSyntaxNode; AWithFix: Boolean);
var
  mFix: TRuleFix;
  mFixes: TArray<TRuleFix>;
begin
  mFixes := nil;
  if AWithFix and MoveFix(AParameters, mFix) then
  begin
    mFixes := [mFix];
  end;
  FReport.Add(NodeRange(AParameter), cTexts[TConstantsText.NeedsDefault].Fmt([StringReplace(AParameter.Name, ',',
    ', ', [rfReplaceAll])]),
    TRuleConfidence.High, mFixes);
end;

procedure TDefaultParameterInvalidScan.CheckParameters(AParameters: TSyntaxNode);
var
  mIndex: Integer;
  mParameter: TSyntaxNode;
  mSeenDefault, mMoved: Boolean;
begin
  mSeenDefault := False;
  mMoved := False;
  for mIndex := 0 to AParameters.ChildCount - 1 do
  begin
    mParameter := AParameters[mIndex];
    if mParameter.Kind <> TSyntaxKind.Parameter then
    begin
      Continue;
    end;
    if HasDefault(mParameter) then
    begin
      mSeenDefault := True;
      CheckDefaultParameter(mParameter);
    end
    else if mSeenDefault then
    begin
      // Die Korrektur nur am ersten betroffenen Parameter; sie ordnet die ganze Liste.
      ReportMissingDefault(AParameters, mParameter, not mMoved);
      mMoved := True;
    end;
  end;
end;

procedure TDefaultParameterInvalidScan.Visit(ARoot: TSyntaxNode);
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
      if mNode.Kind = TSyntaxKind.Parameters then
      begin
        CheckParameters(mNode);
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

procedure TDefaultParameterInvalidScan.Run;
begin
  if (FContext.Tree = nil) or (FContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  FFileName := FContext.ResolverFileName;
  FResolver := nil;
  try
    Visit(FContext.Tree.Root);
  finally
    if FResolver <> nil then
    begin
      FResolver.UnpinTree;
    end;
  end;
end;

procedure TDefaultParameterInvalidRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TDefaultParameterInvalidScan;
begin
  mScan := TDefaultParameterInvalidScan.Create(AContext, AReport);
  mScan.Run;
end;

end.
