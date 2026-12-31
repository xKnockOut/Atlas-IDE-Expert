/// <summary>Eingaben von außen, deren Umwandlung unchecked-conversion meldet, aus der Option sources.</summary>
/// <remarks>
/// Eingaben, die unchecked-conversion meldet (#932, #3400): Der Wert, den StrToInt &amp; Co. umwandeln, stammt von
/// außen. Die Option "sources" nennt sie auf drei Arten:
///   - Name einer Eigenschaft (Text, Cells, Lines, Values, ValueFromIndex): X.Text, X.Cells[…], nach dem Namen,
///   - Name einer Routine (ParamStr, GetEnvironmentVariable): jeder Aufruf dieses Namens,
///   - Typ.Mitglied (TIniFile.ReadString, TJSONValue.Value, TField.AsString): Aufruf oder Eigenschaft, aufgelöst
///     über die Deklaration; ohne Auflösung gilt der deklarierte Typ des Empfängers.
/// Hüllen wie Trim(…) und Klammern zählen nicht.
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.ConversionSources;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Semantics.NameResolver,
  Rules.Contract,
  Rules.Internals.TypedScope,
  Rules.Internals.Builtin.MemberSources;

type
  TConversionSources = class(TTypedExpressionRun)
  private
    FNames: TArray<string>;
    FSources: TArray<TMemberSource>;
    FDeclared: TDeclaredTypes;
    function TypedEntriesFor(const AMember: string): TArray<TMemberSource>;
    function ReceiverIs(AReceiver: TSyntaxNode; const ATypeName: string): Boolean;
    function LooksLike(AReceiver: TSyntaxNode; const AEntries: TArray<TMemberSource>): Boolean;
    function ResolvesTo(const ACandidates: TArray<TResolvedSymbol>; ANode: TSyntaxNode;
      const AEntries: TArray<TMemberSource>): Boolean;
    function IsNamedInput(ANode: TSyntaxNode): Boolean;
    function IsCallInput(ANode: TSyntaxNode): Boolean;
    function IsPropertyInput(ANode: TSyntaxNode): Boolean;
  public
    /// <summary>Lauf über AContext mit Bericht AReport und den Quellen aus AEntries.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport; const AEntries: TArray<string>);
    destructor Destroy; override;
    /// <summary>Die Eingabe, die AArgument umwandelt, hinter Klammern und Hüllen wie Trim(…); nil, wenn es keine ist.
    /// </summary>
    function SourceOf(AArgument: TSyntaxNode): TSyntaxNode;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Trees;

const
  // Hüllen, durch die die Eingabe unverändert geprüft wird: StrToInt(Trim(Edit.Text)).
  cTransparentCalls: array[0..3] of string = ('Trim', 'TrimLeft', 'TrimRight', 'Copy');
  // Feldzugriffe, deren Ergebnis ein TField ist.
  cFieldGetters: array[0..1] of string = ('FieldByName', 'FindField');

constructor TConversionSources.Create(const AContext: TRuleContext; const AReport: IRuleReport;
  const AEntries: TArray<string>);
var
  mSource: TMemberSource;
begin
  inherited Create(AContext, AReport);
  FDeclared := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
  FSources := TMemberSources.Parse(AEntries);
  for mSource in FSources do
  begin
    if mSource.TypeName = '' then
    begin
      FNames := FNames + [mSource.Member];
    end;
  end;
end;

destructor TConversionSources.Destroy;
begin
  FDeclared.Free;
  inherited Destroy;
end;

/// <summary>Die Einträge mit Typ für das Mitglied AMember.</summary>
function TConversionSources.TypedEntriesFor(const AMember: string): TArray<TMemberSource>;
var
  mSource: TMemberSource;
begin
  Result := nil;
  for mSource in FSources do
  begin
    if (mSource.TypeName <> '') and SameText(mSource.Member, AMember) then
    begin
      Result := Result + [mSource];
    end;
  end;
end;

/// <summary>Hat der Empfänger AReceiver den deklarierten Typ ATypeName? Ein Feld (TField) ist auch ein
/// FieldByName(…)-Aufruf.</summary>
function TConversionSources.ReceiverIs(AReceiver: TSyntaxNode; const ATypeName: string): Boolean;
var
  mType: string;
begin
  mType := TypeNameOf(AReceiver);
  if (mType = '') and (AReceiver.Kind = TSyntaxKind.Identifier) then
  begin
    mType := FDeclared.DeclaredType(AReceiver.Name, AReceiver.StartPos);
  end;
  Result := SameText(mType, ATypeName) or (SameText(ATypeName, 'TField') and (AReceiver.Kind = TSyntaxKind.Call) and
    MatchText(AReceiver.Name, cFieldGetters));
