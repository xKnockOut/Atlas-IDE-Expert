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
/// Klammern und Routinen einer Datei werden einmal beim Anlegen gelesen; die Fragen danach schlagen nur nach, weil
/// eine Unit Tausende Texte und Routinen haben kann.
/// Muster und Abgleich der Ausgabe selbst stehen in Semantics.OutputSource (#2613).</remarks>
unit Atlas.Common.Semantics.Internals.OutputCalls;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract;

type
  /// <summary>Aufrufe und Routinen einer Datei.</summary>
  TOutputCalls = class
  private type
    /// <summary>Offene Klammer beim Lesen der Token.</summary>
    TBracket = record
      /// <summary>Wie FOpenings.</summary>
      Opening: Integer;
      Argument: Integer;
    end;
    /// <summary>Implementierte Routine der Datei.</summary>
    TRoutine = record
      Range: TTextRange;
      Name: string;
      /// <summary>Stelle in der Symbolliste.</summary>
      Order: Integer;
      /// <summary>Letzte Routine davor, die noch in den Anfang dieser hineinreicht (Stelle in FRoutines); -1 ohne.
      /// </summary>
      Outer: Integer;
    end;
  private
    FTokens: TArray<TPascalToken>;
    /// <summary>Je Token die öffnende Klammer „(“ um seine Stelle; -1 ohne, in einer Liste [...] und hinter einem Ende
    /// der Anweisung.</summary>
    FOpenings: TArray<Integer>;
    /// <summary>Je Token die Stelle des Arguments (ab 0) in dieser Klammer.</summary>
    FArguments: TArray<Integer>;
    /// <summary>Nach Anfang sortiert, bei gleichem Anfang die frühere der Symbolliste zuletzt.</summary>
    FRoutines: TArray<TRoutine>;
    /// <summary>Füllt FOpenings und FArguments in einem Durchlauf über die Token.</summary>
    procedure ReadBrackets;
    /// <summary>Füllt FRoutines mit den Routinen aus ASymbols, die einen Rumpf haben können.</summary>
    procedure ReadRoutines(const ASymbols: TArray<TIndexSymbol>);
    /// <summary>Letzte Routine, die an oder vor APosition beginnt; -1 ohne.</summary>
    function LastStartedAt(const APosition: TTextPosition): Integer;
  public
    /// <summary>Liest ATokens (ohne Kommentare und Direktiven) und die Symbole der Unit; nil, wenn RoutineAt nicht
    /// gebraucht wird.</summary>
    constructor Create(const ATokens: TArray<TPascalToken>; const ASymbols: TArray<TIndexSymbol>);
    /// <summary>Name des Aufrufs (wie geschrieben, mit Qualifizierern), in dessen Argumentliste der Ausdruck ab
    /// dem Token AIndex steht; Formatroutinen mit dem Ausdruck als Formatstring und Typumwandlungen werden
    /// übersprungen. '' außerhalb eines Aufrufs, in einer Liste [...] und bei einem anderen Argument einer
    /// Formatroutine als dem Formatstring.</summary>
    function CallOf(AIndex: Integer): string;
    /// <summary>Ist der Aufruf ACall (z. B. „FLog.Warn“) eine Ausgabe-Routine: OutputDebugString (A/W) oder einer
    /// der Einträge ARoutines? Gleich ist der letzte Teil des Namens ohne Groß-/Kleinschreibung.</summary>
    class function IsOutputRoutine(const ACall: string; const ARoutines: TArray<string>): Boolean; static;
    /// <summary>Qualifizierter Name der innersten implementierten Routine (Methode, Konstruktor, Routine außerhalb
    /// des interface-Abschnitts), deren Bereich APosition enthält; '' ohne.</summary>
    function RoutineAt(const APosition: TTextPosition): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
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
  cRoutineKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_, TIndexSymbolKind.Routine];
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

{ TOutputCalls }

constructor TOutputCalls.Create(const ATokens: TArray<TPascalToken>; const ASymbols: TArray<TIndexSymbol>);
begin
  inherited Create;
  FTokens := ATokens;
  ReadBrackets;
  ReadRoutines(ASymbols);
end;

procedure TOutputCalls.ReadBrackets;
var
  mOpen: TStack<TBracket>;
  mCurrent: TBracket;
  mIndex: Integer;
