/// <summary>Befehl atlas.server.loadedLibraries (#2659): Bibliotheken, die ein Projekt zur Laufzeit lädt, für die
/// Bereitstellungsprüfung der Build-Pipeline.</summary>
/// <remarks>
/// Die Bereitstellungsprüfung der Build-Pipeline vergleicht sie vor oder nach dem Bauen mit der Bereitstellung der IDE
/// bzw. dem Ausgabeordner. Gelesen werden nur Namen, die als Textliteral im Quelltext stehen; nicht literale Namen rät
/// Atlas nicht:
///   external 'sqlite3.dll' name '…'          Importdeklaration (Art "external")
///   LoadLibrary('x.dll'), SafeLoadLibrary(PChar('x.dll'), …), LoadLibraryEx, dlopen   (Art "load")
///   uses FireDAC.Phys.PG usw.                bekannte Treiber-Units mit ihrer Bibliothek unter Windows (Art "driver")
/// Inaktive Zweige der bedingten Kompilierung gelten nicht ({$IFDEF LINUX} bei Win64); die Symbole der Plattform und
/// die "defines" der Anfrage sind gesetzt. Systembibliotheken je Plattform (kernel32, libc, Frameworks) fehlen in
/// der Antwort, weil das Betriebssystem sie liefert.
/// Argument: [{"platform": "Win64", "project": "&lt;Projektdatei&gt;", "files": ["&lt;Quelltext&gt;", …], "defines":
/// ["A"]}]
/// Antwort: {"platform": "Win64", "libraries": [{"name": "sqlite3.dll", "file": "&lt;Quelltext&gt;", "line": 14,
///   "kind": "external"}], "required": ["config\app.ini", …]} oder {"error": "…"}. "required" sind die Pflichtdateien
/// der Plattform aus deployment.required der atlas.json des Projekts (Schlüssel "*" gilt für alle Plattformen).
/// </remarks>
unit Lsp.Adapters.LoadedLibraries;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Search;

type
  TLoadedLibraryKind = (External, Load, Driver);

  TLoadedLibrary = record
    /// <summary>Name wie im Quelltext (Literal).</summary>
    Name: string;
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    Kind: TLoadedLibraryKind;
  end;

  TLoadedLibraries = class
  public
    /// <summary>external, load oder driver.</summary>
    class function KindName(AKind: TLoadedLibraryKind): string; static;
    /// <summary>Liefert das Betriebssystem der Plattform (Win32, Win64, Linux64, OSX64, OSXARM64, iOSDevice64,
    /// Android, Android64) die Bibliothek? Unbekannte Plattformen gelten wie Windows.</summary>
    class function IsSystemLibrary(const APlatform, AName: string): Boolean; static;
    /// <summary>Symbole der bedingten Kompilierung, die für die Plattform gesetzt sind.</summary>
    class function DefinesOf(const APlatform: string): TArray<string>; static;
    /// <summary>Bibliotheken in AText (Quelltext von AFileName) für APlatform; AExtraDefines sind weitere gesetzte
    /// Symbole (DCC_Define des Projekts). Ohne Systembibliotheken.</summary>
    class function Scan(const AText, AFileName, APlatform: string; const AExtraDefines: TArray<string>):
      TArray<TLoadedLibrary>; static;
  end;

  TLspLoadedLibraries = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.loadedLibraries';
    /// <summary>Schlüssel von deployment.required für alle Plattformen.</summary>
    cAllPlatforms = '*';
  private
    FReadText: TDocumentReadText;
    FRequired: TLspRequiredFiles;
    /// <summary>Ausdrücklich verlangte Bibliotheken des Projekts für APlatform aus dem Rückruf (JSON-Objekt Plattform →
    /// Liste, mit Eintrag für alle Plattformen); leer ohne Angabe.</summary>
    function RequiredOf(const AProjectFile, APlatform: string): TArray<string>;
  public
    /// <summary>ARequired darf nil sein (keine Pflichtdateien).</summary>
    constructor Create(const AReadText: TDocumentReadText; const ARequired: TLspRequiredFiles);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Der Befehl; das Ergebnis gehört dem Aufrufer.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.Text.LibraryNames,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Pascal.InactiveRegions;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspLoadedLibrariesText = (NoPlatform);

  TPlatformFamily = (Windows, Linux, Apple, Android);

