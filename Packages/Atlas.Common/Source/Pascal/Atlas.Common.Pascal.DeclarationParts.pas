/// <summary>Teile einer Unit auf oberster Ebene (Typen, Routinen, Konstanten, Variablen, initialization) mit Bereich
/// und Besitzer.</summary>
/// <remarks>
/// Teile einer Unit auf oberster Ebene (#2154, #2294): Typdeklarationen, Routinen samt Methodenrümpfen,
/// Konstanten, Variablen sowie initialization und finalization, je mit Bereich im Quelltext.
///
/// - Owner ist der Name auf oberster Ebene, zu dem ein Teil gehört: Methodenrümpfe (TFoo.Bar, TFoo&lt;T&gt;.Bar,
///   TFoo.TInner.Bar) gehören zu TFoo, die Deklaration im interface und der Rumpf einer freien Routine zum
///   Routinennamen. So bildet „Unit aufteilen“ Knoten, die sich nicht weiter zerlegen lassen.
/// - Der Bereich beginnt bei den Kommentaren direkt über der Deklaration (XML-Doku, Begründungen; höchstens eine
///   Leerzeile dazwischen), damit Zeilen und Texte die Doku mitzählen.
/// - Names: alle Namen, die ein Teil deklariert (bei var A, B: beide; bei Aufzählungen auch die Werte), über die
///   andere Teile ihn verwenden.</remarks>
unit Atlas.Common.Pascal.DeclarationParts;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
{$SCOPEDENUMS ON}
  TDeclarationPartKind = (TypeDecl, Routine, Constant, Variable, Section);
  /// <summary>Art der Typdeklaration (Other: Alias, Zeiger, Methodentyp, Array usw.).</summary>
  TDeclarationShape = (Other, ClassType, InterfaceType, RecordType, EnumType);
{$SCOPEDENUMS OFF}

  TDeclarationPart = record
    /// <summary>Name auf oberster Ebene (TFoo bei TFoo.Bar), bei initialization und finalization
    /// 'initialization'.</summary>
    Owner: string;
    /// <summary>Name des Teils wie deklariert (TFoo, TFoo.Bar, Bar, cX), Typparameter entfernt.</summary>
    Name: string;
    /// <summary>Deklarierte Namen (Bezeichner, über die andere Teile diesen verwenden).</summary>
    Names: TArray<string>;
    Kind: TDeclarationPartKind;
    /// <summary>Bei Typdeklarationen die Art des Typs, sonst Other.</summary>
    Shape: TDeclarationShape;
    /// <summary>Steht im interface-Abschnitt.</summary>
    InInterface: Boolean;
    /// <summary>Routine mit Rumpf im implementation-Teil.</summary>
    IsBody: Boolean;
    /// <summary>Vorwärtsdeklaration eines Typs (TFoo = class;).</summary>
    IsForward: Boolean;
    /// <summary>Anfang samt Kommentaren darüber (Offset ab 0).</summary>
    StartOffset: Integer;
    /// <summary>Anfang der Deklaration selbst, ohne Kommentare.</summary>
    DeclOffset: Integer;
    EndOffset: Integer;
    /// <summary>Bei Rümpfen: Ende des Kopfs (Parameter, Ergebnis); sonst EndOffset.</summary>
    HeaderEndOffset: Integer;
    /// <summary>Zeilen ab 0, samt Kommentaren darüber.</summary>
    StartLine: Integer;
    /// <summary>Zeile der Deklaration selbst ab 0.</summary>
    DeclLine: Integer;
    EndLine: Integer;
    /// <summary>Vorfahren und Interfaces bei Klassen, Interfaces, Objekten und Helfern (dort der Zieltyp).
    /// </summary>
    Ancestors: TArray<string>;
    /// <summary>Mitglieder mit private oder protected (ohne strict), die andere Typen derselben Unit sehen.
    /// </summary>
    UnitVisibleMembers: TArray<string>;
    /// <summary>Alle Mitgliedernamen eines Typs.</summary>
    Members: TArray<string>;
    /// <summary>Codezeilen der Deklaration ohne Kommentare darüber, XML-Doku, Leerzeilen und Direktiven
    /// (TSyntaxTree.CodeLines, wie metric-unit-length, #4158).</summary>
    CodeLines: Integer;
  end;

  TDeclarationParts = class
  public
    /// <summary>Teile von ATree in Quelltextreihenfolge; nil ohne Baum.</summary>
    class function Collect(ATree: TSyntaxTree): TArray<TDeclarationPart>; static;
    /// <summary>Name auf oberster Ebene zu einem Routinennamen: TFoo.Bar → TFoo, TFoo&lt;T&gt;.Bar → TFoo,
    /// Bar → Bar.</summary>
    class function OwnerOf(const ARoutineName: string): string; static;
    /// <summary>Anfang der Kommentare direkt über ANode (höchstens eine Leerzeile dazwischen); ohne Kommentar
    /// ANode.StartOffset. ALine: Zeile dieses Anfangs ab 0.</summary>
    class function CommentStart(ATree: TSyntaxTree; ANode: TSyntaxNode; out ALine: Integer): Integer; static;
    /// <summary>Typknoten unter der Typdeklaration ADecl (ohne GenericParams und Attribute); nil ohne.</summary>
    class function TypeNodeOf(ADecl: TSyntaxNode): TSyntaxNode; static;
    /// <summary>Teil, in dem AOffset liegt (binär gesucht; AParts nach Offset sortiert wie von Collect); -1 ohne.
    /// </summary>
    class function PartAt(const AParts: TArray<TDeclarationPart>; AOffset: Integer): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.RoutineSignatures,
  Atlas.Text.Names;

