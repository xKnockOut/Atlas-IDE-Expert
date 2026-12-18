/// <summary>Eigenschaftsbasierte Tests für DUnitX (#2629): Erzeuger (Gen), Prüfen mit Verkleinern auf den
/// kleinsten fehlschlagenden Fall (TProperty.Check) und festgehaltene Fälle (TProperty.Pin). Vorlage zum Kopieren
/// ins Testprojekt, frei verwendbar unter der MIT-Lizenz.</summary>
unit Atlas.Testing.Properties;

// Eigenschaftsbasierte Tests für DUnitX (#2629), nach dem Vorbild von QuickCheck, Hypothesis und FsCheck: Statt fester
// Beispiele beschreibt ein Test eine Eigenschaft, die für alle Eingaben gelten soll, und diese Unit erzeugt viele
// Zufallseingaben. Verletzt eine Eingabe die Eigenschaft, verkleinert sie sie auf den kleinsten Fall, der noch
// fehlschlägt. Diese Unit ins Testprojekt kopieren (oder ihren Ordner in den Suchpfad aufnehmen); frei verwendbar unter
// der MIT-Lizenz.
//
//   uses Atlas.Testing.Properties;
//
//   procedure TTestFormatter.FormatIsIdempotent;
//   begin
//     TProperty.Check<string>(Gen.UnitText, 200,
//       function(const ASource: string): Boolean
//       begin
//         Result := Format(Format(ASource)) = Format(ASource);
//       end);
//   end;
//
// - Erzeuger (Gen): Int, Bool, OneOf (Auswahl aus einer Liste), Text (druckbares ASCII), Unicode (auch Zeichen
//   außerhalb der BMP, also Ersatzpaare), Controls (mit Steuerzeichen), ArrayOf<T>, Custom<T> für eigene Typen und
//   für Pascal-Quelltext PascalIdent, Expression und UnitText (aus einer kleinen Grammatik, mit Kommentaren, Direktiven
//   und langen Zeilen an ungewöhnlichen Stellen). Jeder Erzeuger kennt seinen Verkleinerer.
// - TProperty.Check<T>(Erzeuger, Läufe, Eigenschaft[, Startwert]): Die Eigenschaft gilt, wenn sie True liefert und
//   keine Ausnahme auslöst. Die Eingaben wachsen mit der Nummer des Laufs (kleine zuerst). Schlägt ein Lauf fehl,
//   verkleinert Check den Fall (höchstens MaxShrinkTries Versuche und ShrinkLimitMs Millisekunden) und ruft
//   Assert.Fail mit dem kleinsten Fall und dem Startwert auf. Derselbe Startwert (mit denselben Läufen und demselben
//   Erzeuger) erzeugt dieselben Fälle.
// - Startwert: Parameter ASeed, sonst TProperty.Seed, sonst die Umgebungsvariable ATLAS_PROPERTY_SEED, sonst zufällig.
//   In der CI immer einen festen Startwert und eine feste Zahl von Läufen angeben; freie Läufe nur lokal. TimeLimitMs
//   begrenzt die Läufe je Eigenschaft.
// - Meldung: Die letzte Zeile beginnt mit „##atlas-property“ und nennt Startwert, Läufe, Schritte, Typ und den
//   kleinsten Fall als Pascal-Ausdruck. Daran erkennt Atlas einen verkleinerten Fall, und das Fenster „Atlas-Tests“
//   bietet „Als [TestCase] übernehmen“ an: Es legt neben der Eigenschaft eine Testmethode an, die den Fall mit
//   TProperty.Pin festhält und die Eigenschaft noch einmal nur mit diesem Fall prüft.
// - Meldungen deutsch, mit TProperty.English := True englisch; die Zeile „##atlas-property“ bleibt gleich.
// Nur RTL und DUnitX, ohne Atlas-Packages; übersetzt mit Delphi 12 und neuer.

interface

uses
  System.SysUtils,
  System.Math,
  System.Diagnostics,
  DUnitX.TestFramework;

const
  /// <summary>Größter Wert von ASize der Erzeuger.</summary>
  cPropertyMaxSize = 100;

