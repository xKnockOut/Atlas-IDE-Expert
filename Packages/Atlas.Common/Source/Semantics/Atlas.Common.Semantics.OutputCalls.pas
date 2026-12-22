/// <summary>Aufrufe von Ausgabe-Routinen um ein Stringliteral und die Routine, in der eine Stelle steht.</summary>
/// <remarks>
/// Ausgabestelle im Ereignisprotokoll (#4002): Zu einer Zeile, die ein Programm ausgegeben hat, zählen vor allem die
/// Stellen, an denen der Text einer Ausgabe-Routine übergeben wird. Diese Unit liefert dazu ohne Namensauflösung
/// - den Aufruf, in dessen Argument ein Stringausdruck steht (CallOf), durch Formatroutinen mit Formatstring an
///   dieser Stelle (Format, WideFormat, StrFmt …, Liste in Pascal.FormatRoutines) und Typumwandlungen (PChar,
///   string …) hindurch: „FLog.Warn(Format('… %s …', [A]))“ ergibt „FLog.Warn“,
/// - ob ein Aufruf eine Ausgabe-Routine ist (IsOutputRoutine): fest OutputDebugString, OutputDebugStringA und
///   OutputDebugStringW, dazu eigene Einträge wie „TLogger.Warn“ oder „Log“. Verglichen wird der letzte Teil des
///   Namens ohne Groß-/Kleinschreibung, weil ohne Namensauflösung „FLog.Warn“ nicht auf TLogger zurückgeht,
/// - die Routine, in deren Rumpf eine Stelle steht (RoutineAt), aus den Implementierungssymbolen des Index.
/// Muster und Abgleich der Ausgabe selbst stehen in Semantics.OutputSource (#2613).</remarks>
unit Atlas.Common.Semantics.OutputCalls;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract;

type
  TOutputCalls = class
  public
    /// <summary>Name des Aufrufs (wie geschrieben, mit Qualifizierern), in dessen Argumentliste der Ausdruck ab
    /// dem Token AIndex steht; Formatroutinen mit dem Ausdruck als Formatstring und Typumwandlungen werden
    /// übersprungen. '' außerhalb eines Aufrufs, in einer Liste [...] und bei einem anderen Argument einer
    /// Formatroutine als dem Formatstring.</summary>
    class function CallOf(const ATokens: TArray<TPascalToken>; AIndex: Integer): string; static;
    /// <summary>Ist der Aufruf ACall (z. B. „FLog.Warn“) eine Ausgabe-Routine: OutputDebugString (A/W) oder einer
    /// der Einträge ARoutines? Gleich ist der letzte Teil des Namens ohne Groß-/Kleinschreibung.</summary>
    class function IsOutputRoutine(const ACall: string; const ARoutines: TArray<string>): Boolean; static;
    /// <summary>Qualifizierter Name der innersten implementierten Routine (Methode, Konstruktor, Routine außerhalb
    /// des interface-Abschnitts), deren Bereich APosition enthält; '' ohne.</summary>
    class function RoutineAt(const ASymbols: TArray<TIndexSymbol>; const APosition: TTextPosition): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.FormatRoutines;

const
  /// <summary>Feste Ausgabe-Routinen der Windows-API.</summary>
  cBuiltInRoutines: array[0..2] of string = ('OutputDebugString', 'OutputDebugStringA', 'OutputDebugStringW');
  /// <summary>Typumwandlungen, durch die der Text unverändert durchgeht.</summary>
  cCasts: array[0..7] of string = ('PChar', 'PWideChar', 'PAnsiChar', 'string', 'UnicodeString', 'WideString',
    'AnsiString', 'UTF8String');
  /// <summary>Schlüsselwörter, an denen die Suche nach der öffnenden Klammer endet.</summary>
  cStopKeywords: array[0..12] of string = ('begin', 'end', 'then', 'do', 'else', 'of', 'until', 'repeat', 'try',
    'finally', 'except', 'var', 'const');
  /// <summary>Höchstzahl übersprungener Formatroutinen und Typumwandlungen.</summary>
  cMaxWrappers = 8;

/// <summary>Letzter Teil eines Namens mit Punkten, getrimmt.</summary>
function LastPart(const AName: string): string;
begin
  Result := Trim(AName);
  Result := Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
end;

