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
  BaseUnix;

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
