/// <summary>Rümpfe und Codezeilen einer Routine aus dem Text, ohne IDE: Näherung über die Wörter.</summary>
/// <remarks>
/// Gemeinsamer Leser für „Bis hier ausführen“ (#851), „Nächste Anweisung hier“ (#871) und die Rückgabewerte (#844):
/// - CodeLine: Steht an einer Zeile ausführbarer Code? Nur zwischen begin (bzw. asm) und end des Rumpfs einer Routine
///   oder einer lokalen Routine, ohne Leer- und Kommentarzeilen und ohne Zeilen, die nur aus begin, end, try, finally,
///   except, else, repeat, then oder do bestehen. begin und end eines Rumpfs selbst zählen (dort setzt auch die IDE
///   ihre blauen Punkte).
/// - Words: die Wörter je Zeile ohne Kommentare und ohne Inhalt von Zeichenketten.
/// - Routines: Kopf und Anweisungsteil jeder Routine einer Implementierung, auch der lokalen.
/// Zeilen ab 0. Hält keinen Zustand.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.CodeBlocks;

interface

uses
  Atlas.Text.PascalScan.MethodToggle;

type
  /// <summary>Routine einer Implementierung: Kopf und Anweisungsteil (Zeilen ab 0).</summary>
  TAtlasCodeRoutine = record
    /// <summary>Name ohne Klasse und Typparameter.</summary>
    Name: string;
    /// <summary>Kopf mit function oder operator.</summary>
    IsFunction: Boolean;
    /// <summary>Zeile des begin bzw. asm.</summary>
    BeginLine: Integer;
    /// <summary>Zeile des abschließenden end.</summary>
    EndLine: Integer;
  end;

  /// <summary>Liest Rümpfe und Codezeilen aus dem Text einer Unit.</summary>
  TAtlasCodeBlocks = class
  public
    /// <summary>Ausführbarer Code an ALine (ab 0)? ALines: Zeilen des Textes, APlaces: seine Routinen.</summary>
    class function CodeLine(const ALines: TArray<string>; const APlaces: TArray<TAtlasMethodPlace>;
      ALine: Integer): Boolean; overload; static;
    /// <summary>Steht an ALine (ab 0) ausführbarer Code im Rumpf einer Routine? Näherung aus dem Text.</summary>
    class function CodeLine(const AText: string; ALine: Integer): Boolean; overload; static;
    /// <summary>Wörter der Zeilen AFirst..ALast, je Zeile: klein, ohne Kommentare und ohne Inhalt von Strings;
    /// Namen nach einem Punkt und &amp;Namen zählen nicht.</summary>
    class function Words(const ALines: TArray<string>; AFirst, ALast: Integer): TArray<TArray<string>>; static;
    /// <summary>Routinen der Implementierung APlace in den Zeilen ALines: lokale zuerst, die umgebende zuletzt.
    /// </summary>
    class function Routines(const ALines: TArray<string>; const APlace: TAtlasMethodPlace): TArray<TAtlasCodeRoutine>;
      static;
  end;

implementation

uses
  System.SysUtils,
  System.Character,
  System.Math,
  System.StrUtils,
  Atlas.Text.Anchors.Line,
  Atlas.Text.Names;

{ Code ohne Kommentare }

type
  {$SCOPEDENUMS ON}
  TScanState = (Code, Brace, Paren);
  {$SCOPEDENUMS OFF}

function At(const ALine: string; AIndex: Integer; const APair: string): Boolean;
begin
  Result := Copy(ALine, AIndex, Length(APair)) = APair;
end;

/// <summary>Ende des offenen Blockkommentars ab AIndex suchen; AIndex steht danach dahinter bzw. hinter der Zeile.
/// </summary>
procedure SkipComment(const ALine: string; var AIndex: Integer; var AState: TScanState);
var
  mClose: string;
  mEnd: Integer;
