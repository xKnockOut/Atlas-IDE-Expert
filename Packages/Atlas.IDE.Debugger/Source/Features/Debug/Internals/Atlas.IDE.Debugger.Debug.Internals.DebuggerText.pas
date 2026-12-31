/// <summary>Zeichenketten in Delphi-Schreibweise, wie der Debugger sie in Werten liefert.</summary>
/// <remarks>
/// Eine Zeichenkette besteht aus Teilen in Hochkommas ('It''s') und Zeichen als Zahl (#13, #$D) ohne Zwischenraum:
/// 'Zeile 1'#13#10'Zeile 2'. Was dahinter steht, etwa „...“ bei gekürzten Texten oder ein Zusatz des Debuggers, gehört
/// nicht dazu; der Aufrufer entscheidet, was damit geschieht. Gemeinsame Grundlage für das Anhalten bei Datenzugriff
/// (#870) und die Datenmenge als Tabelle (#3024).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.DebuggerText;

interface

type
  /// <summary>Liest Zeichenketten aus Werten des Debuggers.</summary>
  TAtlasDebuggerText = class
  public
    /// <summary>Beginnt AValue (ohne Leerraum am Rand) mit einer Zeichenkette? AText ist ihr Inhalt, ARest der Text
    /// dahinter. False ohne Zeichenkette oder wenn sie nicht zu Ende geht bzw. eine Zahl ungültig ist; beide Texte
    /// sind dann leer.</summary>
    class function Read(const AValue: string; out AText, ARest: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Liest #n bzw. #$n ab AIndex nach AResult; AIndex steht danach hinter der Zahl. False bei ungültiger Zahl.
/// </summary>
function ReadChar(const AValue: string; var AIndex: Integer; AResult: TStringBuilder): Boolean;
var
  mStart, mCode: Integer;
begin
  Inc(AIndex);
  mStart := AIndex;
  if (AIndex <= Length(AValue)) and (AValue[AIndex] = '$') then
  begin
    Inc(AIndex);
    while (AIndex <= Length(AValue)) and CharInSet(AValue[AIndex], ['0'..'9', 'a'..'f', 'A'..'F']) do
    begin
      Inc(AIndex);
    end;
  end
  else
  begin
    while (AIndex <= Length(AValue)) and CharInSet(AValue[AIndex], ['0'..'9']) do
    begin
      Inc(AIndex);
    end;
  end;
  Result := TryStrToInt(Copy(AValue, mStart, AIndex - mStart), mCode) and (mCode >= 0) and (mCode <= $FFFF);
  if Result then
  begin
    AResult.Append(Char(mCode));
  end;
end;

/// <summary>Liest den Teil in Hochkommas ab AIndex nach AResult; AIndex steht danach hinter dem schließenden. False,
/// wenn es fehlt.</summary>
function ReadQuoted(const AValue: string; var AIndex: Integer; AResult: TStringBuilder): Boolean;
begin
  Inc(AIndex);
  while AIndex <= Length(AValue) do
  begin
    if AValue[AIndex] <> '''' then
    begin
      AResult.Append(AValue[AIndex]);
    end
    else if (AIndex < Length(AValue)) and (AValue[AIndex + 1] = '''') then
    begin
      AResult.Append('''');
      Inc(AIndex);
    end
    else
    begin
      Inc(AIndex);
      Exit(True);
    end;
    Inc(AIndex);
  end;
  Result := False;
end;

{ TAtlasDebuggerText }

class function TAtlasDebuggerText.Read(const AValue: string; out AText, ARest: string): Boolean;
var
  mValue: string;
  mIndex: Integer;
  mText: TStringBuilder;
begin
  mValue := Trim(AValue);
  AText := '';
  ARest := '';
  Result := (mValue <> '') and CharInSet(mValue[1], ['''', '#']);
  mIndex := 1;
  mText := TStringBuilder.Create;
  try
    while Result and (mIndex <= Length(mValue)) and CharInSet(mValue[mIndex], ['''', '#']) do
    begin
      if mValue[mIndex] = '#' then
      begin
        Result := ReadChar(mValue, mIndex, mText);
      end
      else
      begin
        Result := ReadQuoted(mValue, mIndex, mText);
      end;
    end;
    if Result then
    begin
      AText := mText.ToString;
      ARest := Copy(mValue, mIndex, MaxInt);
    end;
  finally
    mText.Free;
  end;
end;

end.
