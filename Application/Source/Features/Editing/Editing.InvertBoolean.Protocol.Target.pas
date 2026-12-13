unit Editing.InvertBoolean.Protocol.Target;

// „Boolean umkehren“ über das Protokoll (#715): das umkehrbare Boolean-Symbol an einer Stelle
// finden – Deklaration oder Parameter unter dem Namen (#3096: aus Editing.InvertBoolean.Protocol gelöst).

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver;

/// <summary>Ist ASymbol ein Boolean, das sich umkehren lässt?</summary>
function IsInvertible(const ASymbol: TResolvedSymbol): Boolean;

/// <summary>Wie TNameResolver.Resolve, dazu Namen in Deklarationen: Mitglieder und globale Symbole aus dem
/// Index der Datei, Parameter aus dem Kopf.</summary>
function ResolveAt(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition): TResolvedSymbol;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract;

const
  cBooleanTypes: array[0..4] of string = ('Boolean', 'System.Boolean', 'ByteBool', 'WordBool', 'LongBool');

function IsBooleanType(const ATypeName: string): Boolean;
begin
  Result := IndexText(Trim(ATypeName), cBooleanTypes) >= 0;
end;

/// <summary>Ist ASymbol ein Boolean, das sich umkehren lässt?</summary>
function IsInvertible(const ASymbol: TResolvedSymbol): Boolean;
begin
  Result := False;
  if not ASymbol.Found or (ASymbol.Kind = TResolvedKind.UnitName) or not IsBooleanType(ASymbol.TypeName) then
  begin
    Exit;
  end;
  if MatchText(ASymbol.Name, ['True', 'False', 'Result', 'Self']) then
  begin
    Exit;
  end;
  Result := ASymbol.IsParameter or (ASymbol.SymbolKind in [TIndexSymbolKind.Variable, TIndexSymbolKind.Field,
    TIndexSymbolKind.Constant, TIndexSymbolKind.Property_, TIndexSymbolKind.Method, TIndexSymbolKind.Routine]);
end;

function Inside(const APosition: TTextPosition; const ARange: TTextRange): Boolean;
begin
  Result := ((ARange.StartPos.Line < APosition.Line) or ((ARange.StartPos.Line = APosition.Line) and
    (ARange.StartPos.Character <= APosition.Character))) and ((APosition.Line < ARange.EndPos.Line) or
    ((APosition.Line = ARange.EndPos.Line) and (APosition.Character <= ARange.EndPos.Character)));
end;

/// <summary>Deklaration aus dem Index der Datei, deren Name APosition enthält.</summary>
function DeclarationAt(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition; var AResult: TResolvedSymbol): Boolean;
var
  mSymbol: TIndexSymbol;
begin
  for mSymbol in AResolver.ExtractedUnit(ATree, AFileName).Symbols do
  begin
    if Inside(APosition, mSymbol.SelectionRange) then
    begin
      AResult.Kind := TResolvedKind.Symbol;
      AResult.Name := mSymbol.Name;
      AResult.Container := mSymbol.Container;
      AResult.SymbolKind := mSymbol.Kind;
      AResult.FileName := IfThen(mSymbol.FileName <> '', mSymbol.FileName, AFileName);
      AResult.Range := mSymbol.Range;
      AResult.SelectionRange := mSymbol.SelectionRange;
      AResult.TypeName := mSymbol.TypeName;
      AResult.Visibility := mSymbol.Visibility;
      AResult.Signature := mSymbol.Signature;
      AResult.IsVirtual := mSymbol.IsVirtual;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Innerster Parameter-Knoten namens AToken.Text, der das Token enthält; nil ohne.</summary>
function ParameterNode(ATree: TSyntaxTree; const AToken: TPascalToken): TSyntaxNode;
var
  mFound: TSyntaxNode;
begin
  mFound := nil;
  ATree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode.StartOffset <= AToken.Offset) and (AToken.Offset < ANode.EndOffset);
      if Result and (ANode.Kind = TSyntaxKind.Parameter) and SameText(ANode.Name, AToken.Text) then
      begin
        mFound := ANode;
      end;
    end);
  Result := mFound;
end;

/// <summary>Parameter im Kopf einer Routine an APosition.</summary>
procedure ParameterAt(ATree: TSyntaxTree; const AFileName: string; const APosition: TTextPosition;
  var AResult: TResolvedSymbol);
var
  mToken: TPascalToken;
  mFound, mTypeRef: TSyntaxNode;
begin
  for mToken in ATree.Tokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Identifier) and Inside(APosition, TTextRange.Create(mToken.StartPos,
      mToken.EndPos)) then
    begin
      mFound := ParameterNode(ATree, mToken);
      if mFound = nil then
      begin
        Exit;
      end;
      AResult.Kind := TResolvedKind.Local;
      AResult.Name := mFound.Name;
      AResult.FileName := AFileName;
      AResult.IsParameter := True;
      AResult.SymbolKind := TIndexSymbolKind.Variable;
      AResult.SelectionRange := TTextRange.Create(mToken.StartPos, mToken.EndPos);
      AResult.Range := AResult.SelectionRange;
      mTypeRef := mFound.FindChild(TSyntaxKind.TypeReference);
      if mTypeRef <> nil then
      begin
        AResult.TypeName := mTypeRef.Name;
      end;
      Exit;
    end;
  end;
end;

/// <summary>Wie TNameResolver.Resolve, dazu Namen in Deklarationen: Mitglieder und globale Symbole aus dem
/// Index der Datei, Parameter aus dem Kopf.</summary>
function ResolveAt(AResolver: TNameResolver; ATree: TSyntaxTree; const AFileName: string;
  const APosition: TTextPosition): TResolvedSymbol;
begin
  Result := AResolver.Resolve(ATree, AFileName, APosition);
  if (Result.Kind = TResolvedKind.None) and not DeclarationAt(AResolver, ATree, AFileName, APosition, Result) then
  begin
    ParameterAt(ATree, AFileName, APosition, Result);
  end;
end;

end.
