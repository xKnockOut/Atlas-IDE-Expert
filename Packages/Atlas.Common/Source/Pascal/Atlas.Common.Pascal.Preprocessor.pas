/// <summary>Präprozessor für Object Pascal: bedingte Kompilierung und Include-Dateien auf den Token des
/// Lexers.</summary>
/// <remarks>
/// - Arbeitet auf den Token des Lexers. Ergebnis sind die aktiven Token in
///   Reihenfolge; Token aus Include-Dateien behalten ihre Positionen in ihrer
///   eigenen Datei, FileIndexes sagt, aus welcher Datei jedes Token stammt.
/// - Unterstützt $IFDEF, $IFNDEF, $IF, $ELSEIF, $ELSE, $ENDIF, $IFEND, $IFOPT,
///   $DEFINE, $UNDEF und $I/$INCLUDE. $I+ und $I- sind Schalter, keine Includes.
/// - $IF-Ausdrücke: Defined, Declared, CompilerVersion, RTLVersion, die
///   booleschen Versionskonstanten RTLVersion111 … aus der Compilerversion,
///   SizeOf/High/Low der Grundtypen aus der Zielplattform, Ord, Zahlen,
///   Konstanten aus den Optionen, Vergleiche, and/or/xor/not, Klammern. Der
///   Auswerter steht in Atlas.Common.Pascal.Preprocessor.Expressions.
/// - Konstanten der Unit vor dem $IF und SizeOf ihrer Aufzählungen (#3133) sammelt
///   Atlas.Common.Pascal.Preprocessor.FileDeclarations aus den aktiven Token.
/// - Unbekannte Werte (#847): Konstanten aus dem Code, Declared ohne Treffer,
///   unbekannte Typen ergeben „unbekannt“. Ein solcher Zweig gilt als aktiv,
///   ein {$ELSE} dazu ebenfalls; einen Befund gibt es dafür nicht. Solche Zweige
///   sind in Conditionals als Uncertain markiert; der Parser meldet dort keine
///   Syntaxfehler (MainUncertain, #3133).
/// - $IFOPT (#847): Schalterstände aus Einträgen "$R+" usw. in Defines (aus der
///   .dproj, ProjectSwitches), dann lokale {$R-}, {$R-,Q+}, {$RANGECHECKS ON}
///   ab ihrer Position; {$PUSHOPT}/{$POPOPT} sichern und stellen sie wieder her.
///   Unbekannte Schalter ergeben „unbekannt“. Einträge mit "$" sind keine Symbole.
/// - Declared fragt Options.Declared, sonst den Index über SetDeclaredProvider.
/// - Jede ausgewertete $IF-, $ELSEIF- und $IFOPT-Direktive steht mit Wert und
///   Teilwerten in Checks, für den Hover (#847).
/// - Bricht nie ab; Fehler (fehlendes $ENDIF, unbekannte Include-Datei,
///   kaputter Ausdruck) landen in Issues.
/// - Inaktive Bereiche werden für das Abblenden im Editor (#23) gesammelt.
/// - Wirksame $DEFINE/$UNDEF stehen mit Stelle in DefineSites, für Zustand und
///   Herkunft eines Symbols im Hover (#102).
/// - Alle übrigen wirksamen Direktiven ({$R-}, {$WARN …}, {$PUSHOPT} …) stehen
///   mit Stelle in DirectiveSites, für die Compiler-Schalter an einer Stelle
///   (#558).
///
/// Teile: der Lauf in Atlas.Common.Pascal.Preprocessor.Run, Gemeinsames (Ergebnistypen, Schalternamen, Provider,
/// Einstellungen des Auswerters) in Atlas.Common.Pascal.Preprocessor.Shared.</remarks>
unit Atlas.Common.Pascal.Preprocessor;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor.Shared;

type
  // Typen stehen in Atlas.Common.Pascal.Preprocessor.Shared; hier für Aufrufer erreichbar.
  TIncludeResolver = Atlas.Common.Pascal.Preprocessor.Shared.TIncludeResolver;
  TConditionCheck = Atlas.Common.Pascal.Preprocessor.Shared.TConditionCheck;
  TPreprocessorOptions = Atlas.Common.Pascal.Preprocessor.Shared.TPreprocessorOptions;
  TPreprocessorIssueKind = Atlas.Common.Pascal.Preprocessor.Shared.TPreprocessorIssueKind;
  TPreprocessorIssue = Atlas.Common.Pascal.Preprocessor.Shared.TPreprocessorIssue;
  TInactiveRange = Atlas.Common.Pascal.Preprocessor.Shared.TInactiveRange;
  TConditionalRange = Atlas.Common.Pascal.Preprocessor.Shared.TConditionalRange;
  TDefineSite = Atlas.Common.Pascal.Preprocessor.Shared.TDefineSite;
  TDirectiveSite = Atlas.Common.Pascal.Preprocessor.Shared.TDirectiveSite;
  TIncludeSite = Atlas.Common.Pascal.Preprocessor.Shared.TIncludeSite;
  TPreprocessorResult = Atlas.Common.Pascal.Preprocessor.Shared.TPreprocessorResult;

  TPascalPreprocessor = record
  public
    /// <summary>Verarbeitet AText nach AOptions: aktive Token, bedingte Zweige, Schalter, Include-Dateien und Befunde
    /// (RunPreprocessor).</summary>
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
    /// <summary>ASource(AFileName), ohne Quelle TPascalSource.Default.</summary>
    class function SourceFor(const ASource: TPascalSourceFunc; const AFileName: string): TPascalSource; static;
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
    /// <summary>Name aus "{$I Name}", "{$INCLUDE 'Name'}" bzw. "(*$I Name*)", Hochkommas bleiben stehen; False bei
    /// Schaltern wie {$I+}.</summary>
    class function IncludeFileOf(const ADirective: string; out AName: string): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Defines,
  Atlas.Common.Pascal.Preprocessor.Expressions,
  Atlas.Common.Pascal.Preprocessor.Run;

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
begin
  Result := Atlas.Common.Pascal.Preprocessor.Shared.PreprocessorPlatformOf(ADefines);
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
begin
  Result := Atlas.Common.Pascal.Preprocessor.Shared.CompilerVersionFromDefines(ADefines);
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

class function TPascalPreprocessor.SourceFor(const ASource: TPascalSourceFunc; const AFileName: string): TPascalSource;
begin
  if Assigned(ASource) then
  begin
    Result := ASource(AFileName);
  end
  else
  begin
    Result := TPascalSource.Default;
  end;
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
begin
  Result := Atlas.Common.Pascal.Preprocessor.Shared.IsSwitchEntry(ADefine);
end;

class function TPascalPreprocessor.SwitchProperty(ALetter: Char): string;
begin
  Result := Atlas.Common.Pascal.Preprocessor.Shared.SwitchProperty(ALetter);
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
  Result := Atlas.Common.Pascal.Preprocessor.Shared.PreprocessorProductName(ACompilerVersion);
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
