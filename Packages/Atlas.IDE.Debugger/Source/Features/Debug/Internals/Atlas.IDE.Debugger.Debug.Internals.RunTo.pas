/// <summary>Bis hier ausführen per Klick, Kern ohne IDE: Codezeilen erkennen und Haltepunkte zwischenzeitlich
/// abschalten.</summary>
/// <remarks>
/// Bis hier ausführen per Klick (#851), Kern ohne IDE:
/// - CodeLine: Steht an einer Zeile ausführbarer Code? Näherung aus dem Text:
///   nur zwischen begin (bzw. asm) und end des Rumpfs einer Routine oder einer
///   lokalen Routine, ohne Leer- und Kommentarzeilen und ohne Zeilen, die nur
///   aus begin, end, try, finally, except, else, repeat, then oder do
///   bestehen. begin und end eines Rumpfs selbst zählen (dort setzt auch die
///   IDE ihre blauen Punkte).
/// - Haltepunkte überspringen: ToDisable nennt die aktiven Haltepunkte außer
///   am Ziel. Was Atlas für einen Lauf ändert (Ziel angelegt oder
///   eingeschaltet, andere ausgeschaltet), hält TAtlasRunToState fest; als JSON
///   (ToJson/Parse) übersteht es einen Absturz der IDE und wird beim nächsten
///   Start zurückgesetzt.
/// - Einmaliger Haltepunkt: gewöhnlicher Haltepunkt in der Gruppe cOnceGroup.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.RunTo;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.IDE.Debugger.Debug.Contract.RunTo;

type
  TAtlasRunTo = class
  public const
    /// <summary>Gruppe der einmaligen Haltepunkte (in der Haltepunktliste der IDE sichtbar).</summary>
    cOnceGroup = cAtlasRunToOnceGroup;
    cFormat = 1;
  public
    /// <summary>Ausführbarer Code an ALine (ab 0)? ALines: Zeilen des Textes, APlaces: seine Routinen.</summary>
    class function CodeLine(const ALines: TArray<string>; const APlaces: TArray<TAtlasMethodPlace>;
      ALine: Integer): Boolean; overload; static;
    /// <summary>Steht an ALine (ab 0) ausführbarer Code im Rumpf einer Routine? Näherung aus dem Text.</summary>
    class function CodeLine(const AText: string; ALine: Integer): Boolean; overload; static;
    /// <summary>Wörter der Zeilen AFirst..ALast, je Zeile: klein, ohne Kommentare und ohne Inhalt von Strings;
    /// Namen nach einem Punkt und &amp;Namen zählen nicht. Für „Nächste Anweisung hier“ (#871).</summary>
    class function CodeWords(const ALines: TArray<string>; AFirst, ALast: Integer): TArray<TArray<string>>; static;
    /// <summary>Gleiche Stelle: Datei ohne Groß-/Kleinschreibung, gleiche Zeile.</summary>
    class function SamePlace(const AFileA: string; ALineA: Integer; const AFileB: string; ALineB: Integer): Boolean;
      static;
    /// <summary>Aktive Haltepunkte aus AStates außer an AFileName/ALine; ihr Zustand vorher ist Enabled.</summary>
    class function ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
      ALine: Integer): TAtlasBreakpointStates; static;
    /// <summary>AStates ohne die Einträge an den Stellen in ADone.</summary>
    class function Without(const AStates, ADone: TAtlasBreakpointStates): TAtlasBreakpointStates; static;
    /// <summary>Zustand als JSON-Text zum Ablegen.</summary>
    class function ToJson(const AState: TAtlasRunToState): string; static;
    /// <summary>False bei fremdem Format oder ohne Ziel.</summary>
    class function Parse(const AJson: string; out AState: TAtlasRunToState): Boolean; static;
  end;

  /// <summary>Codezeilen eines Textes als IAtlasRunToCode für das Hosting (#3093).</summary>
  TAtlasRunToCode = class(TInterfacedObject, IAtlasRunToCode)
  private
    FLines: TArray<string>;
    FPlaces: TArray<TAtlasMethodPlace>;
  public
    /// <summary>Codezeilen des Texts AText; Zeilen und Rümpfe werden einmal zerlegt.</summary>
    constructor Create(const AText: string);
    /// <inheritdoc/>
    function IsCode(ALine: Integer): Boolean;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.Anchors.Line,
  Atlas.Text.PathKeys;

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
    procedure Feed(const ACode: string; ALine: Integer);
    procedure Enter(const AWord: string; ALine: Integer);
    procedure Leave;
    function InRecord: Boolean;
  end;

{ TBlockScan }

procedure TBlockScan.Feed(const ACode: string; ALine: Integer);
var
  mWord: string;
begin
  Edge := False;
  for mWord in WordsOf(ACode) do
  begin
    if MatchStr(mWord, ['begin', 'asm', 'try', 'record']) or ((mWord = 'case') and not InRecord) then
    begin
      Enter(mWord, ALine);
    end
    else if (mWord = 'end') and (Depth > 0) then
    begin
      Leave;
    end;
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

{ TAtlasRunTo }