/// <summary>Stoppt das Token die Suche nach der öffnenden Klammer auf Ebene 0?</summary>
function IsStop(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsSymbol(';') or AToken.IsSymbol(':=') or
    ((AToken.Kind = TPascalTokenKind.Keyword) and MatchText(AToken.Text, cStopKeywords));
end;

/// <summary>Öffnende Klammer „(“ des Aufrufs um das Token AIndex; AArgument: Stelle des Arguments (ab 0). False
/// bei einer Liste [...], einem Ende der Anweisung oder ohne Klammer.</summary>
function FindOpening(const ATokens: TArray<TPascalToken>; AIndex: Integer; out AOpening, AArgument: Integer):
  Boolean;
var
  mDepth: Integer;
begin
  mDepth := 0;
  AArgument := 0;
  AOpening := AIndex - 1;
  while AOpening >= 0 do
  begin
    if ATokens[AOpening].IsSymbol(')') or ATokens[AOpening].IsSymbol(']') then
    begin
      Inc(mDepth);
    end
    else if ATokens[AOpening].IsSymbol('(') or ATokens[AOpening].IsSymbol('[') then
    begin
      if mDepth = 0 then
      begin
        Exit(ATokens[AOpening].IsSymbol('('));
      end;
      Dec(mDepth);
    end
    else if (mDepth = 0) and ATokens[AOpening].IsSymbol(',') then
    begin
      Inc(AArgument);
    end
    else if (mDepth = 0) and IsStop(ATokens[AOpening]) then
    begin
      Exit(False);
    end;
    Dec(AOpening);
  end;
  Result := False;
end;

/// <summary>Name vor der Klammer AOpening mit Qualifizierern („Self.FLog.Warn“); AFirst: sein erstes Token. ''
/// ohne Bezeichner.</summary>
function NameBefore(const ATokens: TArray<TPascalToken>; AOpening: Integer; out AFirst: Integer): string;
begin
  Result := '';
  AFirst := AOpening - 1;
  if (AFirst < 0) or not ((ATokens[AFirst].Kind = TPascalTokenKind.Identifier) or
    ATokens[AFirst].IsKeyword('string')) then
  begin
    Exit;
  end;
  Result := ATokens[AFirst].Text;
  while (AFirst >= 2) and ATokens[AFirst - 1].IsSymbol('.') and
    (ATokens[AFirst - 2].Kind = TPascalTokenKind.Identifier) do
  begin
    Dec(AFirst, 2);
    Result := ATokens[AFirst].Text + '.' + Result;
  end;
end;

/// <summary>Stelle des Formatstrings, wenn AName eine Formatroutine ohne Objekt ist; -1 sonst.</summary>
function FormatIndexOf(const AName: string): Integer;
var
  mRoutine: TFormatRoutine;
begin
  for mRoutine in TFormatRoutines.Defaults do
  begin
    if not mRoutine.IsMethod and (mRoutine.FormatIndex >= 0) and TFormatRoutines.SameTail(mRoutine.Name, AName) then
    begin
      Exit(mRoutine.FormatIndex);
    end;
  end;
  Result := -1;
end;

class function TOutputCalls.CallOf(const ATokens: TArray<TPascalToken>; AIndex: Integer): string;
var
  mWrapper, mOpening, mArgument, mFirst, mFormatIndex: Integer;
begin
  for mWrapper := 0 to cMaxWrappers do
  begin
    if not FindOpening(ATokens, AIndex, mOpening, mArgument) then
    begin
      Exit('');
    end;
    Result := NameBefore(ATokens, mOpening, mFirst);
    mFormatIndex := FormatIndexOf(Result);
    if (mFormatIndex < 0) and not MatchText(Result, cCasts) then
    begin
      Exit;
    end;
    if (mFormatIndex >= 0) and (mArgument <> mFormatIndex) then
    begin
      Exit('');
    end;
    AIndex := mFirst;
  end;
  Result := '';
end;

class function TOutputCalls.IsOutputRoutine(const ACall: string; const ARoutines: TArray<string>): Boolean;
var
  mName, mEntry: string;
begin
  mName := LastPart(ACall);
  if mName = '' then
  begin
    Exit(False);
  end;
  if MatchText(mName, cBuiltInRoutines) then
  begin
    Exit(True);
  end;
  for mEntry in ARoutines do
  begin
    if SameText(LastPart(mEntry), mName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TOutputCalls.RoutineAt(const ASymbols: TArray<TIndexSymbol>; const APosition: TTextPosition): string;
var
  mSymbol: TIndexSymbol;
  mBest: TTextPosition;
begin
  Result := '';
  mBest := TTextPosition.Create(-1, -1);
  for mSymbol in ASymbols do
  begin
    if mSymbol.InInterface or not (mSymbol.Kind in [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_,
      TIndexSymbolKind.Routine]) or not mSymbol.Range.Contains(APosition) then
    begin
      Continue;
    end;
    if (mSymbol.Range.StartPos.Line > mBest.Line) or ((mSymbol.Range.StartPos.Line = mBest.Line) and
      (mSymbol.Range.StartPos.Character > mBest.Character)) then
    begin
      mBest := mSymbol.Range.StartPos;
      Result := mSymbol.QualifiedName;
    end;
  end;
end;

end.
