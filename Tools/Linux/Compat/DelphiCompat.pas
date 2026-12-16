{$mode delphi}{$H+}
{$modeswitch unicodestrings}{$modeswitch advancedrecords}{$modeswitch functionreferences}
{$modeswitch anonymousfunctions}
unit DelphiCompat;

// Typen der Delphi-RTL, die Free Pascal (trunk) nicht oder anders mitbringt
// (#1109). Convert-ForFpc.py trägt die Unit in jede umgewandelte Unit ein.
// TMonitor kommt aus der RTL von FPC; die Unit fpmonitor im Programm stellt die
// Umsetzung bereit.

interface

uses
  SysUtils, Classes, SyncObjs;

const
  /// <summary>In Delphi Konstante der Unit System (Delphi 13 = 37.0); FPC kennt sie nicht.</summary>
  CompilerVersion = 37.0;

type
  TProc = reference to procedure;
  TProc<T> = reference to procedure(AArg1: T);
  TProc<T1, T2> = reference to procedure(AArg1: T1; AArg2: T2);
  TProc<T1, T2, T3> = reference to procedure(AArg1: T1; AArg2: T2; AArg3: T3);
  TProc<T1, T2, T3, T4> = reference to procedure(AArg1: T1; AArg2: T2; AArg3: T3; AArg4: T4);
  TFunc<TResult> = reference to function: TResult;
  TFunc<T, TResult> = reference to function(AArg1: T): TResult;
  TFunc<T1, T2, TResult> = reference to function(AArg1: T1; AArg2: T2): TResult;
  TFunc<T1, T2, T3, TResult> = reference to function(AArg1: T1; AArg2: T2; AArg3: T3): TResult;
  TFunc<T1, T2, T3, T4, TResult> = reference to function(AArg1: T1; AArg2: T2; AArg3: T3; AArg4: T4): TResult;
  TPredicate<T> = reference to function(AArg1: T): Boolean;

  /// <summary>In Delphi Basis von EFCreateError und EFOpenError; in FPC leiten beide direkt von EStreamError ab.
  /// Der Alias fängt deshalb etwas mehr (auch EReadError, EWriteError).</summary>
  EFileStreamError = EStreamError;

  /// <summary>Wie System.SyncObjs.TLightweightEvent in Delphi: ein manuell zurückgesetztes Ereignis.</summary>
  TLightweightEvent = class(TEvent)
  public
    constructor Create; overload;
    constructor Create(AInitialState: Boolean); overload;
  end;

  /// <summary>Wie System.SyncObjs.TMutex in Delphi, auch mit Namen (#3990). Die FPC-RTL kennt unter Linux keine
  /// benannten Mutexe (SErrNamesNotSupported); ein benannter Mutex sperrt hier über flock auf eine Datei im
  /// Temp-Ordner, prozessübergreifend wie unter Windows. Ohne Namen gilt der Mutex der RTL.
  /// Convert-ForFpc.py ersetzt TMutex durch diese Klasse.</summary>
  TMutex = class
  private
    FInner: SyncObjs.TMutex;
    FHandle: LongInt;
  public
    constructor Create(AAttributes: Pointer; AInitialOwner: Boolean; const AName: string);
    destructor Destroy; override;
    function WaitFor(ATimeout: Cardinal): TWaitResult;
    procedure Release;
  end;

  /// <summary>Delphis TUTF8Encoding.Create(False): UTF-8 ohne Präambel. FPC kennt den Parameter nicht;
  /// Convert-ForFpc.py ersetzt den Aufruf durch diese Klasse.</summary>
  TUTF8NoBomEncoding = class(TUTF8Encoding)
  public
    function GetPreamble: TBytes; override;
  end;

  /// <summary>Delphis Exception.StackTrace: leer ohne installierten Anbieter, wie in Delphi ohne JCL/madExcept.
  /// FPC kennt die Eigenschaft nicht.</summary>
  TExceptionCompat = class helper for Exception
  public
    function StackTrace: string;
    /// <summary>Delphis Exception.RaiseOuterException (#3919): FPC kennt keine InnerException, die Fassung wirft
    /// nur AException; die gefangene Ausnahme gibt FPC beim Verlassen des Handlers frei.</summary>
    class procedure RaiseOuterException(AException: Exception); static;
  end;