end;

/// <summary>Ohne Auflösung: Hat der Empfänger AReceiver den Typ eines Eintrags von AEntries?</summary>
function TConversionSources.LooksLike(AReceiver: TSyntaxNode; const AEntries: TArray<TMemberSource>): Boolean;
var
  mEntry: TMemberSource;
begin
  Result := False;
  for mEntry in AEntries do
  begin
    Result := Result or ((AReceiver <> nil) and ReceiverIs(AReceiver, mEntry.TypeName));
  end;
end;

/// <summary>Meinen alle aufgelösten Deklarationen ACandidates (und sind sie an der Stelle ANode sicher) einen
/// Eintrag von AEntries?</summary>
function TConversionSources.ResolvesTo(const ACandidates: TArray<TResolvedSymbol>; ANode: TSyntaxNode;
  const AEntries: TArray<TMemberSource>): Boolean;
var
  mCandidate: TResolvedSymbol;
begin
  Result := True;
  for mCandidate in ACandidates do
  begin
    Result := Result and TMemberSources.MatchesAny(AEntries, mCandidate, FContext.Index) and
      FScope.DeclarationSure(mCandidate, ANode);
  end;
end;

/// <summary>Eigenschaft nach dem Namen: Edit.Text, Grid.Cells[C, R], List.Values['K'].</summary>
function TConversionSources.IsNamedInput(ANode: TSyntaxNode): Boolean;
begin
  case ANode.Kind of
    TSyntaxKind.MemberAccess:
      Result := MatchText(ANode.Name, FNames);
    TSyntaxKind.IndexAccess:
      Result := (ANode.ChildCount > 0) and (ANode[0].Kind = TSyntaxKind.MemberAccess) and
        MatchText(ANode.Name, FNames);
  else
    Result := False;
  end;
end;

/// <summary>Aufruf einer Routine oder Methode aus der Liste: ParamStr(1), Ini.ReadString(…).</summary>
function TConversionSources.IsCallInput(ANode: TSyntaxNode): Boolean;
var
  mEntries: TArray<TMemberSource>;
  mCandidates: TArray<TResolvedSymbol>;
  mReceiver: TSyntaxNode;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount > 0);
  if not Result then
  begin
    Exit;
  end;
  if MatchText(ANode.Name, FNames) then
  begin
    Exit;
  end;
  mEntries := TypedEntriesFor(ANode.Name);
  mCandidates := nil;
  if Length(mEntries) > 0 then
  begin
    mCandidates := FScope.Resolver.CallCandidates(FContext.Tree, FScope.FileName, ANode[0]);
  end;
  if Length(mCandidates) > 0 then
  begin
    Exit(ResolvesTo(mCandidates, ANode, mEntries));
  end;
  mReceiver := nil;
  if (ANode[0].Kind = TSyntaxKind.MemberAccess) and (ANode[0].ChildCount = 1) then
  begin
    mReceiver := ANode[0][0];
  end;
  Result := LooksLike(mReceiver, mEntries);
end;

/// <summary>Eigenschaft mit Typ aus der Liste: Json.Value, Query.FieldByName('X').AsString.</summary>
function TConversionSources.IsPropertyInput(ANode: TSyntaxNode): Boolean;
var
  mEntries: TArray<TMemberSource>;
  mSymbol, mType: TResolvedSymbol;
  mTypeFound: Boolean;
begin
  mEntries := TypedEntriesFor(ANode.Name);
  Result := (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and (Length(mEntries) > 0) and
    not ((ANode.Parent <> nil) and (ANode.Parent.Kind = TSyntaxKind.Call) and (ANode.Parent[0] = ANode));
  if not Result then
  begin
    Exit;
  end;
  if FScope.Resolver.NodeType(FContext.Tree, FScope.FileName, ANode, mSymbol, mType, mTypeFound) and mSymbol.Found then
  begin
    Exit(ResolvesTo([mSymbol], ANode, mEntries));
  end;
  Result := LooksLike(ANode[0], mEntries);
end;

function TConversionSources.SourceOf(AArgument: TSyntaxNode): TSyntaxNode;
var
  mNode: TSyntaxNode;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht): durch Klammern und Hüllen wie Trim(…) hindurch.
  mNode := TSyntaxNodes.Unparen(AArgument);
  while (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount > 1) and MatchText(mNode.Name, cTransparentCalls) do
  begin
    mNode := TSyntaxNodes.Unparen(mNode[1]);
  end;
  Result := nil;
  if IsNamedInput(mNode) or IsCallInput(mNode) or IsPropertyInput(mNode) then
  begin
    Result := mNode;
  end;
end;

end.
