/// <summary>Projektquelltext (.dpr) für den Release-Build-Wächter grob lesen, wie der Compiler ihn zerlegt.</summary>
/// <remarks>
/// Projektquelltext (.dpr) für den Release-Build-Wächter (#533, #2301), ohne VCL und Open Tools API: Der Wächter liest
/// ihn grob mit, wie der Compiler ihn zerlegt, nicht tiefer.
/// - Kommentare und Zeichenketten zählen nicht; die Zeilen werden mitgezählt.
/// - Bedingte Blöcke: Was im Release wegfällt, gilt als geklammert (Guarded): {$IFDEF DEBUG}, {$IFNDEF RELEASE}, {$IF
///   Defined(DEBUG)}, {$IF not Defined(RELEASE)} und der {$ELSE}-Zweig von {$IFNDEF DEBUG}, {$IFDEF RELEASE} usw.
///   Andere Symbole schützen nicht: Ob sie im Release fehlen, weiß der Wächter nicht.
/// - memoryLeaks: ReportMemoryLeaksOnShutdown := True außerhalb solcher Blöcke.
/// - debugUnits (#2301): die Units der uses-Klausel des Programms mit ihrer Zeile und ob sie geklammert sind.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseSource;

interface

type
  /// <summary>Eine Unit der uses-Klausel des Programms.</summary>
  TAtlasReleaseUnitUse = record
    /// <summary>Name wie im Quelltext (auch mit Namensraum, ohne „in 'Datei.pas'“).</summary>
    Name: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    /// <summary>Steht in einem Block, der im Release wegfällt.</summary>
    Guarded: Boolean;
  end;

  TAtlasReleaseSource = class
  public
    /// <summary>Zeile (ab 1) des ersten ReportMemoryLeaksOnShutdown := True außerhalb von {$IFDEF DEBUG}; 0 =
    /// keine. Kommentare und Strings zählen nicht.</summary>
    class function LeakReportLine(const ASource: string): Integer; static;
    /// <summary>Units der ersten uses-Klausel in Reihenfolge; leer ohne uses.</summary>
    class function UsedUnits(const ASource: string): TArray<TAtlasReleaseUnitUse>; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Chars;

{$SCOPEDENUMS ON}
type
  /// <summary>Art eines bedingten Blocks: Zweig nur im Debug, nur ohne Debug oder neutral.</summary>
  TGuardKind = (Neutral, IfDebug, IfNotDebug);
  /// <summary>Direktiven, die einen bedingten Block öffnen, umschalten oder schließen; Other für alle anderen.
  /// </summary>
  TGuardDirective = (Other, IfDef, IfNDef, If_, IfOpt, ElseIf, Else_, EndIf, IfEnd);
{$SCOPEDENUMS OFF}

const
  cGuardDirectives: array[TGuardDirective] of string = ('', 'IFDEF', 'IFNDEF', 'IF', 'IFOPT', 'ELSEIF', 'ELSE',
    'ENDIF', 'IFEND');
  /// <summary>Plätze, um die der Wortspeicher beim Wachsen größer wird als verdoppelt.</summary>
  cTokenGrowth = 64;

type
  TGuardFrame = record
    Kind: TGuardKind;
    InElse: Boolean;
  end;

  /// <summary>Bezeichner (auch qualifiziert) oder Zeichen bzw. „:=“ des Quelltextes.</summary>
  TSourceToken = record
    Text: string;
    Line: Integer;
    /// <summary>Zähler der bedingten Direktiven davor: zwei Wörter in verschiedenen Zweigen eines Blocks haben
    /// verschiedene Blöcke.</summary>
    Block: Integer;
    Guarded: Boolean;
    IsWord: Boolean;
  end;

  TSourceTokens = TArray<TSourceToken>;

/// <summary>Direktive zum Namen AName (Großbuchstaben).</summary>
function GuardDirectiveOf(const AName: string): TGuardDirective;
var
  mDirective: TGuardDirective;
begin
  Result := TGuardDirective.Other;
  for mDirective := Low(TGuardDirective) to High(TGuardDirective) do
  begin
    if cGuardDirectives[mDirective] = AName then
    begin
      Result := mDirective;
    end;
  end;
end;

/// <summary>Das Gegenstück: der Zweig, der gilt, wenn der andere wegfällt.</summary>
function Opposite(AKind: TGuardKind): TGuardKind;
begin
  Result := TGuardKind.Neutral;
  if AKind = TGuardKind.IfDebug then
  begin
    Result := TGuardKind.IfNotDebug;
  end
  else if AKind = TGuardKind.IfNotDebug then
  begin
    Result := TGuardKind.IfDebug;
  end;
