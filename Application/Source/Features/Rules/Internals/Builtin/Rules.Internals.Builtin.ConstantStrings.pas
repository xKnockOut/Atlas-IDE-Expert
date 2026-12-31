/// <summary>Text eines Ausdrucks aus Literalen, Zeichencodes und Konstanten ohne Typ, sofern er sicher
/// feststeht.</summary>
/// <remarks>
/// Text eines Ausdrucks, der nur aus Literalen, Zeichencodes, sLineBreak, + und Konstanten ohne Typ der eigenen Unit
/// besteht (#3399 SQL einer Datenmenge, #3400 Text einer Umwandlung). Was sich nicht sicher auswerten lässt, hat
/// keinen Wert.
/// </remarks>
unit Rules.Internals.Builtin.ConstantStrings;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.TypedScope;

type
  TConstantStrings = class
  private
    FScope: TTypedScope;
    FTree: TSyntaxTree;
    /// <summary>Text des Ausdrucks ANode bis zur Tiefe ADepth; False, wenn er sich nicht sicher auswerten
    /// lässt.</summary>
    function TextAt(ANode: TSyntaxNode; ADepth: Integer; out AText: string): Boolean;
    function NamedText(ANode: TSyntaxNode; ADepth: Integer; out AText: string): Boolean;
  public
    /// <summary>AScope und ATree gehören dem Aufrufer und müssen länger leben.</summary>
    constructor Create(AScope: TTypedScope; ATree: TSyntaxTree);
    /// <summary>Text des Ausdrucks ANode; False, wenn er nicht sicher feststeht (auch für nil).</summary>
    function TextOf(ANode: TSyntaxNode; out AText: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Semantics.ConstantTexts,
  Atlas.Common.Semantics.NameResolver;

const
  cMaxDepth = 8;

constructor TConstantStrings.Create(AScope: TTypedScope; ATree: TSyntaxTree);
begin
  inherited Create;
  FScope := AScope;
  FTree := ATree;
end;

function TConstantStrings.TextOf(ANode: TSyntaxNode; out AText: string): Boolean;
begin
  Result := TextAt(ANode, 0, AText);
end;

function TConstantStrings.TextAt(ANode: TSyntaxNode; ADepth: Integer; out AText: string): Boolean;
var
  mLeft, mRight: string;
begin
  AText := '';
  Result := (ANode <> nil) and (ADepth <= cMaxDepth);
  if not Result then
  begin
    Exit;
  end;
  if TStringLiterals.PlainText(FScope.Text(ANode), AText) then
  begin
    Exit;
  end;
  AText := '';
  case ANode.Kind of
    TSyntaxKind.ParenExpr:
      Result := (ANode.ChildCount = 1) and TextAt(ANode[0], ADepth + 1, AText);
    TSyntaxKind.BinaryExpr:
      begin
        Result := (ANode.Name = '+') and (ANode.ChildCount = 2) and TextAt(ANode[0], ADepth + 1, mLeft) and
          TextAt(ANode[1], ADepth + 1, mRight);
        if Result then
        begin
          AText := mLeft + mRight;
        end;
      end;
    TSyntaxKind.Identifier, TSyntaxKind.MemberAccess:
      Result := NamedText(ANode, ADepth, AText);
  else
    Result := False;
  end;
end;

/// <summary>Text der Konstante ohne Typ, die ANode benennt (eigene Unit); sLineBreak ist #13#10 wie in TStringLiterals.PlainText.</summary>
function TConstantStrings.NamedText(ANode: TSyntaxNode; ADepth: Integer; out AText: string): Boolean;
var
  mName: string;
  mSymbol: TResolvedSymbol;
begin
  AText := '';
  mName := TSyntaxNodes.DottedName(ANode);
  if SameText(mName, 'sLineBreak') then
  begin
    AText := TStringLiterals.cPlainLineBreak;
    Exit(True);
  end;
  Result := mName <> '';
  if Result then
  begin
    mSymbol := FScope.Resolver.ResolveChain(FTree, FScope.FileName, mName.Split(['.']), ANode.StartOffset);
    Result := TextAt(TConstantTexts.DeclarationValue(FTree, FScope.FileName, mSymbol), ADepth + 1, AText);
  end;
end;

end.