// FPC bringt LastDelimiter, IsDelimiter und AnsiPos nur für AnsiString mit: Ein UnicodeString wird nach UTF-8
// umgewandelt, das Ergebnis zählt dann Bytes statt Zeichen und verrutscht hinter jedem Nicht-ASCII-Zeichen
// (Pfad „Programação/Unt_X.pas“ ergab den Dateinamen „t_X.pas“). Convert-ForFpc.py ruft deshalb diese
// Fassungen auf, die wie in Delphi in UTF-16-Zeichen zählen.

/// <summary>Wie SysUtils.LastDelimiter in Delphi: Position (ab 1) des letzten Zeichens aus ADelimiters, sonst 0.</summary>
function LastDelimiter(const ADelimiters, AText: UnicodeString): Integer;
/// <summary>Wie SysUtils.IsDelimiter in Delphi: True, wenn AText[AIndex] in ADelimiters steht.</summary>
function IsDelimiter(const ADelimiters, AText: UnicodeString; AIndex: Integer): Boolean;
/// <summary>Wie SysUtils.AnsiPos in Delphi: Position (ab 1) von ASubstr in AText, sonst 0.</summary>
function AnsiPos(const ASubstr, AText: UnicodeString): Integer;
/// <summary>Wie SysUtils.AnsiLowerCase in Delphi: Kleinbuchstaben nach Unicode (#3990). Die Fassung der FPC-RTL wandelt
/// über die Locale um und macht unter der Locale "C" (Container ohne LANG) aus "Ä" ein "Ã".</summary>
function AnsiLowerCase(const AText: UnicodeString): UnicodeString;
/// <summary>Wie SysUtils.AnsiUpperCase in Delphi: Großbuchstaben nach Unicode (siehe AnsiLowerCase).</summary>
function AnsiUpperCase(const AText: UnicodeString): UnicodeString;
/// <summary>Wie SysUtils.FileCreateSymLink in Delphi (fehlt in FPC): legt die Verknüpfung ALink auf ATarget an.
/// </summary>
function FileCreateSymLink(const ALink, ATarget: UnicodeString): Boolean;

type
  /// <summary>Rückruf beim Entladen eines Packages (System in Delphi).</summary>
  TModuleUnloadProc = procedure(AInstance: NativeInt);

/// <summary>Wie System.AddModuleUnloadProc: Unter Linux gibt es keine Packages, die entladen werden; der Rückruf
/// käme nie. Die Fassung tut nichts.</summary>
procedure AddModuleUnloadProc(AProc: TModuleUnloadProc);
/// <summary>Wie System.RemoveModuleUnloadProc: tut nichts (siehe AddModuleUnloadProc).</summary>
procedure RemoveModuleUnloadProc(AProc: TModuleUnloadProc);
/// <summary>Wie System.FindHInstance: Das Programm ist das einzige Modul, jede Adresse gehört zu ihm.</summary>
function FindHInstance(AAddress: Pointer): NativeUInt;

implementation

uses
  BaseUnix, Unix, Character;

function TExceptionCompat.StackTrace: string;
begin
  Result := '';
end;

class procedure TExceptionCompat.RaiseOuterException(AException: Exception);
begin
  raise AException;
end;

function LastDelimiter(const ADelimiters, AText: UnicodeString): Integer;
begin
  Result := Length(AText);
  while (Result > 0) and (Pos(AText[Result], ADelimiters) = 0) do
  begin
    Dec(Result);
  end;
end;

function IsDelimiter(const ADelimiters, AText: UnicodeString; AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 1) and (AIndex <= Length(AText)) and (Pos(AText[AIndex], ADelimiters) > 0);
end;

