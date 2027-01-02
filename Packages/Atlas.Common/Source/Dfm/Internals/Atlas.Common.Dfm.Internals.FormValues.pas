/// <summary>Werte einer Formulardatei vergleichen und lesbar anzeigen: Zahlen nach Wert, Texte ohne #nnn, Listen je
/// Zeile, Binärdaten nach Größe (#2583).</summary>
/// <remarks>
/// Werte einer Formulardatei (.dfm/.fmx) für den Formularvergleich (#2583), so wie sie in der Datei stehen.
///
/// - Vergleichen (Same, TDfmComparableValue): Umbrüche und Einrückung zählen nicht, Texte gelten nach ihrem Inhalt
///   ('L'#246'schen' ist 'Löschen'). Gleitkommawerte gelten nach ihrem
///   Wert: Delphi schreibt sie in Text mit 16 gültigen Stellen und bis zu 18 Nachkommastellen, der binäre Stand trägt
///   den vollen Wert. Ganzzahlen bleiben Text, weil ein Int64 nicht in einen Double passt.
/// - Anzeigen (DisplayText): aufeinanderfolgende Literale, Zeichencodes und Fortsetzungen mit + werden ein Literal in
///   Hochkommas ('L'#246'schen' wird 'Löschen'). Unsichtbare Zeichen bleiben Codes (#13#10, #160), damit sie zu sehen
///   sind. In Listen steht jeder Eintrag in einer Zeile ohne Einrückung.</remarks>
unit Atlas.Common.Dfm.Internals.FormValues;

interface

