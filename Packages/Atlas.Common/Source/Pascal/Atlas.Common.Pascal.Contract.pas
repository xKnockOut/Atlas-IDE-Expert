/// <summary>Contract des Framework-Features Pascal: Token des Lexers, Präfixe neuer Namen, Quellen des Parsers
/// und Werte, die Features über Pascal-Code austauschen.</summary>
/// <remarks>
/// Contract des Framework-Features Pascal: Token des Lexers für Object Pascal.
/// Positionen wie im LSP: Zeile und Spalte ab 0, Spalte in UTF-16-Codeeinheiten.
/// Außerdem die Präfixe neuer Namen (#1111): Korrekturen und Refactorings, die
/// Bezeichner erzeugen (Konstante einführen, Variable einführen, with auflösen,
/// Methode anlegen …), bilden sie mit dem Präfix ihrer Art, damit naming-prefix
/// sie nicht gleich wieder meldet (NewConstant → cNewConstant). Welche Präfixe
/// gelten, entscheidet die Regel (IRuleNewNames, TRuleEngine.NewNames); hier
/// liegen Wertetyp und Namensbildung, damit Rules und Editing sie teilen.
/// Dazu Wert und Teilwerte einer $IF-Bedingung (#847), die Präprozessor und
/// Ausdrucksauswerter (Pascal.Preprocessor.Expressions) teilen, und der Syntaxbaum
/// als Handle (IPascalSyntaxTree) für Schnittstellen zwischen Features.
/// Der Parser nimmt hier entgegen, was der Aufrufer weiß: Quelle einer Datei (TPascalSource: Defines und
/// Includes), Auflösung von {$I} (TIncludeResolver) und Abbruch (IPascalCancellation). Dazu Werte der
/// Einstellungen, die mehrere Features lesen (TStringLiteralSettings, TCompletionFreeStyle, uses-Gruppen und
/// TUsesRewrite).</remarks>
unit Atlas.Common.Pascal.Contract;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Documents.Contract;