function AnsiLowerCase(const AText: UnicodeString): UnicodeString;
begin
  Result := Char.ToLower(AText);
end;

function AnsiUpperCase(const AText: UnicodeString): UnicodeString;
begin
  Result := Char.ToUpper(AText);
end;

function AnsiPos(const ASubstr, AText: UnicodeString): Integer;
begin
  Result := Pos(ASubstr, AText);
end;

function FileCreateSymLink(const ALink, ATarget: UnicodeString): Boolean;
begin
  Result := fpSymlink(PAnsiChar(UTF8Encode(ATarget)), PAnsiChar(UTF8Encode(ALink))) = 0;
end;

procedure AddModuleUnloadProc(AProc: TModuleUnloadProc);
begin
end;

procedure RemoveModuleUnloadProc(AProc: TModuleUnloadProc);
begin
end;

function FindHInstance(AAddress: Pointer): NativeUInt;
begin
  Result := 1;
end;

function TUTF8NoBomEncoding.GetPreamble: TBytes;
begin
  Result := nil;
end;

constructor TMutex.Create(AAttributes: Pointer; AInitialOwner: Boolean; const AName: string);
var
  mFile: string;
  mIndex: Integer;
begin
  inherited Create;
  FHandle := -1;
  if AName = '' then
  begin
    FInner := SyncObjs.TMutex.Create(AAttributes, AInitialOwner, '');
    Exit;
  end;
  // Der Name wird zum Dateinamen; '\' (Local\…) und andere Zeichen außer Buchstaben, Ziffern und '.' werden '_'.
  mFile := AName;
  for mIndex := 1 to Length(mFile) do
  begin
    if not CharInSet(mFile[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '.']) then
    begin
      mFile[mIndex] := '_';
    end;
  end;
  mFile := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'atlas-mutex-' + mFile + '.lock';
  FHandle := FpOpen(UTF8Encode(mFile), O_RDWR or O_CREAT, &666);
  if FHandle < 0 then
  begin
    raise ESyncObjectException.CreateFmt('Mutex %s: open failed (errno %d)', [AName, FpGetErrno]);
  end;
  if AInitialOwner then
  begin
    WaitFor(INFINITE);
  end;
end;

destructor TMutex.Destroy;
begin
  FInner.Free;
  if FHandle >= 0 then
  begin
    // Schließen gibt eine noch gehaltene Sperre frei, wie das Ende des Besitzers unter Windows.
    FpClose(FHandle);
  end;
  inherited;
end;

function TMutex.WaitFor(ATimeout: Cardinal): TWaitResult;
var
  mStart: QWord;
begin
  if FInner <> nil then
  begin
    Exit(FInner.WaitFor(ATimeout));
  end;
  mStart := GetTickCount64;
  while FpFlock(FHandle, LOCK_EX or LOCK_NB) <> 0 do
  begin
    if (ATimeout <> INFINITE) and (GetTickCount64 - mStart >= ATimeout) then
    begin
      Exit(wrTimeout);
    end;
    Sleep(1);
  end;
  Result := wrSignaled;
end;

procedure TMutex.Release;
begin
  if FInner <> nil then
  begin
    FInner.Release;
  end
  else
  begin
    FpFlock(FHandle, LOCK_UN);
  end;
end;

constructor TLightweightEvent.Create;
begin
  inherited Create(nil, True, False, '');
end;

constructor TLightweightEvent.Create(AInitialState: Boolean);
begin
  inherited Create(nil, True, AInitialState, '');
end;

initialization
  // Delphi rechnet string intern in UTF-16; Umwandlungen nach AnsiString (Format mit Literal, Dateinamen)
  // sollen unabhängig von der Locale des Containers (oft "C", also ASCII) verlustfrei bleiben.
  DefaultSystemCodePage := CP_UTF8;
  DefaultFileSystemCodePage := CP_UTF8;
  DefaultRTLFileSystemCodePage := CP_UTF8;

end.
