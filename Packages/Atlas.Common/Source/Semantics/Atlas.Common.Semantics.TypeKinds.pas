/// <summary>Art eines aufgelösten Typs (Ganzzahl, String, Klasse, Interface …).</summary>
/// <remarks>
/// Art eines aufgelösten Typs (#1370): Ganzzahl, Gleitkomma, Currency,
/// Boolean, Zeichen, String, Variant, Zeiger, Aufzählung, Menge, Array, Record,
/// object, Klasse, Klassenreferenz, Interface, Helfer, prozeduraler Typ und
/// Datei. Grundlage für Regeln, die eine bestimmte Typart verlangen
/// (type-kind-required: Index nur auf Arrays, ^ nur auf Zeigern, Punkt nur auf
/// Records, Klassen und object-Typen …) und für Typvergleiche.
///   - Eingebaute Typen über TExpressionTypes.CategoryOf (Integer, Double …).
///   - Typen aus Datei und Index über ihre Symbolart; "class of" im Kopf ist
///     eine Klassenreferenz, auch wenn der Index sie als Klasse führt.
///   - Aliase über den Typtext hinter "=": ^T, class of, set of, array,
///     procedure/function/reference to, file, string[n]; ein Alias auf einen
///     eingebauten Namen bekommt dessen Art.
/// Unknown, wenn die Art nicht sicher feststeht (Teilbereiche, unbekannte
/// Namen, Aliase ohne Text).</remarks>
unit Atlas.Common.Semantics.TypeKinds;

interface

uses
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Index.Contract;

type
{$SCOPEDENUMS ON}
  TResolvedTypeKind = (Unknown, Integer_, Float, Currency_, Boolean_, Char_, String_, Variant_, Pointer_, Enumeration,
    Set_, Array_, Record_, Object_, Class_, ClassReference, Interface_, Helper, Procedure_, File_);
{$SCOPEDENUMS OFF}

  TResolvedTypeKinds = record
  public const
    /// <summary>Typtext hinter "=" eines prozeduralen Alias.</summary>
    cProceduralPattern = '=\s*(reference\s+to\s+)?(procedure|function)\b';
  public
    /// <summary>Art des eingebauten Typnamens AName (mit oder ohne "System."); Unknown, wenn er keiner ist.
    /// </summary>
    class function OfBuiltin(const AName: string): TResolvedTypeKind; static;
    /// <summary>Art eines Typtexts, wie er hinter "=" bzw. ":" steht ("^Integer", "class of TObject",
    /// "array of Byte", "Integer"); Unknown bei Typnamen, die kein eingebauter Typ sind.</summary>
    class function OfText(const ATypeText: string): TResolvedTypeKind; static;
    /// <summary>Art des aufgelösten Typs AType; bei Aliasen aus dem Kopf der Deklaration (Signature).</summary>
    class function OfType(const AType: TResolvedSymbol): TResolvedTypeKind; overload; static;
    /// <summary>Wie oben; ADeclaredText ist der Typtext hinter "=" für Aliase, deren Kopf fehlt (lokale Typen).
    /// </summary>
    class function OfType(const AType: TResolvedSymbol;
      const ADeclaredText: string): TResolvedTypeKind; overload; static;
    /// <summary>Einfacher Wert ohne Mitglieder, Index und Dereferenzierung: Ganzzahl, Gleitkomma, Currency,
    /// Boolean, Zeichen oder Aufzählung.</summary>
    class function IsSimpleValue(AKind: TResolvedTypeKind): Boolean; static;
    /// <summary>Art mit unbestimmtem Artikel für Meldungen ("eine Zahl", "ein Record", "eine Klasse").</summary>
    class function Describe(AKind: TResolvedTypeKind): string; static;
    /// <summary>Typtext hinter dem ersten "=" bzw. ":" auf oberster Ebene des Kopfs ASignature bis zum
    /// Semikolon; '' ohne.</summary>
    class function DeclaredText(const ASignature: string): string; static;
    /// <summary>Ist ATypeName ein prozeduraler Typ (procedure/function … of object, reference to)? Über den Text,
    /// bekannte Methodenzeiger der RTL und Aliase im Index.</summary>
    class function IsProceduralName(const ATypeName: string; const AIndex: ISymbolIndex): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Chars,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.ExpressionTypes,
  Atlas.Common.Semantics.ExpressionTypes.Contract,
  System.RegularExpressions;