type
  /// <summary>Pseudozufall (SplitMix64): Zu einem Startwert gehört in jeder Delphi-Fassung dieselbe Folge.</summary>
  TPropertyRandom = class
  private
    FState: UInt64;
  public
    /// <summary>Beginnt die Folge zum Startwert ASeed; derselbe Startwert ergibt dieselbe Folge. Negative Werte
    /// gelten bitweise als UInt64.</summary>
    constructor Create(ASeed: Int64);
    /// <summary>Nächste 64 Bit.</summary>
    function Next: UInt64;
    /// <summary>Ganzzahl von AMin bis AMax (beide eingeschlossen); die Spanne darf höchstens 2^62 groß sein.</summary>
    function Int(AMin, AMax: Int64): Int64;
    /// <summary>Zahl von 0 bis ACount - 1.</summary>
    function Pick(ACount: Integer): Integer;
    /// <summary>True mit der Wahrscheinlichkeit APercent (0 bis 100).</summary>
    function Chance(APercent: Integer): Boolean;
  end;

  /// <summary>Erzeuger und Verkleinerer für Werte vom Typ T.</summary>
  IGen<T> = interface
    /// <summary>Neuer Wert; ASize wächst von 1 bis 100 mit der Nummer des Laufs.</summary>
    function Generate(ARandom: TPropertyRandom; ASize: Integer): T;
    /// <summary>Kleinere Werte, die kleinsten zuerst; nie AValue selbst.</summary>
    function Shrink(const AValue: T): TArray<T>;
    /// <summary>AValue als Pascal-Ausdruck (für die Meldung).</summary>
    function Show(const AValue: T): string;
    /// <summary>Name des Typs, wie er als Parameter einer Testmethode steht.</summary>
    function TypeName: string;
  end;

  TGenerateFunc<T> = reference to function(ARandom: TPropertyRandom; ASize: Integer): T;
  TShrinkFunc<T> = reference to function(const AValue: T): TArray<T>;
  TShowFunc<T> = reference to function(const AValue: T): string;
  /// <summary>Die Eigenschaft: True, wenn sie für AValue gilt.</summary>
  TPropertyFunc<T> = reference to function(const AValue: T): Boolean;

  /// <summary>Erzeuger aus drei Methodenreferenzen; Gen.Custom legt ihn an.</summary>
  TGen<T> = class(TInterfacedObject, IGen<T>)
  private
    FTypeName: string;
    FGenerate: TGenerateFunc<T>;
    FShrink: TShrinkFunc<T>;
    FShow: TShowFunc<T>;
  public
    /// <summary>Erzeuger mit dem Typnamen ATypeName (für Meldung und [TestCase]) und den drei Methodenreferenzen;
    /// AShrink und AShow dürfen nil sein.</summary>
    constructor Create(const ATypeName: string; const AGenerate: TGenerateFunc<T>; const AShrink: TShrinkFunc<T>;
      const AShow: TShowFunc<T>);
    /// <inheritdoc/>
    function Generate(ARandom: TPropertyRandom; ASize: Integer): T;
    /// <summary>Kleinere Werte aus AShrink; ohne AShrink (nil) keine, dann verkleinert Check nicht.</summary>
    function Shrink(const AValue: T): TArray<T>;
    /// <summary>AValue als Pascal-Ausdruck aus AShow; ohne AShow (nil) ''.</summary>
    function Show(const AValue: T): string;
    /// <inheritdoc/>
    function TypeName: string;
  end;

  /// <summary>Erzeuger für Felder von Werten eines anderen Erzeugers; Gen.ArrayOf legt ihn an.</summary>
  TArrayGen<T> = class(TInterfacedObject, IGen<TArray<T>>)
  private
    FElement: IGen<T>;
    FMaxLen: Integer;
  public
    /// <summary>Erzeuger für Felder mit höchstens AMaxLen Elementen, die AElement erzeugt.</summary>
    constructor Create(const AElement: IGen<T>; AMaxLen: Integer);
    /// <summary>Neues Feld: Länge zufällig von 0 bis AMaxLen * ASize div 100 (mindestens bis 1), die Elemente
    /// erzeugt der Elementerzeuger mit demselben ASize.</summary>
    function Generate(ARandom: TPropertyRandom; ASize: Integer): TArray<T>;
    /// <summary>Leer, ohne Teilstücke, dann je ein Element kleiner.</summary>
    function Shrink(const AValue: TArray<T>): TArray<TArray<T>>;
    /// <summary>AValue als Pascal-Ausdruck: 'nil' für ein leeres Feld, sonst Create des Feldtyps (siehe TypeName)
    /// mit den Elementen, wie der Elementerzeuger sie zeigt.</summary>
    function Show(const AValue: TArray<T>): string;
    /// <inheritdoc/>
    function TypeName: string;
  end;

  /// <summary>Der mit TProperty.Pin festgehaltene Fall je Typ.</summary>
  TPinned<T> = class
  private
    class var FValue: T;
    class var FHas: Boolean;
  public
    /// <summary>Hält AValue als Fall für den Typ T fest und ersetzt einen schon festgehaltenen; Take gibt ihn
    /// einmal heraus. Klassenvariablen, nicht threadsicher.</summary>
    class procedure Put(const AValue: T); static;
    /// <summary>Gibt den Fall und hält ihn danach nicht mehr fest.</summary>
    class function Take(out AValue: T): Boolean; static;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Zeichenvorrat von Gen.Text, Gen.Unicode und Gen.Controls.</summary>
  TPropertyTextKind = (Ascii, Unicode, Controls);
  {$SCOPEDENUMS OFF}

  /// <summary>Zeichenketten: zufällig erzeugen, verkleinern und als Pascal-Literal schreiben.</summary>
  TPropertyText = class
  public
    /// <summary>Zeichenkette mit höchstens AMaxLen Zeichen (Ersatzpaare zählen doppelt).</summary>
    class function Random(ARandom: TPropertyRandom; AMaxLen: Integer; AKind: TPropertyTextKind): string; static;
    /// <summary>Kleinere Zeichenketten: leer, ohne Zeilen, ohne Teilstücke, mit einfacheren Zeichen. Ersatzpaare
    /// bleiben ganz.</summary>
    class function Shrink(const AText: string): TArray<string>; static;
    /// <summary>AText als Pascal-Literal: 'abc', Steuerzeichen als #13, Hochkomma verdoppelt.</summary>
    class function Literal(const AText: string): string; static;
  end;

  /// <summary>Pascal-Quelltext aus einer kleinen Grammatik.</summary>
  TPropertyPascal = class
  public
    /// <summary>Gültiger Name, kein reserviertes Wort.</summary>
    class function Ident(ARandom: TPropertyRandom): string; static;
    /// <summary>Ob AText ein gültiger Name und kein reserviertes Wort ist.</summary>
    class function IsIdent(const AText: string): Boolean; static;
    /// <summary>Ausdruck mit höchstens ADepth Schachtelungen.</summary>
    class function Expression(ARandom: TPropertyRandom; ADepth: Integer): string; static;
    /// <summary>Unit mit Typen, Routinen und Anweisungen; ASize (1 bis 100) bestimmt den Umfang.</summary>
    class function UnitText(ARandom: TPropertyRandom; ASize: Integer): string; static;
  end;

  /// <summary>Die Erzeuger für TProperty.Check.</summary>
  Gen = class
  public const
    cMaxText = 40;
    cMaxArray = 8;
  public
    /// <summary>Ganzzahlen von AMin bis AMax; Grenzen, 0 und ±1 kommen öfter vor.</summary>
    class function Int(AMin, AMax: Integer): IGen<Integer>; overload; static;
    /// <summary>Ganzzahlen von -1000 bis 1000.</summary>
    class function Int: IGen<Integer>; overload; static;
    /// <summary>Wahrheitswerte, je zur Hälfte True und False; True verkleinert zu False.</summary>
    class function Bool: IGen<Boolean>; static;
    /// <summary>Eine der Zeichenketten aus AValues; verkleinert wird zur ersten hin.</summary>
    class function OneOf(const AValues: array of string): IGen<string>; overload; static;
    /// <summary>Eine der Zahlen aus AValues; verkleinert wird zur ersten hin.</summary>
    class function OneOf(const AValues: array of Integer): IGen<Integer>; overload; static;
    /// <summary>Druckbares ASCII, bis AMaxLen Zeichen.</summary>
    class function Text(AMaxLen: Integer = cMaxText): IGen<string>; static;
    /// <summary>Wie Text, dazu Umlaute, kyrillische, griechische und chinesische Zeichen, Kombinationszeichen und
    /// Zeichen außerhalb der BMP (Ersatzpaare).</summary>
    class function Unicode(AMaxLen: Integer = cMaxText): IGen<string>; static;
    /// <summary>Wie Text, dazu Steuerzeichen (#0 bis #31, #127).</summary>
    class function Controls(AMaxLen: Integer = cMaxText): IGen<string>; static;
    /// <summary>Felder mit höchstens AMaxLen Elementen von AElement.</summary>
    class function ArrayOf<T>(const AElement: IGen<T>; AMaxLen: Integer = cMaxArray): IGen<TArray<T>>; static;
    /// <summary>Eigener Erzeuger; AShrink und AShow dürfen nil sein (dann kein Verkleinern, Show leer).</summary>
    class function Custom<T>(const ATypeName: string; const AGenerate: TGenerateFunc<T>;
      const AShrink: TShrinkFunc<T>; const AShow: TShowFunc<T>): IGen<T>; static;
    /// <summary>Gültige Namen.</summary>
    class function PascalIdent: IGen<string>; static;
    /// <summary>Ausdrücke wie A + B * (C - 1) und F(X, 'text').</summary>
    class function Expression: IGen<string>; static;
    /// <summary>Units mit Typen, Routinen und Anweisungen, dazu Kommentare, {$IFDEF} und lange Zeilen.</summary>
    class function UnitText: IGen<string>; static;
  end;

  /// <summary>Ergebnis von TProperty.Run.</summary>
  TPropertyOutcome<T> = record
    Passed: Boolean;
    /// <summary>Anzahl der Läufe bis zum Fehlschlag (bei Erfolg: alle).</summary>
    Runs: Integer;
    /// <summary>Angenommene Verkleinerungen.</summary>
    Shrinks: Integer;
    Seed: Int64;
    /// <summary>Der Fall, der zuerst fehlschlug.</summary>
    Original: T;
    /// <summary>Der kleinste Fall, der noch fehlschlägt (bei Erfolg leer).</summary>
    Smallest: T;
    /// <summary>Text der Ausnahme, die die Eigenschaft beim kleinsten Fall auslöste; leer, wenn sie False lieferte.
    /// </summary>
    Problem: string;
    /// <summary>Der Fall kam von TProperty.Pin.</summary>
    Pinned: Boolean;
  end;

  TProperty = class
  public const
    cSeedVariable = 'ATLAS_PROPERTY_SEED';
    cMarker = '##atlas-property';
  public
    /// <summary>Startwert für Läufe ohne ASeed; 0 = Umgebungsvariable oder zufällig.</summary>
    class var Seed: Int64;
    /// <summary>Meldungen englisch statt deutsch.</summary>
    class var English: Boolean;
    /// <summary>Obergrenze für die Zeit der Läufe je Eigenschaft in Millisekunden.</summary>
    class var TimeLimitMs: Integer;
    /// <summary>Obergrenze für die Versuche beim Verkleinern.</summary>
    class var MaxShrinkTries: Integer;
    /// <summary>Obergrenze für die Zeit beim Verkleinern in Millisekunden.</summary>
    class var ShrinkLimitMs: Integer;
  private
    /// <summary>Startwert des Laufs: ASeed, sonst Seed, sonst die Umgebungsvariable ATLAS_PROPERTY_SEED, sonst
    /// zufällig von 1 bis 999999999. Nie 0.</summary>
    class function SeedFor(ASeed: Int64): Int64; static;
    /// <summary>True, wenn die Eigenschaft für AValue False liefert oder eine Ausnahme auslöst; AProblem nennt dann
    /// Klasse und Text der Ausnahme, sonst ''.</summary>
    class function Fails<T>(const AProperty: TPropertyFunc<T>; const AValue: T; out AProblem: string): Boolean; static;
    /// <summary>Verkleinert AOutcome.Original: nimmt je Schritt den ersten kleineren Kandidaten, der noch fehlschlägt,
    /// bis keiner mehr fehlschlägt oder MaxShrinkTries bzw. ShrinkLimitMs erreicht ist. Schreibt Smallest, Problem
    /// und Shrinks in AOutcome.</summary>
    class procedure Smaller<T>(const AGen: IGen<T>; const AProperty: TPropertyFunc<T>;
      var AOutcome: TPropertyOutcome<T>); static;
  public
    /// <summary>Vorgaben der Grenzen: TimeLimitMs 30000, MaxShrinkTries 5000, ShrinkLimitMs 15000.</summary>
    class constructor Create;
    /// <summary>Prüft die Eigenschaft ARuns-mal und liefert das Ergebnis, ohne Assert.Fail aufzurufen.</summary>
    class function Run<T>(const AGen: IGen<T>; ARuns: Integer; const AProperty: TPropertyFunc<T>;
      ASeed: Int64 = 0): TPropertyOutcome<T>; static;
    /// <summary>Meldung zu einem fehlgeschlagenen Ergebnis: Text, Startwert und die Zeile „##atlas-property“.
    /// </summary>
    class function Describe<T>(const AGen: IGen<T>; const AOutcome: TPropertyOutcome<T>): string; static;
    /// <summary>Wie Run, bei Fehlschlag mit Assert.Fail und der Meldung von Describe.</summary>
    class procedure Check<T>(const AGen: IGen<T>; ARuns: Integer; const AProperty: TPropertyFunc<T>;
      ASeed: Int64 = 0); static;
    /// <summary>Hält AValue fest: Das nächste Check<T> prüft die Eigenschaft nur mit diesem Fall (feste
    /// Regressionstests aus verkleinerten Fällen).</summary>
    class procedure Pin<T>(const AValue: T); static;
  end;