type
  /// <summary>Sammelt die Teile über die Abschnitte der Unit.</summary>
  TPartCollector = class
  private
    FTree: TSyntaxTree;
    FParts: TArray<TDeclarationPart>;
    FCount: Integer;
    function LeadingStart(ANode: TSyntaxNode; out ALine: Integer): Integer;
    function NewPart(ANode: TSyntaxNode; AKind: TDeclarationPartKind; const AName: string;
      AInInterface: Boolean): Integer;
    procedure AddTypeDecl(ANode: TSyntaxNode; AInInterface: Boolean);
    procedure AddRoutine(ANode: TSyntaxNode; AInInterface: Boolean);
    procedure AddNamed(ANode: TSyntaxNode; AKind: TDeclarationPartKind; AInInterface: Boolean);
    procedure AddSection(ANode: TSyntaxNode; AInInterface: Boolean);
  public
    constructor Create(ATree: TSyntaxTree);
    function Run: TArray<TDeclarationPart>;
  end;

/// <summary>Namen aus einer Liste "A,B" (Felder, Variablen) an AList anhängen.</summary>
procedure AppendNames(var AList: TArray<string>; const ANames: string);
var
  mName: string;
begin
  for mName in ANames.Split([',']) do
  begin
    if Trim(mName) <> '' then
    begin
      AList := AList + [Trim(mName)];
    end;
  end;
end;

/// <summary>Mitglieder eines Klassen- oder Recordtyps: alle Namen und die, die andere Typen der Unit sehen.
/// </summary>
procedure CollectMembers(AType: TSyntaxNode; var APart: TDeclarationPart);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mVisible: Boolean;
  mNames: TArray<string>;
begin
  mVisible := False;
  for mIndex := 0 to AType.ChildCount - 1 do
  begin
    mChild := AType[mIndex];
    if mChild.Kind = TSyntaxKind.Visibility then
    begin
      mVisible := (mChild.Name = 'private') or (mChild.Name = 'protected');
      Continue;
    end;
    if not (mChild.Kind in [TSyntaxKind.Field, TSyntaxKind.PropertyDecl, TSyntaxKind.RoutineHeader]) then
    begin
      Continue;
    end;
    mNames := nil;
    AppendNames(mNames, mChild.Name);
    APart.Members := APart.Members + mNames;
    if mVisible then
    begin
      APart.UnitVisibleMembers := APart.UnitVisibleMembers + mNames;
    end;
  end;
end;

{ TPartCollector }

constructor TPartCollector.Create(ATree: TSyntaxTree);
begin
  inherited Create;
  FTree := ATree;
end;

function TPartCollector.LeadingStart(ANode: TSyntaxNode; out ALine: Integer): Integer;
begin
  Result := TDeclarationParts.CommentStart(FTree, ANode, ALine);
end;

function TPartCollector.NewPart(ANode: TSyntaxNode; AKind: TDeclarationPartKind; const AName: string;
  AInInterface: Boolean): Integer;
var
  mPart: TDeclarationPart;