const
  /// <summary>Bekannte Methodenzeiger der RTL, falls die RTL nicht im Index steht.</summary>
  cKnownProcedural: array[0..5] of string = ('TProc', 'TFunc', 'TPredicate', 'TNotifyEvent', 'TThreadMethod',
    'TThreadProcedure');
  // Art als Satzteil („ist eine Menge“), deutsch und englisch (#1458).
  cKindTexts: array[TResolvedTypeKind] of TAtlasText = (
    (De: 'ein Typ unbekannter Art'; En: 'a type of unknown kind'),
    (De: 'eine Ganzzahl'; En: 'an integer'),
    (De: 'eine Gleitkommazahl'; En: 'a floating-point number'),
    (De: 'eine Zahl vom Typ Currency'; En: 'a number of type Currency'),
    (De: 'ein Boolean'; En: 'a Boolean'),
    (De: 'ein Zeichen'; En: 'a character'),
    (De: 'ein String'; En: 'a string'),
    (De: 'ein Variant'; En: 'a Variant'),
    (De: 'ein Zeiger'; En: 'a pointer'),
    (De: 'eine Aufzählung'; En: 'an enumeration'),
    (De: 'eine Menge'; En: 'a set'),
    (De: 'ein Array'; En: 'an array'),
    (De: 'ein Record'; En: 'a record'),
    (De: 'ein object-Typ'; En: 'an object type'),
    (De: 'eine Klasse'; En: 'a class'),
    (De: 'eine Klassenreferenz'; En: 'a class reference'),
    (De: 'ein Interface'; En: 'an interface'),
    (De: 'ein Helfer'; En: 'a helper'),
    (De: 'ein prozeduraler Typ'; En: 'a procedural type'),
    (De: 'eine Datei'; En: 'a file'));

{ TResolvedTypeKinds }

class function TResolvedTypeKinds.OfBuiltin(const AName: string): TResolvedTypeKind;
var
  mWidth: Integer;
  mSigned: Boolean;
begin
  case TExpressionTypes.CategoryOf(Trim(AName), mWidth, mSigned) of
    TExpressionCategory.Integer_:
      Result := TResolvedTypeKind.Integer_;
    TExpressionCategory.Float:
      Result := TResolvedTypeKind.Float;
    TExpressionCategory.Currency_:
      Result := TResolvedTypeKind.Currency_;
    TExpressionCategory.Boolean_:
      Result := TResolvedTypeKind.Boolean_;
    TExpressionCategory.Char_:
      Result := TResolvedTypeKind.Char_;
    TExpressionCategory.String_:
      Result := TResolvedTypeKind.String_;
    TExpressionCategory.Variant_:
      Result := TResolvedTypeKind.Variant_;
    TExpressionCategory.Pointer_:
      Result := TResolvedTypeKind.Pointer_;
    TExpressionCategory.Set_:
      Result := TResolvedTypeKind.Set_;
  else
    Result := TResolvedTypeKind.Unknown;
  end;
end;

type
  TTypeTextPrefix = record
    Prefix: string;
    Kind: TResolvedTypeKind;
  end;

const
  // Reihenfolge wie die Prüfung: der erste passende Anfang entscheidet.
  cTypeTextPrefixes: array[0..9] of TTypeTextPrefix = (
    (Prefix: '^'; Kind: TResolvedTypeKind.Pointer_),
    (Prefix: 'class of '; Kind: TResolvedTypeKind.ClassReference),
    (Prefix: 'set of '; Kind: TResolvedTypeKind.Set_),
    (Prefix: 'array'; Kind: TResolvedTypeKind.Array_),
    (Prefix: 'packed array'; Kind: TResolvedTypeKind.Array_),
    (Prefix: 'procedure'; Kind: TResolvedTypeKind.Procedure_),
    (Prefix: 'function'; Kind: TResolvedTypeKind.Procedure_),
    (Prefix: 'reference to '; Kind: TResolvedTypeKind.Procedure_),
    (Prefix: 'file of '; Kind: TResolvedTypeKind.File_),
    (Prefix: 'string['; Kind: TResolvedTypeKind.String_));

/// <summary>Art nach dem Anfang von AText ("^", "class of ", "set of " ...); False ohne passenden Anfang.</summary>
function KindOfPrefix(const AText: string; out AKind: TResolvedTypeKind): Boolean;
var
  mPrefix: TTypeTextPrefix;
  mLength: Integer;
begin
  for mPrefix in cTypeTextPrefixes do
  begin
    mLength := Length(mPrefix.Prefix);
    // Ein Wort gilt nur ganz: FunctionList und ArrayOfByte sind Typnamen.
    if StartsText(mPrefix.Prefix, AText) and ((mLength = Length(AText)) or
      not TTextChars.IsIdentChar(mPrefix.Prefix[mLength]) or not TTextChars.IsIdentChar(AText[mLength + 1])) then
    begin
      AKind := mPrefix.Kind;
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Art eines Typtexts ohne passenden Anfang: Dateityp, Aufzählung oder eingebauter Name.</summary>
function KindOfWord(const AText: string): TResolvedTypeKind;
begin
  if SameText(AText, 'file') or SameText(AText, 'Text') or SameText(AText, 'TextFile') then
  begin
    Result := TResolvedTypeKind.File_;
  end
  else if StartsStr('(', AText) then
  begin
    Result := TResolvedTypeKind.Enumeration;
  end
  else
  begin
    Result := TResolvedTypeKinds.OfBuiltin(AText);
  end;