class function TAtlasRunTo.CodeLine(const ALines: TArray<string>; const APlaces: TArray<TAtlasMethodPlace>;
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
  mScan := Default(TBlockScan);
  mScan.Open := -1;
  mCode := '';
  mInside := False;
  for mIndex := mPlace.FirstLine + 1 to ALine do
  begin
    mCode := StripComments(ALines[mIndex], mState);
    mInside := mScan.Open >= 0;
    mScan.Feed(mCode, mIndex);
  end;
  Result := (mInside or mScan.Edge) and (mCode <> '') and (mScan.Edge or not IsBareKeyword(mCode));
end;

class function TAtlasRunTo.CodeLine(const AText: string; ALine: Integer): Boolean;
begin
  Result := CodeLine(TAtlasLineAnchors.Lines(AText), TAtlasMethodToggle.Places(AText), ALine);
end;

class function TAtlasRunTo.CodeWords(const ALines: TArray<string>; AFirst, ALast: Integer): TArray<TArray<string>>;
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

class function TAtlasRunTo.SamePlace(const AFileA: string; ALineA: Integer; const AFileB: string;
  ALineB: Integer): Boolean;
begin
  Result := TPathKeys.Same(AFileA, AFileB) and (ALineA = ALineB);
end;

class function TAtlasRunTo.ToDisable(const AStates: TAtlasBreakpointStates; const AFileName: string;
  ALine: Integer): TAtlasBreakpointStates;
var
  mState: TAtlasBreakpointState;
begin
  Result := nil;
  for mState in AStates do
  begin
    if mState.Enabled and not SamePlace(mState.FileName, mState.Line, AFileName, ALine) then
    begin
      Result := Result + [mState];
    end;
  end;
end;

class function TAtlasRunTo.Without(const AStates, ADone: TAtlasBreakpointStates): TAtlasBreakpointStates;
var
  mState, mDone: TAtlasBreakpointState;
  mFound: Boolean;
begin
  Result := nil;
  for mState in AStates do
  begin
    mFound := False;
    for mDone in ADone do
    begin
      mFound := mFound or SamePlace(mState.FileName, mState.Line, mDone.FileName, mDone.Line);
    end;
    if not mFound then
    begin
      Result := Result + [mState];
    end;
  end;
end;

function StateJson(const AState: TAtlasBreakpointState): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AState.FileName);
  Result.AddPair('line', TJSONNumber.Create(AState.Line + 1));
  Result.AddPair('enabled', TJSONBool.Create(AState.Enabled));
end;

class function TAtlasRunTo.ToJson(const AState: TAtlasRunToState): string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mState: TAtlasBreakpointState;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('file', AState.FileName);
    mRoot.AddPair('line', TJSONNumber.Create(AState.Line + 1));
    mRoot.AddPair('created', TJSONBool.Create(AState.Created));
    mList := TJSONArray.Create;
    mRoot.AddPair('changed', mList);
    for mState in AState.Changed do
    begin
      mList.AddElement(StateJson(mState));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

/// <summary>Einträge von „changed“ in ARoot.</summary>
function ReadChanged(ARoot: TJSONObject): TAtlasBreakpointStates;
var
  mList: TJSONArray;
  mObject: TJSONObject;
  mIndex: Integer;
begin
  Result := nil;
  mList := TJsonRead.Items(ARoot, 'changed');
  if mList = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mList.Count - 1 do
  begin
    mObject := TJsonRead.AsObject(mList.Items[mIndex]);
    if (mObject <> nil) and (TJsonRead.Text(mObject, 'file') <> '') then
    begin
      Result := Result + [TAtlasBreakpointState.Create(TJsonRead.Text(mObject, 'file'),
        Max(0, TJsonRead.IntOr(mObject, 'line', 1) - 1), TJsonRead.FlagOr(mObject, 'enabled', True))];
    end;
  end;
end;

class function TAtlasRunTo.Parse(const AJson: string; out AState: TAtlasRunToState): Boolean;
var
  mValue: TJSONValue;
  mRoot: TJSONObject;
begin
  AState := Default(TAtlasRunToState);
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    mRoot := TJsonRead.AsObject(mValue);
    Result := (mRoot <> nil) and (TJsonRead.IntOr(mRoot, 'format', 0) = cFormat);
    if Result then
    begin
      AState.FileName := TJsonRead.Text(mRoot, 'file');
      AState.Line := Max(0, TJsonRead.IntOr(mRoot, 'line', 1) - 1);
      AState.Created := TJsonRead.FlagOr(mRoot, 'created', False);
      AState.Changed := ReadChanged(mRoot);
      Result := AState.Active;
    end;
  finally
    mValue.Free;
  end;
end;

{ TAtlasRunToCode }

constructor TAtlasRunToCode.Create(const AText: string);
begin
  inherited Create;
  FLines := TAtlasLineAnchors.Lines(AText);
  FPlaces := TAtlasMethodToggle.Places(AText);
end;

function TAtlasRunToCode.IsCode(ALine: Integer): Boolean;
begin
  Result := TAtlasRunTo.CodeLine(FLines, FPlaces, ALine);
end;

end.
