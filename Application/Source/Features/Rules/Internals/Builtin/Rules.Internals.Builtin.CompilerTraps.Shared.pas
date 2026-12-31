/// <summary>Gemeinsame Bausteine der Compilerfallen: Ergebnistyp, dynamische Arrays, umgebende Routine.</summary>
/// <remarks>
/// Gemeinsame Bausteine der Regeln für Fallen, die erst dcc meldet (Rules.Internals.Builtin.CompilerTraps,
/// .CompilerTraps.MethodRefs und .DelphiSemantics).
/// </remarks>
unit Rules.Internals.Builtin.CompilerTraps.Shared;

interface

uses
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Contract;

/// <summary>Name ohne Unit-Vorsatz: System.TArray&lt;T&gt; ergibt TArray&lt;T&gt;.</summary>
function WithoutUnit(const AName: string): string;

/// <summary>Ergebnistyp der Routine ARoutine wie im Quelltext; '' ohne.</summary>
function ResultTypeText(const AText: string; ARoutine: TSyntaxNode): string;

/// <summary>Ist ATypeText ein dynamisches Array: TArray&lt;T&gt;, array of T, ein bekannter Typ wie TBytes oder ein
/// Typ der Datei, der so deklariert ist?</summary>
function IsDynamicArrayType(const AContext: TRuleContext; const ATypeText: string): Boolean;

/// <summary>Routine, deren Rumpf ANode enthält; nil in anonymen Methoden.</summary>
function EnclosingRoutine(ANode: TSyntaxNode): TSyntaxNode;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Rules.Internals.Trees;

const
  // Bekannte Typen dynamischer Arrays aus System und System.Types.
  cDynamicArrayTypes: array[0..5] of string = ('TBytes', 'TStringDynArray', 'TIntegerDynArray',
    'TInt64DynArray', 'TDoubleDynArray', 'TBooleanDynArray');

function WithoutUnit(const AName: string): string;
var
  mBracket, mDot: Integer;
begin
  mBracket := Pos('<', AName);
  if mBracket = 0 then
  begin
    mBracket := Length(AName) + 1;
  end;
  mDot := LastDelimiter('.', Copy(AName, 1, mBracket - 1));
  Result := Copy(AName, mDot + 1, MaxInt);
end;

function ResultTypeText(const AText: string; ARoutine: TSyntaxNode): string;
var
  mHeader, mChild: TSyntaxNode;
  mIndex: Integer;
begin
  Result := '';
  mHeader := ARoutine.FindChild(TSyntaxKind.RoutineHeader);
  if mHeader = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mHeader.ChildCount - 1 do
  begin
    mChild := mHeader[mIndex];
    if mChild.Kind in [TSyntaxKind.TypeReference, TSyntaxKind.ArrayType] then
    begin
      Exit(Trim(Copy(AText, mChild.StartOffset + 1, mChild.EndOffset - mChild.StartOffset)));
    end;
  end;
end;

function IsDynamicArrayType(const AContext: TRuleContext; const ATypeText: string): Boolean;
var
  mType: string;
  mFound: Boolean;
begin
  mType := StringReplace(ATypeText, ' ', '', [rfReplaceAll]);
  Result := StartsText('TArray<', WithoutUnit(mType)) or StartsText('arrayof', mType) or
    MatchText(WithoutUnit(mType), cDynamicArrayTypes);
  if Result or not IsValidIdent(mType) then
  begin
    Exit;
  end;
  mFound := False;
  AContext.Tree.Root.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      mTarget: TSyntaxNode;
      mText: string;
    begin
      Result := not mFound;
      if (ANode.Kind = TSyntaxKind.TypeDecl) and SameText(ANode.Name, mType) then
      begin
        mTarget := ANode.FindChild(TSyntaxKind.TypeReference);
        if mTarget = nil then
        begin
          mTarget := ANode.FindChild(TSyntaxKind.ArrayType);
        end;
        if mTarget <> nil then
        begin
          mText := StringReplace(Copy(AContext.Text, mTarget.StartOffset + 1, mTarget.EndOffset -
            mTarget.StartOffset), ' ', '', [rfReplaceAll]);
          mFound := StartsText('TArray<', WithoutUnit(mText)) or StartsText('arrayof', mText);
        end;
      end;
    end);
  Result := mFound;
end;

function EnclosingRoutine(ANode: TSyntaxNode): TSyntaxNode;
begin
  Result := ANode.Parent;
  while (Result <> nil) and not (Result.Kind in [TSyntaxKind.RoutineDecl, TSyntaxKind.AnonymousMethod]) do
  begin
    Result := Result.Parent;
  end;
  if (Result <> nil) and (Result.Kind = TSyntaxKind.AnonymousMethod) then
  begin
    Result := nil;
  end;
end;

end.