const
  cTexts: array[TLspLoadedLibrariesText] of TAtlasText = (
    (De: 'Keine Plattform angegeben'; En: 'No platform given'));

  cKindNames: array[TLoadedLibraryKind] of string = ('external', 'load', 'driver');

  /// <summary>Funktionen, die eine Bibliothek aus einem Textliteral laden.</summary>
  cLoadFunctions: array[0..6] of string = ('loadlibrary', 'loadlibrarya', 'loadlibraryw', 'loadlibraryex',
    'loadlibraryexw', 'safeloadlibrary', 'dlopen');
  /// <summary>Umwandlungen, die um das Literal stehen dürfen: LoadLibrary(PChar('x.dll')).</summary>
  cCastFunctions: array[0..3] of string = ('pchar', 'pwidechar', 'pansichar', 'pbyte');

  /// <summary>Treiber-Units von FireDAC mit der Client-Bibliothek, die sie unter Windows laden (Vorgabe des
  /// Treibers; ein anderer Pfad im Verbindungsparameter VendorLib bleibt unberührt).</summary>
  cDriverUnits: array[0..3] of array[0..1] of string = (
    ('FireDAC.Phys.PG', 'libpq.dll'), ('FireDAC.Phys.MySQL', 'libmysql.dll'),
    ('FireDAC.Phys.FB', 'fbclient.dll'), ('FireDAC.Phys.Oracle', 'oci.dll'));

  /// <summary>Systembibliotheken von Windows ohne Endung (kleingeschrieben).</summary>
  cWindowsSystem: array[0..76] of string = (
    'kernel32', 'kernelbase', 'ntdll', 'user32', 'gdi32', 'advapi32', 'shell32', 'shlwapi', 'ole32', 'oleaut32',
    'comctl32', 'comdlg32', 'version', 'winmm', 'ws2_32', 'wsock32', 'wininet', 'winhttp', 'crypt32', 'secur32',
    'netapi32', 'mpr', 'imm32', 'msimg32', 'uxtheme', 'dwmapi', 'gdiplus', 'opengl32', 'glu32', 'winspool',
    'setupapi', 'psapi', 'iphlpapi', 'rpcrt4', 'shfolder', 'urlmon', 'odbc32', 'odbccp32', 'bcrypt', 'ncrypt',
    'wtsapi32', 'userenv', 'powrprof', 'cfgmgr32', 'dnsapi', 'wintrust', 'dbghelp', 'imagehlp', 'avrt', 'd3d9',
    'd3d11', 'd3d12', 'dxgi', 'd2d1', 'dwrite', 'mscoree', 'msvcrt', 'ucrtbase', 'normaliz', 'rasapi32', 'shcore',
    'wlanapi', 'winscard', 'hid', 'wevtapi', 'credui', 'mapi32', 'cabinet', 'mscms', 'oleacc', 'propsys',
    'sensapi', 'winusb', 'activeds', 'authz', 'comsvcs', 'ntdsapi');

  cLinuxSystem: array[0..15] of string = (
    'libc', 'libm', 'libdl', 'libpthread', 'librt', 'libutil', 'libstdc++', 'libgcc_s', 'libresolv', 'libnsl',
    'libcrypt', 'ld-linux-x86-64', 'ld-linux-aarch64', 'ld-linux', 'linux-vdso', 'libanl');

  cAppleSystem: array[0..16] of string = (
    'libsystem', 'libsystem_c', 'libc', 'libm', 'libdl', 'libpthread', 'libobjc', 'libc++', 'libz', 'libsqlite3',
    'libiconv', 'libresolv', 'libxml2', 'libbz2', 'libcurses', 'libncurses', 'libutil');

  cAndroidSystem: array[0..23] of string = (
    'libc', 'libm', 'libdl', 'liblog', 'libandroid', 'libegl', 'libglesv1_cm', 'libglesv2', 'libglesv3', 'libz',
    'libopensles', 'libjnigraphics', 'libmediandk', 'libcamera2ndk', 'libvulkan', 'libstdc++', 'libnativewindow',
    'libsync', 'libbinder_ndk', 'libaaudio', 'libamidi', 'libneuralnetworks', 'libnativehelper', 'libcutils');

  cWindowsDefines: array[0..4] of string = ('MSWINDOWS', 'WINDOWS', 'ASSEMBLER', 'UNICODE', 'CONDITIONALEXPRESSIONS');

