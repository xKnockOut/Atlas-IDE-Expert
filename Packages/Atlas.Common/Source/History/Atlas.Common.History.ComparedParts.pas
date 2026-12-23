/// <summary>Ein Stand einer Unit für den Vergleich nach Klassen und Methoden: Teile (TStructuredParts) und die Namen,
/// die sie deklarieren.</summary>
/// <remarks>
/// Gelesen wird der Text aus allen Zweigen von $IFDEF oder nur aus denen, die der Compiler liest (AActive). Beide
/// Stände eines Vergleichs brauchen dieselbe Lesart, sonst fehlte auf einer Seite, was nur im inaktiven Zweig steht.
/// Der Baum lebt so lange wie der Stand, weil die deklarierten Namen erst bei Bedarf gesucht werden.</remarks>
unit Atlas.Common.History.ComparedParts;

interface

uses
  System.Generics.Collections,
  Atlas.Common.History.StructuredParts,
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Namen, die ein Teil deklariert, klein geschrieben.</summary>
  TDeclaredNames = record
    /// <summary>Alle, auch Parameter und lokale Variablen.</summary>
    Own: TArray<string>;
    /// <summary>Die, die auch andere Teile verwenden: der Teil selbst und die Werte einer Aufzählung.</summary>
    Shared: TArray<string>;
  end;

  /// <summary>Ein Stand, zerlegt.</summary>
  TComparedStand = class
  private
    /// <summary>Baum des Stands; nil bei leerem Text.</summary>
    FTree: TSyntaxTree;
    FParsed: Boolean;
    FFailedLine: Integer;
    FParts: TArray<TStructuredPart>;
    /// <summary>Hängt die Namen, die ANode in APart deklariert, an AOwn und, wenn andere Teile sie verwenden, an
    /// AShared.</summary>
    procedure AddDeclared(ANode: TSyntaxNode; const APart: TStructuredPart; AOwn, AShared: TList<string>);
    /// <summary>Hängt die Namen aus dem Stück APiece von APart an AOwn und AShared.</summary>
    procedure AddPiece(const APart: TStructuredPart; APiece: Integer; AOwn, AShared: TList<string>);
    /// <summary>Namen, die ANode selbst deklariert; nil bei anderen Knoten.</summary>
    function NamesOf(ANode: TSyntaxNode): TArray<string>;
  public
    /// <summary>Zerlegt AText, gelesen aus allen bzw. nur aus den aktiven Zweigen (AActive); ein leerer Text ist ein
    /// Stand ohne Teile.</summary>
    constructor Create(const AText: string; AActive: Boolean = False);
    destructor Destroy; override;
    /// <summary>Namen, die der Teil APart dieses Stands deklariert.</summary>
    function DeclaredBy(const APart: TStructuredPart): TDeclaredNames;
    /// <summary>Ließ sich der Text zerlegen? Sonst gibt es keine Teile.</summary>
    property Parsed: Boolean read FParsed;
    /// <summary>Ohne Parsed: Zeile des ersten Syntaxfehlers ab 0.</summary>
    property FailedLine: Integer read FFailedLine;
    /// <summary>Teile in der Reihenfolge des Texts, der Rest zuletzt.</summary>
    property Parts: TArray<TStructuredPart> read FParts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.RoutineLocals,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Names;

{ TComparedStand }

constructor TComparedStand.Create(const AText: string; AActive: Boolean);
begin
  inherited Create;
  FParsed := AText.Trim = '';
  if FParsed then
  begin
    Exit;
  end;
  if AActive then
  begin
    FTree := TSyntaxTreeCache.ParseFile('', AText);
  end
  else
  begin
    FTree := TSyntaxTreeCache.Parse(AText);
  end;
  FParsed := Length(FTree.Diagnostics) = 0;
  if FParsed then
  begin
    FParts := TStructuredParts.Collect(FTree, AText);
  end
  else
  begin
    FFailedLine := FTree.Diagnostics[0].StartPos.Line;
  end;
end;

destructor TComparedStand.Destroy;
begin
  FTree.Free;
  inherited Destroy;
end;

function TComparedStand.NamesOf(ANode: TSyntaxNode): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  case ANode.Kind of
    TSyntaxKind.TypeDecl, TSyntaxKind.ConstDecl, TSyntaxKind.VarDecl, TSyntaxKind.Field, TSyntaxKind.PropertyDecl,
    TSyntaxKind.Parameter, TSyntaxKind.InlineVar, TSyntaxKind.InlineConst, TSyntaxKind.ExceptionHandler:
      Result := TTextNames.SplitList(TRoutineSignatures.WithoutTypeParams(ANode.Name));
    TSyntaxKind.RoutineDecl, TSyntaxKind.RoutineHeader:
      Result := TArray<string>.Create(TTextNames.LastPart(TRoutineSignatures.WithoutTypeParams(ANode.Name)));
    TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement:
      if TRoutineLocals.IsInlineFor(FTree.Tokens, ANode) then
      begin
        Result := TArray<string>.Create(ANode.Name);
      end;
    TSyntaxKind.EnumType, TSyntaxKind.GenericParams:
      begin
        SetLength(Result, ANode.ChildCount);
        for mIndex := 0 to ANode.ChildCount - 1 do
        begin
          Result[mIndex] := ANode[mIndex].Name;
        end;
      end;
  else
    ; // Alles andere deklariert nichts.
  end;
end;

procedure TComparedStand.AddDeclared(ANode: TSyntaxNode; const APart: TStructuredPart; AOwn,
  AShared: TList<string>);
var
  mName: string;
begin
  for mName in NamesOf(ANode) do
  begin
    AOwn.Add(mName.ToLower);
    // Von einer Routine kennen die anderen nur den Namen, nicht Parameter, lokale Variablen und innere Routinen.
    if (APart.Kind <> TStructuredPartKind.Routine) or SameText(mName, APart.DeclaredName) then
    begin
      AShared.Add(mName.ToLower);
    end;
  end;
end;

procedure TComparedStand.AddPiece(const APart: TStructuredPart; APiece: Integer; AOwn, AShared: TList<string>);
var
  mPart: TStructuredPart;
  mFrom, mTo: Integer;
begin
  mPart := APart;
  mFrom := APart.Pieces[APiece].Offset;
  mTo := APart.Pieces[APiece].EndOffset;
  FTree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    begin
      Result := (ANode.StartOffset < mTo) and (ANode.EndOffset > mFrom);
      if Result and (ANode.StartOffset >= mFrom) then
      begin
        AddDeclared(ANode, mPart, AOwn, AShared);
      end;
    end);
end;

function TComparedStand.DeclaredBy(const APart: TStructuredPart): TDeclaredNames;
var
  mOwn, mShared: TList<string>;
  mPiece: Integer;
begin
  mShared := nil;
  mOwn := TList<string>.Create;
  try
    mShared := TList<string>.Create;
    for mPiece := 0 to High(APart.Pieces) do
    begin
      AddPiece(APart, mPiece, mOwn, mShared);
    end;
    Result.Own := mOwn.ToArray;
    Result.Shared := mShared.ToArray;
  finally
    mShared.Free;
    mOwn.Free;
  end;
end;

end.