type
  /// <summary>"stringLiteral.style" (#312).</summary>
  TStringLiteralStyle = (Auto, Multiline, Concat);
  /// <summary>"stringLiteral.lineBreak": Trenner zwischen verketteten Zeilen (#312).</summary>
  TStringLiteralBreak = (SLineBreak, CrLf, Lf, Space, None);

  /// <summary>Klartext als String-Literal (#312).</summary>
  TStringLiteralSettings = record
    Style: TStringLiteralStyle;
    LineBreak: TStringLiteralBreak;
    /// <summary>Bei Verkettung lange Zeilen zusätzlich umbrechen; 0 = nicht umbrechen.</summary>
    MaxLineLength: Integer;
    /// <summary>Vorgaben: Stil Auto, Umbruch mit sLineBreak, keine Zeilengrenze (0).</summary>
    class function Default: TStringLiteralSettings; static;
  end;

  /// <summary>Freigabe im finally von „Freigabe absichern“ (#489): "List.Free" oder "FreeAndNil(List)".</summary>
  TCompletionFreeStyle = (Free, FreeAndNil);

  TPascalTokenKind = (
    /// <summary>Bezeichner, auch mit &amp;-Escape (&amp;begin).</summary>
    Identifier,
    /// <summary>Reserviertes Wort wie begin, class, procedure.</summary>
    Keyword,
    /// <summary>Zahl: dezimal, Gleitkomma, $-Hex oder %-Binär.</summary>
    Number,
    /// <summary>String in Hochkommas, auch mehrzeilig mit '''.</summary>
    StringLiteral,
    /// <summary>Zeichenkonstante wie #13 oder #$0D.</summary>
    CharLiteral,
    /// <summary>Kommentar mit //, { } oder (* *).</summary>
    Comment,
    /// <summary>Compiler-Direktive {$...} oder (*$...*).</summary>
    Directive,
    /// <summary>Operator oder Satzzeichen, z. B. := .. ; ( ).</summary>
    Symbol,
    /// <summary>Zeichen, das in Object Pascal nicht vorkommt.</summary>
    Unknown);

  TPascalToken = record
    Kind: TPascalTokenKind;
    /// <summary>Quelltext des Tokens, unverändert.</summary>
    Text: string;
    /// <summary>Offset ab 0 im Dokument.</summary>
    Offset: Integer;
    StartPos: TTextPosition;
    /// <summary>Position hinter dem letzten Zeichen.</summary>
    EndPos: TTextPosition;
    /// <summary>False bei String, Kommentar oder Direktive ohne Abschluss (unvollständiger Code) und bei einer
    /// Zahl mit leerem Exponenten wie 1.5e (E2053).</summary>
    Terminated: Boolean;
    /// <summary>Für Keyword: Wort in Kleinbuchstaben vergleichen, z. B. IsKeyword('begin').</summary>
    function IsKeyword(const AWord: string): Boolean;
    /// <summary>Für Symbol: z. B. IsSymbol(':='). Die Ersatzklammern (. und .) gelten als [ und ] (#862).
    /// </summary>
    function IsSymbol(const ASymbol: string): Boolean;
  end;

  /// <summary>Beantwortet Declared(X); True = deklariert, False = nicht gefunden (gilt als unbekannt).</summary>
  TDeclaredFunc = reference to function(const AName: string): Boolean;

  /// <summary>Sucht eine Include-Datei; AFromFile ist die einbindende Datei ('' = Hauptdatei).</summary>
  TIncludeResolver = reference to function(const AName, AFromFile: string;
    out AFileName, AText: string): Boolean;

  /// <summary>Woher die Symbole einer Datei kommen (#860): Datei, Symbole des Projekts, Suche nach {$I}-Dateien und
  /// Antwort auf Declared.
  /// Die Präprozessor-Optionen dazu liefert TPascalPreprocessor.SourceOptions.</summary>
  TPascalSource = record
    /// <summary>Vollständiger Pfad der Datei; Ausgangspunkt für {$I}.</summary>
    FileName: string;
    /// <summary>Symbole des Projekts; leer = Vordefinitionen (Win32, Delphi 13).</summary>
    Defines: TArray<string>;
    /// <summary>Sucht {$I}-Dateien; nil = nicht lesen.</summary>
    ResolveInclude: TIncludeResolver;
    /// <summary>Antwort auf {$IF Declared(X)}, im Server aus dem Symbolindex; nil = unbekannt (der Zweig gilt als
    /// aktiv).</summary>
    Declared: TDeclaredFunc;
    /// <summary>Ohne Projekt, Datei und Include-Dateien.</summary>
    class function Default: TPascalSource; static;
    /// <summary>Quelle AFileName mit den Symbolen ADefines und dem Include-Resolver AResolveInclude (nil =
    /// ohne), ohne Antwort auf Declared.</summary>
    class function Create(const AFileName: string; const ADefines: TArray<string>;
      const AResolveInclude: TIncludeResolver): TPascalSource; static;
  end;

  /// <summary>Quelle der Symbole je Datei aus ihrem Projekt. Der Host erzeugt sie einmal und reicht sie an alle
  /// weiter, die Dateien wie der Editor lesen; nil = Vordefinitionen.</summary>
  TPascalSourceFunc = reference to function(const AFileName: string): TPascalSource;

  /// <summary>Wert einer Bedingung (#847). Unknown: ein Wert ist dem Server nicht bekannt; der Zweig gilt als
  /// aktiv, ein {$ELSE} dazu ebenfalls.</summary>
  TConditionValue = (No, Yes, Unknown);

  /// <summary>Teilwert einer Bedingung für den Hover (#847).</summary>
  TConditionPart = record
    /// <summary>Teilausdruck, z. B. "SizeOf(Pointer)", "RTLVersion111" oder bei $IFOPT "R+".</summary>
    Text: string;
    /// <summary>Wert als Text: "8", "wahr", "falsch", "unbekannt".</summary>
    Value: string;
    /// <summary>Herkunft, z. B. "Zielplattform Win64", "Delphi 13", "Index", "DCC_RangeChecking" oder
    /// "{$R-} in Zeile 4"; '' ohne.</summary>
    Origin: string;
  end;

  /// <summary>Präfixe neuer Namen je Art (lokale Variable, Feld, Parameter, Konstante); leer = ohne.</summary>
  TPascalNamePrefixes = record
    LocalPrefix: string;
    FieldPrefix: string;
    ParameterPrefix: string;
    ConstantPrefix: string;
    /// <summary>Ohne Präfixe: Namen bleiben, wie die Korrektur sie bildet.</summary>
    class function None: TPascalNamePrefixes; static;
    /// <summary>Trägt AName das Präfix APrefix? Bei einem Präfix, das auf einen Buchstaben endet, folgt ein
    /// Großbuchstabe oder eine Ziffer (mIndex, nicht menu). True für ein leeres Präfix.</summary>
    class function Follows(const AName, APrefix: string): Boolean; static;
    /// <summary>APrefix vor AName, dessen erster Buchstabe groß, wenn das Präfix auf einen Buchstaben endet
    /// (Index → mIndex, index → mIndex).</summary>
    class function Expected(const AName, APrefix: string): string; static;
    /// <summary>AName mit APrefix, außer er trägt es schon oder APrefix ist leer.</summary>
    class function WithPrefix(const AName, APrefix: string): string; static;
    /// <summary>AName mit dem Präfix lokaler Variablen (WithPrefix).</summary>
    function Local(const AName: string): string;
    /// <summary>AName mit dem Präfix von Feldern (WithPrefix).</summary>
    function Field(const AName: string): string;
    /// <summary>AName mit dem Präfix von Parametern (WithPrefix).</summary>
    function Parameter(const AName: string): string;
    /// <summary>AName mit dem Präfix von Konstanten (WithPrefix).</summary>
    function Constant(const AName: string): string;
  end;

  /// <summary>Syntaxbaum einer Unit über Feature-Grenzen: Wer einen Baum hat (etwa eine Prüfregel), reicht ihn so
  /// an andere Features weiter, ohne dass deren Contract den Baum selbst kennt. Den Baum dahinter liefert nur Pascal
  /// (TSyntaxTree.FromHandle); der Handle besitzt ihn nicht und gilt, solange der Baum lebt.</summary>
  IPascalSyntaxTree = interface
    ['{7EFE0286-5C2E-4960-8BE5-443766A93893}']
  end;

  /// <summary>Abbruchsignal für lange Läufe, z. B. Parsen großer Dateien.</summary>
  IPascalCancellation = interface
    ['{4A7D2E91-6B3C-4F58-8E1A-C9D05B2F7E36}']
    /// <summary>Soll der Lauf abbrechen? Der Parser fragt während des Laufs immer wieder.</summary>
    function IsCancelled: Boolean;
  end;

  // Gruppen der uses nach Herkunft (#2794); Logik in Atlas.Common.Pascal.UsesGroups, die Listen
  // schreibt Atlas.Common.Pascal.UsesEdits.
  /// <summary>Gruppe eines uses-Eintrags, in der Reihenfolge der Ausgabe.</summary>
  TUsesGroup = (RuntimeLibrary, DelphiComponents, Framework, LibraryPath, ProjectGroup, Project);

  /// <summary>Darstellung der Gruppen: Kommentar über jeder Gruppe oder nur eine neue Zeile.</summary>
  TUsesGroupStyle = (Comments, Lines);

  /// <summary>Wo der Host die Datei der Unit gefunden hat.</summary>
  TUsesFileOrigin = (Unknown, Installation, LibraryPath, ProjectGroup, OwnProject);

  /// <summary>Fundort einer Unit, vom Host bestimmt.</summary>
  TUsesUnitFile = record
    Origin: TUsesFileOrigin;
    /// <summary>Bei Installation: Pfad der Datei relativ zum Ordner der Installation ($(BDS)), sonst ''.</summary>
    InstallPath: string;
  end;

  /// <summary>Gruppe zu einem Unit-Namen.</summary>
  TUsesGroupFunc = reference to function(const AUnitName: string): TUsesGroup;

  /// <summary>Namen, die eine Unit in ihrem interface auf Unit-Ebene deklariert (#3445).</summary>
  TUsesDeclaredFunc = reference to function(const AUnitName: string): TArray<string>;

  /// <summary>Was TPascalUsesEdits.Rewrite (Atlas.Common.Pascal.UsesEdits) mit den Listen tut.</summary>
  TUsesRewrite = record
    Dedupe: Boolean;
    Sort: Boolean;
    /// <summary>Mit Sort: erst nach Namespace (System, Vcl, ...), Units ohne Namespace zuletzt.</summary>
    ByNamespace: Boolean;
    /// <summary>Diese Units entfallen.</summary>
    Drop: TArray<string>;
    /// <summary>Mit Sort: nach Herkunft gliedern (#2794); nil = nicht.</summary>
    GroupOf: TUsesGroupFunc;
    /// <summary>Darstellung der Gruppen mit GroupOf.</summary>
    GroupStyle: TUsesGroupStyle;
    /// <summary>Mit GroupOf: längere Zeilen einer Gruppe umbrechen; 0 = cDefaultLineLength.</summary>
    MaxLineLength: Integer;
    /// <summary>Mit Sort: Namen auf Unit-Ebene je Unit (#3445). Delphi nimmt einen Bezeichner ohne Punkt davor aus
    /// der zuletzt genannten Unit, die ihn deklariert; diese bleibt beim Sortieren hinter den anderen Einträgen ihrer
    /// Liste, die ihn auch deklarieren. nil = ohne diese Rücksicht.</summary>
    DeclaredOf: TUsesDeclaredFunc;
  public const
    cDefaultLineLength = 120;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