begin
  mClose := '}';
  if AState = TScanState.Paren then
  begin
    mClose := '*)';
  end;
  mEnd := Pos(mClose, ALine, AIndex);
  if mEnd = 0 then
  begin
    AIndex := Length(ALine) + 1;
    Exit;
  end;
  AIndex := mEnd + Length(mClose);
  AState := TScanState.Code;
end;

/// <summary>String ab AIndex (auf dem Hochkomma) an AResult hängen; AIndex steht danach dahinter.</summary>
procedure TakeString(const ALine: string; var AIndex: Integer; var AResult: string);
var
  mEnd: Integer;
begin
  mEnd := Pos('''', ALine, AIndex + 1);
  if mEnd = 0 then
  begin
    mEnd := Length(ALine);
  end;
  AResult := AResult + Copy(ALine, AIndex, mEnd - AIndex + 1);
  AIndex := mEnd + 1;
end;

/// <summary>Code von ALine ohne Kommentare; AState trägt offene Blockkommentare in die nächste Zeile.</summary>
function StripComments(const ALine: string; var AState: TScanState): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := 1;
  while mIndex <= Length(ALine) do
  begin
    if AState <> TScanState.Code then
    begin
      SkipComment(ALine, mIndex, AState);
    end
    else if ALine[mIndex] = '''' then
    begin
      TakeString(ALine, mIndex, Result);
    end
    else if At(ALine, mIndex, '//') then
    begin
      Break;
    end
    else if At(ALine, mIndex, '(*') then
    begin
      AState := TScanState.Paren;
      Inc(mIndex, 2);
    end
    else
    begin
      if ALine[mIndex] = '{' then
      begin
        AState := TScanState.Brace;
      end
      else
      begin
        Result := Result + ALine[mIndex];
      end;
      Inc(mIndex);
    end;
  end;
  Result := Trim(Result);
end;

/// <summary>Nur ein Schlüsselwort ohne Anweisung (begin, end;, try …)?</summary>
function IsBareKeyword(const ACode: string): Boolean;
var
  mCode: string;
begin
  mCode := LowerCase(ACode);
  if mCode.EndsWith(';') then
  begin
    mCode := Trim(Copy(mCode, 1, Length(mCode) - 1));
  end;
  Result := (mCode = 'begin') or (mCode = 'end') or (mCode = 'try') or (mCode = 'finally') or (mCode = 'except') or
    (mCode = 'else') or (mCode = 'repeat') or (mCode = 'then') or (mCode = 'do') or (mCode = 'otherwise');
end;

/// <summary>Wörter von ACode (ohne Inhalt von Strings), klein.</summary>
function WordsOf(const ACode: string): TArray<string>;
var
  mIndex, mStart: Integer;
  mInString: Boolean;
begin
  Result := nil;
  mInString := False;
  mIndex := 1;
  while mIndex <= Length(ACode) do
  begin
    if ACode[mIndex] = '''' then
    begin
      mInString := not mInString;
      Inc(mIndex);
    end
    else if not mInString and CharInSet(ACode[mIndex], ['A'..'Z', 'a'..'z', '_']) and
      ((mIndex = 1) or not CharInSet(ACode[mIndex - 1], ['.', '&', '#', '$'])) then
    begin
      mStart := mIndex;
      while (mIndex <= Length(ACode)) and CharInSet(ACode[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
      begin
        Inc(mIndex);
      end;
      Result := Result + [LowerCase(Copy(ACode, mStart, mIndex - mStart))];
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

type
  /// <summary>Blöcke beim Lesen einer Routine, Zeile für Zeile. Rümpfe öffnen begin und asm auf oberster Ebene
  /// (Routine und lokale Routinen); record, case und try zählen nur für die Tiefe.</summary>
  TBlockScan = record
    Depth: Integer;
    /// <summary>Zeile, in der der offene Rumpf begann; -1 außerhalb eines Rumpfs.</summary>
    Open: Integer;
    /// <summary>Hat die zuletzt gelesene Zeile einen Rumpf geöffnet oder geschlossen?</summary>
    Edge: Boolean;
    /// <summary>Je offenem Block: Ist es ein Record? Der variante Teil eines Records (case … of) öffnet keinen
    /// eigenen Block, er endet mit dem end des Records.</summary>
    Records: TArray<Boolean>;
    /// <summary>Vor der ersten Zeile: kein offener Block.</summary>
    procedure Reset;
    /// <summary>Nächstes Wort lesen. True, wenn es einen Rumpf schließt; ABegin ist dann die Zeile seines begin.
    /// </summary>
    function Step(const AWord: string; ALine: Integer; out ABegin: Integer): Boolean;
    /// <summary>Alle Wörter der Zeile ALine lesen.</summary>
    procedure Feed(const AWords: TArray<string>; ALine: Integer);
    /// <summary>Block öffnen.</summary>
    procedure Enter(const AWord: string; ALine: Integer);
    /// <summary>Innersten Block schließen.</summary>
    procedure Leave;
    /// <summary>Ist der innerste Block ein Record?</summary>
    function InRecord: Boolean;
  end;

{ TBlockScan }

procedure TBlockScan.Reset;
begin
  Self := Default(TBlockScan);
  Open := -1;
end;

function TBlockScan.Step(const AWord: string; ALine: Integer; out ABegin: Integer): Boolean;
begin
  ABegin := Open;
  Result := False;
  if MatchStr(AWord, ['begin', 'asm', 'try', 'record']) or ((AWord = 'case') and not InRecord) then
  begin
    Enter(AWord, ALine);
  end
  else if (AWord = 'end') and (Depth > 0) then
  begin
    Leave;
    Result := (Depth = 0) and (ABegin >= 0);
  end;
end;

procedure TBlockScan.Feed(const AWords: TArray<string>; ALine: Integer);
var
  mWord: string;
  mBegin: Integer;
begin
  Edge := False;
  for mWord in AWords do
  begin
    Step(mWord, ALine, mBegin);
  end;
end;

procedure TBlockScan.Enter(const AWord: string; ALine: Integer);
begin
  if (Depth = 0) and ((AWord = 'begin') or (AWord = 'asm')) then
  begin
    Open := ALine;
    Edge := True;
  end;
  Inc(Depth);
  SetLength(Records, Depth);
  Records[Depth - 1] := AWord = 'record';
end;

procedure TBlockScan.Leave;
begin
  Dec(Depth);
  SetLength(Records, Depth);
  Edge := Edge or ((Depth = 0) and (Open >= 0));
  if Depth = 0 then
  begin
    Open := -1;
  end;
end;

function TBlockScan.InRecord: Boolean;
begin
  Result := (Depth > 0) and Records[Depth - 1];
end;

{ Köpfe }

/// <summary>Name hinter dem Schlüsselwort AKeyword in AText ohne Klasse und Typparameter: „function TA.Run&lt;T&gt;(“
/// → Run.</summary>
function NameAfter(const AText, AKeyword: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := Pos(AKeyword, LowerCase(AText));
  if mIndex = 0 then
  begin
    Exit;
  end;
  Inc(mIndex, Length(AKeyword));
  while (mIndex <= Length(AText)) and (AText[mIndex] = ' ') do
  begin
    Inc(mIndex);
  end;
  while (mIndex <= Length(AText)) and (AText[mIndex].IsLetterOrDigit or CharInSet(AText[mIndex], ['_', '.'])) do
  begin
    Result := Result + AText[mIndex];
    Inc(mIndex);
  end;
  Result := TTextNames.LastPart(Result);
end;

/// <summary>Kopf einer Routine am Anfang der Zeile AText mit den Wörtern AWords? Name und Art kommen nach ARoutine;
/// „TF = function: Integer“ und „F: procedure“ sind Typen und zählen nicht.</summary>
function TryHead(const AWords: TArray<string>; const AText: string; out ARoutine: TAtlasCodeRoutine): Boolean;
var
  mFirst: Integer;
begin
  ARoutine := Default(TAtlasCodeRoutine);
  ARoutine.BeginLine := -1;
  ARoutine.EndLine := -1;
  mFirst := 0;
  if (Length(AWords) > 1) and (AWords[0] = 'class') then
  begin
    mFirst := 1;
  end;
  Result := (Length(AWords) > 0) and
    MatchStr(AWords[mFirst], ['function', 'procedure', 'constructor', 'destructor', 'operator']);
  if Result then
  begin
    ARoutine.Name := NameAfter(AText, AWords[mFirst]);
    ARoutine.IsFunction := MatchStr(AWords[mFirst], ['function', 'operator']);
  end;
end;

{ TAtlasCodeBlocks }

class function TAtlasCodeBlocks.CodeLine(const ALines: TArray<string>; const APlaces: TArray<TAtlasMethodPlace>;
  ALine: Integer): Boolean;
var
  mPlace: TAtlasMethodPlace;
  mState: TScanState;
  mScan: TBlockScan;
  mIndex: Integer;
  mCode: string;
  mInside: Boolean;
begin
  Result := False;
  if (ALine < 0) or (ALine > High(ALines)) or not TAtlasMethodToggle.BodyAt(APlaces, ALine, mPlace) then
  begin
    Exit;
  end;
  mState := TScanState.Code;
  mScan.Reset;
  mCode := '';
  mInside := False;
  for mIndex := mPlace.FirstLine + 1 to ALine do
  begin
    mCode := StripComments(ALines[mIndex], mState);
    mInside := mScan.Open >= 0;
    mScan.Feed(WordsOf(mCode), mIndex);
  end;
  Result := (mInside or mScan.Edge) and (mCode <> '') and (mScan.Edge or not IsBareKeyword(mCode));
end;

class function TAtlasCodeBlocks.CodeLine(const AText: string; ALine: Integer): Boolean;
begin
  Result := CodeLine(TAtlasLineAnchors.Lines(AText), TAtlasMethodToggle.Places(AText), ALine);
end;

class function TAtlasCodeBlocks.Words(const ALines: TArray<string>; AFirst, ALast: Integer): TArray<TArray<string>>;
var
  mState: TScanState;
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Max(0, ALast - AFirst + 1));
  mState := TScanState.Code;
  for mIndex := AFirst to ALast do
  begin
    Result[mIndex - AFirst] := WordsOf(StripComments(ALines[mIndex], mState));
  end;
end;

class function TAtlasCodeBlocks.Routines(const ALines: TArray<string>;
  const APlace: TAtlasMethodPlace): TArray<TAtlasCodeRoutine>;
var
  mWords: TArray<TArray<string>>;
  mWord: string;
  mScan: TBlockScan;
  mHeads: TArray<TAtlasCodeRoutine>;
  mRoutine: TAtlasCodeRoutine;
  mIndex, mBegin: Integer;
begin
  Result := nil;
  mHeads := nil;
  mScan.Reset;
  mWords := Words(ALines, APlace.FirstLine, Min(APlace.LastLine, High(ALines)));
  for mIndex := 0 to High(mWords) do
  begin
    if (mScan.Depth = 0) and TryHead(mWords[mIndex], ALines[APlace.FirstLine + mIndex], mRoutine) then
    begin
      mHeads := mHeads + [mRoutine];
    end;
    for mWord in mWords[mIndex] do
    begin
      // Ein geschlossener Rumpf gehört zum obersten Kopf: So bekommen lokale Routinen ihren eigenen Anweisungsteil,
      // der der umgebenden kommt zuletzt.
      if mScan.Step(mWord, APlace.FirstLine + mIndex, mBegin) and (Length(mHeads) > 0) then
      begin
        mRoutine := mHeads[High(mHeads)];
        SetLength(mHeads, Length(mHeads) - 1);
        mRoutine.BeginLine := mBegin;
        mRoutine.EndLine := APlace.FirstLine + mIndex;
        Result := Result + [mRoutine];
      end;
    end;
  end;
  // Der umgebende Kopf: Name aus der Implementierung (mit Klasse aufgelöst).
  if Length(Result) > 0 then
  begin
    Result[High(Result)].Name := TTextNames.LastPart(APlace.Name);
  end;
end;

end.