type
  /// <summary>Wert, einmal zum Vergleichen aufbereitet: für Suchen, die denselben Wert oft vergleichen.</summary>
  TDfmComparableValue = record
  private
    /// <summary>Wert ohne Umbrüche und Einrückung, jeder Text darin als ein Literal.</summary>
    FText: string;
    /// <summary>Ist FText eine Zahl, dann ihr Wert.</summary>
    FNumber: Double;
    /// <summary>Lässt sich FText als Zahl lesen?</summary>
    FIsNumber: Boolean;
    /// <summary>Steht in FText ein Dezimalpunkt?</summary>
    FHasPoint: Boolean;
  public
    /// <summary>Bereitet AValue auf.</summary>
    class function Make(const AValue: string): TDfmComparableValue; static;
    /// <summary>Gleicher Text oder gleicher Gleitkommawert?</summary>
    function SameAs(const AOther: TDfmComparableValue): Boolean;
  end;

  /// <summary>Art, Vergleich und Anzeige der Werte einer Formulardatei.</summary>
  TDfmFormValue = class
  public const
    /// <summary>Zeilenumbruch in angezeigten Listen, wie in Formulardateien.</summary>
    cLineBreak = #13#10;
  public
    /// <summary>Binärdaten ({..})?</summary>
    class function IsData(const AValue: string): Boolean; static;
    /// <summary>Kollektion (&lt;item .. end&gt;)?</summary>
    class function IsCollection(const AValue: string): Boolean; static;
    /// <summary>Größe der Binärdaten AValue ({..}) in Bytes.</summary>
    class function DataSize(const AValue: string): Integer; static;
    /// <summary>Bedeuten beide Schreibweisen denselben Wert?</summary>
    class function Same(const AOld, ANew: string): Boolean; static;
    /// <summary>AValue zum Lesen: Texte als ein Literal in Hochkommas mit lesbaren Zeichen, Listen je Eintrag eine
    /// Zeile, Binärdaten als Größe in Bytes ({16}).</summary>
    class function DisplayText(const AValue: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Leerraum in Formulardateien.</summary>
  cBlanks: TSysCharSet = [' ', #9, #10, #13];
  /// <summary>Beginn eines Texts: Hochkomma oder Zeichencode.</summary>
  cLiteralStarts: TSysCharSet = ['''', '#'];
  /// <summary>Halber Abstand zweier Zahlen mit 16 gültigen Stellen, bezogen auf den Wert, samt Rundung des
  /// Double.</summary>
  cRelativeStep = 7E-16;
  /// <summary>Halber Abstand zweier Zahlen mit 18 Nachkommastellen, samt Rundung.</summary>
  cAbsoluteStep = 6E-19;

/// <summary>Setzt AIndex hinter den Leerraum ab AIndex; True, wenn darin ein Zeilenumbruch steht.</summary>
function SkipBlanks(const AText: string; var AIndex: Integer): Boolean;
begin
  Result := False;
  while (AIndex <= Length(AText)) and CharInSet(AText[AIndex], cBlanks) do
  begin
    Result := Result or (AText[AIndex] = #10);
    Inc(AIndex);
  end;
end;

/// <summary>Liest den Text in Hochkommas ab AIndex nach ATarget; zwei Hochkommas darin sind eins.</summary>
procedure ReadQuoted(const AText: string; var AIndex: Integer; ATarget: TStringBuilder);
begin
  Inc(AIndex);
  while AIndex <= Length(AText) do
  begin
    if AText[AIndex] = '''' then
    begin
      Inc(AIndex);
      if (AIndex > Length(AText)) or (AText[AIndex] <> '''') then
      begin
        Exit;
      end;
    end;
    ATarget.Append(AText[AIndex]);
    Inc(AIndex);
  end;
end;

/// <summary>Liest den Zeichencode (#246 bzw. #$F6) ab AIndex nach ATarget.</summary>
procedure ReadCharCode(const AText: string; var AIndex: Integer; ATarget: TStringBuilder);
var
  mStart: Integer;
begin
  Inc(AIndex);
  mStart := AIndex;
  while (AIndex <= Length(AText)) and CharInSet(AText[AIndex], ['0'..'9', 'A'..'F', 'a'..'f', '$']) do
  begin
    Inc(AIndex);
  end;
  ATarget.Append(Char(Word(StrToIntDef(Copy(AText, mStart, AIndex - mStart), Ord('?')))));
end;

/// <summary>Inhalt der Literale und Zeichencodes ab AIndex, auch über Fortsetzungen mit + hinweg.</summary>
function ReadLiteral(const AText: string; var AIndex: Integer): string;
var
  mTarget: TStringBuilder;
  mEnd: Integer;
  mContinued: Boolean;
begin
  mTarget := TStringBuilder.Create;
  try
    repeat
      while (AIndex <= Length(AText)) and CharInSet(AText[AIndex], cLiteralStarts) do
      begin
        if AText[AIndex] = '''' then
        begin
          ReadQuoted(AText, AIndex, mTarget);
        end
        else
        begin
          ReadCharCode(AText, AIndex, mTarget);
        end;
      end;
      mEnd := AIndex;
      SkipBlanks(AText, AIndex);
      mContinued := (AIndex <= Length(AText)) and (AText[AIndex] = '+');
      if mContinued then
      begin
        Inc(AIndex);
        SkipBlanks(AText, AIndex);
      end;
    until not mContinued;
    // Der Leerraum hinter dem letzten Literal trennt es vom nächsten Eintrag.
    AIndex := mEnd;
    Result := mTarget.ToString;
  finally
    mTarget.Free;
  end;
end;

/// <summary>Ist AChar zu sehen? Steuerzeichen, feste und schmale Leerzeichen und Zeichen ohne Breite nicht.</summary>
function IsVisible(AChar: Char): Boolean;
begin
  case Ord(AChar) of
    0..31, 127..160, 173, $2000..$200F, $2028..$202F, $205F..$206F, $FEFF:
      Result := False;
  else
    Result := True;
  end;
end;

/// <summary>AText als ein Literal in Hochkommas; unsichtbare Zeichen als Code.</summary>
function Quoted(const AText: string): string;
var
  mTarget: TStringBuilder;
  mChar: Char;
  mOpen: Boolean;
begin
  if AText = '' then
  begin
    Exit('''''');
  end;
  mTarget := TStringBuilder.Create;
  try
    mOpen := False;
    for mChar in AText do
    begin
      if IsVisible(mChar) <> mOpen then
      begin
        mTarget.Append('''');
        mOpen := not mOpen;
      end;
      if not mOpen then
      begin
        mTarget.Append('#').Append(IntToStr(Ord(mChar)));
      end
      else if mChar = '''' then
      begin
        mTarget.Append('''''');
      end
      else
      begin
        mTarget.Append(mChar);
      end;
    end;
    if mOpen then
    begin
      mTarget.Append('''');
    end;
    Result := mTarget.ToString;
  finally
    mTarget.Free;
  end;
end;

/// <summary>AValue in einer Schreibweise zum Vergleichen: Leerraum zwischen den Teilen wird zu einem Leerzeichen, in
/// Binärdaten entfällt er; Literale samt Zeichencodes und Fortsetzungen werden ein Literal.</summary>
function Normalized(const AValue: string): string;
var
  mTarget: TStringBuilder;
  mIndex: Integer;
  mSpace, mData: Boolean;
begin
  mData := TDfmFormValue.IsData(AValue);
  // Bilder sind viele Kilobyte lang: in einen Puffer schreiben statt Zeichen anzuhängen.
  mTarget := TStringBuilder.Create(Length(AValue) + 1);
  try
    mSpace := False;
    mIndex := 1;
    while mIndex <= Length(AValue) do
    begin
      if CharInSet(AValue[mIndex], cBlanks) then
      begin
        mSpace := not mData;
        Inc(mIndex);
        Continue;
      end;
      if mSpace and (mTarget.Length > 0) then
      begin
        mTarget.Append(' ');
      end;
      mSpace := False;
      if CharInSet(AValue[mIndex], cLiteralStarts) then
      begin
        mTarget.Append(Quoted(ReadLiteral(AValue, mIndex)));
      end
      else
      begin
        mTarget.Append(AValue[mIndex]);
        Inc(mIndex);
      end;
    end;
    Result := mTarget.ToString;
  finally
    mTarget.Free;
  end;
end;

{ TDfmComparableValue }

class function TDfmComparableValue.Make(const AValue: string): TDfmComparableValue;
begin
  Result := Default(TDfmComparableValue);
  Result.FText := Normalized(AValue);
  if (Result.FText <> '') and CharInSet(Result.FText[1], ['0'..'9', '-']) then
  begin
    Result.FHasPoint := Result.FText.Contains('.');
    Result.FIsNumber := TryStrToFloat(Result.FText, Result.FNumber, TFormatSettings.Invariant);
  end;
end;

function TDfmComparableValue.SameAs(const AOther: TDfmComparableValue): Boolean;
var
  mStep: Double;
begin
  Result := FText = AOther.FText;
  // Zwei Ganzzahlen vergleicht der Text: Ein Int64 verliert als Double seine letzten Stellen.
  if not Result and FIsNumber and AOther.FIsNumber and (FHasPoint or AOther.FHasPoint) then
  begin
    mStep := Abs(FNumber) * cRelativeStep;
    if mStep < cAbsoluteStep then
    begin
      mStep := cAbsoluteStep;
    end;
    Result := Abs(FNumber - AOther.FNumber) <= mStep;
  end;
end;

{ TDfmFormValue }

class function TDfmFormValue.IsData(const AValue: string): Boolean;
begin
  Result := (AValue <> '') and (AValue[1] = '{');
end;

class function TDfmFormValue.IsCollection(const AValue: string): Boolean;
begin
  Result := (AValue <> '') and (AValue[1] = '<');
end;

class function TDfmFormValue.DataSize(const AValue: string): Integer;
begin
  Result := (Length(Normalized(AValue)) - 2) div 2;
end;

class function TDfmFormValue.Same(const AOld, ANew: string): Boolean;
begin
  Result := (AOld = ANew) or TDfmComparableValue.Make(AOld).SameAs(TDfmComparableValue.Make(ANew));
end;

class function TDfmFormValue.DisplayText(const AValue: string): string;
var
  mTarget: TStringBuilder;
  mIndex: Integer;
  mList: Boolean;
begin
  if IsData(AValue) then
  begin
    Exit('{' + IntToStr(DataSize(AValue)) + '}');
  end;
  mList := (AValue <> '') and (AValue[1] = '(');
  mTarget := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AValue) do
    begin
      if CharInSet(AValue[mIndex], cLiteralStarts) then
      begin
        mTarget.Append(Quoted(ReadLiteral(AValue, mIndex)));
      end
      else if not CharInSet(AValue[mIndex], cBlanks) then
      begin
        mTarget.Append(AValue[mIndex]);
        Inc(mIndex);
      end
      else if SkipBlanks(AValue, mIndex) and mList then
      begin
        mTarget.Append(cLineBreak);
      end
      else
      begin
        mTarget.Append(' ');
      end;
    end;
    Result := mTarget.ToString;
  finally
    mTarget.Free;
  end;
end;

end.