{ TStringLiteralSettings }

class function TStringLiteralSettings.Default: TStringLiteralSettings;
begin
  Result.Style := TStringLiteralStyle.Auto;
  Result.LineBreak := TStringLiteralBreak.SLineBreak;
  Result.MaxLineLength := 0;
end;

{ TPascalSource }

class function TPascalSource.Default: TPascalSource;
begin
  Result := Create('', nil, nil);
end;

class function TPascalSource.Create(const AFileName: string; const ADefines: TArray<string>;
  const AResolveInclude: TIncludeResolver): TPascalSource;
begin
  Result.FileName := AFileName;
  Result.Defines := ADefines;
  Result.ResolveInclude := AResolveInclude;
  Result.Declared := nil;
end;

{ TPascalToken }

function TPascalToken.IsKeyword(const AWord: string): Boolean;
begin
  Result := (Kind = TPascalTokenKind.Keyword) and SameText(Text, AWord);
end;

function TPascalToken.IsSymbol(const ASymbol: string): Boolean;
begin
  Result := (Kind = TPascalTokenKind.Symbol) and ((Text = ASymbol) or
    (ASymbol = '[') and (Text = '(.') or (ASymbol = ']') and (Text = '.)'));
end;

function IsLetter(ACh: Char): Boolean;
begin
  Result := AnsiUpperCase(ACh) <> AnsiLowerCase(ACh);