function FamilyOf(const APlatform: string): TPlatformFamily;
begin
  Result := TPlatformFamily.Windows;
  if StartsText('linux', APlatform) then
  begin
    Result := TPlatformFamily.Linux;
  end
  else if StartsText('osx', APlatform) or StartsText('macos', APlatform) or StartsText('ios', APlatform) then
  begin
    Result := TPlatformFamily.Apple;
  end
  else if StartsText('android', APlatform) then
  begin
    Result := TPlatformFamily.Android;
  end;
end;

function Is64Bit(const APlatform: string): Boolean;
begin
  Result := EndsText('64', APlatform) or EndsText('arm64', APlatform);
end;

{ TLoadedLibraries }

class function TLoadedLibraries.KindName(AKind: TLoadedLibraryKind): string;
begin
  Result := cKindNames[AKind];
end;

/// <summary>Name ohne Pfad und ohne Endung (alles ab dem ersten Punkt), kleingeschrieben.</summary>
function BaseNameOf(const AName: string): string;
var
  mDot: Integer;
begin
  Result := TTextLibraryNames.FileNameOf(AName);
  mDot := Pos('.', Result);
  if mDot > 1 then
  begin
    Result := Copy(Result, 1, mDot - 1);
  end;
end;

class function TLoadedLibraries.IsSystemLibrary(const APlatform, AName: string): Boolean;
var
  mBase: string;
begin
  mBase := BaseNameOf(AName);
  case FamilyOf(APlatform) of
    TPlatformFamily.Windows:
      Result := StartsText('api-ms-win-', mBase) or StartsText('ext-ms-', mBase) or MatchText(mBase, cWindowsSystem);
    TPlatformFamily.Linux:
      Result := StartsStr('/', Trim(AName)) or MatchText(mBase, cLinuxSystem);
    TPlatformFamily.Apple:
      // Frameworks und alles unter einem absoluten Pfad liefert das System; @rpath/ liegt im Bundle.
      Result := StartsStr('/', Trim(AName)) or ContainsText(AName, '.framework') or MatchText(mBase, cAppleSystem);
  else
    Result := StartsStr('/', Trim(AName)) or MatchText(mBase, cAndroidSystem);
  end;
end;

class function TLoadedLibraries.DefinesOf(const APlatform: string): TArray<string>;
var
  mDefine: string;
begin
  Result := nil;
  case FamilyOf(APlatform) of
    TPlatformFamily.Windows:
      begin
        for mDefine in cWindowsDefines do
        begin
          Result := Result + [mDefine];
        end;
        Result := Result + [IfThen(Is64Bit(APlatform), 'WIN64', 'WIN32')];
      end;
    TPlatformFamily.Linux:
      Result := ['LINUX', 'LINUX64', 'POSIX', 'POSIX64', 'UNIX'];
    TPlatformFamily.Apple:
      Result := ['MACOS', 'POSIX', 'UNIX', IfThen(StartsText('ios', APlatform), 'IOS', 'OSX')];
  else
    Result := ['ANDROID', 'LINUX', 'POSIX', 'UNIX'];
  end;
  if FamilyOf(APlatform) <> TPlatformFamily.Windows then
  begin
    Result := Result + [IfThen(ContainsText(APlatform, 'arm'), 'CPUARM', 'CPUX64')];
  end;
  if (FamilyOf(APlatform) <> TPlatformFamily.Windows) and Is64Bit(APlatform) then
  begin
    Result := Result + ['CPU64BITS'];
  end;
end;

/// <summary>Quelltext-Token ohne Kommentare, Direktiven und inaktive Zweige.</summary>
function CodeTokens(const AText: string; const ADefines: TArray<string>): TArray<TPascalToken>;
var
  mToken: TPascalToken;
  mRanges: TArray<TTextRange>;
begin
  Result := nil;
  mRanges := TInactiveRegions.Ranges(AText, ADefines);
  for mToken in TPascalLexer.Tokenize(AText) do
  begin
    if not (mToken.Kind in [TPascalTokenKind.Comment, TPascalTokenKind.Directive]) and
      not TTextRange.AnyContains(mRanges, mToken.StartPos) then
    begin
      Result := Result + [mToken];
    end;
  end;
end;

function IsWord(const AToken: TPascalToken; const AWord: string): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and SameText(AToken.Text, AWord);
end;

function IsSymbolAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; const ASymbol: string): Boolean;
begin
  Result := (AIndex <= High(ATokens)) and (ATokens[AIndex].Kind = TPascalTokenKind.Symbol) and
    (ATokens[AIndex].Text = ASymbol);