begin
  mPart := Default(TDeclarationPart);
  mPart.Kind := AKind;
  mPart.Name := AName;
  mPart.Owner := AName;
  mPart.InInterface := AInInterface;
  mPart.DeclOffset := ANode.StartOffset;
  mPart.StartOffset := LeadingStart(ANode, mPart.StartLine);
  mPart.EndOffset := ANode.EndOffset;
  mPart.HeaderEndOffset := ANode.EndOffset;
  mPart.EndLine := ANode.EndPos.Line;
  mPart.DeclLine := ANode.StartPos.Line;
  mPart.CodeLines := FTree.CodeLines(ANode.StartOffset, ANode.EndOffset, nil);
  if FCount = Length(FParts) then
  begin
    SetLength(FParts, 2 * FCount + 16);
  end;
  FParts[FCount] := mPart;
  Result := FCount;
  Inc(FCount);
end;

function ShapeOf(AKind: TSyntaxKind): TDeclarationShape;
begin
  case AKind of
    TSyntaxKind.ClassType:
      Result := TDeclarationShape.ClassType;
    TSyntaxKind.InterfaceType:
      Result := TDeclarationShape.InterfaceType;
    TSyntaxKind.RecordType:
      Result := TDeclarationShape.RecordType;
  else
    Result := TDeclarationShape.Other;
  end;
end;

procedure TPartCollector.AddTypeDecl(ANode: TSyntaxNode; AInInterface: Boolean);
var
  mAt, mIndex: Integer;
  mType: TSyntaxNode;
begin
  mAt := NewPart(ANode, TDeclarationPartKind.TypeDecl, TTextNames.WithoutGenerics(ANode.Name), AInInterface);
  FParts[mAt].Names := [FParts[mAt].Name];
  mType := TDeclarationParts.TypeNodeOf(ANode);
  if mType = nil then
  begin
    Exit;
  end;
  FParts[mAt].IsForward := mType.Kind = TSyntaxKind.ForwardType;
  case mType.Kind of
    TSyntaxKind.ClassType, TSyntaxKind.InterfaceType, TSyntaxKind.ObjectType, TSyntaxKind.HelperType,
    TSyntaxKind.RecordType:
      begin
        FParts[mAt].Shape := ShapeOf(mType.Kind);
        for mIndex := 0 to mType.ChildCount - 1 do
        begin
          if mType[mIndex].Kind = TSyntaxKind.TypeReference then
          begin
            FParts[mAt].Ancestors := FParts[mAt].Ancestors + [TTextNames.WithoutGenerics(mType[mIndex].Name)];
          end;
        end;
        CollectMembers(mType, FParts[mAt]);
      end;
    TSyntaxKind.EnumType:
      begin
        FParts[mAt].Shape := TDeclarationShape.EnumType;
        for mIndex := 0 to mType.ChildCount - 1 do
        begin
          if mType[mIndex].Name <> '' then
          begin
            FParts[mAt].Names := FParts[mAt].Names + [mType[mIndex].Name];
          end;
        end;
      end;
  end;
end;

procedure TPartCollector.AddRoutine(ANode: TSyntaxNode; AInInterface: Boolean);
var
  mAt: Integer;
  mHeader: TSyntaxNode;
begin
  mAt := NewPart(ANode, TDeclarationPartKind.Routine, TRoutineSignatures.WithoutTypeParams(ANode.Name), AInInterface);
  FParts[mAt].Owner := TDeclarationParts.OwnerOf(ANode.Name);
  FParts[mAt].Names := [FParts[mAt].Owner];
  mHeader := ANode.FindChild(TSyntaxKind.RoutineHeader);
  FParts[mAt].IsBody := not AInInterface and ((ANode.FindChild(TSyntaxKind.Block) <> nil) or
    (ANode.FindChild(TSyntaxKind.AsmBlock) <> nil));
  if mHeader <> nil then
  begin
    FParts[mAt].HeaderEndOffset := mHeader.EndOffset;
  end;
end;

procedure TPartCollector.AddNamed(ANode: TSyntaxNode; AKind: TDeclarationPartKind; AInInterface: Boolean);
var
  mAt: Integer;
  mNames: TArray<string>;
begin
  mNames := nil;
  AppendNames(mNames, ANode.Name);
  if Length(mNames) = 0 then
  begin
    Exit;
  end;
  mAt := NewPart(ANode, AKind, mNames[0], AInInterface);
  FParts[mAt].Names := mNames;
end;

procedure TPartCollector.AddSection(ANode: TSyntaxNode; AInInterface: Boolean);
var
  mIndex, mInner: Integer;
  mChild: TSyntaxNode;
