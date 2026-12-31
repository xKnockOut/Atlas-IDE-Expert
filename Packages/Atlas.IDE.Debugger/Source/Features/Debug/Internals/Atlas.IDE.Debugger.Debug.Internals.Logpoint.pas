/// <summary>Logpunkte ohne IDE: Vorlage zerlegen, Haltepunkt planen und Meldungen zusammenführen.</summary>
/// <remarks>
/// Logpunkte (#583), ohne IDE: Ein Logpunkt ist ein Haltepunkt der IDE ohne
/// Anhalten, der einen Text ins Ereignisprotokoll schreibt.
/// - TAtlasLogpoints.Parse zerlegt den Text mit Platzhaltern:
///   „Kunde {Kunde.Name}, Summe {Summe:0.00}“; „{{“ und „}}“ stehen für
///   geschweifte Klammern, die Formatangabe folgt dem letzten „:“ außerhalb
///   von Klammern und Anführungszeichen. Eine fehlende Klammer ist ein Fehler
///   mit Stelle.
/// - TAtlasLogpoints.Build übersetzt in die Eigenschaften des Haltepunkts
///   (vorher geprüft: ein Haltepunkt der IDE wertet genau einen Ausdruck aus
///   und schreibt ihn hinter die Meldung ins Ereignisprotokoll):
///   ohne Platzhalter nur die Meldung; mit genau einem Platzhalter ohne
///   Formatangabe wertet die IDE ihn aus (jeder Typ), Atlas setzt den Wert an
///   die Stelle von „{0}“ in der Meldung; sonst setzt ein Pascal-Ausdruck die
///   Teile zusammen (d = IntToStr, x = IntToHex, Muster mit 0 oder # =
///   FormatFloat, sonst Format), Platzhalter ohne Angabe gehen unverändert ein
///   und müssen Strings sein.
/// - TAtlasLogpoints.TemplateOf gewinnt den Text aus Meldung und Ausdruck eines
///   Haltepunkts zurück.
/// - TAtlasLogpointMerger führt im Ereignisprotokoll Meldung und Wert zu einer
///   Zeile der Art Logpunkt zusammen.
/// Die Meldung endet mit dem Ort („· Datei.pas:12“), damit das Protokoll zur
/// Zeile springt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.Logpoint;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint;

