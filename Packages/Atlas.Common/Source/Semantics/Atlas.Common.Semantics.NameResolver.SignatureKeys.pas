/// <summary>Signaturschlüssel von Methoden: Name und Parametertypen, vergleichbar über Units, Aliasse und
/// Typargumente.</summary>
/// <remarks>
/// Zwei Methoden mit demselben Schlüssel haben dieselbe Signatur: Typnamen zählen ohne Unit-Präfix (#466) und ohne
/// umgebenden Typ, schlichte Aliasse als ihr Ziel, Typparameter mit ihren gebundenen Typargumenten. Damit ordnen
/// TResolverInterfaceMembers (fehlende Interface-Methoden) und TResolverOverrides (überschriebene und umgesetzte
/// Methoden) Methoden einander zu.</remarks>
unit Atlas.Common.Semantics.NameResolver.SignatureKeys;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver.Symbols,
  Atlas.Common.Semantics.NameResolver.Expressions;

type
  /// <summary>Typtexte ohne Unit-Präfixe: "System.Classes.TList" → "TList".</summary>
  TResolverUnqualify = class
  public
    /// <summary>AText mit jedem Bezeichner ohne Unit-Präfix (Units aus AIndex oder AOwnUnit).</summary>
    class function TypeText(const AIndex: ISymbolIndex; const AText, AOwnUnit: string): string; static;
    /// <summary>Punktkette AChain ohne das längste Präfix, das eine Unit ist.</summary>
    class function Chain(const AIndex: ISymbolIndex; const AChain, AOwnUnit: string): string; static;
    /// <summary>Typtext AText, jede Punktkette darin auf ihren letzten Namen gekürzt: TList&lt;TOuter.TInner&gt; →
    /// TList&lt;TInner&gt;.</summary>
    class function WithoutQualifiers(const AText: string): string; static;
  end;

  /// <summary>Bildet Signaturschlüssel über die Teile der Namensauflösung.</summary>
  TResolverSignatureKeys = class
  private
    FParts: TResolverParts;
    /// <summary>Typname, auf den der schlichte Alias ATypeText in AUnit zeigt (TV = Integer ergibt Integer); eigene
    /// Typen (type Integer) und unbekannte Namen bleiben.</summary>
    function AliasTarget(const ATypeText: string; const AUnit: TUnitIndex): string;
  public
    /// <summary>Schlüssel über die Teile AParts; sie gehören weiter dem Aufrufer.</summary>
    constructor Create(const AParts: TResolverParts);
    /// <summary>Typbindungen (T=Typ) mit Typtexten ohne Unit-Präfixe, auch der eigenen Unit AOwnUnitName.</summary>
    function Unqualified(const ABindings: TArray<string>; const AOwnUnitName: string): TArray<string>;
    /// <summary>Signaturschlüssel der Methode ASymbol aus AUnit mit eingesetzten Typargumenten ABindings; schlichte
    /// Aliasse zählen als ihr Ziel.</summary>
    function KeyOf(const ASymbol: TIndexSymbol; const ABindings: TArray<string>; const AUnit: TUnitIndex): string;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Kann eine Punktkette mit AC anfangen?</summary>
function StartsChain(AC: Char): Boolean;
begin
  Result := TResolverText.IsChainChar(AC) and not CharInSet(AC, ['0'..'9', '.']);
end;

