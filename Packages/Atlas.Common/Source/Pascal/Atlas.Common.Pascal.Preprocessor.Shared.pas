unit Atlas.Common.Pascal.Preprocessor.Shared;

// Gemeinsames von Atlas.Common.Pascal.Preprocessor und Atlas.Common.Pascal.Preprocessor.Run: Schalter mit
// langem Namen und Eigenschaft der .dproj, die Provider für Declared und die Systemnamen und die Einstellungen
// des $IF-Auswerters.

interface

uses
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor.Expressions,
  Atlas.Common.Pascal.Preprocessor;

type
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

function CurrentDeclaredProvider: TDeclaredFunc;
function CurrentSystemNamesProvider: TDeclaredFunc;
/// <summary>Einstellungen des $IF-Auswerters aus den Optionen und den Symbolen ADefines (Schlüssel in
/// Großbuchstaben); Declared ohne Options.Declared fragt den Provider (SetDeclaredProvider).</summary>
function ExpressionSettings(const AOptions: TPreprocessorOptions;
  ADefines: TDictionary<string, Boolean>): TExpressionSettings;

implementation

uses
  System.SysUtils;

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
    Result.ProductName := TPascalPreprocessor.ProductName(AOptions.CompilerVersion);
  end;
  Result.Platform := TPascalPreprocessor.PlatformOf(ADefines.Keys.ToArray);
end;

initialization
  ProviderLock := TCriticalSection.Create;

finalization
  DeclaredProvider := nil;
  SystemNamesProvider := nil;
  FreeAndNil(ProviderLock);

end.