type
  /// <summary>Vorlage lesen und Haltepunkt planen.</summary>
  TAtlasLogpoints = class
  public
    /// <summary>Text eines Logpunkts mit Platzhaltern {Ausdruck} bzw. {Ausdruck:Format}.</summary>
    class function Parse(const AText: string): TAtlasLogpointTemplate; static;
    /// <summary>Eigenschaften des Haltepunkts zu ATemplate; APlace z. B. "Unit1.pas:12".</summary>
    class function Build(const ATemplate: TAtlasLogpointTemplate; const APrefix, APlace, ACondition: string;
      APassCount: Integer): TAtlasLogpointPlan; static;
    /// <summary>Text der Vorlage aus Meldung und Ausdruck eines Haltepunkts, Gegenstück zu Build.</summary>
    class function TemplateOf(const AMessage, AExpression, APrefix: string): string; static;
    /// <summary>Ort für Meldung und Titel zu ALine (0-basiert): "Unit1.pas:12".</summary>
    class function PlaceOf(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Bedingung ohne geschweifte Klammern: "{Summe} > 1000" wird "Summe > 1000".</summary>
    class function ConditionOf(const AText: string): string; static;
    /// <summary>Pascal-Stringliteral zu AText.</summary>
    class function Quoted(const AText: string): string; static;
  end;

  /// <inheritdoc/>
  TAtlasLogpointMerger = class(TInterfacedObject, IAtlasLogpointMerger)
  private
    FPrefix: string;
    FPending: string;
  public
    /// <summary>Führt Meldungen mit dem Präfix APrefix zusammen.</summary>
    constructor Create(const APrefix: string);
    /// <inheritdoc/>
    function Feed(const AText: string; out AOutput: string; out AIsLogpoint: Boolean): Boolean;
    /// <summary>Wert aus einer Ausdruckszeile der IDE: alles nach „Ausdruck:“ bzw. „Ausdruck =“, ohne
    /// Anführungszeichen eines Strings.</summary>
    class function ValueOf(const ALine: string): string; static;
    /// <inheritdoc/>
    function Pending: Boolean;
    /// <inheritdoc/>
    function Prefix: string;
  end;

implementation

uses
  System.StrUtils;

const
  /// <summary>Trenner zwischen Ausdruck und Wert in der Ausdruckszeile der IDE.</summary>
  cEqualsMark = ' = ';
  cColonMark = ': ';
  /// <summary>Formatangaben mit eigener Umwandlung, Stellen in IndexText.</summary>
  cPlainFormats: array[0..3] of string = ('', 's', 'd', 'x');
  cFormatNone = 0;
  cFormatString = 1;
  cFormatDecimal = 2;
  cFormatHex = 3;

/// <summary>Tiefe der Klammern außerhalb von Anführungszeichen nach dem Zeichen AChar.</summary>
procedure Track(AChar: Char; var ADepth: Integer; var AQuoted: Boolean);
begin
  if AChar = '''' then
  begin
    AQuoted := not AQuoted;
  end
  else if AQuoted then
  begin
    Exit;
  end
  else if CharInSet(AChar, ['(', '[']) then
  begin
    Inc(ADepth);
  end
  else if CharInSet(AChar, [')', ']']) then
  begin
    Dec(ADepth);
  end;
end;

/// <summary>Stelle des letzten „:“ außerhalb von Klammern und Anführungszeichen; 0 ohne.</summary>
function LastFormatColon(const AInner: string): Integer;
var
  mIndex, mDepth: Integer;
  mQuoted: Boolean;
begin
  mDepth := 0;
  mQuoted := False;
  Result := 0;
  for mIndex := 1 to Length(AInner) do
  begin
    Track(AInner[mIndex], mDepth, mQuoted);
    if (AInner[mIndex] = ':') and not mQuoted and (mDepth = 0) then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Formatangabe hinter dem letzten „:“ außerhalb von Klammern und Anführungszeichen abtrennen.</summary>
procedure SplitFormat(const AInner: string; out AExpression, AFormat: string);
var
  mSplit: Integer;
begin
  mSplit := LastFormatColon(AInner);
  // ":=" ist eine Zuweisung, keine Formatangabe.
  if (mSplit > 0) and (mSplit < Length(AInner)) and (AInner[mSplit + 1] = '=') then
  begin
    mSplit := 0;
  end;
  if mSplit = 0 then
  begin
    AExpression := Trim(AInner);
    AFormat := '';
  end
  else
  begin
    AExpression := Trim(Copy(AInner, 1, mSplit - 1));
    AFormat := Trim(Copy(AInner, mSplit + 1, MaxInt));
  end;
end;

procedure AddPart(var AParts: TArray<TAtlasLogpointPart>; AKind: TAtlasLogpointPartKind;
  const AText, AFormat: string);
var
  mPart: TAtlasLogpointPart;
begin
  // Aufeinanderfolgender Text wird eins.
  if (AKind = TAtlasLogpointPartKind.Text) and (Length(AParts) > 0) and
    (AParts[High(AParts)].Kind = TAtlasLogpointPartKind.Text) then
  begin
    AParts[High(AParts)].Text := AParts[High(AParts)].Text + AText;
    Exit;
  end;
  mPart.Kind := AKind;
  mPart.Text := AText;
  mPart.Format := AFormat;
  AParts := AParts + [mPart];
end;

function Fail(var ATemplate: TAtlasLogpointTemplate; AError: TAtlasLogpointError;
  APos: Integer): TAtlasLogpointTemplate;
begin
  ATemplate.Error := AError;
  ATemplate.ErrorPos := APos;
  Result := ATemplate;
end;

/// <summary>Steht an AIndex zweimal AChar („{{“ oder „}}“)?</summary>
function Doubled(const AText: string; AIndex: Integer; AChar: Char): Boolean;
begin
  Result := (AText[AIndex] = AChar) and (AIndex < Length(AText)) and (AText[AIndex + 1] = AChar);
end;

/// <summary>Bisherigen Text als Teil anfügen und leeren.</summary>
procedure FlushText(var AParts: TArray<TAtlasLogpointPart>; AText: TStringBuilder);
begin
  if AText.Length > 0 then
  begin
    AddPart(AParts, TAtlasLogpointPartKind.Text, AText.ToString, '');
    AText.Clear;
  end;
end;

/// <summary>Platzhalter ab AIndex („{“) lesen; AIndex steht danach hinter „}“. False mit Fehler in ATemplate.</summary>
function ReadPlaceholder(const AText: string; var AIndex: Integer; var ATemplate: TAtlasLogpointTemplate): Boolean;
var
  mClose: Integer;
  mExpression, mFormat: string;
begin
  mClose := Pos('}', AText, AIndex + 1);
  if mClose = 0 then
  begin
    Fail(ATemplate, TAtlasLogpointError.MissingClose, AIndex);
    Exit(False);
  end;
  SplitFormat(Copy(AText, AIndex + 1, mClose - AIndex - 1), mExpression, mFormat);
  if mExpression = '' then
  begin
    Fail(ATemplate, TAtlasLogpointError.EmptyPlaceholder, AIndex);
    Exit(False);
  end;
  AddPart(ATemplate.Parts, TAtlasLogpointPartKind.Expression, mExpression, mFormat);
  AIndex := mClose + 1;
  Result := True;
end;

/// <summary>Ausdruck AExpression nach Formatangabe AFormat als String.</summary>
function Converted(const AExpression, AFormat: string): string;
begin
  case IndexText(AFormat, cPlainFormats) of
    cFormatNone, cFormatString:
      Result := '(' + AExpression + ')';
    cFormatDecimal:
      Result := 'IntToStr(' + AExpression + ')';
    cFormatHex:
      Result := 'IntToHex(' + AExpression + ')';
  else
    if (Pos('0', AFormat) > 0) or (Pos('#', AFormat) > 0) then
    begin
      Result := 'FormatFloat(' + TAtlasLogpoints.Quoted(AFormat) + ', ' + AExpression + ')';
    end
    else
    begin
      Result := 'Format(' + TAtlasLogpoints.Quoted('%' + AFormat) + ', [' + AExpression + '])';
    end;
  end;
end;

/// <summary>Text der Meldung: Textteile, Platzhalter als „{0}“; AExpression bekommt den (letzten) Ausdruck.</summary>
function MessageText(const AParts: TArray<TAtlasLogpointPart>; out AExpression: string): string;
var
  mPart: TAtlasLogpointPart;
  mText: TStringBuilder;
begin
  AExpression := '';
  mText := TStringBuilder.Create;
  try
    for mPart in AParts do
    begin
      if mPart.Kind = TAtlasLogpointPartKind.Text then
      begin
        mText.Append(mPart.Text);
      end
      else
      begin
        mText.Append(TAtlasLogpointPlan.cValueMark);
        AExpression := mPart.Text;
      end;
    end;
    Result := mText.ToString;
  finally
    mText.Free;
  end;
end;

/// <summary>Pascal-Ausdruck, der alle Teile zu einem String zusammensetzt.</summary>
function Concatenated(const AParts: TArray<TAtlasLogpointPart>): string;
var
  mPart: TAtlasLogpointPart;
  mPieces: TArray<string>;
begin
  mPieces := nil;
  for mPart in AParts do
  begin
    if mPart.Kind = TAtlasLogpointPartKind.Text then
    begin
      mPieces := mPieces + [TAtlasLogpoints.Quoted(mPart.Text)];
    end
    else
    begin
      mPieces := mPieces + [Converted(mPart.Text, mPart.Format)];
    end;
  end;
  Result := string.Join(' + ', mPieces);
end;

{ TAtlasLogpoints }

class function TAtlasLogpoints.Parse(const AText: string): TAtlasLogpointTemplate;
var
  mIndex: Integer;
  mText: TStringBuilder;
begin
  Result := Default(TAtlasLogpointTemplate);
  mText := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      if Doubled(AText, mIndex, '{') or Doubled(AText, mIndex, '}') then
      begin
        mText.Append(AText[mIndex]);
        Inc(mIndex, 2);
      end
      else if AText[mIndex] = '}' then
      begin
        Exit(Fail(Result, TAtlasLogpointError.StrayClose, mIndex));
      end
      else if AText[mIndex] = '{' then
      begin
        FlushText(Result.Parts, mText);
        if not ReadPlaceholder(AText, mIndex, Result) then
        begin
          Exit;
        end;
      end
      else
      begin
        mText.Append(AText[mIndex]);
        Inc(mIndex);
      end;
    end;
    FlushText(Result.Parts, mText);
  finally
    mText.Free;
  end;
end;

class function TAtlasLogpoints.ConditionOf(const AText: string): string;
begin
  Result := Trim(AText.Replace('{', '').Replace('}', ''));
end;

class function TAtlasLogpoints.Build(const ATemplate: TAtlasLogpointTemplate; const APrefix, APlace,
  ACondition: string; APassCount: Integer): TAtlasLogpointPlan;
var
  mText, mPlace: string;
begin
  Result := Default(TAtlasLogpointPlan);
  Result.Condition := ConditionOf(ACondition);
  Result.PassCount := APassCount;
  if Result.PassCount < 0 then
  begin
    Result.PassCount := 0;
  end;
  mPlace := '';
  if APlace <> '' then
  begin
    mPlace := TAtlasLogpointPlan.cPlaceMark + APlace;
  end;
  if (Length(ATemplate.Expressions) = 0) or ATemplate.SingleRaw then
  begin
    // Ohne Platzhalter nur Text; mit einem wertet die IDE aus und kennt jeden Typ, Atlas setzt den Wert an „{0}“.
    mText := MessageText(ATemplate.Parts, Result.EvalExpression);
    Result.LogMessage := Trim(APrefix + ' ' + mText) + mPlace;
  end
  else
  begin
    Result.EvalExpression := Concatenated(ATemplate.Parts);
    Result.LogMessage := Trim(APrefix + ' ' + TAtlasLogpointPlan.cValueMark) + mPlace;
  end;
end;

class function TAtlasLogpoints.Quoted(const AText: string): string;
begin
  Result := '''' + AText.Replace('''', '''''') + '''';
end;

/// <summary>Text des Logpunkts als Text der Vorlage: Klammern verdoppelt.</summary>
function Escaped(const AText: string): string;
begin
  Result := AText.Replace('{', '{{').Replace('}', '}}');
end;

class function TAtlasLogpoints.TemplateOf(const AMessage, AExpression, APrefix: string): string;
var
  mText: string;
  mAt: Integer;
begin
  mText := Trim(AMessage);
  if (APrefix <> '') and mText.StartsWith(APrefix, True) then
  begin
    mText := TrimLeft(Copy(mText, Length(APrefix) + 1, MaxInt));
  end;
  mAt := mText.LastIndexOf(TAtlasLogpointPlan.cPlaceMark);
  if mAt >= 0 then
  begin
    mText := Copy(mText, 1, mAt);
  end;
  mAt := Pos(TAtlasLogpointPlan.cValueMark, mText);
  if (AExpression = '') or (mAt = 0) then
  begin
    Exit(Escaped(mText));
  end;
  // Ein Platzhalter ohne Angabe wertet denselben Ausdruck aus, auch einen zusammengesetzten.
  Result := Escaped(Copy(mText, 1, mAt - 1)) + '{' + AExpression + '}' +
    Escaped(Copy(mText, mAt + Length(TAtlasLogpointPlan.cValueMark), MaxInt));
end;

class function TAtlasLogpoints.PlaceOf(const AFileName: string; ALine: Integer): string;
begin
  Result := ExtractFileName(AFileName) + ':' + IntToStr(ALine + 1);
end;

{ TAtlasLogpointMerger }

constructor TAtlasLogpointMerger.Create(const APrefix: string);
begin
  inherited Create;
  FPrefix := Trim(APrefix);
end;

function TAtlasLogpointMerger.Feed(const AText: string; out AOutput: string; out AIsLogpoint: Boolean): Boolean;
var
  mText: string;
begin
  AOutput := '';
  mText := Trim(AText);
  if FPending <> '' then
  begin
    // Die Zeile nach einer Meldung mit „{0}“ ist ihr Wert.
    AIsLogpoint := True;
    AOutput := FPending.Replace(TAtlasLogpointPlan.cValueMark, ValueOf(mText));
    FPending := '';
    Exit(True);
  end;
  AIsLogpoint := (FPrefix <> '') and mText.StartsWith(FPrefix, True);
  if not AIsLogpoint then
  begin
    Exit(False);
  end;
  if Pos(TAtlasLogpointPlan.cValueMark, mText) > 0 then
  begin
    FPending := mText;
    Exit(False);
  end;
  AOutput := mText;
  Result := True;
end;

/// <summary>Stelle hinter dem ersten Trennzeichen zwischen Ausdruck und Wert, das weder in einem Text noch in
/// Klammern steht; 1 ohne.</summary>
function ValueStart(const ALine: string): Integer;
var
  mIndex, mDepth: Integer;
  mQuoted: Boolean;
  mMark: string;
begin
  mDepth := 0;
  mQuoted := False;
  for mIndex := 1 to Length(ALine) do
  begin
    Track(ALine[mIndex], mDepth, mQuoted);
    if not mQuoted and (mDepth = 0) then
    begin
      for mMark in TArray<string>.Create(cColonMark, cEqualsMark) do
      begin
        if Copy(ALine, mIndex, Length(mMark)) = mMark then
        begin
          Exit(mIndex + Length(mMark));
        end;
      end;
    end;
  end;
  Result := 1;
end;

class function TAtlasLogpointMerger.ValueOf(const ALine: string): string;
begin
  Result := Trim(ALine);
  Result := Trim(Copy(Result, ValueStart(Result), MaxInt));
  if (Length(Result) >= 2) and (Result[1] = '''') and (Result[Length(Result)] = '''') then
  begin
    Result := Copy(Result, 2, Length(Result) - 2).Replace('''''', '''');
  end;
end;

function TAtlasLogpointMerger.Pending: Boolean;
begin
  Result := FPending <> '';
end;

function TAtlasLogpointMerger.Prefix: string;
begin
  Result := FPrefix;
end;

end.
