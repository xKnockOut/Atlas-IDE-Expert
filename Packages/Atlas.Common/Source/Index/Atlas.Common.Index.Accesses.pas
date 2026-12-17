/// <summary>Art einer Verwendung aus dem Syntaxbaum (#2994): lesen, schreiben, aufrufen, Adresse oder Typverweis,
/// gemeinsam für Index, Hervorhebung und Referenzsuche.</summary>
/// <remarks>
/// Art einer Verwendung aus dem Syntaxbaum (#2994): lesen, schreiben, aufrufen, Adresse oder Typverweis.
/// Gemeinsam für den Index (Extractor), das Hervorheben in der Datei (Lsp.DocumentHighlights) und die
/// Referenzsuche (Semantics.References); vorher erkannte nur das Hervorheben eine Zuweisung, und das am
/// Token danach.
///
/// - Schreiben: linke Seite einer Zuweisung (auch über Index, A[I] := …), Laufvariable von for und for-in,
///   Lese- und Schreibangabe einer Property (read FX / write FX), erstes Argument von Inc, Dec, Include,
///   Exclude.
/// - Adresse: @X und Übergabe an einen var- oder out-Parameter, wenn ALookup die Signatur sicher kennt;
///   sonst gilt die Übergabe als Unknown.
/// - Aufruf: X(…), X; als Anweisung. Typumwandlungen T(X) sehen im Baum wie Aufrufe aus; ob X ein Typ ist,
///   weiß erst die Namensauflösung (TIndexAccesses.Refined).
/// - Typverweis: Typangaben (TypeReference) und die rechte Seite von is und as.
/// - Unknown: asm, Stellen ohne Knoten (Attribute, uses) und Übergaben an unbekannte Signaturen.</remarks>
unit Atlas.Common.Index.Accesses;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Index.Contract;

type
  /// <summary>Menge von Zugriffsarten, etwa als Filter von find_references.</summary>
  TIndexAccessSet = set of TIndexAccess;

  TIndexAccesses = class
  public
    /// <summary>Name der Art in Kleinbuchstaben für MCP und JSON: unknown, read, write, call, address, type.
    /// </summary>
    class function Name(AAccess: TIndexAccess): string; static;
    /// <summary>Art zum Namen (ohne Groß-/Kleinschreibung); False bei unbekanntem Namen.</summary>
    class function TryParse(const AText: string; out AAccess: TIndexAccess): Boolean; static;
    /// <summary>Art des Bezeichners ATree.Tokens[ATokenIndex]; ALookup beantwortet die Übergabeart von
    /// Argumenten (nil: Übergaben außer an Inc/Dec/Include/Exclude sind Unknown).</summary>
    class function At(ATree: TSyntaxTree; ATokenIndex: Integer; const ALookup: TFlowSignatureLookup): TIndexAccess;
      static;
    /// <summary>Art nach der Art des Ziels, das die Namensauflösung gefunden hat: Bei Typen ist jede Stelle ein
    /// Typverweis (auch T(X) und T.Create), bei Routinen ist ein Lesen ein Aufruf ohne Klammern; sonst
    /// AAccess.</summary>
    class function Refined(AAccess: TIndexAccess; AKind: TIndexSymbolKind): TIndexAccess; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.TokenCursor;

const
  cAccessNames: array[TIndexAccess] of string = ('unknown', 'read', 'write', 'call', 'address', 'type');
  /// <summary>Standardroutinen, die ihr erstes Argument ändern.</summary>
  cWritingRoutines: array[0..3] of string = ('Inc', 'Dec', 'Include', 'Exclude');

class function TIndexAccesses.Name(AAccess: TIndexAccess): string;
begin
  Result := cAccessNames[AAccess];
end;

class function TIndexAccesses.TryParse(const AText: string; out AAccess: TIndexAccess): Boolean;
var
  mAccess: TIndexAccess;