end;

class function TResolvedTypeKinds.OfText(const ATypeText: string): TResolvedTypeKind;
var
  mText: string;
begin
  mText := Trim(ATypeText);
  // "type Integer" ist ein eigener Typ derselben Art.
  if StartsText('type ', mText) then
  begin
    mText := Trim(Copy(mText, 6, MaxInt));
  end;
  if mText = '' then
  begin
    Result := TResolvedTypeKind.Unknown;
  end
  else if not KindOfPrefix(mText, Result) then
  begin
    Result := KindOfWord(mText);
  end;
end;

class function TResolvedTypeKinds.OfType(const AType: TResolvedSymbol): TResolvedTypeKind;
begin
  Result := OfType(AType, '');
end;

class function TResolvedTypeKinds.OfType(const AType: TResolvedSymbol; const ADeclaredText: string): TResolvedTypeKind;
var
  mText: string;
begin
  // Eingebaute Typen tragen in der Namensauflösung die Symbolart RecordType; maßgeblich ist ihr Name.
  if AType.Builtin then
  begin
    Exit(OfBuiltin(AType.Name));
  end;
  if not AType.Found or not AType.IsType then
  begin
    Exit(TResolvedTypeKind.Unknown);
  end;
  // "TClass = class of TObject" steht im Index als Klasse.
  mText := ADeclaredText;
  if mText = '' then
  begin
    mText := DeclaredText(AType.Signature);
  end;
  if StartsText('class of ', mText) then
  begin
    Exit(TResolvedTypeKind.ClassReference);
  end;
  case AType.SymbolKind of
    TIndexSymbolKind.ClassType:
      Result := TResolvedTypeKind.Class_;
    TIndexSymbolKind.ObjectType:
      Result := TResolvedTypeKind.Object_;
    TIndexSymbolKind.RecordType:
      Result := TResolvedTypeKind.Record_;
    TIndexSymbolKind.InterfaceType:
      Result := TResolvedTypeKind.Interface_;
    TIndexSymbolKind.HelperType:
      Result := TResolvedTypeKind.Helper;
    TIndexSymbolKind.EnumType:
      Result := TResolvedTypeKind.Enumeration;
    TIndexSymbolKind.TypeAlias:
      Result := OfText(mText);
  else
    Result := TResolvedTypeKind.Unknown;
  end;
end;

class function TResolvedTypeKinds.IsSimpleValue(AKind: TResolvedTypeKind): Boolean;
begin
  Result := AKind in [TResolvedTypeKind.Integer_, TResolvedTypeKind.Float, TResolvedTypeKind.Currency_,
    TResolvedTypeKind.Boolean_, TResolvedTypeKind.Char_,
    TResolvedTypeKind.Enumeration];
end;

class function TResolvedTypeKinds.Describe(AKind: TResolvedTypeKind): string;
begin
  Result := cKindTexts[AKind].Text;
end;

class function TResolvedTypeKinds.DeclaredText(const ASignature: string): string;
var
  mIndex, mDepth, mEnd: Integer;
begin
  Result := '';
  mDepth := 0;
  for mIndex := 1 to Length(ASignature) do
    case ASignature[mIndex] of
      '(', '[', '<':
        Inc(mDepth);
      ')', ']', '>':
        Dec(mDepth);
      ':', '=':
        if mDepth = 0 then
        begin
          Result := Copy(ASignature, mIndex + 1, MaxInt);
          mEnd := Pos(';', Result);
          if mEnd > 0 then
          begin
            Result := Copy(Result, 1, mEnd - 1);
          end;
          Exit(Trim(Result));
        end;
    end;
end;

class function TResolvedTypeKinds.IsProceduralName(const ATypeName: string; const AIndex: ISymbolIndex): Boolean;
var
  mName: string;
  mLocation: TSymbolLocation;
begin
  if TRegEx.IsMatch(ATypeName, '^\s*(reference\s+to\s+)?(procedure|function)\b', [roIgnoreCase]) then
  begin
    Exit(True);
  end;
  mName := Trim(ATypeName);
  if Pos('<', mName) > 0 then
  begin
    mName := Copy(mName, 1, Pos('<', mName) - 1);
  end;
  if Pos('.', mName) > 0 then
  begin
    mName := Copy(mName, LastDelimiter('.', mName) + 1, MaxInt);
  end;
  if IndexText(mName, cKnownProcedural) >= 0 then
  begin
    Exit(True);
  end;
  if AIndex <> nil then
  begin
    for mLocation in AIndex.FindSymbols(mName) do
    begin
      if (mLocation.Symbol.Container = '') and (mLocation.Symbol.Kind = TIndexSymbolKind.TypeAlias) and
        TRegEx.IsMatch(mLocation.Symbol.Signature, cProceduralPattern, [roIgnoreCase]) then
      begin
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.TypeKinds', cKindTexts);

end.
