/// <summary>Gemeinsame Hilfen der Typregeln: Typdeklarationen der Datei und eingebaute Typnamen.</summary>
/// <remarks>
/// Gemeinsame Hilfen der Regeln aus TypeRestrictions (Operators, Generics, TypeRestrictionViolated, Attributes,
/// TypeInfo): die Typdeklarationen der Datei samt Aliasen (TFileTypes), die Namen eingebauter Typen und der Name eines
/// Typs ohne Unit-Präfix.
/// </remarks>
unit Rules.Internals.Builtin.TypeRestrictions.FileTypes;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree;

const
  // Eingebaute Typen, die sicher für sich stehen (kein Alias eines Typs der Datei).
  cBuiltinTypeNames: array[0..33] of string = ('Integer', 'Cardinal', 'Int64', 'UInt64', 'NativeInt', 'NativeUInt',
    'ShortInt', 'SmallInt', 'LongInt', 'Byte', 'Word', 'LongWord', 'Int8', 'Int16', 'Int32', 'UInt8', 'UInt16',
    'UInt32', 'string', 'AnsiString', 'UnicodeString', 'WideString', 'ShortString', 'Char', 'AnsiChar', 'WideChar',
    'Single', 'Double', 'Extended', 'Currency', 'Real', 'Variant', 'Pointer', 'TDateTime');
  cBooleanTypeNames: array[0..3] of string = ('Boolean', 'ByteBool', 'WordBool', 'LongBool');

type
  /// <summary>Typdeklarationen der Datei: Name, Knoten des Typs und Alias-Ziel.</summary>
  TFileTypes = record
    Names: TArray<string>;
    Types: TArray<TSyntaxNode>;
    /// <summary>Ziel bei type A = B (ohne type), sonst ''.</summary>
    AliasOf: TArray<string>;
    /// <summary>Typdeklarationen unter ARoot.</summary>
    class function Collect(ARoot: TSyntaxNode): TFileTypes; static;
    /// <summary>Eintrag zu AName; eine vollständige Deklaration vor einer Vorwärtsdeklaration, -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Art der Deklaration AName in der Datei (ClassType, RecordType …); Error, wenn AName fehlt, ein
    /// Alias ist oder mehrdeutig deklariert ist.</summary>
    function DeclaredKind(const AName: string): TSyntaxKind;
    /// <summary>Namen, die denselben Typ meinen wie AName: AName und seine Aliase in der Datei.</summary>
    function SameNames(const AName: string): TArray<string>;
    /// <summary>Steht AName sicher für einen anderen Typ als die Namen in AOwn? Eingebaut oder in der Datei als
    /// eigener Typ (kein Alias) deklariert.</summary>
    function CertainlyOther(const AName: string; const AOwn: array of string): Boolean;
    /// <summary>Direkter Vorfahr der Klasse AName aus der Datei, '' ohne.</summary>
    function ParentOf(const AName: string): string;
  end;

/// <summary>Name ohne Unit-Präfix und ohne Typargumente: "System.TList&lt;T&gt;" ergibt "TList".</summary>
function BareTypeName(const AName: string): string;

implementation

uses
  System.StrUtils;

function BareTypeName(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := Trim(AName);
  mIndex := Pos('<', Result);
  if mIndex > 0 then
  begin
    Result := Copy(Result, 1, mIndex - 1);
  end;
  mIndex := LastDelimiter('.', Result);
  if mIndex > 0 then
  begin
    Result := Copy(Result, mIndex + 1, MaxInt);
  end;
  Result := Trim(Result);
end;

{ TFileTypes }

class function TFileTypes.Collect(ARoot: TSyntaxNode): TFileTypes;
var
  mTypes: TFileTypes;
begin
  mTypes := Default(TFileTypes);
  ARoot.Walk(
    function(ANode: TSyntaxNode): Boolean
    var
      Index: Integer;
      Target: string;
    begin
      Result := True;
      if (ANode.Kind <> TSyntaxKind.TypeDecl) or (ANode.Name = '') then
      begin
        Exit;
      end;
      Target := '';
      for Index := 0 to ANode.ChildCount - 1 do
      begin
        if ANode[Index].Kind <> TSyntaxKind.GenericParams then
        begin
          if ANode[Index].Kind = TSyntaxKind.TypeReference then
          begin
            Target := ANode[Index].Name;
          end;
          mTypes.Names := mTypes.Names + [ANode.Name];
          mTypes.Types := mTypes.Types + [ANode[Index]];
          mTypes.AliasOf := mTypes.AliasOf + [Target];
          Break;
        end;
      end;
    end);
  Result := mTypes;
end;

function TFileTypes.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Names) do
  begin
    if SameText(Names[mIndex], AName) then
    begin
      if Types[mIndex].Kind <> TSyntaxKind.ForwardType then
      begin
        Exit(mIndex);
      end;
      if Result < 0 then
      begin
        Result := mIndex;
      end;
    end;
  end;
end;

function TFileTypes.DeclaredKind(const AName: string): TSyntaxKind;
var
  mIndex: Integer;
  mFound: Boolean;
begin
  Result := TSyntaxKind.Error;
  mFound := False;
  for mIndex := 0 to High(Names) do
  begin
    if SameText(Names[mIndex], AName) and (Types[mIndex].Kind <> TSyntaxKind.ForwardType) then
    begin
      if (AliasOf[mIndex] <> '') or (mFound and (Types[mIndex].Kind <> Result)) then
      begin
        Exit(TSyntaxKind.Error);
      end;
      Result := Types[mIndex].Kind;
      mFound := True;
    end;
  end;
end;

function TFileTypes.SameNames(const AName: string): TArray<string>;
var
  mIndex: Integer;
  mChanged: Boolean;
begin
  Result := [BareTypeName(AName)];
  repeat
    mChanged := False;
    for mIndex := 0 to High(Names) do
    begin
      if (AliasOf[mIndex] <> '') and MatchText(BareTypeName(AliasOf[mIndex]), Result) and
        not MatchText(Names[mIndex], Result) then
      begin
        Result := Result + [Names[mIndex]];
        mChanged := True;
      end;
    end;
  until not mChanged;
end;

function TFileTypes.CertainlyOther(const AName: string; const AOwn: array of string): Boolean;
var
  mBare: string;
  mIndex: Integer;
begin
  mBare := BareTypeName(AName);
  if (mBare = '') or MatchText(mBare, AOwn) then
  begin
    Exit(False);
  end;
  mIndex := IndexOf(mBare);
  if mIndex >= 0 then
  begin
    Exit(AliasOf[mIndex] = '');
  end;
  Result := MatchText(mBare, cBuiltinTypeNames) or MatchText(mBare, cBooleanTypeNames);
end;

function TFileTypes.ParentOf(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := IndexOf(AName);
  if (mIndex >= 0) and (Types[mIndex].Kind = TSyntaxKind.ClassType) and (Types[mIndex].ChildCount > 0) and
    (Types[mIndex][0].Kind = TSyntaxKind.TypeReference) then
  begin
    Result := BareTypeName(Types[mIndex][0].Name);
  end;
end;

end.