begin
  for mAccess := Low(TIndexAccess) to High(TIndexAccess) do
  begin
    if SameText(AText, cAccessNames[mAccess]) then
    begin
      AAccess := mAccess;
      Exit(True);
    end;
  end;
  AAccess := TIndexAccess.Unknown;
  Result := False;
end;

/// <summary>Art eines Arguments AExpr im Aufruf ACall.</summary>
function ArgumentAccess(ACall, AExpr: TSyntaxNode; const ALookup: TFlowSignatureLookup): TIndexAccess;
var
  mArgument: Integer;
  mMode: TFlowArgumentMode;
begin
  mArgument := TSyntaxNodes.IndexOf(ACall, AExpr) - 1;
  if (mArgument = 0) and (ACall[0].Kind = TSyntaxKind.Identifier) and
    (IndexText(ACall[0].Name, cWritingRoutines) >= 0) then
  begin
    Exit(TIndexAccess.Write);
  end;
  mMode := TFlowArgumentMode.Unknown;
  if Assigned(ALookup) then
  begin
    mMode := ALookup(ACall, mArgument);
  end;
  case mMode of
    TFlowArgumentMode.Value:
      Result := TIndexAccess.Read;
    TFlowArgumentMode.Reference, TFlowArgumentMode.Output:
      Result := TIndexAccess.Address;
  else
    Result := TIndexAccess.Unknown;
  end;
end;

function ExpressionAccess(AExpr: TSyntaxNode; const ALookup: TFlowSignatureLookup): TIndexAccess; forward;

/// <summary>Art von AExpr als Kind des Ausdrucks AParent (Aufruf, Index, is/as); Read, wenn nichts davon passt.
/// </summary>
function OperandAccess(AParent, AExpr: TSyntaxNode; const ALookup: TFlowSignatureLookup): TIndexAccess;
begin
  Result := TIndexAccess.Read;
  case AParent.Kind of
    TSyntaxKind.Call:
      if AParent[0] = AExpr then
      begin
        Result := TIndexAccess.Call;
      end
      else
      begin
        Result := ArgumentAccess(AParent, AExpr, ALookup);
      end;
    TSyntaxKind.IndexAccess:
      // A[I] := …, Inc(A[I]) und @A[I] ändern A; der Index I wird gelesen.
      if AParent[0] = AExpr then
      begin
        Result := ExpressionAccess(AParent, ALookup);
        if not (Result in [TIndexAccess.Write, TIndexAccess.Address]) then
        begin
          Result := TIndexAccess.Read;
        end;
      end;
    TSyntaxKind.BinaryExpr:
      if MatchText(AParent.Name, ['is', 'as']) and (AParent.ChildCount > 1) and (AParent[1] = AExpr) then
      begin
        Result := TIndexAccess.TypeRef;
      end;
  end;
end;

/// <summary>Art des Ausdrucks AExpr (Bezeichner oder Mitgliedszugriff) nach seiner Stellung im Baum.</summary>
function ExpressionAccess(AExpr: TSyntaxNode; const ALookup: TFlowSignatureLookup): TIndexAccess;
var
  mParent: TSyntaxNode;
begin
  mParent := AExpr.Parent;
  while (mParent <> nil) and (mParent.Kind = TSyntaxKind.ParenExpr) do
  begin
    AExpr := mParent;
    mParent := AExpr.Parent;
  end;
  if mParent = nil then
  begin
    Exit(TIndexAccess.Read);
  end;
  case mParent.Kind of
    TSyntaxKind.AddressOf:
      Result := TIndexAccess.Address;
    TSyntaxKind.AssignStatement:
      if mParent[0] = AExpr then
      begin
        Result := TIndexAccess.Write;
      end
      else
      begin
        Result := TIndexAccess.Read;
      end;
    TSyntaxKind.CallStatement:
      Result := TIndexAccess.Call;
  else
    Result := OperandAccess(mParent, AExpr, ALookup);
  end;
end;