begin
  for mIndex := 0 to ANode.ChildCount - 1 do
  begin
    mChild := ANode[mIndex];
    case mChild.Kind of
      TSyntaxKind.TypeSection:
        for mInner := 0 to mChild.ChildCount - 1 do
        begin
          if mChild[mInner].Kind = TSyntaxKind.TypeDecl then
          begin
            AddTypeDecl(mChild[mInner], AInInterface);
          end;
        end;
      TSyntaxKind.ConstSection:
        for mInner := 0 to mChild.ChildCount - 1 do
        begin
          if mChild[mInner].Kind = TSyntaxKind.ConstDecl then
          begin
            AddNamed(mChild[mInner], TDeclarationPartKind.Constant, AInInterface);
          end;
        end;
      TSyntaxKind.VarSection:
        for mInner := 0 to mChild.ChildCount - 1 do
        begin
          if mChild[mInner].Kind = TSyntaxKind.VarDecl then
          begin
            AddNamed(mChild[mInner], TDeclarationPartKind.Variable, AInInterface);
          end;
        end;
      TSyntaxKind.RoutineDecl:
        AddRoutine(mChild, AInInterface);
    end;
  end;
end;

function TPartCollector.Run: TArray<TDeclarationPart>;
var
  mIndex, mAt: Integer;
  mSection: TSyntaxNode;
begin
  FCount := 0;
  FParts := nil;
  for mIndex := 0 to FTree.Root.ChildCount - 1 do
  begin
    mSection := FTree.Root[mIndex];
    case mSection.Kind of
      TSyntaxKind.InterfaceSection:
        AddSection(mSection, True);
      TSyntaxKind.ImplementationSection:
        AddSection(mSection, False);
      TSyntaxKind.InitializationSection, TSyntaxKind.FinalizationSection:
        begin
          mAt := NewPart(mSection, TDeclarationPartKind.Section, 'initialization', False);
          FParts[mAt].IsBody := True;
          FParts[mAt].HeaderEndOffset := mSection.StartOffset;
        end;
    end;
  end;
  Result := Copy(FParts, 0, FCount);
end;

{ TDeclarationParts }

class function TDeclarationParts.Collect(ATree: TSyntaxTree): TArray<TDeclarationPart>;
var
  mCollector: TPartCollector;
begin
  Result := nil;
  if (ATree = nil) or (ATree.Root = nil) then
  begin
    Exit;
  end;
  mCollector := TPartCollector.Create(ATree);
  try
    Result := mCollector.Run;
  finally
    mCollector.Free;
  end;
end;

class function TDeclarationParts.CommentStart(ATree: TSyntaxTree; ANode: TSyntaxNode; out ALine: Integer): Integer;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := ANode.StartOffset;
  ALine := ANode.StartPos.Line;
  mTokens := ATree.Tokens;
  mIndex := ATree.FirstTokenFrom(ANode.StartOffset) - 1;
  while (mIndex >= 0) and (mTokens[mIndex].Kind = TPascalTokenKind.Comment) and
    (ALine - mTokens[mIndex].EndPos.Line <= 2) do
  begin
    Result := mTokens[mIndex].Offset;
    ALine := mTokens[mIndex].StartPos.Line;
    Dec(mIndex);
  end;
end;

class function TDeclarationParts.OwnerOf(const ARoutineName: string): string;
var
  mDot: Integer;
begin
  Result := TRoutineSignatures.WithoutTypeParams(ARoutineName);
  mDot := Pos('.', Result);
  if mDot > 0 then
  begin
    Result := Copy(Result, 1, mDot - 1);
  end;
end;

class function TDeclarationParts.TypeNodeOf(ADecl: TSyntaxNode): TSyntaxNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ADecl.ChildCount - 1 do
  begin
    if not (ADecl[mIndex].Kind in [TSyntaxKind.GenericParams, TSyntaxKind.Attribute]) then
    begin
      Exit(ADecl[mIndex]);
    end;
  end;
  Result := nil;
end;

class function TDeclarationParts.PartAt(const AParts: TArray<TDeclarationPart>; AOffset: Integer): Integer;
var
  mLow, mHigh, mMid: Integer;
begin
  mLow := 0;
  mHigh := High(AParts);
  while mLow <= mHigh do
  begin
    mMid := (mLow + mHigh) div 2;
    if AOffset < AParts[mMid].StartOffset then
    begin
      mHigh := mMid - 1;
    end
    else if AOffset >= AParts[mMid].EndOffset then
    begin
      mLow := mMid + 1;
    end
    else
    begin
      Exit(mMid);
    end;
  end;
  Result := -1;
end;

end.