/// <summary>Name und Parametertypen ohne Unit-Präfix, für den Vergleich von Methodensignaturen (#466).</summary>
function SignatureKey(const AName: string; const AParamTypes: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := UpperCase(AName) + '(';
  for mIndex := 0 to High(AParamTypes) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ';';
    end;
    Result := Result + UpperCase(TResolverUnqualify.WithoutQualifiers(AParamTypes[mIndex]));
  end;
  Result := Result + ')';
end;

{ TResolverUnqualify }

class function TResolverUnqualify.WithoutQualifiers(const AText: string): string;
var
  mIndex, mStart: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mStart := mIndex;
    while (mIndex <= Length(AText)) and TResolverText.IsChainChar(AText[mIndex]) do
    begin
      Inc(mIndex);
    end;
    Result := Result + TResolverText.LastPart(Copy(AText, mStart, mIndex - mStart)) + Copy(AText, mIndex, 1);
    Inc(mIndex);
  end;
end;

class function TResolverUnqualify.TypeText(const AIndex: ISymbolIndex; const AText, AOwnUnit: string): string;
var
  mIndex, mStart: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    if StartsChain(AText[mIndex]) then
    begin
      mStart := mIndex;
      while (mIndex <= Length(AText)) and TResolverText.IsChainChar(AText[mIndex]) do
      begin
        Inc(mIndex);
      end;
      Result := Result + Chain(AIndex, Copy(AText, mStart, mIndex - mStart), AOwnUnit);
    end
    else
    begin
      Result := Result + AText[mIndex];
      Inc(mIndex);
    end;
  end;
end;

class function TResolverUnqualify.Chain(const AIndex: ISymbolIndex; const AChain, AOwnUnit: string): string;
var
  mDot: Integer;
  mPrefix: string;
  mUnit: TUnitIndex;
begin
  // Längstes Präfix, das eine Unit ist, entfernen.
  mDot := LastDelimiter('.', AChain);
  while mDot > 0 do
  begin
    mPrefix := Copy(AChain, 1, mDot - 1);
    if ((AOwnUnit <> '') and SameText(mPrefix, AOwnUnit)) or ((AIndex <> nil) and AIndex.FindUnit(mPrefix, mUnit)) then
    begin
      Exit(Copy(AChain, mDot + 1, MaxInt));
    end;
    mDot := LastDelimiter('.', mPrefix);
  end;
  Result := AChain;
end;

{ TResolverSignatureKeys }

constructor TResolverSignatureKeys.Create(const AParts: TResolverParts);
begin
  inherited Create;
  FParts := AParts;
end;

function TResolverSignatureKeys.Unqualified(const ABindings: TArray<string>;
  const AOwnUnitName: string): TArray<string>;
var
  mIndex, mEqual: Integer;
begin
  Result := Copy(ABindings);
  for mIndex := 0 to High(Result) do
  begin
    mEqual := Pos('=', Result[mIndex]);
    // Auch die eigene Unit, falls sie (noch) nicht im Index steht.
    Result[mIndex] := Copy(Result[mIndex], 1, mEqual) +
      TResolverUnqualify.TypeText(FParts.Place.Index, Copy(Result[mIndex], mEqual + 1, MaxInt), AOwnUnitName);
  end;
end;

/// <summary>Ist AText eine schlichte Namenskette (A, A.B), kein Typausdruck mit Typargumenten, array oder ^?</summary>
function IsNameChain(const AText: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AText <> '') and StartsChain(AText[1]);
  for mIndex := 2 to Length(AText) do
  begin
    Result := Result and TResolverText.IsChainChar(AText[mIndex]);
  end;
end;

function TResolverSignatureKeys.AliasTarget(const ATypeText: string; const AUnit: TUnitIndex): string;
var
  mCurrent, mNext: TResolvedSymbol;
  mFrom: TUnitIndex;
  mDepth: Integer;
begin
  // Typname, auf den der schlichte Alias ATypeText (in AUnit) zeigt: TV = Integer ist Integer, TW = UnicodeString
  // ist string (E2211 im Korpus: Parameter der Klasse mit Alias, im Interface mit dem Ziel). "TV = type Integer"
  // ist ein eigener Typ und bleibt, ebenso unbekannte Namen.
  Result := TResolverText.BuiltinAlias(ATypeText);
  if not IsNameChain(ATypeText) or TResolverText.IsBuiltinTypeName(ATypeText) or
    not FParts.Lookup.ResolveTypeText(ATypeText, AUnit, True, mCurrent) then
  begin
    Exit;
  end;
  mDepth := 0;
  while not mCurrent.Builtin and (mCurrent.SymbolKind = TIndexSymbolKind.TypeAlias) and (mCurrent.TypeName <> '') and
    (mCurrent.TypeArgs = '') and IsNameChain(mCurrent.TypeName) and
    not TResolverText.IsDistinctAlias(mCurrent.Signature) and (mDepth < cMaxDepth) do
  begin
    if not FParts.Units.UnitOf(mCurrent, mFrom) or
      not FParts.Lookup.ResolveTypeText(mCurrent.TypeName, mFrom, True, mNext) then
    begin
      // Ziel ohne Index (eingebauter Typ wie WideString): sein Name.
      Exit(TResolverText.BuiltinAlias(TResolverText.LastPart(mCurrent.TypeName)));
    end;
    mCurrent := mNext;
    Inc(mDepth);
  end;
  Result := TResolverText.BuiltinAlias(mCurrent.Name);
end;

function TResolverSignatureKeys.KeyOf(const ASymbol: TIndexSymbol; const ABindings: TArray<string>;
  const AUnit: TUnitIndex): string;
var
  mTypes: TArray<string>;
  mIndex: Integer;
begin
  // Signaturschlüssel mit eingesetzten Typargumenten; schlichte Aliase zählen als ihr Ziel.
  mTypes := Copy(ASymbol.ParamTypes);
  for mIndex := 0 to High(mTypes) do
  begin
    mTypes[mIndex] := AliasTarget(TResolverUnqualify.TypeText(FParts.Place.Index,
      TResolverText.Substitute(mTypes[mIndex], ABindings), ''), AUnit);
  end;
  Result := SignatureKey(ASymbol.Name, mTypes);
end;

end.
