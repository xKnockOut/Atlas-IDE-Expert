unit Atlas.Common.Pascal.Preprocessor;

// Präprozessor für Object Pascal: bedingte Kompilierung und Include-Dateien.
//
// - Arbeitet auf den Token des Lexers. Ergebnis sind die aktiven Token in
//   Reihenfolge; Token aus Include-Dateien behalten ihre Positionen in ihrer
//   eigenen Datei, FileIndexes sagt, aus welcher Datei jedes Token stammt.
// - Unterstützt $IFDEF, $IFNDEF, $IF, $ELSEIF, $ELSE, $ENDIF, $IFEND, $IFOPT,
//   $DEFINE, $UNDEF und $I/$INCLUDE. $I+ und $I- sind Schalter, keine Includes.
// - $IF-Ausdrücke: Defined, Declared, CompilerVersion, RTLVersion, die
//   booleschen Versionskonstanten RTLVersion111 … aus der Compilerversion,
//   SizeOf/High/Low der Grundtypen aus der Zielplattform, Ord, Zahlen,
//   Konstanten aus den Optionen, Vergleiche, and/or/xor/not, Klammern. Der
//   Auswerter steht in Atlas.Common.Pascal.Preprocessor.Expressions.
// - Konstanten der Unit vor dem $IF und SizeOf ihrer Aufzählungen (#3133) sammelt
//   Atlas.Common.Pascal.Preprocessor.FileDeclarations aus den aktiven Token.
// - Unbekannte Werte (#847): Konstanten aus dem Code, Declared ohne Treffer,
//   unbekannte Typen ergeben „unbekannt“. Ein solcher Zweig gilt als aktiv,
//   ein {$ELSE} dazu ebenfalls; einen Befund gibt es dafür nicht. Solche Zweige
//   sind in Conditionals als Uncertain markiert; der Parser meldet dort keine
//   Syntaxfehler (MainUncertain, #3133).
// - $IFOPT (#847): Schalterstände aus Einträgen "$R+" usw. in Defines (aus der
//   .dproj, ProjectSwitches), dann lokale {$R-}, {$R-,Q+}, {$RANGECHECKS ON}
//   ab ihrer Position; {$PUSHOPT}/{$POPOPT} sichern und stellen sie wieder her.
//   Unbekannte Schalter ergeben „unbekannt“. Einträge mit "$" sind keine Symbole.
// - Declared fragt Options.Declared, sonst den Index über SetDeclaredProvider.
// - Jede ausgewertete $IF-, $ELSEIF- und $IFOPT-Direktive steht mit Wert und
//   Teilwerten in Checks, für den Hover (#847).
// - Bricht nie ab; Fehler (fehlendes $ENDIF, unbekannte Include-Datei,
//   kaputter Ausdruck) landen in Issues.
// - Inaktive Bereiche werden für das Abblenden im Editor (#23) gesammelt.
// - Wirksame $DEFINE/$UNDEF stehen mit Stelle in DefineSites, für Zustand und
//   Herkunft eines Symbols im Hover (#102).
// - Alle übrigen wirksamen Direktiven ({$R-}, {$WARN …}, {$PUSHOPT} …) stehen
//   mit Stelle in DirectiveSites, für die Compiler-Schalter an einer Stelle
//   (#558).
//
// Teile: der Lauf in Atlas.Common.Pascal.Preprocessor.Run, Gemeinsames (Schalternamen, Provider, Einstellungen
// des Auswerters) in Atlas.Common.Pascal.Preprocessor.Shared.

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  TIncludeResolver = Atlas.Common.Pascal.Contract.TIncludeResolver;

  /// <summary>Ausgewertete $IF-, $ELSEIF- oder $IFOPT-Direktive (#847).</summary>
  TConditionCheck = record
    FileIndex: Integer;
    /// <summary>Bereich der Direktive.</summary>
    Range: TTextRange;
    /// <summary>IF, ELSEIF oder IFOPT.</summary>
    Directive: string;
    Expression: string;
    Value: TConditionValue;
    Parts: TArray<TConditionPart>;
  end;

  TPreprocessorOptions = record
    Defines: TArray<string>;
    CompilerVersion: Double;
    RTLVersion: Double;
    /// <summary>Weitere Konstanten für $IF als Name=Wert.</summary>
    Constants: TArray<TPair<string, Double>>;
    FileName: string;
    ResolveInclude: TIncludeResolver;
    Declared: TDeclaredFunc;
    MaxIncludeDepth: Integer;
    class function Default: TPreprocessorOptions; static;
  end;

  /// <summary>Art eines Präprozessor-Befunds; Include-Probleme werden in Diagnosen unterschieden (#264).</summary>
  TPreprocessorIssueKind = (General, IncludeMissing, IncludeCycle);

  TPreprocessorIssue = record
    Kind: TPreprocessorIssueKind;
    FileIndex: Integer;
    Range: TTextRange;
    /// <summary>Bereich der $I-Direktive in der Hauptdatei, über die der Befund erreicht wurde;
    /// bei FileIndex = 0 gleich Range.</summary>
    RootRange: TTextRange;
    Message: string;
  end;

  TInactiveRange = record
    FileIndex: Integer;
    Range: TTextRange;
  end;

  /// <summary>Zweig eines $IFDEF/$IF (#476): Bereich, Bedingung als Text ("WIN64", "not MSWINDOWS",
  /// bei Verschachtelung "DEBUG und WIN64") und ob er unter den aktuellen Symbolen gilt.</summary>
  TConditionalRange = record
    FileIndex: Integer;
    Range: TTextRange;
    Condition: string;
    Active: Boolean;
    /// <summary>Gilt nur vielleicht (#3133): Die Bedingung oder die eines Vorgängers bzw. Elternzweigs ist
    /// unbekannt.</summary>
    Uncertain: Boolean;
  end;

  /// <summary>Wirksames $DEFINE bzw. $UNDEF (#102), in Reihenfolge der Verarbeitung. RootPos ist die Stelle in der
  /// Hauptdatei: die Direktive selbst oder die $I-Direktive, über die die Include-Datei eingebunden ist.</summary>
  TDefineSite = record
    FileIndex: Integer;
    Range: TTextRange;
    RootPos: TTextPosition;
    Name: string;
    Undefine: Boolean;
  end;

  /// <summary>Wirksame Direktive außer Bedingungen, $DEFINE, $UNDEF und $I (#558), in Reihenfolge der
  /// Verarbeitung; RootPos wie bei TDefineSite. Body: Inhalt ohne "{$" und "}".</summary>
  TDirectiveSite = record
    FileIndex: Integer;
    Range: TTextRange;
    RootPos: TTextPosition;
    Body: string;
  end;

  /// <summary>Aufgelöstes {$I} der Hauptdatei (#3139): Bereich der Direktive und ihre Token in Tokens (auch aus
  /// darin eingebundenen Dateien).</summary>
  TIncludeSite = record
    Range: TTextRange;
    FirstToken: Integer;
    TokenCount: Integer;
  end;

  TPreprocessorResult = record
    /// <summary>Aktive Token ohne die verarbeiteten Direktiven.</summary>
    Tokens: TArray<TPascalToken>;
    /// <summary>Je Token der Index in Files.</summary>
    FileIndexes: TArray<Integer>;
    /// <summary>Files[0] ist die Hauptdatei, danach die Include-Dateien.</summary>
    Files: TArray<string>;
    InactiveRanges: TArray<TInactiveRange>;
    /// <summary>Alle Zweige mit Bedingung, deren übergeordneter Zweig gilt (#476).</summary>
    Conditionals: TArray<TConditionalRange>;
    Issues: TArray<TPreprocessorIssue>;
    /// <summary>Symbole am Ende der Datei (nach $DEFINE/$UNDEF).</summary>
    Defines: TArray<string>;
    /// <summary>Wirksame $DEFINE und $UNDEF, auch aus Include-Dateien (#102).</summary>
    DefineSites: TArray<TDefineSite>;
    /// <summary>Ausgewertete Bedingungen unter geltendem Elternzweig (#847).</summary>
    Checks: TArray<TConditionCheck>;
    /// <summary>Übrige wirksame Direktiven, auch aus Include-Dateien (#558).</summary>
    DirectiveSites: TArray<TDirectiveSite>;
    /// <summary>Aufgelöste {$I} der Hauptdatei in Reihenfolge (#3139).</summary>
    IncludeSites: TArray<TIncludeSite>;
  end;

  TPascalPreprocessor = record
  public
    class function Process(const AText: string; const AOptions: TPreprocessorOptions): TPreprocessorResult; static;
    /// <summary>Vordefinierte Symbole für Plattform und Compilerversion (z. B. Win64, 37.0).</summary>
    class function PredefinedSymbols(const APlatform: string; ACompilerVersion: Double): TArray<string>; static;
    /// <summary>Zielplattform zu den Symbolen ADefines ("Win32", "Win64", "Linux64" …, wie die Plattformnamen
    /// der .dproj); '' ohne Plattformsymbol (#1380).</summary>
    class function PlatformOf(const ADefines: TArray<string>): string; static;
    /// <summary>Compilerversion zur BDS-Version der Registry: bis Delphi 12 (BDS 23.0) BDS + 13,
    /// z. B. 23.0 -> 36.0; ab Delphi 13 gleich (37.0). 0 für unbekannte Werte.</summary>
    class function CompilerVersionOfBds(ABdsVersion: Double): Double; static;
    /// <summary>Compilerversion aus einem Symbol VERnnn in ADefines (VER360 -> 36.0); 0 ohne.</summary>
    class function CompilerVersionFromDefines(const ADefines: TArray<string>): Double; static;
    /// <summary>Optionen für Editor-Baum und Syntaxfehler (#845): ADefines des Projekts samt Compilerversion
    /// aus VERnnn; leer = Vordefinitionen von Delphi 13 für Win32.</summary>
    class function EditorOptions(const ADefines: TArray<string>): TPreprocessorOptions; overload; static;
    /// <summary>Wie oben, mit Dateiname und Include-Resolver (#860): $DEFINE aus {$I datei.inc} wirken dann
    /// auf die Zweige der Datei.</summary>
    class function EditorOptions(const ADefines: TArray<string>; const AFileName: string;
      const AResolver: TIncludeResolver): TPreprocessorOptions; overload; static;
    /// <summary>Optionen wie beim Editor-Baum für die Datei ASource (Symbole, Dateiname, Include-Suche).</summary>
    class function SourceOptions(const ASource: TPascalSource): TPreprocessorOptions; static;
    /// <summary>Inaktive Bereiche der Hauptdatei (ohne Include-Dateien).</summary>
    class function MainInactive(const AResult: TPreprocessorResult): TArray<TTextRange>; static;
    /// <summary>Zweige der Hauptdatei (ohne Include-Dateien).</summary>
    class function MainConditionals(const AResult: TPreprocessorResult): TArray<TConditionalRange>; static;
    /// <summary>Aktive Zweige der Hauptdatei, die nur vielleicht gelten (#3133): Syntaxfehler dort sind keine
    /// sicheren Befunde.</summary>
    class function MainUncertain(const AResult: TPreprocessorResult): TArray<TTextRange>; static;
    /// <summary>Bereiche der aufgelösten {$I} der Hauptdatei (#3139): Dort steht im Baum der eingebundene Code.
    /// </summary>
    class function MainIncludes(const AResult: TPreprocessorResult): TArray<TTextRange>; static;
    /// <summary>Kann AText bedingte Zweige enthalten ($IF, $IFDEF, $IFNDEF, $IFOPT)?</summary>
    class function HasConditionals(const AText: string): Boolean; static;
    /// <summary>Kann AText {$I datei} oder {$INCLUDE datei} enthalten (#860)? Schalter wie {$I+} zählen nicht.
    /// </summary>
    class function HasIncludes(const AText: string): Boolean; static;
    /// <summary>Wertet einen $IF-Ausdruck aus; unbekannt gilt als True (aktiv), False und AError bei Fehlern.
    /// </summary>
    class function Evaluate(const AExpression: string; const AOptions: TPreprocessorOptions;
      const ADefines: TArray<string>; out AError: string): Boolean; static;
    /// <summary>Wie Evaluate, mit drei Werten und den Teilwerten für den Hover (#847).</summary>
    class function Explain(const AExpression: string; const AOptions: TPreprocessorOptions;
      const ADefines: TArray<string>; out AParts: TArray<TConditionPart>; out AError: string): TConditionValue;
      static;
    /// <summary>Schalterstände für $IFOPT aus den Eigenschaften der .dproj (DCC_RangeChecking → "$R+" usw.,
    /// #847); ohne Eintrag die Vorgabe des Compilers mit "*" ("$R-*"). Die Einträge gehören zu den Defines.</summary>
    class function ProjectSwitches(const AProperties: TArray<TPair<string, string>>): TArray<string>; static;
    /// <summary>Ist ADefine ein Schaltereintrag wie "$R+" statt eines Symbols?</summary>
    class function IsSwitchEntry(const ADefine: string): Boolean; static;
    /// <summary>Eigenschaft der .dproj zum Schalter ALetter ("DCC_RangeChecking" für R); '' ohne.</summary>
    class function SwitchProperty(ALetter: Char): string; static;
    /// <summary>Buchstabe zum langen Schalternamen ("RANGECHECKS" → R, #558); False für andere Namen.</summary>
    class function LongSwitchLetter(const AName: string; out ALetter: Char): Boolean; static;
    /// <summary>Stand des Schalters ALetter ohne Eintrag in der .dproj ('+', '-'); #0, wenn Atlas ihn nicht
    /// kennt (#558).</summary>
    class function SwitchDefault(ALetter: Char): Char; static;
    /// <summary>Declared(X) ohne Options.Declared: fragt AProvider (Server: den Symbolindex); nil = keiner.
    /// </summary>
    class procedure SetDeclaredProvider(const AProvider: TDeclaredFunc); static;
    /// <summary>Declared(X) für eingebaute Namen der Unit System, die in keiner Quelldatei stehen (#3134);
    /// meldet Atlas.Common.Semantics.SystemIntrinsics an. nil = keiner.</summary>
    class procedure SetSystemNamesProvider(const AProvider: TDeclaredFunc); static;
    /// <summary>"Delphi 13" zu CompilerVersion 37 usw.; sonst "CompilerVersion n".</summary>
    class function ProductName(ACompilerVersion: Double): string; static;
    /// <summary>Name aus "{$I Name}", "{$INCLUDE 'Name'}" bzw. "(*$I Name*)"; False bei Schaltern wie {$I+}.
    /// </summary>
    class function IncludeFileOf(const ADirective: string; out AName: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Defines,
  Atlas.Common.Pascal.Preprocessor.Expressions,
  Atlas.Common.Pascal.Preprocessor.Shared,
  Atlas.Common.Pascal.Preprocessor.Run;

{ TPreprocessorOptions }

class function TPreprocessorOptions.Default: TPreprocessorOptions;
begin
  Result.Defines := nil;
  Result.CompilerVersion := 0;
  Result.RTLVersion := 0;
  Result.Constants := nil;
  Result.FileName := '';
  Result.ResolveInclude := nil;
  Result.Declared := nil;
  Result.MaxIncludeDepth := 16;
end;

{ TPascalPreprocessor }

class function TPascalPreprocessor.Process(const AText: string;
  const AOptions: TPreprocessorOptions): TPreprocessorResult;
begin
  Result := RunPreprocessor(AText, AOptions);
end;

class function TPascalPreprocessor.PredefinedSymbols(const APlatform: string; ACompilerVersion: Double): TArray<string>;
begin
  // Gemeinsam mit dem Plugin (#759): Defines ohne Quelle.
  Result := TTextDefines.Predefined(APlatform, ACompilerVersion);
end;

class function TPascalPreprocessor.PlatformOf(const ADefines: TArray<string>): string;

  function Has(const AName: string): Boolean;
  var
    mDefine: string;
  begin
    for mDefine in ADefines do
    begin
      if SameText(Trim(mDefine), AName) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

begin
  if Has('WIN64') then
  begin
    Result := 'Win64';
  end
  else if Has('WIN32') then
  begin
    Result := 'Win32';
  end
  else if Has('LINUX64') then
  begin
    Result := 'Linux64';
  end
  else if Has('MACOS64') and Has('CPUARM64') then
  begin
    Result := 'OSXARM64';
  end
  else if Has('MACOS64') and not Has('IOS') then
  begin
    Result := 'OSX64';
  end
  else if Has('IOS64') then
  begin
    Result := 'iOSDevice64';
  end
  else if Has('ANDROID64') then
  begin
    Result := 'Android64';
  end
  else if Has('ANDROID') then
  begin
    Result := 'Android';
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>"+" bzw. "-" zum Wert einer Schaltereigenschaft der .dproj (true/false; DCC_DebugInformation auch
/// 0 = keine, 1 = begrenzt, 2 = voll); '' bei anderen Werten.</summary>
function PropertySign(const AValue: string): string;
var
  mValue: string;
begin
  mValue := LowerCase(Trim(AValue));
  if MatchStr(mValue, ['true', '1', '2']) then
  begin
    Result := '+';
  end
  else if MatchStr(mValue, ['false', '0']) then
  begin
    Result := '-';
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Eintrag "$R+" für den Schalter ASwitch aus AProperties; ohne Eintrag die Vorgabe des Compilers,
/// markiert mit "*".</summary>
function ProjectSwitchEntry(const ASwitch: TSwitchName; const AProperties: TArray<TPair<string, string>>): string;
var
  mPair: TPair<string, string>;
  mSign: string;
begin
  Result := '';
  for mPair in AProperties do
  begin
    mSign := '';
    if SameText(mPair.Key, ASwitch.Prop) then
    begin
      mSign := PropertySign(mPair.Value);
    end;
    if mSign <> '' then
    begin
      Result := '$' + ASwitch.Letter + mSign;
    end;
  end;
  if Result = '' then
  begin
    Result := '$' + ASwitch.Letter + ASwitch.Default + '*';
  end;
end;

class function TPascalPreprocessor.CompilerVersionOfBds(ABdsVersion: Double): Double;
begin
  // Gemeinsam mit dem Plugin (#759).
  Result := TTextDefines.CompilerVersionOfBds(ABdsVersion);
end;

class function TPascalPreprocessor.CompilerVersionFromDefines(const ADefines: TArray<string>): Double;
var
  mDefine, mDigits: string;
  mNumber: Integer;
begin
  for mDefine in ADefines do
  begin
    mDigits := Trim(mDefine);
    if (Length(mDigits) > 3) and SameText(Copy(mDigits, 1, 3), 'VER') and
      TryStrToInt(Copy(mDigits, 4, MaxInt), mNumber) and (mNumber > 0) then
    begin
      Exit(mNumber / 10);
    end;
  end;
  Result := 0;
end;

class function TPascalPreprocessor.EditorOptions(const ADefines: TArray<string>): TPreprocessorOptions;
const
  cDefaultPlatform = 'Win32';
  cDefaultCompilerVersion = 37.0;
begin
  Result := TPreprocessorOptions.Default;
  if Length(ADefines) > 0 then
  begin
    Result.Defines := ADefines;
    Result.CompilerVersion := CompilerVersionFromDefines(ADefines);
  end
  else
  begin
    Result.Defines := PredefinedSymbols(cDefaultPlatform, cDefaultCompilerVersion);
    Result.CompilerVersion := cDefaultCompilerVersion;
  end;
  Result.RTLVersion := Result.CompilerVersion;
end;

class function TPascalPreprocessor.EditorOptions(const ADefines: TArray<string>; const AFileName: string;
  const AResolver: TIncludeResolver): TPreprocessorOptions;
begin
  Result := EditorOptions(ADefines);
  Result.FileName := AFileName;
  Result.ResolveInclude := AResolver;
end;

class function TPascalPreprocessor.SourceOptions(const ASource: TPascalSource): TPreprocessorOptions;
begin
  Result := EditorOptions(ASource.Defines, ASource.FileName, ASource.ResolveInclude);
end;

class function TPascalPreprocessor.MainInactive(const AResult: TPreprocessorResult): TArray<TTextRange>;
var
  mInactive: TInactiveRange;
begin
  Result := nil;
  for mInactive in AResult.InactiveRanges do
  begin
    if mInactive.FileIndex = 0 then
    begin
      Result := Result + [mInactive.Range];
    end;
  end;
end;

class function TPascalPreprocessor.MainConditionals(const AResult: TPreprocessorResult): TArray<TConditionalRange>;
var
  mConditional: TConditionalRange;
begin
  Result := nil;
  for mConditional in AResult.Conditionals do
  begin
    if mConditional.FileIndex = 0 then
    begin
      Result := Result + [mConditional];
    end;
  end;
end;

class function TPascalPreprocessor.MainUncertain(const AResult: TPreprocessorResult): TArray<TTextRange>;
var
  mConditional: TConditionalRange;
begin
  Result := nil;
  for mConditional in AResult.Conditionals do
  begin
    if (mConditional.FileIndex = 0) and mConditional.Uncertain then
    begin
      Result := Result + [mConditional.Range];
    end;
  end;
end;

class function TPascalPreprocessor.MainIncludes(const AResult: TPreprocessorResult): TArray<TTextRange>;
var
  mSite: TIncludeSite;
begin
  Result := nil;
  for mSite in AResult.IncludeSites do
  begin
    Result := Result + [mSite.Range];
  end;
end;

class function TPascalPreprocessor.Evaluate(const AExpression: string; const AOptions: TPreprocessorOptions;
  const ADefines: TArray<string>; out AError: string): Boolean;
var
  mParts: TArray<TConditionPart>;
begin
  Result := Explain(AExpression, AOptions, ADefines, mParts, AError) <> TConditionValue.No;
  if AError <> '' then
  begin
    Result := False;
  end;
end;

class function TPascalPreprocessor.Explain(const AExpression: string; const AOptions: TPreprocessorOptions;
  const ADefines: TArray<string>; out AParts: TArray<TConditionPart>; out AError: string): TConditionValue;
var
  mDefines: TDictionary<string, Boolean>;
  mEvaluator: TExpressionEvaluator;
  mDefine: string;
begin
  AError := '';
  AParts := nil;
  mDefines := TDictionary<string, Boolean>.Create;
  try
    for mDefine in ADefines do
    begin
      if not IsSwitchEntry(mDefine) then
      begin
        mDefines.AddOrSetValue(UpperCase(mDefine), True);
      end;
    end;
    mEvaluator := TExpressionEvaluator.Create(ExpressionSettings(AOptions, mDefines), mDefines);
    try
      try
        Result := mEvaluator.Evaluate(AExpression);
        AParts := mEvaluator.Parts;
      except
        on E: EPreprocessorExpression do
        begin
          AError := E.Message;
          Result := TConditionValue.No;
        end;
      end;
    finally
      mEvaluator.Free;
    end;
  finally
    mDefines.Free;
  end;
end;

class function TPascalPreprocessor.ProjectSwitches(const AProperties: TArray<TPair<string, string>>): TArray<string>;
var
  mSwitchName: TSwitchName;
begin
  Result := nil;
  for mSwitchName in cSwitchNames do
  begin
    if mSwitchName.Prop <> '' then
    begin
      Result := Result + [ProjectSwitchEntry(mSwitchName, AProperties)];
    end;
  end;
end;

class function TPascalPreprocessor.IsSwitchEntry(const ADefine: string): Boolean;
var
  mText: string;
begin
  mText := Trim(ADefine);
  Result := (mText <> '') and (mText[1] = '$');
end;

class function TPascalPreprocessor.SwitchProperty(ALetter: Char): string;
var
  mSwitchName: TSwitchName;
begin
  for mSwitchName in cSwitchNames do
  begin
    if mSwitchName.Letter = UpCase(ALetter) then
    begin
      Exit(mSwitchName.Prop);
    end;
  end;
  Result := '';
end;

class function TPascalPreprocessor.LongSwitchLetter(const AName: string; out ALetter: Char): Boolean;
var
  mSwitchName: TSwitchName;
begin
  for mSwitchName in cSwitchNames do
  begin
    if SameText(mSwitchName.Long, Trim(AName)) then
    begin
      ALetter := mSwitchName.Letter;
      Exit(True);
    end;
  end;
  ALetter := #0;
  Result := False;
end;

class function TPascalPreprocessor.SwitchDefault(ALetter: Char): Char;
var
  mSwitchName: TSwitchName;
begin
  for mSwitchName in cSwitchNames do
  begin
    if (mSwitchName.Letter = UpCase(ALetter)) and (mSwitchName.Default <> '') then
    begin
      Exit(mSwitchName.Default[1]);
    end;
  end;
  Result := #0;
end;

class procedure TPascalPreprocessor.SetDeclaredProvider(const AProvider: TDeclaredFunc);
begin
  ProviderLock.Enter;
  try
    DeclaredProvider := AProvider;
  finally
    ProviderLock.Leave;
  end;
end;

class procedure TPascalPreprocessor.SetSystemNamesProvider(const AProvider: TDeclaredFunc);
begin
  ProviderLock.Enter;
  try
    SystemNamesProvider := AProvider;
  finally
    ProviderLock.Leave;
  end;
end;

/// <summary>Die Zeichen ab AStart in AText lauten AUpper (Großbuchstaben, ASCII), ohne Rücksicht auf die
/// Schreibung.</summary>
function UpperAt(const AText: string; AStart: Integer; const AUpper: string): Boolean;
var
  mIndex: Integer;
begin
  Result := AStart + Length(AUpper) - 1 <= Length(AText);
  mIndex := 1;
  while Result and (mIndex <= Length(AUpper)) do
  begin
    Result := UpCase(AText[AStart + mIndex - 1]) = AUpper[mIndex];
    Inc(mIndex);
  end;
end;

/// <summary>Steht vor dem '$' bei AStart "{" oder "(*", beginnt dort also eine Direktive?</summary>
function OpensDirective(const AText: string; AStart: Integer): Boolean;
begin
  Result := (AStart > 1) and (AText[AStart - 1] = '{');
  if not Result and (AStart > 2) then
  begin
    Result := (AText[AStart - 1] = '*') and (AText[AStart - 2] = '(');
  end;
end;

/// <summary>Geht es bei ANext (hinter "$I") mit Leerraum, Hochkomma oder "NCLUDE" weiter?</summary>
function ContinuesInclude(const AText: string; ANext: Integer): Boolean;
begin
  Result := (ANext <= Length(AText)) and (CharInSet(AText[ANext], [' ', #9, '''']) or UpperAt(AText, ANext, 'NCLUDE'));
end;

class function TPascalPreprocessor.HasConditionals(const AText: string): Boolean;
var
  mStart: Integer;
begin
  // Je '$' statt den ganzen Text in Großbuchstaben zu kopieren: Der Baum-Cache fragt das bei jedem Zugriff,
  // jeder Anbieter einer Code-Aktion einmal (#1761).
  mStart := Pos('$', AText);
  while mStart > 0 do
  begin
    if UpperAt(AText, mStart + 1, 'IF') and OpensDirective(AText, mStart) then
    begin
      Exit(True);
    end;
    mStart := Pos('$', AText, mStart + 1);
  end;
  Result := False;
end;

class function TPascalPreprocessor.HasIncludes(const AText: string): Boolean;
var
  mStart, mNext: Integer;
begin
  mStart := Pos('$', AText);
  while mStart > 0 do
  begin
    mNext := mStart + 2;
    if (mStart > 1) and CharInSet(AText[mStart - 1], ['{', '*']) and UpperAt(AText, mStart + 1, 'I') and
      ContinuesInclude(AText, mNext) then
    begin
      Exit(True);
    end;
    mStart := Pos('$', AText, mStart + 1);
  end;
  Result := False;
end;

class function TPascalPreprocessor.ProductName(ACompilerVersion: Double): string;
begin
  // Ab Delphi 11 (CompilerVersion 35) zählt die Hauptversion mit; davor nur die Zahl.
  if ACompilerVersion >= 35 then
  begin
    Result := Format('Delphi %d', [Trunc(ACompilerVersion) - 24]);
  end
  else
  begin
    Result := 'CompilerVersion ' + FloatToStr(ACompilerVersion, TFormatSettings.Invariant);
  end;
end;

class function TPascalPreprocessor.IncludeFileOf(const ADirective: string; out AName: string): Boolean;
var
  mText, mWord: string;
  mIndex: Integer;
begin
  Result := False;
  mText := ADirective;
  if mText.StartsWith('{$') and mText.EndsWith('}') then
  begin
    mText := Copy(mText, 3, Length(mText) - 3);
  end
  else if mText.StartsWith('(*$') and mText.EndsWith('*)') then
  begin
    mText := Copy(mText, 4, Length(mText) - 5);
  end
  else
  begin
    Exit;
  end;
  mIndex := 1;
  while (mIndex <= Length(mText)) and CharInSet(mText[mIndex], ['A'..'Z', 'a'..'z']) do
  begin
    Inc(mIndex);
  end;
  mWord := UpperCase(Copy(mText, 1, mIndex - 1));
  if (mWord <> 'I') and (mWord <> 'INCLUDE') then
  begin
    Exit;
  end;
  AName := Trim(Copy(mText, mIndex, MaxInt));
  Result := (AName <> '') and not CharInSet(AName[1], ['+', '-']);
end;

end.
