/// <summary>Namen und Dateien in den Compiler-Direktiven des Minimalfalls (#2604): finden, neutral benennen und für den
/// Vergleich ausblenden.</summary>
/// <remarks>
/// Teil des Neutralisierens (#2604, Stufen Strings und Names). Eigene Bedingungssymbole ({$IFDEF KUNDE},
/// {$IF Defined(KUNDE)}, {$DEFINE KUNDE}) und Dateinamen ({$I}, {$R}, {$L}) verraten so viel wie jeder andere Name:
///   - Symbole werden SYMBOL1, SYMBOL2, ...; ohne Groß-/Kleinschreibung dasselbe Symbol überall gleich. Symbole, die
///     der Compiler, die Build-Konfigurationen oder die RTL setzen (MSWINDOWS, WIN64, VER360, DEBUG), bleiben.
///   - Dateinamen werden File1, File2, ... ohne Ordner, mit ihrer Endung; Dateien, die sich nur in der Endung
///     unterscheiden ({$R 'Bild.res' 'Bild.rc'}), behalten den gemeinsamen Namen. {$R *.dfm} bleibt.
///   - Schalter ({$I+}, {$R-}, {$IFOPT R+}) und Direktiven ohne Namen bleiben.
///   - Bezeichner aus dem Code in Direktiven ({$IF Declared(TKunde)}, {$NODEFINE TKunde}) nennt Parts nur; ersetzt
///     werden sie mit den übrigen Bezeichnern, damit sie dort und im Code gleich heißen.
/// Alle Formen gelten auch als (*$…*).</remarks>
unit Atlas.Common.Findings.Internals.MinimalCase.Directives;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Was ein Teil einer Direktive nennt: ein eigenes Bedingungssymbol, eine Datei oder einen Bezeichner aus
  /// dem Code.</summary>
  TMinimalCaseDirectivePartKind = (Symbol, FileName, Identifier);