begin
  SetLength(FOpenings, Length(FTokens));
  SetLength(FArguments, Length(FTokens));
  mCurrent.Opening := -1;
  mCurrent.Argument := 0;
  mOpen := TStack<TBracket>.Create;
  try
    for mIndex := 0 to High(FTokens) do
    begin
      FOpenings[mIndex] := mCurrent.Opening;
      FArguments[mIndex] := mCurrent.Argument;
      if FTokens[mIndex].IsSymbol('(') or FTokens[mIndex].IsSymbol('[') then
      begin
        mOpen.Push(mCurrent);
        mCurrent.Argument := 0;
        mCurrent.Opening := -1;
        if FTokens[mIndex].IsSymbol('(') then
        begin
          mCurrent.Opening := mIndex;
        end;
      end
      else if FTokens[mIndex].IsSymbol(')') or FTokens[mIndex].IsSymbol(']') then
      begin
        if mOpen.Count > 0 then
        begin
          mCurrent := mOpen.Pop;
        end;
      end
      else if FTokens[mIndex].IsSymbol(',') then
      begin
        Inc(mCurrent.Argument);
      end
      else if IsStop(FTokens[mIndex]) then
      begin
        mCurrent.Opening := -1;
      end;
    end;
  finally
    mOpen.Free;
  end;
end;

procedure TOutputCalls.ReadRoutines(const ASymbols: TArray<TIndexSymbol>);
var
  mIndex, mCount, mOuter: Integer;
begin
  SetLength(FRoutines, Length(ASymbols));
  mCount := 0;
  for mIndex := 0 to High(ASymbols) do
  begin
    if not ASymbols[mIndex].InInterface and (ASymbols[mIndex].Kind in cRoutineKinds) then
    begin
      FRoutines[mCount].Range := ASymbols[mIndex].Range;
      FRoutines[mCount].Name := ASymbols[mIndex].QualifiedName;
      FRoutines[mCount].Order := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(FRoutines, mCount);
  TArray.Sort<TRoutine>(FRoutines, TComparer<TRoutine>.Construct(
    function(const ALeft, ARight: TRoutine): Integer
    begin
      Result := TTextPosition.Compare(ALeft.Range.StartPos, ARight.Range.StartPos);
      if Result = 0 then
      begin
        Result := ARight.Order - ALeft.Order;
      end;
    end));
  for mIndex := 0 to High(FRoutines) do
  begin
    // Was vor diesem Anfang endet, enthält auch keine spätere Stelle.
    mOuter := mIndex - 1;
    while (mOuter >= 0) and
      (TTextPosition.Compare(FRoutines[mOuter].Range.EndPos, FRoutines[mIndex].Range.StartPos) < 0) do
    begin
      mOuter := FRoutines[mOuter].Outer;
    end;
    FRoutines[mIndex].Outer := mOuter;
  end;
end;

function TOutputCalls.CallOf(AIndex: Integer): string;
var
  mWrapper, mOpening, mArgument, mFirst, mFormatIndex: Integer;
begin
  for mWrapper := 0 to cMaxWrappers do
  begin
    if (AIndex < 0) or (AIndex > High(FTokens)) or (FOpenings[AIndex] < 0) then
    begin
      Exit('');
    end;
    mOpening := FOpenings[AIndex];
    mArgument := FArguments[AIndex];
    Result := NameBefore(FTokens, mOpening, mFirst);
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

function TOutputCalls.LastStartedAt(const APosition: TTextPosition): Integer;
var
  mLow, mHigh, mMiddle: Integer;
begin
  Result := -1;
  mLow := 0;
  mHigh := High(FRoutines);
  while mLow <= mHigh do
  begin
    mMiddle := (mLow + mHigh) div 2;
    if TTextPosition.Compare(FRoutines[mMiddle].Range.StartPos, APosition) <= 0 then
    begin
      Result := mMiddle;
      mLow := mMiddle + 1;
    end
    else
    begin
      mHigh := mMiddle - 1;
    end;
  end;
end;

function TOutputCalls.RoutineAt(const APosition: TTextPosition): string;
var
  mIndex: Integer;
begin
  mIndex := LastStartedAt(APosition);
  while (mIndex >= 0) and not FRoutines[mIndex].Range.Contains(APosition) do
  begin
    mIndex := FRoutines[mIndex].Outer;
  end;
  Result := '';
  if mIndex >= 0 then
  begin
    Result := FRoutines[mIndex].Name;
  end;
end;

end.