end;

/// <summary>Steht an AIndex ein einzeiliges Textliteral?</summary>
function IsLiteralAt(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (AIndex <= High(ATokens)) and (ATokens[AIndex].Kind = TPascalTokenKind.StringLiteral) and
    not TStringLiterals.IsMultilineToken(ATokens[AIndex].Text);
end;

function LiteralName(const AToken: TPascalToken): string;
begin
  Result := Trim(TPascalLexer.UnquotedString(AToken.Text));
end;

/// <summary>Name der Bibliothek in "external 'x.dll'" (AIndex = Stelle von external); False ohne Literal.</summary>
function ExternalName(const ATokens: TArray<TPascalToken>; AIndex: Integer; out AName: string): Boolean;
begin
  AName := '';
  Result := IsLiteralAt(ATokens, AIndex + 1);
  if Result then
  begin
    AName := LiteralName(ATokens[AIndex + 1]);
  end;
end;

/// <summary>Name der Bibliothek im Aufruf, der bei AIndex (nach dem Funktionsnamen) beginnt: ('x.dll'),
/// ('x.dll', …) oder (PChar('x.dll'), …); False bei allem anderen (Bezeichner, Ausdruck).</summary>
function LoadedName(const ATokens: TArray<TPascalToken>; AIndex: Integer; out AName: string): Boolean;
var
  mPos: Integer;
  mWrapped: Boolean;
begin
  AName := '';
  Result := False;
  if not IsSymbolAt(ATokens, AIndex, '(') then
  begin
    Exit;
  end;
  mPos := AIndex + 1;
  mWrapped := (mPos < High(ATokens)) and (ATokens[mPos].Kind = TPascalTokenKind.Identifier) and
    MatchText(ATokens[mPos].Text, cCastFunctions) and IsSymbolAt(ATokens, mPos + 1, '(');
  if mWrapped then
  begin
    Inc(mPos, 2);
  end;
  Result := IsLiteralAt(ATokens, mPos) and
    (IsSymbolAt(ATokens, mPos + 1, ')') or (not mWrapped and IsSymbolAt(ATokens, mPos + 1, ',')));
  if Result then
  begin
    AName := LiteralName(ATokens[mPos]);
  end;
end;

/// <summary>Bibliothek der Treiber-Unit, die bei AIndex beginnt (in einer uses-Klausel: nach uses oder einem
/// Komma); '' ohne.</summary>
function DriverLibrary(const ATokens: TArray<TPascalToken>; AIndex: Integer): string;
var
  mName: string;
  mPos: Integer;
  mDriver: Integer;
begin
  Result := '';
  if (AIndex = 0) or not (IsWord(ATokens[AIndex - 1], 'uses') or IsSymbolAt(ATokens, AIndex - 1, ',')) then
  begin
    Exit;
  end;
  mName := ATokens[AIndex].Text;
  mPos := AIndex + 1;
  while IsSymbolAt(ATokens, mPos, '.') and (mPos < High(ATokens)) do
  begin
    mName := mName + '.' + ATokens[mPos + 1].Text;
    Inc(mPos, 2);
  end;
  for mDriver := 0 to High(cDriverUnits) do
  begin
    if SameText(mName, cDriverUnits[mDriver][0]) then
    begin
      Result := cDriverUnits[mDriver][1];
    end;
  end;
end;

function Found(const AName, AFileName: string; ALine: Integer; AKind: TLoadedLibraryKind): TLoadedLibrary;
begin
  Result.Name := AName;
  Result.FileName := AFileName;
  Result.Line := ALine;
  Result.Kind := AKind;
end;

procedure AddLibrary(var AResult: TArray<TLoadedLibrary>; const ALibrary: TLoadedLibrary; const APlatform: string);
begin
  if (ALibrary.Name <> '') and not TLoadedLibraries.IsSystemLibrary(APlatform, ALibrary.Name) then
  begin
    AResult := AResult + [ALibrary];
  end;
end;

/// <summary>Bibliothek, die ab dem Token AIndex geladen wird; Name '' ohne.</summary>
function LibraryAt(const ATokens: TArray<TPascalToken>; AIndex: Integer; const AFileName, APlatform: string):
  TLoadedLibrary;
var
  mName: string;
  mToken: TPascalToken;
begin
  mToken := ATokens[AIndex];
  Result := Default(TLoadedLibrary);
  if mToken.Kind = TPascalTokenKind.Symbol then
  begin
    Exit;
  end;
  if IsWord(mToken, 'external') and ExternalName(ATokens, AIndex, mName) then
  begin
    Result := Found(mName, AFileName, mToken.StartPos.Line + 1, TLoadedLibraryKind.External);
  end
  else if (mToken.Kind = TPascalTokenKind.Identifier) and MatchText(mToken.Text, cLoadFunctions) and
    LoadedName(ATokens, AIndex + 1, mName) then
  begin
    Result := Found(mName, AFileName, mToken.StartPos.Line + 1, TLoadedLibraryKind.Load);
  end
  else if (mToken.Kind = TPascalTokenKind.Identifier) and (FamilyOf(APlatform) = TPlatformFamily.Windows) then
  begin
    Result := Found(DriverLibrary(ATokens, AIndex), AFileName, mToken.StartPos.Line + 1, TLoadedLibraryKind.Driver);
  end;
end;

class function TLoadedLibraries.Scan(const AText, AFileName, APlatform: string;
  const AExtraDefines: TArray<string>): TArray<TLoadedLibrary>;
var
  mTokens: TArray<TPascalToken>;
  mIndex: Integer;
begin
  Result := nil;
  mTokens := CodeTokens(AText, DefinesOf(APlatform) + AExtraDefines);
  for mIndex := 0 to High(mTokens) do
  begin
    AddLibrary(Result, LibraryAt(mTokens, mIndex, AFileName, APlatform), APlatform);
  end;
end;

{ TLspLoadedLibraries }

constructor TLspLoadedLibraries.Create(const AReadText: TDocumentReadText; const ARequired: TLspRequiredFiles);
begin
  inherited Create;
  FReadText := AReadText;
  FRequired := ARequired;
end;

procedure TLspLoadedLibraries.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

function TLspLoadedLibraries.RequiredOf(const AProjectFile, APlatform: string): TArray<string>;
var
  mText: string;
  mObject: TJSONObject;
  mPair: TJSONPair;
begin
  Result := nil;
  mText := '';
  if Assigned(FRequired) then
  begin
    mText := FRequired(AProjectFile);
  end;
  if mText = '' then
  begin
    Exit;
  end;
  mObject := TJsonRead.ParseObjectOrEmpty(mText);
  try
    for mPair in mObject do
    begin
      if SameText(mPair.JsonString.Value, APlatform) or (mPair.JsonString.Value = cAllPlatforms) then
      begin
        Result := Result + TJsonRead.Strings(mPair.JsonValue);
      end;
    end;
  finally
    mObject.Free;
  end;
end;

function LibraryJson(const ALibrary: TLoadedLibrary): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'name', ALibrary.Name);
  TJsonBuild.AddText(Result, 'file', ALibrary.FileName);
  Result.AddPair('line', TJSONNumber.Create(ALibrary.Line));
  TJsonBuild.AddText(Result, 'kind', TLoadedLibraries.KindName(ALibrary.Kind));