end;

function IsUpperOrDigit(ACh: Char): Boolean;
begin
  Result := CharInSet(ACh, ['0'..'9']) or (IsLetter(ACh) and (AnsiUpperCase(ACh) = ACh));
end;

{ TPascalNamePrefixes }

class function TPascalNamePrefixes.None: TPascalNamePrefixes;
begin
  Result.LocalPrefix := '';
  Result.FieldPrefix := '';
  Result.ParameterPrefix := '';
  Result.ConstantPrefix := '';
end;

class function TPascalNamePrefixes.Follows(const AName, APrefix: string): Boolean;
begin
  if APrefix = '' then
  begin
    Exit(True);
  end;
  if (Length(AName) <= Length(APrefix)) or not StartsStr(APrefix, AName) then
  begin
    Exit(False);
  end;
  Result := not IsLetter(APrefix[Length(APrefix)]) or IsUpperOrDigit(AName[Length(APrefix) + 1]);
end;

class function TPascalNamePrefixes.Expected(const AName, APrefix: string): string;
begin
  if (APrefix <> '') and IsLetter(APrefix[Length(APrefix)]) and (AName <> '') then
  begin
    Result := APrefix + AnsiUpperCase(AName[1]) + Copy(AName, 2, MaxInt);
  end
  else
  begin
    Result := APrefix + AName;
  end;
end;

class function TPascalNamePrefixes.WithPrefix(const AName, APrefix: string): string;
begin
  if Follows(AName, APrefix) then
  begin
    Result := AName;
  end
  else
  begin
    Result := Expected(AName, APrefix);
  end;
end;

function TPascalNamePrefixes.Local(const AName: string): string;
begin
  Result := WithPrefix(AName, LocalPrefix);
end;

function TPascalNamePrefixes.Field(const AName: string): string;
begin
  Result := WithPrefix(AName, FieldPrefix);
end;

function TPascalNamePrefixes.Parameter(const AName: string): string;
begin
  Result := WithPrefix(AName, ParameterPrefix);
end;

function TPascalNamePrefixes.Constant(const AName: string): string;
begin
  Result := WithPrefix(AName, ConstantPrefix);
end;

end.