implementation

const
  cQuote = '''';
  cReserved: array[0..62] of string = ('and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const', 'constructor',
    'destructor', 'div', 'do', 'downto', 'else', 'end', 'except', 'exports', 'file', 'finalization', 'finally', 'for',
    'function', 'goto', 'if', 'implementation', 'in', 'inherited', 'initialization', 'inline', 'interface', 'is',
    'label', 'library', 'mod', 'nil', 'not', 'object', 'of', 'or', 'packed', 'procedure', 'program', 'property',
    'raise', 'record', 'repeat', 'resourcestring', 'set', 'shl', 'shr', 'string', 'then', 'threadvar', 'to', 'try',
    'type', 'unit', 'until', 'uses', 'var', 'while', 'with', 'xor');

{ TPropertyRandom }

constructor TPropertyRandom.Create(ASeed: Int64);
begin
  inherited Create;
  FState := UInt64(ASeed);
end;

{$IFOPT Q+}{$DEFINE ATLAS_PROPERTIES_Q}{$Q-}{$ENDIF}
function TPropertyRandom.Next: UInt64;
var
  mZ: UInt64;
begin
  FState := FState + UInt64($9E3779B97F4A7C15);
  mZ := FState;
  mZ := (mZ xor (mZ shr 30)) * UInt64($BF58476D1CE4E5B9);
  mZ := (mZ xor (mZ shr 27)) * UInt64($94D049BB133111EB);
  Result := mZ xor (mZ shr 31);
end;
{$IFDEF ATLAS_PROPERTIES_Q}{$Q+}{$UNDEF ATLAS_PROPERTIES_Q}{$ENDIF}

function TPropertyRandom.Int(AMin, AMax: Int64): Int64;
var
  mSpan: UInt64;
begin
  if AMax <= AMin then
  begin
    Result := AMin;
    Exit;
  end;
  mSpan := UInt64(AMax - AMin) + 1;
  Result := AMin + Int64(Next mod mSpan);
end;

function TPropertyRandom.Pick(ACount: Integer): Integer;
begin
  Result := Integer(Int(0, ACount - 1));
end;

function TPropertyRandom.Chance(APercent: Integer): Boolean;
begin
  Result := Int(0, 99) < APercent;
end;

{ TGen<T> }

constructor TGen<T>.Create(const ATypeName: string; const AGenerate: TGenerateFunc<T>; const AShrink: TShrinkFunc<T>;
  const AShow: TShowFunc<T>);
begin
  inherited Create;
  FTypeName := ATypeName;
  FGenerate := AGenerate;
  FShrink := AShrink;
  FShow := AShow;
end;

function TGen<T>.Generate(ARandom: TPropertyRandom; ASize: Integer): T;
begin
  Result := FGenerate(ARandom, ASize);
end;

function TGen<T>.Shrink(const AValue: T): TArray<T>;
begin
  Result := nil;
  if Assigned(FShrink) then
  begin
    Result := FShrink(AValue);
  end;
end;

function TGen<T>.Show(const AValue: T): string;
begin
  Result := '';
  if Assigned(FShow) then
  begin
    Result := FShow(AValue);
  end;
end;

function TGen<T>.TypeName: string;
begin
  Result := FTypeName;
end;

{ TPinned<T> }

class procedure TPinned<T>.Put(const AValue: T);
begin
  FValue := AValue;
  FHas := True;
end;

class function TPinned<T>.Take(out AValue: T): Boolean;
begin
  Result := FHas;
  AValue := FValue;
  // Den festgehaltenen Wert loslassen (Zeichenketten und Verweise), sonst bleibt er bis zum Programmende liegen.
  FValue := Default(T);
  FHas := False;
end;

{ TArrayGen<T> }

constructor TArrayGen<T>.Create(const AElement: IGen<T>; AMaxLen: Integer);
begin
  inherited Create;
  FElement := AElement;
  FMaxLen := AMaxLen;
end;

function TArrayGen<T>.Generate(ARandom: TPropertyRandom; ASize: Integer): TArray<T>;
var
  mCount, mIndex: Integer;
begin
  mCount := Integer(ARandom.Int(0, Max(1, FMaxLen * ASize div cPropertyMaxSize)));
  Result := nil;
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    Result[mIndex] := FElement.Generate(ARandom, ASize);
  end;
end;

function TArrayGen<T>.Shrink(const AValue: TArray<T>): TArray<TArray<T>>;
var
  mChunk, mFrom, mAt, mTo, mNext, mCount: Integer;
  mElement: T;
  mCopy: TArray<T>;
  mShrunk: TArray<TArray<T>>;
begin
  Result := nil;
  if Length(AValue) = 0 then
  begin
    Exit;
  end;
  // Die Zahl der Kandidaten steht vorher fest, damit das Ergebnis nicht Schritt für Schritt wächst.
  SetLength(mShrunk, Length(AValue));
  mCount := 1;
  for mAt := 0 to High(AValue) do
  begin
    mShrunk[mAt] := FElement.Shrink(AValue[mAt]);
    Inc(mCount, Length(mShrunk[mAt]));
  end;
  mChunk := Length(AValue) div 2;
  while mChunk >= 1 do
  begin
    Inc(mCount, (Length(AValue) + mChunk - 1) div mChunk);
    mChunk := mChunk div 2;
  end;
  SetLength(Result, mCount);
  Result[0] := nil;
  mNext := 1;
  mChunk := Length(AValue) div 2;
  while mChunk >= 1 do
  begin
    mFrom := 0;
    while mFrom < Length(AValue) do
    begin
      mTo := Min(Length(AValue), mFrom + mChunk);
      mCopy := Copy(AValue, 0, mFrom);
      Result[mNext] := mCopy + Copy(AValue, mTo, Length(AValue));
      Inc(mNext);
      Inc(mFrom, mChunk);
    end;
    mChunk := mChunk div 2;
  end;
  for mAt := 0 to High(AValue) do
  begin
    for mElement in mShrunk[mAt] do
    begin
      mCopy := Copy(AValue, 0, Length(AValue));
      mCopy[mAt] := mElement;
      Result[mNext] := mCopy;
      Inc(mNext);
    end;
  end;
end;

function TArrayGen<T>.Show(const AValue: TArray<T>): string;
var
  mIndex: Integer;
begin
  if Length(AValue) = 0 then
  begin
    Result := 'nil';
    Exit;
  end;
  Result := 'TArray<' + FElement.TypeName + '>.Create(';
  for mIndex := 0 to High(AValue) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ', ';
    end;
    Result := Result + FElement.Show(AValue[mIndex]);
  end;
  Result := Result + ')';
end;

function TArrayGen<T>.TypeName: string;
begin
  Result := 'TArray<' + FElement.TypeName + '>';
end;

{ Hilfen für Listen }

procedure AddText(var AList: TArray<string>; const AText, AOriginal: string);
begin
  if AText <> AOriginal then
  begin
    SetLength(AList, Length(AList) + 1);
    AList[High(AList)] := AText;
  end;
end;

function IsHighSurrogate(AChar: Char): Boolean;
begin
  Result := (Ord(AChar) >= $D800) and (Ord(AChar) <= $DBFF);
end;

function IsLowSurrogate(AChar: Char): Boolean;
begin
  Result := (Ord(AChar) >= $DC00) and (Ord(AChar) <= $DFFF);
end;

/// <summary>Zeichen von AIndex an, das nicht in der Mitte eines Ersatzpaars beginnt.</summary>
function PairStart(const AText: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  if (Result > 1) and (Result <= Length(AText)) and IsLowSurrogate(AText[Result]) and
    IsHighSurrogate(AText[Result - 1]) then
  begin
    Dec(Result);
  end;
end;

/// <summary>Ende des Bereichs ab AIndex, der kein Ersatzpaar zerreißt.</summary>
function PairEnd(const AText: string; AIndex: Integer): Integer;
begin
  Result := AIndex;
  if (Result >= 1) and (Result < Length(AText)) and IsHighSurrogate(AText[Result]) and
    IsLowSurrogate(AText[Result + 1]) then
  begin
    Inc(Result);
  end;
end;

function SurrogatePair(ACodePoint: Integer): string;
var
  mOffset: Integer;
begin
  mOffset := ACodePoint - $10000;
  Result := Char($D800 + (mOffset shr 10)) + Char($DC00 + (mOffset and $3FF));
end;

{ TPropertyText }

function RandomChar(ARandom: TPropertyRandom; AKind: TPropertyTextKind): string;
var
  mPick: Integer;
begin
  Result := Char(ARandom.Int(32, 126));
  if ARandom.Chance(15) then
  begin
    Result := ' ';
  end;
  mPick := ARandom.Pick(100);
  if (AKind = TPropertyTextKind.Controls) and (mPick < 25) then
  begin
    Result := Char(ARandom.Int(0, 31));
    if ARandom.Chance(10) then
    begin
      Result := #127;
    end;
  end
  else if (AKind = TPropertyTextKind.Unicode) and (mPick < 40) then
  begin
    case ARandom.Pick(5) of
      0: Result := Char(ARandom.Int($C0, $24F));
      1: Result := Char(ARandom.Int($370, $52F));
      2: Result := Char(ARandom.Int($4E00, $4E80));
      3: Result := Char(ARandom.Int($300, $36F));
    else
      Result := SurrogatePair(Integer(ARandom.Int($1F600, $1F64F)));
    end;
  end;
end;

class function TPropertyText.Random(ARandom: TPropertyRandom; AMaxLen: Integer; AKind: TPropertyTextKind): string;
var
  mLength: Integer;
begin
  Result := '';
  mLength := Integer(ARandom.Int(0, AMaxLen));
  while Length(Result) < mLength do
  begin
    Result := Result + RandomChar(ARandom, AKind);
  end;
end;

/// <summary>Zeichenketten ohne je eine Zeile von AText.</summary>
procedure AddWithoutLines(var AList: TArray<string>; const AText: string);
var
  mLines: TArray<string>;
  mSkip, mIndex: Integer;
  mText: string;
begin
  mLines := AText.Split([#10]);
  if Length(mLines) < 2 then
  begin
    Exit;
  end;
  for mSkip := 0 to High(mLines) do
  begin
    mText := '';
    for mIndex := 0 to High(mLines) do
    begin
      if mIndex <> mSkip then
      begin
        mText := mText + mLines[mIndex] + #10;
      end;
    end;
    AddText(AList, Copy(mText, 1, Length(mText) - 1), AText);
  end;
end;

/// <summary>Zeichenketten ohne je ein Teilstück von AText, große Stücke zuerst.</summary>
procedure AddWithoutChunks(var AList: TArray<string>; const AText: string);
var
  mChunk, mFrom, mTo: Integer;
begin
  mChunk := Length(AText) div 2;
  while mChunk >= 1 do
  begin
    mFrom := 1;
    while mFrom <= Length(AText) do
    begin
      mTo := PairEnd(AText, Min(Length(AText), mFrom + mChunk - 1));
      AddText(AList, Copy(AText, 1, PairStart(AText, mFrom) - 1) + Copy(AText, mTo + 1, Length(AText)), AText);
      Inc(mFrom, mChunk);
    end;
    mChunk := mChunk div 2;
  end;
end;

/// <summary>Zeichenketten, in denen je ein Zeichen durch ein einfacheres ersetzt ist.</summary>
procedure AddSimpler(var AList: TArray<string>; const AText: string);
var
  mIndex, mEnd: Integer;
begin
  mIndex := 1;
  while mIndex <= Length(AText) do
  begin
    mEnd := PairEnd(AText, mIndex);
    if (AText[mIndex] <> 'a') or (mEnd > mIndex) then
    begin
      AddText(AList, Copy(AText, 1, mIndex - 1) + 'a' + Copy(AText, mEnd + 1, Length(AText)), AText);
    end;
    mIndex := mEnd + 1;
  end;
end;

class function TPropertyText.Shrink(const AText: string): TArray<string>;
begin
  Result := nil;
  if AText = '' then
  begin
    Exit;
  end;
  AddText(Result, '', AText);
  AddWithoutLines(Result, AText);
  AddWithoutChunks(Result, AText);
  AddSimpler(Result, AText);
end;

class function TPropertyText.Literal(const AText: string): string;
var
  mChar: Char;
  mOpen: Boolean;
begin
  Result := '';
  mOpen := False;
  for mChar in AText do
  begin
    if Ord(mChar) < 32 then
    begin
      if mOpen then
      begin
        Result := Result + cQuote;
        mOpen := False;
      end;
      Result := Result + '#' + IntToStr(Ord(mChar));
      Continue;
    end;
    if not mOpen then
    begin
      Result := Result + cQuote;
      mOpen := True;
    end;
    Result := Result + mChar;
    if mChar = cQuote then
    begin
      Result := Result + cQuote;
    end;
  end;
  if mOpen then
  begin
    Result := Result + cQuote;
  end;
  if Result = '' then
  begin
    Result := cQuote + cQuote;
  end;
end;

{ Pascal-Quelltext }

class function TPropertyPascal.IsIdent(const AText: string): Boolean;
var
  mIndex: Integer;
  mReserved: string;
begin
  Result := (AText <> '') and (CharInSet(AText[1], ['A'..'Z', 'a'..'z', '_']));
  for mIndex := 2 to Length(AText) do
  begin
    Result := Result and CharInSet(AText[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']);
  end;
  for mReserved in cReserved do
  begin
    Result := Result and not SameText(AText, mReserved);
  end;
end;

class function TPropertyPascal.Ident(ARandom: TPropertyRandom): string;
const
  cFirst = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_';
  cNext = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz_0123456789';
var
  mCount, mIndex: Integer;
begin
  Result := cFirst[ARandom.Pick(Length(cFirst)) + 1];
  mCount := ARandom.Pick(8);
  for mIndex := 1 to mCount do
  begin
    Result := Result + cNext[ARandom.Pick(Length(cNext)) + 1];
  end;
  if not IsIdent(Result) then
  begin
    Result := Result + 'X';
  end;
end;

function Operators(ARandom: TPropertyRandom): string;
const
  cOperators: array[0..17] of string = ('+', '-', '*', '/', 'div', 'mod', 'and', 'or', 'xor', 'shl', 'shr', '=',
    '<>', '<', '>', '<=', '>=', 'in');
begin
  Result := cOperators[ARandom.Pick(Length(cOperators))];
end;

function ArgumentList(ARandom: TPropertyRandom; ADepth: Integer): string;
var
  mCount, mIndex: Integer;
begin
  Result := '';
  mCount := ARandom.Pick(4);
  for mIndex := 1 to mCount do
  begin
    if mIndex > 1 then
    begin
      Result := Result + ', ';
    end;
    Result := Result + TPropertyPascal.Expression(ARandom, ADepth);
  end;
end;

function StringLiteral(ARandom: TPropertyRandom): string;
begin
  Result := TPropertyText.Literal(TPropertyText.Random(ARandom, 12, TPropertyTextKind.Unicode));
  if Result = '''''' then
  begin
    Result := '''x''';
  end;
end;

class function TPropertyPascal.Expression(ARandom: TPropertyRandom; ADepth: Integer): string;
var
  mChoice: Integer;
begin
  mChoice := ARandom.Pick(4);
  if ADepth > 0 then
  begin
    mChoice := ARandom.Pick(12);
  end;
  case mChoice of
    0: Result := IntToStr(ARandom.Int(0, 99999));
    1: Result := '$' + IntToHex(ARandom.Int(0, 65535), 2);
    2: Result := Ident(ARandom);
    3: Result := StringLiteral(ARandom);
    4: Result := Ident(ARandom) + '(' + ArgumentList(ARandom, ADepth - 1) + ')';
    5: Result := '(' + Expression(ARandom, ADepth - 1) + ')';
    6: Result := Expression(ARandom, ADepth - 1) + ' ' + Operators(ARandom) + ' ' + Expression(ARandom, ADepth - 1);
    7: Result := 'not ' + Expression(ARandom, ADepth - 1);
    8: Result := '-' + Ident(ARandom);
    9: Result := Ident(ARandom) + '[' + Expression(ARandom, ADepth - 1) + ']';
    10: Result := Ident(ARandom) + '.' + Ident(ARandom);
  else
    Result := '@' + Ident(ARandom);
  end;
end;

{ Anweisungen, Zwischenräume und Aufbau einer Unit }

type
  TPascalWriter = class
  private
    FRandom: TPropertyRandom;
  public
    constructor Create(ARandom: TPropertyRandom);
    /// <summary>Kommentar, Direktive oder Leerraum an einer Stelle, an der Pascal sie erlaubt.</summary>
    function Trivia: string;
    function Statement(ADepth: Integer): string;
    function StatementList(AMaxCount, ADepth: Integer): string;
    function Routine(const AOwner: string): string;
    function TypeSection: string;
    function Declarations: string;
  end;

constructor TPascalWriter.Create(ARandom: TPropertyRandom);
begin
  inherited Create;
  FRandom := ARandom;
end;

function TPascalWriter.Trivia: string;
begin
  case FRandom.Pick(14) of
    0: Result := '{ ' + TPropertyText.Random(FRandom, 20, TPropertyTextKind.Unicode) + ' }';
    1: Result := '(* ' + TPropertyText.Random(FRandom, 20, TPropertyTextKind.Ascii) + ' *)';
    2: Result := '// ' + TPropertyText.Random(FRandom, 20, TPropertyTextKind.Unicode) + #10;
    3: Result := '(*{*)';
    4: Result := '{(*}';
    5: Result := '{$IFDEF ' + TPropertyPascal.Ident(FRandom) + '}{$ENDIF}';
    6: Result := '// ' + StringOfChar('x', Integer(FRandom.Int(120, 260))) + #10;
    7: Result := #10;
  else
    Result := '';
  end;
end;

function Wrapped(AWriter: TPascalWriter; const AText: string): string;
begin
  Result := AText;
  if AWriter.FRandom.Chance(8) then
  begin
    Result := '{$IFDEF ' + TPropertyPascal.Ident(AWriter.FRandom) + '}' + AText + '{$ELSE}' +
      AWriter.Statement(0) + '{$ENDIF}';
  end;
end;

function TPascalWriter.Statement(ADepth: Integer): string;
var
  mChoice: Integer;
begin
  mChoice := FRandom.Pick(4);
  if ADepth > 0 then
  begin
    mChoice := FRandom.Pick(12);
  end;
  case mChoice of
    0: Result := TPropertyPascal.Ident(FRandom) + ' := ' + TPropertyPascal.Expression(FRandom, 2);
    1: Result := TPropertyPascal.Ident(FRandom) + '(' + ArgumentList(FRandom, 1) + ')';
    2: Result := TPropertyPascal.Ident(FRandom) + '.' + TPropertyPascal.Ident(FRandom) + '(' +
      ArgumentList(FRandom, 1) + ')';
    3: Result := 'inherited';
    4: Result := 'if ' + TPropertyPascal.Expression(FRandom, 2) + ' then ' + Wrapped(Self, Statement(ADepth - 1));
    5: Result := 'if ' + TPropertyPascal.Expression(FRandom, 1) + ' then ' + Statement(ADepth - 1) + ' else ' +
      Statement(ADepth - 1);
    6: Result := 'while ' + TPropertyPascal.Expression(FRandom, 1) + ' do ' + Statement(ADepth - 1);
    7: Result := 'for ' + TPropertyPascal.Ident(FRandom) + ' := 1 to ' + TPropertyPascal.Expression(FRandom, 1) +
      ' do ' + Statement(ADepth - 1);
    8: Result := 'begin ' + StatementList(3, ADepth - 1) + ' end';
    9: Result := 'case ' + TPropertyPascal.Expression(FRandom, 1) + ' of 1: ' + Statement(ADepth - 1) + '; 2, 3: ' +
      Statement(ADepth - 1) + '; else ' + Statement(ADepth - 1) + ' end';
    10: Result := 'try ' + StatementList(2, ADepth - 1) + ' except on E: Exception do ' + Statement(ADepth - 1) +
      ' end';
  else
    Result := 'try ' + StatementList(2, ADepth - 1) + ' finally ' + StatementList(2, ADepth - 1) + ' end';
  end;
end;

function TPascalWriter.StatementList(AMaxCount, ADepth: Integer): string;
var
  mCount, mIndex: Integer;
begin
  Result := '';
  mCount := 1 + FRandom.Pick(AMaxCount);
  for mIndex := 1 to mCount do
  begin
    Result := Result + Trivia + Wrapped(Self, Statement(ADepth)) + ';' + #10;
  end;
end;

function TPascalWriter.Routine(const AOwner: string): string;
var
  mName: string;
begin
  mName := TPropertyPascal.Ident(FRandom);
  if AOwner <> '' then
  begin
    mName := AOwner + '.' + mName;
  end;
  if FRandom.Chance(50) then
  begin
    Result := 'procedure ' + mName + '(A: Integer);'#10;
  end
  else
  begin
    Result := 'function ' + mName + ': string;'#10;
  end;
  Result := Result + 'var'#10'  m: Integer;'#10'begin'#10 + StatementList(4, 2) + 'end;'#10#10;
end;

function TPascalWriter.TypeSection: string;
var
  mName: string;
begin
  mName := 'T' + TPropertyPascal.Ident(FRandom);
  Result := 'type'#10'  ' + mName + ' = class'#10'  private'#10'    F' + TPropertyPascal.Ident(FRandom) +
    ': Integer;'#10'  public'#10'    procedure ' + TPropertyPascal.Ident(FRandom) + '(A: Integer);'#10 +
    '    function ' + TPropertyPascal.Ident(FRandom) + ': string;'#10'  end;'#10#10;
end;

function TPascalWriter.Declarations: string;
begin
  Result := '';
  case FRandom.Pick(3) of
    0: Result := 'const'#10'  ' + TPropertyPascal.Ident(FRandom) + ' = ' + TPropertyPascal.Expression(FRandom, 2) +
      ';'#10#10;
    1: Result := 'var'#10'  ' + TPropertyPascal.Ident(FRandom) + ': Integer;'#10#10;
  else
    Result := 'procedure ' + TPropertyPascal.Ident(FRandom) + '(A: Integer);'#10#10;
  end;
end;

class function TPropertyPascal.UnitText(ARandom: TPropertyRandom; ASize: Integer): string;
var
  mWriter: TPascalWriter;
  mCount, mIndex: Integer;
begin
  mWriter := TPascalWriter.Create(ARandom);
  try
    mCount := 1 + ASize div 25;
    Result := 'unit U' + Ident(ARandom) + ';'#10#10 + mWriter.Trivia + 'interface'#10#10;
    if ARandom.Chance(50) then
    begin
      Result := Result + 'uses'#10'  ' + Ident(ARandom) + ', ' + Ident(ARandom) + ';'#10#10;
    end;
    for mIndex := 1 to mCount do
    begin
      Result := Result + mWriter.Trivia + mWriter.Declarations;
    end;
    Result := Result + mWriter.TypeSection + 'implementation'#10#10;
    for mIndex := 1 to mCount do
    begin
      Result := Result + mWriter.Trivia + mWriter.Routine('');
    end;
    Result := Result + mWriter.Trivia + 'end.'#10;
  finally
    mWriter.Free;
  end;
end;

{ Gen }

function IntShrinks(AValue, AMin, AMax: Integer): TArray<Integer>;
var
  mTarget, mDelta, mStep, mNext: Integer;
begin
  Result := nil;
  mTarget := 0;
  if mTarget < AMin then
  begin
    mTarget := AMin;
  end;
  if mTarget > AMax then
  begin
    mTarget := AMax;
  end;
  if AValue = mTarget then
  begin
    Exit;
  end;
  mDelta := AValue - mTarget;
  // Das Ziel, dann Schritte von der Hälfte der Strecke abwärts (höchstens 31), zuletzt ein Schritt zum Ziel hin.
  SetLength(Result, 34);
  Result[0] := mTarget;
  mNext := 1;
  mStep := mDelta div 2;
  while mStep <> 0 do
  begin
    Result[mNext] := AValue - mStep;
    Inc(mNext);
    mStep := mStep div 2;
  end;
  if Abs(mDelta) > 1 then
  begin
    Result[mNext] := AValue - mDelta div Abs(mDelta);
    Inc(mNext);
  end;
  SetLength(Result, mNext);
end;

class function Gen.Int(AMin, AMax: Integer): IGen<Integer>;
begin
  Result := TGen<Integer>.Create('Integer',
    function(ARandom: TPropertyRandom; ASize: Integer): Integer
    var
      mEdges: array[0..4] of Integer;
      mValue: Integer;
    begin
      mEdges[0] := AMin;
      mEdges[1] := AMax;
      mEdges[2] := 0;
      mEdges[3] := 1;
      mEdges[4] := -1;
      mValue := mEdges[ARandom.Pick(Length(mEdges))];
      if (mValue < AMin) or (mValue > AMax) or not ARandom.Chance(20) then
      begin
        mValue := Integer(ARandom.Int(AMin, AMax));
      end;
      Result := mValue;
    end,
    function(const AValue: Integer): TArray<Integer>
    begin
      Result := IntShrinks(AValue, AMin, AMax);
    end,
    function(const AValue: Integer): string
    begin
      Result := IntToStr(AValue);
    end);
end;

class function Gen.Int: IGen<Integer>;
begin
  Result := Int(-1000, 1000);
end;

class function Gen.Bool: IGen<Boolean>;
begin
  Result := TGen<Boolean>.Create('Boolean',
    function(ARandom: TPropertyRandom; ASize: Integer): Boolean
    begin
      Result := ARandom.Chance(50);
    end,
    function(const AValue: Boolean): TArray<Boolean>
    begin
      Result := nil;
      if AValue then
      begin
        SetLength(Result, 1);
        Result[0] := False;
      end;
    end,
    function(const AValue: Boolean): string
    begin
      Result := BoolToStr(AValue, True);
    end);
end;

class function Gen.OneOf(const AValues: array of string): IGen<string>;
var
  mValues: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mValues, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    mValues[mIndex] := AValues[mIndex];
  end;
  Result := TGen<string>.Create('string',
    function(ARandom: TPropertyRandom; ASize: Integer): string
    begin
      Result := mValues[ARandom.Pick(Length(mValues))];
    end,
    function(const AValue: string): TArray<string>
    var
      mAt: Integer;
    begin
      Result := nil;
      for mAt := 0 to High(mValues) do
      begin
        if mValues[mAt] = AValue then
        begin
          Result := Copy(mValues, 0, mAt);
          Break;
        end;
      end;
    end,
    function(const AValue: string): string
    begin
      Result := TPropertyText.Literal(AValue);
    end);
end;

class function Gen.OneOf(const AValues: array of Integer): IGen<Integer>;
var
  mValues: TArray<Integer>;
  mIndex: Integer;
begin
  SetLength(mValues, Length(AValues));
  for mIndex := 0 to High(AValues) do
  begin
    mValues[mIndex] := AValues[mIndex];
  end;
  Result := TGen<Integer>.Create('Integer',
    function(ARandom: TPropertyRandom; ASize: Integer): Integer
    begin
      Result := mValues[ARandom.Pick(Length(mValues))];
    end,
    function(const AValue: Integer): TArray<Integer>
    var
      mAt: Integer;
    begin
      Result := nil;
      for mAt := 0 to High(mValues) do
      begin
        if mValues[mAt] = AValue then
        begin
          Result := Copy(mValues, 0, mAt);
          Break;
        end;
      end;
    end,
    function(const AValue: Integer): string
    begin
      Result := IntToStr(AValue);
    end);
end;

function TextGen(AMaxLen: Integer; AKind: TPropertyTextKind): IGen<string>;
begin
  Result := TGen<string>.Create('string',
    function(ARandom: TPropertyRandom; ASize: Integer): string
    begin
      Result := TPropertyText.Random(ARandom, Max(1, AMaxLen * ASize div cPropertyMaxSize), AKind);
    end,
    function(const AValue: string): TArray<string>
    begin
      Result := TPropertyText.Shrink(AValue);
    end,
    function(const AValue: string): string
    begin
      Result := TPropertyText.Literal(AValue);
    end);
end;

class function Gen.Text(AMaxLen: Integer): IGen<string>;
begin
  Result := TextGen(AMaxLen, TPropertyTextKind.Ascii);
end;

class function Gen.Unicode(AMaxLen: Integer): IGen<string>;
begin
  Result := TextGen(AMaxLen, TPropertyTextKind.Unicode);
end;

class function Gen.Controls(AMaxLen: Integer): IGen<string>;
begin
  Result := TextGen(AMaxLen, TPropertyTextKind.Controls);
end;

class function Gen.ArrayOf<T>(const AElement: IGen<T>; AMaxLen: Integer): IGen<TArray<T>>;
begin
  Result := TArrayGen<T>.Create(AElement, AMaxLen);
end;

class function Gen.Custom<T>(const ATypeName: string; const AGenerate: TGenerateFunc<T>;
  const AShrink: TShrinkFunc<T>; const AShow: TShowFunc<T>): IGen<T>;
begin
  Result := TGen<T>.Create(ATypeName, AGenerate, AShrink, AShow);
end;

function PascalGen(ADepth: Integer; AKind: Integer): IGen<string>;
begin
  Result := TGen<string>.Create('string',
    function(ARandom: TPropertyRandom; ASize: Integer): string
    begin
      case AKind of
        0: Result := TPropertyPascal.Ident(ARandom);
        1: Result := TPropertyPascal.Expression(ARandom, ADepth);
      else
        Result := TPropertyPascal.UnitText(ARandom, ASize);
      end;
    end,
    function(const AValue: string): TArray<string>
    var
      mText: string;
    begin
      Result := nil;
      for mText in TPropertyText.Shrink(AValue) do
      begin
        if (AKind <> 0) or TPropertyPascal.IsIdent(mText) then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := mText;
        end;
      end;
    end,
    function(const AValue: string): string
    begin
      Result := TPropertyText.Literal(AValue);
    end);
end;

class function Gen.PascalIdent: IGen<string>;
begin
  Result := PascalGen(0, 0);
end;

class function Gen.Expression: IGen<string>;
begin
  Result := PascalGen(4, 1);
end;

class function Gen.UnitText: IGen<string>;
begin
  Result := PascalGen(0, 2);
end;

{ TProperty }

class constructor TProperty.Create;
begin
  TimeLimitMs := 30000;
  MaxShrinkTries := 5000;
  ShrinkLimitMs := 15000;
end;

class function TProperty.SeedFor(ASeed: Int64): Int64;
var
  mRandom: TPropertyRandom;
begin
  Result := ASeed;
  if Result = 0 then
  begin
    Result := Seed;
  end;
  if Result = 0 then
  begin
    Result := StrToInt64Def(GetEnvironmentVariable(cSeedVariable), 0);
  end;
  if Result = 0 then
  begin
    mRandom := TPropertyRandom.Create(TStopwatch.GetTimeStamp);
    try
      Result := mRandom.Int(1, 999999999);
    finally
      mRandom.Free;
    end;
  end;
end;

class function TProperty.Fails<T>(const AProperty: TPropertyFunc<T>; const AValue: T; out AProblem: string): Boolean;
begin
  AProblem := '';
  try
    Result := not AProperty(AValue);
  except
    on mError: Exception do
    begin
      AProblem := mError.ClassName + ': ' + mError.Message;
      Result := True;
    end;
  end;
end;

class procedure TProperty.Smaller<T>(const AGen: IGen<T>; const AProperty: TPropertyFunc<T>;
  var AOutcome: TPropertyOutcome<T>);
var
  mCandidate: T;
  mProblem: string;
  mFound: Boolean;
  mTries: Integer;
  mWatch: TStopwatch;
begin
  AOutcome.Smallest := AOutcome.Original;
  mTries := 0;
  mWatch := TStopwatch.StartNew;
  repeat
    mFound := False;
    for mCandidate in AGen.Shrink(AOutcome.Smallest) do
    begin
      Inc(mTries);
      if (mTries > MaxShrinkTries) or (mWatch.ElapsedMilliseconds > ShrinkLimitMs) then
      begin
        Exit;
      end;
      if Fails<T>(AProperty, mCandidate, mProblem) then
      begin
        AOutcome.Smallest := mCandidate;
        AOutcome.Problem := mProblem;
        Inc(AOutcome.Shrinks);
        mFound := True;
        Break;
      end;
    end;
  until not mFound;
end;

class function TProperty.Run<T>(const AGen: IGen<T>; ARuns: Integer; const AProperty: TPropertyFunc<T>;
  ASeed: Int64): TPropertyOutcome<T>;
var
  mRandom: TPropertyRandom;
  mValue: T;
  mProblem: string;
  mIndex: Integer;
  mWatch: TStopwatch;
begin
  Result := Default(TPropertyOutcome<T>);
  Result.Passed := True;
  Result.Seed := SeedFor(ASeed);
  if TPinned<T>.Take(mValue) then
  begin
    Result.Pinned := True;
    Result.Runs := 1;
    if Fails<T>(AProperty, mValue, mProblem) then
    begin
      Result.Passed := False;
      Result.Original := mValue;
      Result.Smallest := mValue;
      Result.Problem := mProblem;
    end;
    Exit;
  end;
  mRandom := TPropertyRandom.Create(Result.Seed);
  mWatch := TStopwatch.StartNew;
  try
    for mIndex := 1 to ARuns do
    begin
      mValue := AGen.Generate(mRandom, 1 + (mIndex - 1) * (cPropertyMaxSize - 1) div Max(1, ARuns - 1));
      Result.Runs := mIndex;
      if Fails<T>(AProperty, mValue, mProblem) then
      begin
        Result.Passed := False;
        Result.Original := mValue;
        Result.Problem := mProblem;
        Smaller<T>(AGen, AProperty, Result);
        Break;
      end;
      if mWatch.ElapsedMilliseconds > TimeLimitMs then
      begin
        Break;
      end;
    end;
  finally
    mRandom.Free;
  end;
end;

class function TProperty.Describe<T>(const AGen: IGen<T>; const AOutcome: TPropertyOutcome<T>): string;
var
  mCase: string;
begin
  mCase := AGen.Show(AOutcome.Smallest);
  if English then
  begin
    Result := Format('Property violated after %d runs, shrunk in %d steps to:'#10'  %s'#10'Seed %d (to repeat)',
      [AOutcome.Runs, AOutcome.Shrinks, mCase, AOutcome.Seed]);
    if AOutcome.Pinned then
    begin
      Result := Format('Property violated for the pinned case:'#10'  %s', [mCase]);
    end;
  end
  else
  begin
    Result := Format('Eigenschaft verletzt nach %d Läufen, verkleinert in %d Schritten auf:'#10'  %s'#10 +
      'Startwert %d (zum Wiederholen)', [AOutcome.Runs, AOutcome.Shrinks, mCase, AOutcome.Seed]);
    if AOutcome.Pinned then
    begin
      Result := Format('Eigenschaft verletzt für den festen Fall:'#10'  %s', [mCase]);
    end;
  end;
  if AOutcome.Problem <> '' then
  begin
    Result := Result + #10 + AOutcome.Problem;
  end;
  Result := Result + #10 + Format('%s seed=%d runs=%d shrinks=%d pinned=%d type=%s case=%s',
    [cMarker, AOutcome.Seed, AOutcome.Runs, AOutcome.Shrinks, Ord(AOutcome.Pinned), AGen.TypeName, mCase]);
end;

class procedure TProperty.Check<T>(const AGen: IGen<T>; ARuns: Integer; const AProperty: TPropertyFunc<T>;
  ASeed: Int64);
var
  mOutcome: TPropertyOutcome<T>;
begin
  mOutcome := Run<T>(AGen, ARuns, AProperty, ASeed);
  if not mOutcome.Passed then
  begin
    Assert.Fail(Describe<T>(AGen, mOutcome));
  end;
end;

class procedure TProperty.Pin<T>(const AValue: T);
begin
  TPinned<T>.Put(AValue);
end;

end.