end;

function TLspLoadedLibraries.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mRequest, mAnswer: TJSONObject;
  mPlatform, mFile, mText: string;
  mLibraries: TJSONArray;
  mLibrary: TLoadedLibrary;
  mDefines: TArray<string>;
begin
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  mRequest := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mRequest := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mPlatform := TJsonRead.Text(mRequest, 'platform');
  if mPlatform = '' then
  begin
    mAnswer.AddPair('error', cTexts[TLspLoadedLibrariesText.NoPlatform].Text);
    Exit;
  end;
  mDefines := TJsonRead.Strings(mRequest, 'defines');
  mLibraries := TJSONArray.Create;
  for mFile in TJsonRead.Strings(mRequest, 'files') do
  begin
    if Assigned(FReadText) and FReadText(mFile, mText) then
    begin
      for mLibrary in TLoadedLibraries.Scan(mText, mFile, mPlatform, mDefines) do
      begin
        mLibraries.Add(LibraryJson(mLibrary));
      end;
    end;
  end;
  TJsonBuild.AddText(mAnswer, 'platform', mPlatform);
  mAnswer.AddPair('libraries', mLibraries);
  mAnswer.AddPair('required',
    TJsonBuild.Strings(RequiredOf(TJsonRead.Text(mRequest, 'project'), mPlatform)));
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.LoadedLibraries', cTexts);

end.