/// <summary>Liegt ANode in einem Knoten der Art AKind (ANode eingeschlossen)?</summary>
function Inside(ANode: TSyntaxNode; AKind: TSyntaxKind): Boolean;
begin
  while ANode <> nil do
  begin
    if ANode.Kind = AKind then
    begin
      Exit(True);
    end;
    ANode := ANode.Parent;
  end;
  Result := False;
end;

/// <summary>Ist ATokens[AIndex] der Name hinter dem Punkt des Mitgliedszugriffs ANode?</summary>
function IsMemberName(ANode: TSyntaxNode; const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.MemberAccess) and (ANode.ChildCount = 1) and
    (ATokens[AIndex].Offset >= ANode[0].EndOffset) and SameText(ANode.Name, ATokens[AIndex].Text);
end;

/// <summary>Ist ATokens[AIndex] die Laufvariable der for-Schleife ANode?</summary>
function IsLoopVariable(ANode: TSyntaxNode; const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (ANode.Kind in [TSyntaxKind.ForStatement, TSyntaxKind.ForInStatement]) and
    SameText(ANode.Name, ATokens[AIndex].Text) and
    ((ANode.ChildCount = 0) or (ATokens[AIndex].Offset < ANode[0].StartOffset));
end;

/// <summary>Lese- oder Schreibangabe einer Property (read FX, write SetX); Unknown sonst.</summary>
function PropertyAccess(ANode: TSyntaxNode; const ATokens: TArray<TPascalToken>; AIndex: Integer): TIndexAccess;
var
  mBefore: Integer;
begin
  Result := TIndexAccess.Unknown;
  if ANode.Kind <> TSyntaxKind.PropertyDecl then
  begin
    Exit;
  end;
  mBefore := PreviousCode(ATokens, AIndex);
  if mBefore < 0 then
  begin
    Exit;
  end;
  if SameText(ATokens[mBefore].Text, 'read') then
  begin
    Result := TIndexAccess.Read;
  end
  else if SameText(ATokens[mBefore].Text, 'write') then
  begin
    Result := TIndexAccess.Write;
  end;
end;

class function TIndexAccesses.At(ATree: TSyntaxTree; ATokenIndex: Integer;
  const ALookup: TFlowSignatureLookup): TIndexAccess;
var
  mTokens: TArray<TPascalToken>;
  mNode: TSyntaxNode;
begin
  Result := TIndexAccess.Unknown;
  mTokens := ATree.Tokens;
  if (ATokenIndex < 0) or (ATokenIndex > High(mTokens)) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mNode := ATree.InnermostAt(mTokens[ATokenIndex].Offset);
  if Inside(mNode, TSyntaxKind.AsmBlock) then
  begin
    Exit;
  end;
  if ((mNode.Kind = TSyntaxKind.Identifier) and (mNode.StartOffset = mTokens[ATokenIndex].Offset)) or
    IsMemberName(mNode, mTokens, ATokenIndex) then
  begin
    Result := ExpressionAccess(mNode, ALookup);
  end
  else if IsLoopVariable(mNode, mTokens, ATokenIndex) then
  begin
    Result := TIndexAccess.Write;
  end
  else if Inside(mNode, TSyntaxKind.TypeReference) then
  begin
    Result := TIndexAccess.TypeRef;
  end
  else
  begin
    Result := PropertyAccess(mNode, mTokens, ATokenIndex);
  end;
end;

class function TIndexAccesses.Refined(AAccess: TIndexAccess; AKind: TIndexSymbolKind): TIndexAccess;
begin
  Result := AAccess;
  case AKind of
    TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias:
      if AAccess in [TIndexAccess.Read, TIndexAccess.Call] then
      begin
        Result := TIndexAccess.TypeRef;
      end;
    TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine:
      if AAccess = TIndexAccess.Read then
      begin
        Result := TIndexAccess.Call;
      end;
  else
    // Felder, Variablen, Konstanten und Properties: die Art aus dem Baum.
    Result := AAccess;
  end;
end;

end.