{$SCOPEDENUMS OFF}

  /// <summary>Teil einer Direktive, der einen Namen trägt.</summary>
  TMinimalCaseDirectivePart = record
    Kind: TMinimalCaseDirectivePartKind;
    /// <summary>Offset ab 0 in der Direktive.</summary>
    Offset: Integer;
    /// <summary>Der Name, ein Dateiname ohne Hochkommas.</summary>
    Text: string;
    /// <summary>Teil AText an der Stelle AOffset.</summary>
    class function Make(AKind: TMinimalCaseDirectivePartKind; AOffset: Integer; const AText: string):
      TMinimalCaseDirectivePart; static;
  end;

  TMinimalCaseDirectives = class
  public
    /// <summary>Teile von ADirective ({$…} oder (*$…*)) in der Reihenfolge des Textes; Symbole des Compilers und der
    /// RTL, Schalter und *.dfm sind keine.</summary>
    class function Parts(const ADirective: string): TArray<TMinimalCaseDirectivePart>; static;
    /// <summary>Gehört ADirective zu den Direktiven, die Dateien nennen ({$I}, {$R}, {$L}; auch als Schalter)?
    /// </summary>
    class function NamesFiles(const ADirective: string): Boolean; static;
    /// <summary>ADirective ohne den freien Text, den der Compiler übergeht: {$ENDIF KUNDE} wird zu {$ENDIF}.
    /// </summary>
    class function WithoutRemark(const ADirective: string): string; static;
    /// <summary>ADirective mit einem Platzhalter für jeden Teil; gleich für zwei Direktiven, die sich nur in ihren
    /// Namen unterscheiden.</summary>
    class function Masked(const ADirective: string): string; static;
    /// <summary>AText mit neutralen Symbolen und Dateinamen in allen Direktiven.</summary>
    class function Rename(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Defines,
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer;

const
  /// <summary>Direktiven mit einem Symbol dahinter.</summary>
  cSymbolDirectives: array[0..3] of string = ('IFDEF', 'IFNDEF', 'DEFINE', 'UNDEF');
  /// <summary>Direktiven mit einem Ausdruck dahinter.</summary>
  cExpressionDirectives: array[0..1] of string = ('IF', 'ELSEIF');
  /// <summary>Direktiven mit Dateinamen dahinter; die kurzen sind mit + oder - Schalter.</summary>
  cFileDirectives: array[0..5] of string = ('I', 'INCLUDE', 'R', 'RESOURCE', 'L', 'LINK');
  /// <summary>Direktiven mit einem Bezeichner aus dem Code dahinter.</summary>
  cIdentifierDirectives: array[0..3] of string = ('NODEFINE', 'EXTERNALSYM', 'OBJTYPENAME', 'NOINCLUDE');
  /// <summary>Direktiven, hinter denen nur Text steht, den der Compiler übergeht.</summary>
  cBareDirectives: array[0..2] of string = ('ELSE', 'ENDIF', 'IFEND');

  /// <summary>Symbole der Build-Konfigurationen und der RTL, die TTextDefines.IsCompilerSymbol nicht nennt, weil sie
  /// aus den Projektoptionen oder dem Quelltext kommen.</summary>
  cSharedSymbols: array[0..4] of string = ('DEBUG', 'RELEASE', 'FRAMEWORK_VCL', 'FRAMEWORK_FMX', 'PUREPASCAL');
  /// <summary>Funktion in {$IF}, deren Argument ein Symbol ist.</summary>
  cDefined = 'Defined';
  /// <summary>Funktionen und Konstanten, die der Compiler in {$IF} selbst kennt.</summary>
  cExpressionNames: array[0..9] of string = (cDefined, 'Declared', 'SizeOf', 'High', 'Low', 'Ord', 'True', 'False',
    'CompilerVersion', 'RTLVersion');
  /// <summary>Vorsilbe der Versionskonstanten je Update (RTLVersion111).</summary>
  cVersionPrefix = 'RTLVersion';

  /// <summary>Neutrale Namen; dahinter steht eine laufende Nummer.</summary>
  cSymbolPrefix = 'SYMBOL';
  cFilePrefix = 'File';
  /// <summary>Platzhalter von Masked; steht in keiner Direktive.</summary>
  cMask = #2;

type
  /// <summary>Direktive, zerlegt in Namen und Argument.</summary>
  TDirectiveText = record
    /// <summary>Name in Großbuchstaben.</summary>
    Name: string;
    /// <summary>Text hinter dem Namen bis vor die schließende Klammer.</summary>
    Argument: string;
    /// <summary>Offset des Arguments in der Direktive, ab 0.</summary>
    Offset: Integer;
    /// <summary>Zerlegt ADirective; ohne Direktive bleibt der Name leer.</summary>
    class function Read(const ADirective: string): TDirectiveText; static;
  end;

  /// <summary>Wort eines Arguments; in Hochkommas mit Leerzeichen.</summary>
  TArgumentWord = record
    Text: string;
    /// <summary>Offset im Argument, ab 0.</summary>
    Offset: Integer;
  end;

  /// <summary>Was statt des Teils APart in der Direktive stehen soll.</summary>
  TPartText = reference to function(const APart: TMinimalCaseDirectivePart): string;

  /// <summary>Ein Lauf des Umbenennens: Zuordnung der alten zu den neuen Namen.</summary>
  TDirectiveRenamer = class
  private
    /// <summary>Symbol (groß) → neuer Name.</summary>
    FSymbols: TDictionary<string, string>;
    /// <summary>Dateiname mit Ordner, ohne Endung (klein) → neuer Name ohne Endung.</summary>
    FFiles: TDictionary<string, string>;
    /// <summary>Neuer Name zu AKey aus ANames; ein noch unbekannter bekommt APrefix mit der nächsten Nummer.</summary>
    class function NameOf(ANames: TDictionary<string, string>; const AKey, APrefix: string): string; static;
    /// <summary>Neuer Name der Datei AFileName, ohne Ordner und mit ihrer Endung.</summary>
    function NewFileName(const AFileName: string): string;
    /// <summary>Neuer Name zum Teil APart; Bezeichner aus dem Code bleiben.</summary>
    function NewName(const APart: TMinimalCaseDirectivePart): string;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>ADirective mit neutralen Symbolen und Dateinamen.</summary>
    function Renamed(const ADirective: string): string;
  end;

{ TMinimalCaseDirectivePart }

class function TMinimalCaseDirectivePart.Make(AKind: TMinimalCaseDirectivePartKind; AOffset: Integer;
  const AText: string): TMinimalCaseDirectivePart;
begin
  Result.Kind := AKind;
  Result.Offset := AOffset;
  Result.Text := AText;
end;

{ TDirectiveText }

class function TDirectiveText.Read(const ADirective: string): TDirectiveText;
var
  mEnd: Integer;
begin
  Result := Default(TDirectiveText);
  Result.Name := TPascalLexer.DirectiveName(ADirective);
  if Result.Name = '' then
  begin
    Exit;
  end;
  mEnd := Length(ADirective);
  if ADirective.StartsWith('{') then
  begin
    Dec(mEnd, Ord(ADirective.EndsWith('}')));
  end
  else
  begin
    Dec(mEnd, 2 * Ord(ADirective.EndsWith('*)')));
  end;
  Result.Offset := Pos('$', ADirective) + Length(Result.Name);
  Result.Argument := Copy(ADirective, Result.Offset + 1, mEnd - Result.Offset);
end;

/// <summary>Kommt ASymbol vom Compiler, einer Build-Konfiguration oder der RTL?</summary>
function IsKnownSymbol(const ASymbol: string): Boolean;
begin
  Result := TTextDefines.IsCompilerSymbol(ASymbol) or MatchText(ASymbol, cSharedSymbols);
end;

/// <summary>Kennt der Compiler AName in {$IF} selbst?</summary>
function IsExpressionName(const AName: string): Boolean;
var
  mNumber: Integer;
begin
  Result := MatchText(AName, cExpressionNames) or
    (StartsText(cVersionPrefix, AName) and TryStrToInt(Copy(AName, Length(cVersionPrefix) + 1, MaxInt), mNumber));
end;

/// <summary>Wörter von AArgument, durch Leerraum getrennt; in Hochkommas gehört er zum Wort, die Hochkommas nicht.
/// </summary>
function WordsOf(const AArgument: string): TArray<TArgumentWord>;
var
  mIndex, mStart: Integer;
  mWord: TArgumentWord;
  mQuoted: Boolean;
begin
  Result := nil;
  mIndex := 1;
  while mIndex <= Length(AArgument) do
  begin
    if AArgument[mIndex] <= ' ' then
    begin
      Inc(mIndex);
      Continue;
    end;
    mQuoted := AArgument[mIndex] = '''';
    Inc(mIndex, Ord(mQuoted));
    mStart := mIndex;
    while (mIndex <= Length(AArgument)) and (AArgument[mIndex] <> '''') and
      (mQuoted or (AArgument[mIndex] > ' ')) do
    begin
      Inc(mIndex);
    end;
    mWord.Text := Copy(AArgument, mStart, mIndex - mStart);
    mWord.Offset := mStart - 1;
    if mWord.Text <> '' then
    begin
      Result := Result + [mWord];
    end;
    Inc(mIndex, Ord(mQuoted));
  end;
end;

/// <summary>Symbol hinter {$IFDEF}, {$IFNDEF}, {$DEFINE} und {$UNDEF}.</summary>
function SymbolParts(const ADirective: TDirectiveText): TArray<TMinimalCaseDirectivePart>;
var
  mWords: TArray<TArgumentWord>;
begin
  Result := nil;
  mWords := WordsOf(ADirective.Argument);
  if (mWords <> nil) and not IsKnownSymbol(mWords[0].Text) then
  begin
    Result := [TMinimalCaseDirectivePart.Make(TMinimalCaseDirectivePartKind.Symbol,
      ADirective.Offset + mWords[0].Offset, mWords[0].Text)];
  end;
end;

/// <summary>Dateien hinter {$I}, {$R} und {$L}; keine bei Schaltern ({$I+}) und Platzhaltern (*.dfm).</summary>
function FileParts(const ADirective: TDirectiveText): TArray<TMinimalCaseDirectivePart>;
var
  mWord: TArgumentWord;
  mArgument: string;
begin
  Result := nil;
  mArgument := TrimLeft(ADirective.Argument);
  if (mArgument <> '') and CharInSet(mArgument[1], ['+', '-']) then
  begin
    Exit;
  end;
  for mWord in WordsOf(ADirective.Argument) do
  begin
    if not mWord.Text.StartsWith('*') then
    begin
      Result := Result + [TMinimalCaseDirectivePart.Make(TMinimalCaseDirectivePartKind.FileName,
        ADirective.Offset + mWord.Offset, mWord.Text)];
    end;
  end;
end;

/// <summary>Symbole in Defined(…) und übrige Bezeichner eines Ausdrucks oder einer Liste von Bezeichnern.</summary>
function ExpressionParts(const ADirective: TDirectiveText): TArray<TMinimalCaseDirectivePart>;
var
  mToken: TPascalToken;
  mKind: TMinimalCaseDirectivePartKind;
begin
  Result := nil;
  mKind := TMinimalCaseDirectivePartKind.Identifier;
  for mToken in TPascalLexer.CodeTokens(ADirective.Argument) do
  begin
    if mToken.IsSymbol('(') then
    begin
      Continue;
    end;
    if (mToken.Kind = TPascalTokenKind.Identifier) and not ((mKind = TMinimalCaseDirectivePartKind.Symbol) and
      IsKnownSymbol(mToken.Text)) and not IsExpressionName(mToken.Text) then
    begin
      Result := Result + [TMinimalCaseDirectivePart.Make(mKind, ADirective.Offset + mToken.Offset, mToken.Text)];
    end;
    mKind := TMinimalCaseDirectivePartKind.Identifier;
    if SameText(mToken.Text, cDefined) then
    begin
      mKind := TMinimalCaseDirectivePartKind.Symbol;
    end;
  end;
end;

/// <summary>ADirective mit AText(Teil) statt jedes Teils.</summary>
function Replaced(const ADirective: string; const AText: TPartText): string;
var
  mPart: TMinimalCaseDirectivePart;
  mPosition: Integer;
begin
  Result := '';
  mPosition := 0;
  for mPart in TMinimalCaseDirectives.Parts(ADirective) do
  begin
    Result := Result + Copy(ADirective, mPosition + 1, mPart.Offset - mPosition) + AText(mPart);
    mPosition := mPart.Offset + Length(mPart.Text);
  end;
  Result := Result + Copy(ADirective, mPosition + 1, MaxInt);
end;

{ TDirectiveRenamer }

constructor TDirectiveRenamer.Create;
begin
  inherited Create;
  FSymbols := TDictionary<string, string>.Create;
  FFiles := TDictionary<string, string>.Create;
end;

destructor TDirectiveRenamer.Destroy;
begin
  FFiles.Free;
  FSymbols.Free;
  inherited Destroy;
end;

class function TDirectiveRenamer.NameOf(ANames: TDictionary<string, string>; const AKey, APrefix: string): string;
begin
  if not ANames.TryGetValue(AKey, Result) then
  begin
    Result := APrefix + IntToStr(ANames.Count + 1);
    ANames.Add(AKey, Result);
  end;
end;

function TDirectiveRenamer.NewFileName(const AFileName: string): string;
var
  mPath, mExtension: string;
  mDot: Integer;
begin
  mPath := AFileName.Replace('/', '\');
  mExtension := '';
  mDot := mPath.LastIndexOf('.');
  if mDot > mPath.LastIndexOf('\') then
  begin
    mExtension := mPath.Substring(mDot);
    mPath := mPath.Substring(0, mDot);
  end;
  Result := NameOf(FFiles, TPathKeys.KeyOf(mPath), cFilePrefix) + mExtension;
end;

function TDirectiveRenamer.NewName(const APart: TMinimalCaseDirectivePart): string;
begin
  case APart.Kind of
    TMinimalCaseDirectivePartKind.Symbol:
      Result := NameOf(FSymbols, UpperCase(APart.Text), cSymbolPrefix);
    TMinimalCaseDirectivePartKind.FileName:
      Result := NewFileName(APart.Text);
  else
    Result := APart.Text;
  end;
end;

function TDirectiveRenamer.Renamed(const ADirective: string): string;
begin
  Result := Replaced(ADirective, NewName);
end;

{ TMinimalCaseDirectives }

class function TMinimalCaseDirectives.Parts(const ADirective: string): TArray<TMinimalCaseDirectivePart>;
var
  mDirective: TDirectiveText;
begin
  Result := nil;
  mDirective := TDirectiveText.Read(ADirective);
  if MatchStr(mDirective.Name, cSymbolDirectives) then
  begin
    Result := SymbolParts(mDirective);
  end
  else if MatchStr(mDirective.Name, cFileDirectives) then
  begin
    Result := FileParts(mDirective);
  end
  else if MatchStr(mDirective.Name, cExpressionDirectives) or MatchStr(mDirective.Name, cIdentifierDirectives) then
  begin
    Result := ExpressionParts(mDirective);
  end;
end;

class function TMinimalCaseDirectives.NamesFiles(const ADirective: string): Boolean;
begin
  Result := MatchStr(TPascalLexer.DirectiveName(ADirective), cFileDirectives);
end;

class function TMinimalCaseDirectives.WithoutRemark(const ADirective: string): string;
var
  mDirective: TDirectiveText;
  mWords: TArray<TArgumentWord>;
  mKept: Integer;
begin
  Result := ADirective;
  mDirective := TDirectiveText.Read(ADirective);
  mKept := 1;
  if MatchStr(mDirective.Name, cBareDirectives) then
  begin
    mKept := 0;
  end
  else if not MatchStr(mDirective.Name, cSymbolDirectives) and (mDirective.Name <> 'IFOPT') then
  begin
    Exit;
  end;
  mWords := WordsOf(mDirective.Argument);
  if Length(mWords) > mKept then
  begin
    if mKept > 0 then
    begin
      mKept := mWords[0].Offset + Length(mWords[0].Text);
    end;
    Result := Copy(ADirective, 1, mDirective.Offset + mKept) +
      Copy(ADirective, mDirective.Offset + Length(mDirective.Argument) + 1, MaxInt);
  end;
end;

class function TMinimalCaseDirectives.Masked(const ADirective: string): string;
begin
  Result := Replaced(ADirective,
    function(const APart: TMinimalCaseDirectivePart): string
    begin
      Result := cMask;
    end);
end;

class function TMinimalCaseDirectives.Rename(const AText: string): string;
var
  mRenamer: TDirectiveRenamer;
  mBuilder: TStringBuilder;
  mToken: TPascalToken;
  mPosition: Integer;
begin
  mBuilder := nil;
  mRenamer := TDirectiveRenamer.Create;
  try
    mBuilder := TStringBuilder.Create;
    mPosition := 0;
    for mToken in TPascalLexer.Tokenize(AText) do
    begin
      if mToken.Kind = TPascalTokenKind.Directive then
      begin
        mBuilder.Append(Copy(AText, mPosition + 1, mToken.Offset - mPosition));
        mBuilder.Append(mRenamer.Renamed(mToken.Text));
        mPosition := mToken.Offset + Length(mToken.Text);
      end;
    end;
    mBuilder.Append(Copy(AText, mPosition + 1, MaxInt));
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
    mRenamer.Free;
  end;
end;

end.
