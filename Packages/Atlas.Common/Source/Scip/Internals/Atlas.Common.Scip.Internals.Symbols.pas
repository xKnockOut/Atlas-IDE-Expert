/// <summary>Symbolnamen und Arten von SCIP für Symbole des Index.</summary>
/// <remarks>
/// Framework-Feature Scip (#3959): Symbolnamen nach der Grammatik von scip.proto aus dem voll qualifizierten Namen.
/// Schema atlas, Paket "delphi . ." (ohne Name und Version); heißen mehrere Units gleich, ist der Paketname der Pfad
/// der Datei ("delphi App/Main.pas ."), denn ein Symbolname muss im Paket eindeutig sein. Dann die Unit als Namensraum (allein: die Unit selbst),
/// die umgebenden Typen, zuletzt das Symbol: Typen mit #, Routinen mit (…)., Typparameter in eckigen Klammern hinter
/// ihrem Typ bzw. ihrer Methode ([T]), alles andere mit Punkt. Namen mit anderen Zeichen als
/// Buchstaben, Ziffern, _ + - $ stehen in Backticks (Unit-Namen mit Punkt). Überladungen unterscheiden sich über die
/// Parametertypen, Klassenoperatoren auch über den Ergebnistyp (Signature); wann das nötig ist, entscheidet
/// TScipNames. Die Unterscheidung darf nur aus diesen Zeichen bestehen, darum trennt - die Parameter, + steht vor dem
/// Ergebnis und $ für jedes andere Zeichen. So bleibt der Name über Läufe gleich.</remarks>
unit Atlas.Common.Scip.Internals.Symbols;

interface

uses
  Atlas.Common.Index.Contract;

type
  TScipSymbols = class
  public
    /// <summary>Globaler Symbolname von ASymbol aus der Unit AUnitName; APackage wie bei UnitSymbol, ASignature:
    /// Unterscheidung einer überladenen Routine (Signature), '' ohne.</summary>
    class function Global(const APackage, AUnitName: string; const ASymbol: TIndexSymbol;
      const ASignature: string): string; static;
    /// <summary>Unterscheidung der Routine ASymbol von gleichnamigen: Parametertypen, bei Klassenoperatoren
    /// (Implicit, Explicit) auch der Ergebnistyp.</summary>
    class function Signature(const ASymbol: TIndexSymbol): string; static;
    /// <summary>Symbolname der Unit AUnitName (Namensraum aller ihrer Symbole). APackage: Paketname, der
    /// gleichnamige Units unterscheidet; '' bei eindeutigen.</summary>
    class function UnitSymbol(const APackage, AUnitName: string): string; static;
    /// <summary>AText als Codeblock in Markdown, der Hover-Text eines Symbols.</summary>
    class function CodeBlock(const AText: string): string; static;
    /// <summary>Symbolname des Typparameters AName, den der Typ bzw. die Methode mit dem Symbolnamen AOwner
    /// vergibt.</summary>
    class function TypeParameter(const AOwner, AName: string): string; static;
    /// <summary>Lokales Symbol (nur im eigenen Dokument) mit der Nummer AId.</summary>
    class function Local(AId: Integer): string; static;
    /// <summary>SymbolInformation.Kind zu AKind.</summary>
    class function KindOf(AKind: TIndexSymbolKind): Integer; static;
  public const
    /// <summary>SymbolInformation.Kind einer Unit: Namespace.</summary>
    cUnitKind = 30;
    /// <summary>SymbolInformation.Kind eines Typparameters: TypeParameter.</summary>
    cTypeParameterKind = 58;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Schema und Manager des Pakets.</summary>
  cPrefix = 'atlas delphi ';
  /// <summary>Ein leerer Name im Paket, auch die Version: Die Grammatik verlangt einen Platzhalter.</summary>
  cEmpty = '.';
  /// <summary>Trennt die Parametertypen in der Unterscheidung von Überladungen.</summary>
  cParameterSeparator = '-';
  /// <summary>Steht in der Unterscheidung eines Klassenoperators vor dem Ergebnistyp.</summary>
  cResultSeparator = '+';
  /// <summary>Anfang des Kopfs eines Klassenoperators im Index.</summary>
  cOperatorHead = 'class operator ';
  /// <summary>Steht in der Unterscheidung für jedes nicht erlaubte Zeichen eines Parametertyps.</summary>
  cOtherChar = '$';
  /// <summary>SymbolInformation.Kind je Symbolart.</summary>
  cKinds: array[TIndexSymbolKind] of Integer = (
    7, // ClassType: Class
    33, // ObjectType: Object
    49, // RecordType: Struct
    21, // InterfaceType: Interface
    84, // HelperType: Extension
    11, // EnumType: Enum
    55, // TypeAlias: TypeAlias
    12, // EnumMember: EnumMember
    8, // Constant: Constant
    61, // Variable: Variable
    15, // Field: Field
    41, // Property_: Property
    26, // Method: Method
    9, // Constructor_: Constructor
    17); // Routine: Function