end;

/// <summary>Art des Blocks zu {$IF …}: Defined(DEBUG) und not Defined(RELEASE) schützen, die Umkehrungen
/// ebenso; alles andere ist neutral.</summary>
function DirectiveKind(const AExpression: string): TGuardKind;
var
  mText: string;
begin
  mText := UpperCase(StringReplace(StringReplace(AExpression, ' ', '', [rfReplaceAll]), #9, '', [rfReplaceAll]));
  if Pos('NOTDEFINED(DEBUG)', mText) > 0 then
  begin
    Result := TGuardKind.IfNotDebug;
  end
  else if Pos('DEFINED(DEBUG)', mText) > 0 then
  begin
    Result := TGuardKind.IfDebug;
  end
  else if Pos('NOTDEFINED(RELEASE)', mText) > 0 then
  begin
    Result := TGuardKind.IfDebug;
  end
  else if Pos('DEFINED(RELEASE)', mText) > 0 then
  begin
    Result := TGuardKind.IfNotDebug;
  end
  else
  begin
    Result := TGuardKind.Neutral;
  end;
end;

/// <summary>Art des Blocks zu {$IFDEF X}/{$IFNDEF X}: DEBUG und RELEASE schützen, alles andere ist neutral.
/// ADebugKind gilt für {$IFDEF DEBUG}.</summary>
function DefineKind(const AArgument: string; ADebugKind: TGuardKind): TGuardKind;
begin
  if SameText(AArgument, 'DEBUG') then
  begin
    Result := ADebugKind;
  end
  else if SameText(AArgument, 'RELEASE') then
  begin
    Result := Opposite(ADebugKind);
  end
  else
  begin
    Result := TGuardKind.Neutral;
  end;
end;

function FrameGuarded(const AFrame: TGuardFrame): Boolean;
begin
  Result := ((AFrame.Kind = TGuardKind.IfDebug) and not AFrame.InElse) or
    ((AFrame.Kind = TGuardKind.IfNotDebug) and AFrame.InElse);
end;

/// <summary>Zeichen eines qualifizierten Bezeichners (System.ReportMemoryLeaksOnShutdown).</summary>
function IsQualifiedChar(AChar: Char): Boolean;
begin
  Result := TTextChars.IsIdentChar(AChar) or (AChar = '.');
end;

type
  /// <summary>Zerlegt den Projektquelltext in Token: Kommentare und Zeichenketten fallen weg, bedingte Blöcke
  /// ({$IFDEF DEBUG} …) werden mitgeführt und die Zeilen gezählt.</summary>
  TSourceScanner = record
  private
    FSource: string;
    FIndex: Integer;
    FLength: Integer;
    FLine: Integer;
    FBlock: Integer;
    FCount: Integer;
    FFrames: TArray<TGuardFrame>;
    FTokens: TSourceTokens;
    function Guarded: Boolean;
    function NextIs(AChar: Char): Boolean;
    procedure CountLines(AFrom, ATo: Integer);
    procedure PushFrame(AKind: TGuardKind);
    procedure HandleDirective(const AText: string);
    procedure SkipLineComment;
    procedure SkipComment(const AClose: string; AOpenLength: Integer);
    procedure SkipString;
    procedure AddToken(const AText: string; AIsWord: Boolean);
    procedure AddWord;
    procedure AddSymbol;
    procedure Step;
  public
    function Run(const ASource: string): TSourceTokens;
  end;

{ TSourceScanner }

function TSourceScanner.Guarded: Boolean;
var
  mItem: TGuardFrame;
begin
  Result := False;
  for mItem in FFrames do
  begin
    if FrameGuarded(mItem) then
    begin
      Exit(True);
    end;
  end;
end;

function TSourceScanner.NextIs(AChar: Char): Boolean;
begin
  Result := (FIndex < FLength) and (FSource[FIndex + 1] = AChar);
end;

procedure TSourceScanner.CountLines(AFrom, ATo: Integer);
var
  mPosition: Integer;
begin
  for mPosition := AFrom to ATo do
  begin
    if FSource[mPosition] = #10 then
    begin
      Inc(FLine);
    end;
  end;
end;

procedure TSourceScanner.PushFrame(AKind: TGuardKind);
var
  mFrame: TGuardFrame;
begin
  mFrame.InElse := False;
  mFrame.Kind := AKind;
  FFrames := FFrames + [mFrame];
end;

procedure TSourceScanner.HandleDirective(const AText: string);
var
  mSpace: Integer;
  mDirective: TGuardDirective;
  mArgument: string;
begin
  mSpace := Pos(' ', AText + ' ');
  mDirective := GuardDirectiveOf(UpperCase(Copy(AText, 1, mSpace - 1)));
  mArgument := Trim(Copy(AText, mSpace + 1, MaxInt));
  // Umschalten und Schließen ohne offenen Block: nichts zu tun.
  if (mDirective in [TGuardDirective.ElseIf, TGuardDirective.Else_, TGuardDirective.EndIf, TGuardDirective.IfEnd])
    and (System.Length(FFrames) = 0) then
  begin
    Exit;
  end;
  if mDirective <> TGuardDirective.Other then
  begin
    Inc(FBlock);
  end;
  case mDirective of
    TGuardDirective.IfDef:
      PushFrame(DefineKind(mArgument, TGuardKind.IfDebug));
    TGuardDirective.IfNDef:
      PushFrame(DefineKind(mArgument, TGuardKind.IfNotDebug));
    TGuardDirective.If_:
      PushFrame(DirectiveKind(mArgument));
    TGuardDirective.IfOpt:
      PushFrame(TGuardKind.Neutral);
    TGuardDirective.ElseIf:
      begin
        FFrames[High(FFrames)].Kind := DirectiveKind(mArgument);
        FFrames[High(FFrames)].InElse := False;
      end;
    TGuardDirective.Else_:
      FFrames[High(FFrames)].InElse := True;
    TGuardDirective.EndIf, TGuardDirective.IfEnd:
      SetLength(FFrames, System.Length(FFrames) - 1);
    TGuardDirective.Other:
      // Andere Direktiven ändern keinen bedingten Block.
      ;
  end;
end;

procedure TSourceScanner.SkipLineComment;
begin
  while (FIndex <= FLength) and (FSource[FIndex] <> #10) do
  begin
    Inc(FIndex);
  end;
end;

/// <summary>Kommentar ab FIndex bis AClose; mit $ direkt nach der Öffnung eine Compileranweisung.</summary>
procedure TSourceScanner.SkipComment(const AClose: string; AOpenLength: Integer);
var
  mStart, mFound: Integer;
begin
  mStart := FIndex;
  mFound := Pos(AClose, FSource, FIndex + AOpenLength);
  if mFound = 0 then
  begin
    mFound := FLength;
  end;
  if (FIndex + AOpenLength <= FLength) and (FSource[FIndex + AOpenLength] = '$') then
  begin
    HandleDirective(Trim(Copy(FSource, FIndex + AOpenLength + 1, mFound - FIndex - AOpenLength - 1)));
  end;
  CountLines(mStart, mFound);
  FIndex := mFound + System.Length(AClose);
end;

procedure TSourceScanner.SkipString;
begin
  Inc(FIndex);
  while (FIndex <= FLength) and (FSource[FIndex] <> '''') and (FSource[FIndex] <> #10) do
  begin
    Inc(FIndex);
  end;
  // Das Zeilenende zählt die Hauptschleife.
  if (FIndex <= FLength) and (FSource[FIndex] = '''') then
  begin
    Inc(FIndex);
  end;
end;

procedure TSourceScanner.AddToken(const AText: string; AIsWord: Boolean);
var
  mToken: TSourceToken;
begin
  mToken.Text := AText;
  mToken.Line := FLine;
  mToken.Block := FBlock;
  mToken.Guarded := Guarded;
  mToken.IsWord := AIsWord;
  if FCount = System.Length(FTokens) then
  begin
    SetLength(FTokens, FCount * 2 + cTokenGrowth);
  end;
  FTokens[FCount] := mToken;
  Inc(FCount);
end;

procedure TSourceScanner.AddWord;
var
  mStart: Integer;
begin
  mStart := FIndex;
  while (FIndex <= FLength) and IsQualifiedChar(FSource[FIndex]) do
  begin
    Inc(FIndex);
  end;
  AddToken(Copy(FSource, mStart, FIndex - mStart), True);
end;

procedure TSourceScanner.AddSymbol;
var
  mLength: Integer;
begin
  mLength := 1;
  if (FSource[FIndex] = ':') and NextIs('=') then
  begin
    mLength := 2;
  end;
  AddToken(Copy(FSource, FIndex, mLength), False);
  Inc(FIndex, mLength);
end;

/// <summary>Ein Schritt ab FIndex.</summary>
procedure TSourceScanner.Step;
var
  mChar: Char;
begin
  mChar := FSource[FIndex];
  if mChar = #10 then
  begin
    Inc(FLine);
    Inc(FIndex);
  end
  else if (mChar = '/') and NextIs('/') then
  begin
    SkipLineComment;
  end
  else if mChar = '{' then
  begin
    SkipComment('}', 1);
  end
  else if (mChar = '(') and NextIs('*') then
  begin
    SkipComment('*)', 2);
  end
  else if mChar = '''' then
  begin
    SkipString;
  end
  else if IsQualifiedChar(mChar) then
  begin
    AddWord;
  end
  else if CharInSet(mChar, [' ', #9, #13]) then
  begin
    Inc(FIndex);
  end
  else
  begin
    AddSymbol;
  end;
end;

function TSourceScanner.Run(const ASource: string): TSourceTokens;
begin
  FSource := ASource;
  FFrames := nil;
  FTokens := nil;
  FCount := 0;
  FBlock := 0;
  FLength := System.Length(ASource);
  FLine := 1;
  FIndex := 1;
  while FIndex <= FLength do
  begin
    Step;
  end;
  SetLength(FTokens, FCount);
  Result := FTokens;
end;

function Tokenize(const ASource: string): TSourceTokens;
var
  mScanner: TSourceScanner;
begin
  mScanner := Default(TSourceScanner);
  Result := mScanner.Run(ASource);
end;

{ TAtlasReleaseSource }

/// <summary>Ist AToken der Bezeichner der Leckmeldung (auch mit System.)?</summary>
function IsLeakName(const AToken: TSourceToken): Boolean;
begin
  Result := AToken.IsWord and (SameText(AToken.Text, 'ReportMemoryLeaksOnShutdown') or
    SameText(AToken.Text, 'System.ReportMemoryLeaksOnShutdown'));
end;

class function TAtlasReleaseSource.LeakReportLine(const ASource: string): Integer;
var
  mTokens: TSourceTokens;
  mIndex: Integer;
begin
  Result := 0;
  mTokens := Tokenize(ASource);
  for mIndex := 0 to High(mTokens) - 2 do
  begin
    if IsLeakName(mTokens[mIndex]) and (mTokens[mIndex + 1].Text = ':=') and mTokens[mIndex + 2].IsWord and
      SameText(mTokens[mIndex + 2].Text, 'True') and not mTokens[mIndex + 2].Guarded then
    begin
      Exit(mTokens[mIndex].Line);
    end;
  end;
end;

/// <summary>Index des ersten Wortes AWord (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
function FindWord(const ATokens: TSourceTokens; const AWord: string): Integer;
begin
  for Result := 0 to High(ATokens) do
  begin
    if ATokens[Result].IsWord and SameText(ATokens[Result].Text, AWord) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

class function TAtlasReleaseSource.UsedUnits(const ASource: string): TArray<TAtlasReleaseUnitUse>;
var
  mTokens: TSourceTokens;
  mIndex, mBlock: Integer;
  mExpectName: Boolean;
  mUse: TAtlasReleaseUnitUse;
begin
  Result := nil;
  mTokens := Tokenize(ASource);
  mIndex := FindWord(mTokens, 'uses');
  if mIndex < 0 then
  begin
    Exit;
  end;
  mExpectName := True;
  mBlock := mTokens[mIndex].Block;
  for mIndex := mIndex + 1 to High(mTokens) do
  begin
    if not mTokens[mIndex].IsWord then
    begin
      if mTokens[mIndex].Text = ';' then
      begin
        Break;
      end;
      mExpectName := mExpectName or (mTokens[mIndex].Text = ',');
      Continue;
    end;
    // Ein Name steht nach dem Komma oder in einem anderen Zweig eines bedingten Blocks als das Wort davor; „in“
    // des Dateinamens nicht.
    if mExpectName or (mTokens[mIndex].Block <> mBlock) then
    begin
      mUse.Name := mTokens[mIndex].Text;
      mUse.Line := mTokens[mIndex].Line;
      mUse.Guarded := mTokens[mIndex].Guarded;
      Result := Result + [mUse];
    end;
    mExpectName := False;
    mBlock := mTokens[mIndex].Block;
  end;
end;

end.
