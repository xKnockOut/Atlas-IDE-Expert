/// <summary>Bibliotheken, die eine Unit zur Laufzeit lädt (#573, #3613), aus external-Deklarationen und LoadLibrary mit
/// Literal.</summary>
/// <remarks>
/// Bibliotheken, die eine Unit zur Laufzeit lädt (#573, #3613), aus ihren Token:
///
///   function Foo: Integer; external 'bar.dll';   external mit festem Bibliotheksnamen
///   LoadLibrary('libeay32.dll')                  LoadLibrary, SafeLoadLibrary und Abwandlungen mit Literal,
///   LoadLibrary(PChar('libeay32'))               auch mit einer Typumwandlung davor
///
/// Namen aus Konstanten oder Ausdrücken bleiben unberücksichtigt: Atlas rät sie nicht. Das Ergebnis nennt nur
/// Dateinamen mit der Endung .dll (ohne Endung ergänzt Windows .dll), keine Pfade und keine Systemdateien.</remarks>
unit Atlas.Common.RuntimeFiles.Declarations;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.RuntimeFiles.Contract;

type
  TLibraryDeclarations = class
  public
    /// <summary>Deklarationen in ATokens (inaktive Zweige schon ausgeblendet) für die Unit AUnitName, in der
    /// Reihenfolge des Quelltexts; je Name und Deklaration nur der erste Treffer.</summary>
    class function Scan(const ATokens: TArray<TPascalToken>; const AUnitName: string): TArray<TDeclaredLibrary>;
      static;
    /// <summary>Dateiname aus dem Literal ALiteral: ohne Pfad, mit .dll; '' bei Namen mit Makro oder anderer
    /// Endung.</summary>
    class function NormalizeName(const ALiteral: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.RuntimeFiles.Internals.SystemFiles;

const
  cExternal = 'external';
  cLoaders: array[0..6] of string = ('loadlibrary', 'loadlibrarya', 'loadlibraryw', 'loadlibraryex',
    'loadlibraryexa', 'loadlibraryexw', 'safeloadlibrary');
  cLibrarySuffix = '.dll';
  cMacroMarkers: array[0..1] of string = ('$(', '%');

function IsWord(const AToken: TPascalToken; const AWord: string): Boolean;
begin
  Result := (AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword]) and
    SameText(AToken.Text, AWord);
end;

function IsSymbol(const ATokens: TArray<TPascalToken>; AIndex: Integer; const ASymbol: string): Boolean;
begin
  Result := (AIndex <= High(ATokens)) and (ATokens[AIndex].Kind = TPascalTokenKind.Symbol) and
    ATokens[AIndex].IsSymbol(ASymbol);
end;

function IsLiteral(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (AIndex <= High(ATokens)) and (ATokens[AIndex].Kind = TPascalTokenKind.StringLiteral) and
    ATokens[AIndex].Terminated;
end;

/// <summary>Index des Stringliterals im Aufruf, dessen "(" bei AOpen steht: direkt dahinter oder hinter einer
/// Typumwandlung (PChar('…')); -1 ohne Literal.</summary>
function LiteralAfterOpen(const ATokens: TArray<TPascalToken>; AOpen: Integer): Integer;
begin
  Result := -1;
  if IsLiteral(ATokens, AOpen + 1) then
  begin
    Result := AOpen + 1;
  end
  else if (AOpen + 1 <= High(ATokens)) and (ATokens[AOpen + 1].Kind = TPascalTokenKind.Identifier) and
    IsSymbol(ATokens, AOpen + 2, '(') and IsLiteral(ATokens, AOpen + 3) then
  begin
    Result := AOpen + 3;
  end;
end;

/// <summary>Index des Stringliterals zu AToken[AIndex]: hinter external bzw. im Aufruf eines Loaders; -1 ohne.
/// ADeclaration bekommt "external" bzw. den Namen des Loaders.</summary>
function LiteralOf(const ATokens: TArray<TPascalToken>; AIndex: Integer; out ADeclaration: string): Integer;
var
  mLoader: string;
begin
  Result := -1;
  ADeclaration := '';
  if IsWord(ATokens[AIndex], cExternal) and IsLiteral(ATokens, AIndex + 1) then
  begin
    ADeclaration := cExternal;
    Exit(AIndex + 1);
  end;
  if (ATokens[AIndex].Kind <> TPascalTokenKind.Identifier) or not IsSymbol(ATokens, AIndex + 1, '(') then
  begin
    Exit;
  end;
  for mLoader in cLoaders do
  begin
    if SameText(ATokens[AIndex].Text, mLoader) then
    begin
      ADeclaration := ATokens[AIndex].Text;
      Exit(LiteralAfterOpen(ATokens, AIndex + 1));
    end;
  end;
end;

class function TLibraryDeclarations.NormalizeName(const ALiteral: string): string;
var
  mSlash: Integer;
  mMarker: string;
begin
  Result := Trim(ALiteral);
  for mMarker in cMacroMarkers do
  begin
    if Pos(mMarker, Result) > 0 then
    begin
      Exit('');
    end;
  end;
  mSlash := LastDelimiter('\/', Result);
  if mSlash > 0 then
  begin
    Result := Copy(Result, mSlash + 1, MaxInt);
  end;
  if (Result <> '') and (Pos('.', Result) = 0) then
  begin
    Result := Result + cLibrarySuffix;
  end;
  if not EndsText(cLibrarySuffix, Result) or TSystemFiles.IsSystemFile(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Ist die Bibliothek mit diesem Namen und dieser Deklaration schon in AFound?</summary>
function IsKnown(const AFound: TArray<TDeclaredLibrary>; const AName, ADeclaration: string): Boolean;
var
  mFound: TDeclaredLibrary;
begin
  Result := False;
  for mFound in AFound do
  begin
    Result := Result or (SameText(mFound.Name, AName) and SameText(mFound.Declaration, ADeclaration));
  end;
end;

class function TLibraryDeclarations.Scan(const ATokens: TArray<TPascalToken>; const AUnitName: string):
  TArray<TDeclaredLibrary>;
var
  mIndex, mLiteral: Integer;
  mDeclaration, mName: string;
  mLibrary: TDeclaredLibrary;
begin
  Result := nil;
  for mIndex := 0 to High(ATokens) do
  begin
    mLiteral := LiteralOf(ATokens, mIndex, mDeclaration);
    if mLiteral < 0 then
    begin
      Continue;
    end;
    mName := NormalizeName(TPascalLexer.UnquotedString(ATokens[mLiteral].Text));
    if (mName = '') or IsKnown(Result, mName, mDeclaration) then
    begin
      Continue;
    end;
    mLibrary := Default(TDeclaredLibrary);
    mLibrary.Name := mName;
    mLibrary.UnitName := AUnitName;
    mLibrary.Declaration := mDeclaration;
    mLibrary.Line := ATokens[mIndex].StartPos.Line + 1;
    Result := Result + [mLibrary];
  end;
end;

end.
