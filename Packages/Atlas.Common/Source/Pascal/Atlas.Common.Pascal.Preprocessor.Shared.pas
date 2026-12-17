/// <summary>Optionen, Ergebnistypen und Hilfen, die der Präprozessor und sein Lauf gemeinsam brauchen.</summary>
/// <remarks>
/// Gemeinsames von Atlas.Common.Pascal.Preprocessor und Atlas.Common.Pascal.Preprocessor.Run: Optionen und
/// Ergebnistypen (#3901, ohne Rückweg zur Fassade), Schalter mit
/// langem Namen und Eigenschaft der .dproj, die Provider für Declared und die Systemnamen und die Einstellungen
/// des $IF-Auswerters.</remarks>
unit Atlas.Common.Pascal.Preprocessor.Shared;

interface

{$SCOPEDENUMS ON}

uses
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor.Expressions;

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
    /// <summary>Optionen ohne Symbole, Versionen, Konstanten, Datei, Resolver und Declared; Include-Tiefe höchstens
    /// 16.</summary>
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

  /// <summary>Schalter mit langem Namen ({$RANGECHECKS ON}) und Eigenschaft der .dproj.</summary>
  TSwitchName = record
    Letter: Char;
    Long: string;
    Prop: string;
    /// <summary>Stand ohne Eintrag in der .dproj ('+', '-'; '' = keine Eigenschaft).</summary>
    Default: string;
  end;

const
  cSwitchNames: array[0..17] of TSwitchName = (
    (Letter: 'A'; Long: 'ALIGN'; Prop: ''; Default: ''),
    (Letter: 'B'; Long: 'BOOLEVAL'; Prop: ''; Default: ''),
    (Letter: 'C'; Long: 'ASSERTIONS'; Prop: 'DCC_AssertionsAtRuntime'; Default: '+'),
    (Letter: 'D'; Long: 'DEBUGINFO'; Prop: 'DCC_DebugInformation'; Default: '+'),
    (Letter: 'G'; Long: 'IMPORTEDDATA'; Prop: ''; Default: ''),
    (Letter: 'H'; Long: 'LONGSTRINGS'; Prop: ''; Default: ''),
    (Letter: 'I'; Long: 'IOCHECKS'; Prop: 'DCC_IOChecking'; Default: '+'),
    (Letter: 'J'; Long: 'WRITEABLECONST'; Prop: 'DCC_WriteableConstants'; Default: '-'),
    (Letter: 'L'; Long: 'LOCALSYMBOLS'; Prop: 'DCC_LocalDebugSymbols'; Default: '+'),
    (Letter: 'M'; Long: 'TYPEINFO'; Prop: ''; Default: ''),
    (Letter: 'O'; Long: 'OPTIMIZATION'; Prop: 'DCC_Optimize'; Default: '+'),
    (Letter: 'P'; Long: 'OPENSTRINGS'; Prop: ''; Default: ''),
    (Letter: 'Q'; Long: 'OVERFLOWCHECKS'; Prop: 'DCC_IntegerOverflowCheck'; Default: '-'),
    (Letter: 'R'; Long: 'RANGECHECKS'; Prop: 'DCC_RangeChecking'; Default: '-'),
    (Letter: 'T'; Long: 'TYPEDADDRESS'; Prop: ''; Default: ''),
    (Letter: 'U'; Long: 'SAFEDIVIDE'; Prop: ''; Default: ''),
    (Letter: 'V'; Long: 'VARSTRINGCHECKS'; Prop: ''; Default: ''),
    (Letter: 'W'; Long: 'STACKFRAMES'; Prop: 'DCC_GenerateStackFrames'; Default: '-'));

var
  ProviderLock: TCriticalSection;
  DeclaredProvider: TDeclaredFunc;
  SystemNamesProvider: TDeclaredFunc;

/// <summary>Provider aus TPascalPreprocessor.SetDeclaredProvider unter ProviderLock; nil ohne.</summary>
function CurrentDeclaredProvider: TDeclaredFunc;
/// <summary>Provider aus TPascalPreprocessor.SetSystemNamesProvider unter ProviderLock; nil ohne.</summary>
function CurrentSystemNamesProvider: TDeclaredFunc;
/// <summary>Siehe TPascalPreprocessor.PlatformOf.</summary>
function PreprocessorPlatformOf(const ADefines: TArray<string>): string;
/// <summary>Siehe TPascalPreprocessor.CompilerVersionFromDefines.</summary>
function CompilerVersionFromDefines(const ADefines: TArray<string>): Double;
/// <summary>Siehe TPascalPreprocessor.IsSwitchEntry.</summary>
function IsSwitchEntry(const ADefine: string): Boolean;
/// <summary>Siehe TPascalPreprocessor.SwitchProperty.</summary>
function SwitchProperty(ALetter: Char): string;
/// <summary>Siehe TPascalPreprocessor.ProductName.</summary>
function PreprocessorProductName(ACompilerVersion: Double): string;
/// <summary>Einstellungen des $IF-Auswerters aus den Optionen und den Symbolen ADefines (Schlüssel in
/// Großbuchstaben); Declared ohne Options.Declared fragt den Provider (SetDeclaredProvider).</summary>
function ExpressionSettings(const AOptions: TPreprocessorOptions;
  ADefines: TDictionary<string, Boolean>): TExpressionSettings;

implementation

uses
  System.SysUtils;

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

{ Hilfen für Fassade und Lauf }

function PreprocessorPlatformOf(const ADefines: TArray<string>): string;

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

function CompilerVersionFromDefines(const ADefines: TArray<string>): Double;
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

function IsSwitchEntry(const ADefine: string): Boolean;
var
  mText: string;
begin
  mText := Trim(ADefine);
  Result := (mText <> '') and (mText[1] = '$');
end;

function SwitchProperty(ALetter: Char): string;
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

function PreprocessorProductName(ACompilerVersion: Double): string;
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

function CurrentDeclaredProvider: TDeclaredFunc;
begin
  ProviderLock.Enter;
  try
    Result := DeclaredProvider;
  finally
    ProviderLock.Leave;
  end;
end;

function CurrentSystemNamesProvider: TDeclaredFunc;
begin
  ProviderLock.Enter;
  try
    Result := SystemNamesProvider;
  finally
    ProviderLock.Leave;
  end;
end;

/// <summary>Einstellungen des $IF-Auswerters aus den Optionen und den Symbolen ADefines (Schlüssel in
/// Großbuchstaben); Declared ohne Options.Declared fragt den Provider (SetDeclaredProvider).</summary>
function ExpressionSettings(const AOptions: TPreprocessorOptions;
  ADefines: TDictionary<string, Boolean>): TExpressionSettings;
begin
  Result.CompilerVersion := AOptions.CompilerVersion;
  Result.RTLVersion := AOptions.RTLVersion;
  Result.AnyUpdate := False;
  Result.Constants := AOptions.Constants;
  Result.Declared := AOptions.Declared;
  if not Assigned(Result.Declared) then
  begin
    Result.Declared := CurrentDeclaredProvider();
  end;
  Result.SystemNames := CurrentSystemNamesProvider();
  Result.ProductName := '';
  if AOptions.CompilerVersion > 0 then
  begin
    Result.ProductName := PreprocessorProductName(AOptions.CompilerVersion);
  end;
  Result.Platform := PreprocessorPlatformOf(ADefines.Keys.ToArray);
end;

initialization
  ProviderLock := TCriticalSection.Create;

finalization
  DeclaredProvider := nil;
  SystemNamesProvider := nil;
  FreeAndNil(ProviderLock);

end.