/// <summary>Zeichen eines einfachen Bezeichners von SCIP: Buchstabe, Ziffer, _ + - $ (nur ASCII).</summary>
function IsSimpleChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_', '+', '-', '$']);
end;

/// <summary>AName als Name eines Deskriptors: einfach, sonst in Backticks (Backticks verdoppelt).</summary>
function Escaped(const AName: string): string;
var
  mChar: Char;
begin
  for mChar in AName do
  begin
    if not IsSimpleChar(mChar) then
    begin
      Exit('`' + StringReplace(AName, '`', '``', [rfReplaceAll]) + '`');
    end;
  end;
  Result := AName;
end;

/// <summary>Parametertyp für die Unterscheidung: Buchstaben, Ziffern und _ bleiben, alles andere wird $; ein
/// untypisierter Parameter ('') ist $.</summary>
function ParameterPart(const AType: string): string;
var
  mChar: Char;
begin
  if AType = '' then
  begin
    Exit(cOtherChar);
  end;
  Result := '';
  for mChar in AType do
  begin
    if CharInSet(mChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']) then
    begin
      Result := Result + mChar;
    end
    else
    begin
      Result := Result + cOtherChar;
    end;
  end;
end;

class function TScipSymbols.Signature(const ASymbol: TIndexSymbol): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ASymbol.ParamTypes) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + cParameterSeparator;
    end;
    Result := Result + ParameterPart(ASymbol.ParamTypes[mIndex]);
  end;
  if StartsText(cOperatorHead, ASymbol.Signature) then
  begin
    Result := Result + cResultSeparator + ParameterPart(ASymbol.TypeName);
  end;
end;

/// <summary>Deskriptor des Symbols selbst: Typ mit #, Routine mit (ASignature)., sonst Term mit Punkt.</summary>
function OwnDescriptor(const ASymbol: TIndexSymbol; const ASignature: string): string;
begin
  case ASymbol.Kind of
    TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias:
      Result := Escaped(ASymbol.Name) + '#';
    TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine:
      Result := Escaped(ASymbol.Name) + '(' + ASignature + ').';
  else
    Result := Escaped(ASymbol.Name) + '.';
  end;
end;

class function TScipSymbols.Global(const APackage, AUnitName: string; const ASymbol: TIndexSymbol;
  const ASignature: string): string;
var
  mPart: string;
begin
  Result := UnitSymbol(APackage, AUnitName);
  if ASymbol.Container <> '' then
  begin
    for mPart in ASymbol.Container.Split(['.']) do
    begin
      Result := Result + Escaped(mPart) + '#';
    end;
  end;
  Result := Result + OwnDescriptor(ASymbol, ASignature);
end;

class function TScipSymbols.UnitSymbol(const APackage, AUnitName: string): string;
var
  mPackage: string;
begin
  mPackage := cEmpty;
  if APackage <> '' then
  begin
    // Ein Leerzeichen trennt die Teile des Pakets; im Namen steht es doppelt.
    mPackage := StringReplace(APackage, ' ', '  ', [rfReplaceAll]);
  end;
  Result := cPrefix + mPackage + ' ' + cEmpty + ' ' + Escaped(AUnitName) + '/';
end;

class function TScipSymbols.CodeBlock(const AText: string): string;
begin
  Result := '```pascal'#10 + AText + #10'```';
end;

class function TScipSymbols.TypeParameter(const AOwner, AName: string): string;
begin
  Result := AOwner + '[' + Escaped(AName) + ']';
end;

class function TScipSymbols.Local(AId: Integer): string;
begin
  Result := 'local ' + IntToStr(AId);
end;

class function TScipSymbols.KindOf(AKind: TIndexSymbolKind): Integer;
begin
  Result := cKinds[AKind];
end;

end.
