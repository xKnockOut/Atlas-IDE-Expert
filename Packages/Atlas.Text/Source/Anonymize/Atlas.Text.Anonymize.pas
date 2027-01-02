/// <summary>Anonymisiert Fehlerberichte (#108) für Server und Plugin nach denselben Regeln: gekennzeichnete Werte,
/// Pfade, Benutzer- und Rechnernamen sowie Textwerte in Einstellungen.</summary>
/// <remarks>
/// Anonymisierung für Fehlerberichte (#108), gemeinsam für Server und Plugin,
/// damit beide Teile eines Berichts dieselben Regeln haben:
/// - Gekennzeichnete Werte (Atlas.Text.LogMarks, #1478): Name zu &lt;name&gt;, Text
///   zu &lt;text&gt;, Pfad wie unten bzw. ohne erkennbaren Ort zu &lt;datei&gt; mit Endung.
/// - Pfade unter einem Arbeitsbereich werden zu &lt;ws&gt;/&lt;datei&gt; mit der Endung
///   (ohne Unterordner und Dateiname), alle anderen
///   absoluten Pfade und Datei-URIs zu &lt;pfad&gt;.
/// - Pfade mit Leerzeichen: In Anführungszeichen endet ein Pfad vor dem schließenden. Im Fließtext gehört hinter
///   einem Leerzeichen oder einer Klammer noch dazu, was bis zum nächsten Trenner ein Ordnername sein kann (bis zu
///   einem / nur, wenn der Pfad davor schon einen hat), am Ende
///   der Rest eines Dateinamens bis zur Endung und unter \Users\ der Nachname. Im Zweifel verschwindet so eher ein
///   Wort zu viel als ein Name zu wenig.
/// - Benutzer- und Rechnername als ganzes Wort zu &lt;benutzer&gt;; in Protokollzeilen zusätzlich
///   Text in Anführungszeichen zu &lt;wert&gt;.
/// - Einstellungen als JSON (AnonymizeJsonValues, #1478): Schlüssel, Zahlen und
///   Wahrheitswerte bleiben, Textwerte nur, wenn sie wie ein Schlüsselwort
///   aussehen (Regelkennung, Stufe, Aufzählungswert wie "warning" oder
///   "unused-unit", Standardkonfiguration und -plattform); Unit-Namen, Muster,
///   Adressen und Pfade werden &lt;wert&gt;.</remarks>
unit Atlas.Text.Anonymize;

interface

uses
  System.SysUtils;

type
  TTextAnonymizer = class
  public const
    cWorkspaceLabel = '<ws>';
    cPathLabel = '<pfad>';
    cUserLabel = '<benutzer>';
    cValueLabel = '<wert>';
    /// <summary>Gekennzeichneter Name (TLogMarks.Name).</summary>
    cNameLabel = '<name>';
    /// <summary>Gekennzeichneter fremder Text (TLogMarks.Text).</summary>
    cTextLabel = '<text>';
    /// <summary>Datei unter einem Arbeitsbereich oder gekennzeichneter Dateiname, gefolgt von der Endung.</summary>
    cFileLabel = '<datei>';
  public
    /// <summary>Gekennzeichnete Werte (TLogMarks) ersetzen: Name → &lt;name&gt;, Text → &lt;text&gt;, Pfad wie
    /// AnonymizePaths bzw. &lt;datei&gt; mit Endung; der übrige Text bleibt.</summary>
    class function RedactMarks(const AText: string; const ARoots: TArray<string>): string; static;
    /// <summary>Gekennzeichnete Werte wie RedactMarks, Pfade unter ARoots → &lt;ws&gt;/&lt;datei&gt; mit Endung,
    /// andere absolute Pfade und Datei-URIs → &lt;pfad&gt;, AIdentity (Einträge ab drei Zeichen) →
    /// &lt;benutzer&gt;.</summary>
    class function AnonymizePaths(const AText: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>AnonymizePaths, dann Text in Anführungszeichen → &lt;wert&gt;.</summary>
    class function AnonymizeLogLine(const ALine: string; const ARoots, AIdentity: TArray<string>): string; static;
    /// <summary>Text in "…", '…', „…“, “…”, «…», »…« → &lt;wert&gt;; ein Apostroph im Wort
    /// bleibt.</summary>
    class function ReplaceQuoted(const AText: string): string; static;
    /// <summary>Entschärft ``` in einer Zeile, die in einem Markdown-Codeblock steht.</summary>
    class function FenceSafe(const AText: string): string; static;
    /// <summary>Textwerte in AJson, die kein Schlüsselwort sind (IsKeyword), zu &lt;wert&gt;; Schlüssel, Zahlen und
    /// Wahrheitswerte bleiben. Ergebnis eingerückt mit zwei Leerzeichen; ungültiges JSON wird '{}'.</summary>
    class function AnonymizeJsonValues(const AJson: string): string; static;
    /// <summary>Sieht AValue wie ein fester Wert einer Einstellung aus: klein geschriebenes Wort mit „-“, „_“ oder
    /// „.“ (warning, unused-unit, editor.fontSize), Zahl oder Version, Debug, Release, eine Delphi-Plattform oder
    /// ein schon ersetzter Wert wie &lt;pfad&gt;?</summary>
    class function IsKeyword(const AValue: string): Boolean; static;
    /// <summary>Endung von AName mit Punkt, wenn sie wie eine Dateiendung aussieht (1 bis 8 Buchstaben oder
    /// Ziffern); sonst ''.</summary>
    class function FileExtension(const AName: string): string; static;
  end;

implementation

uses
  System.Character,
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.Chars,
  Atlas.Text.LogMarks;

const
  // Feste Werte mit Großbuchstaben, die in Einstellungen vorkommen und nichts verraten.
  cKeywords: array[0..10] of string = ('Debug', 'Release', 'Win32', 'Win64', 'Win64x', 'Linux64', 'OSX64',
    'OSXARM64', 'Android', 'Android64', 'iOSDevice64');

const
  // Zeichen, an denen ein Pfad im Fließtext endet.
  cPathEnd: TSysCharSet = [#0..' ', '"', '''', '|', '`', '(', ')', '[', ']', '{', '}', ',', ';', '<', '>', '*', '?'];
  /// <summary>Länge einer Laufwerkswurzel ("C:\").</summary>
  cDriveRootLength = 3;
  cFileScheme = 'file://';
  /// <summary>Längste Dateiendung mit Punkt (Punkt und bis zu 8 Zeichen).</summary>
  cMaxExtensionLength = 9;
  /// <summary>Kürzere Namen der Identität werden nicht ersetzt, sie stecken in zu vielen Wörtern.</summary>
  cMinIdentityLength = 3;
  /// <summary>Trenner in Pfaden.</summary>
  cDelimiters: TSysCharSet = ['\', '/'];
  cDelimiterChars = '\/';
  /// <summary>Zeichen, an denen ein Datei- oder Ordnername sicher endet; der Backtick begrenzt Code in Markdown, das
  /// Gleichheitszeichen trennt „Name=Wert“ in Protokollzeilen.</summary>
  cNotInName: TSysCharSet = [#0..#31, '"', '|', '`', '<', '>', '*', '?', ':', '='];
  /// <summary>Steht eins davon direkt vor einem Trenner, beginnt dort ein neuer Pfad.</summary>
  cBeforeNewPath: TSysCharSet = [' ', ',', ';', '(', '[', '{', ''''];
  /// <summary>Ordner, unter dem Windows die Benutzerordner führt.</summary>
  cUsersFolder = '\users';
  /// <summary>Kleine Wörter zwischen Vor- und Nachname.</summary>
  cNameParticles: array[0..11] of string = ('van', 'von', 'vom', 'de', 'der', 'den', 'del', 'della', 'di', 'da', 'la',
    'ten');
  /// <summary>Längste Abkürzung in Dateinamen mit Punkt („Prof.“).</summary>
  cMaxAbbreviationLength = 5;
  /// <summary>Steht beim Ersetzen für ein Leerzeichen in einem Namen der Identität (Private Use Area), damit ein Pfad
  /// mit diesem Namen dort nicht endet.</summary>
  cNameSpace = #$F6FE;

function IsPathEnd(AC: Char): Boolean;
begin
  Result := CharInSet(AC, cPathEnd) or (AC = #$201C) or (AC = #$201D) or (AC = #$201E) or (AC = #$00AB) or
    (AC = #$00BB);
end;

/// <summary>Gehört AC zu einem Wort? Anführungszeichen wie „ zählen hier nicht, anders als bei IsIdentChar.</summary>
function IsWordChar(AC: Char): Boolean;
begin
  Result := TTextChars.IsIdentChar(AC) and not IsPathEnd(AC);
end;

function TrimDelimiters(const APath: string): string;
begin
  Result := APath;
  while (Length(Result) > cDriveRootLength) and CharInSet(Result[Length(Result)], ['\', '/']) do
  begin
    SetLength(Result, Length(Result) - 1);
  end;
end;

/// <summary>Endung von AName mit Punkt, wenn sie wie eine Dateiendung aussieht (1 bis 8 Buchstaben oder Ziffern);
/// sonst ''.</summary>
function FileExtensionOf(const AName: string): string;
var
  mIndex: Integer;
begin
  Result := ExtractFileExt(StringReplace(AName, '/', '\', [rfReplaceAll]));
  if (Length(Result) < 2) or (Length(Result) > cMaxExtensionLength) then
  begin
    Exit('');
  end;
  for mIndex := 2 to Length(Result) do
  begin
    if not CharInSet(Result[mIndex], ['A'..'Z', 'a'..'z', '0'..'9']) then
    begin
      Exit('');
    end;
  end;
end;

// Schließendes Anführungszeichen zu AText[AIndex]; #0, wenn dort keins beginnt.
function ClosingQuote(const AText: string; AIndex: Integer): Char;
begin
  case AText[AIndex] of
    '"':
      Result := '"';
    '''':
      begin
        // Apostroph im Wort (z. B. „don't“) ist kein Anführungszeichen.
        Result := #0;
        if (AIndex = 1) or not TTextChars.IsIdentChar(AText[AIndex - 1]) then
        begin
          Result := '''';
        end;
      end;
    // „…“ (deutsch)
    #$201E:
      Result := #$201C;
    // “…” (englisch)
    #$201C:
      Result := #$201D;
    #$00BB:
      Result := #$00AB;
    #$00AB:
      Result := #$00BB;
  else
    Result := #0;
  end;
end;

// Stelle des schließenden Anführungszeichens zu dem bei AIndex; 0 ohne.
function QuoteEnd(const AText: string; AIndex: Integer): Integer;
var
  mClose: Char;
begin
  mClose := ClosingQuote(AText, AIndex);
  if mClose = #0 then
  begin
    Exit(0);
  end;
  Result := AIndex + 1;
  while (Result <= Length(AText)) and (AText[Result] <> mClose) do
  begin
    Inc(Result);
  end;
  if Result > Length(AText) then
  begin
    Result := 0;
  end;
end;

/// <summary>Stelle hinter dem Pfad ab AStart, wenn direkt davor ein Anführungszeichen oder Backtick steht und in
/// derselben Zeile schließt; 0 sonst.</summary>
function QuotedPathEnd(const AText: string; AStart: Integer): Integer;
var
  mClose: Char;
  mIndex: Integer;
begin
  Result := 0;
  if AStart <= 1 then
  begin
    Exit;
  end;
  mClose := ClosingQuote(AText, AStart - 1);
  if AText[AStart - 1] = '`' then
  begin
    mClose := '`';
  end;
  mIndex := AStart;
  while (mClose <> #0) and (mIndex <= Length(AText)) and (AText[mIndex] >= ' ') do
  begin
    // Ein Apostroph im Namen (O'Brien) schließt nicht.
    if (AText[mIndex] = mClose) and ((mClose <> '''') or (mIndex = Length(AText)) or
      not IsWordChar(AText[mIndex + 1])) then
    begin
      Exit(mIndex);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Kann AC in einem Datei- oder Ordnernamen stehen?</summary>
function IsNameChar(AC: Char): Boolean;
begin
  Result := not CharInSet(AC, cNotInName) and (CharInSet(AC, cPathEnd) or not IsPathEnd(AC));
end;

/// <summary>Stelle hinter dem nächsten Trenner, wenn von AStop bis dorthin ein Ordnername reichen kann; sonst AStop.
/// Der Trenner / zählt nur in einem Pfad, der ihn selbst benutzt (ASlashes), sonst wäre „C:\a.pas öffnen und/oder“ ein
/// Pfad, und nicht hinter einem Komma, sonst wäre es „C:/a.pas, 3/4“.</summary>
function BehindFolder(const AText: string; AStop: Integer; ASlashes: Boolean): Integer;
var
  mIndex: Integer;
  mNoSlash: Boolean;
begin
  Result := AStop;
  mNoSlash := not ASlashes;
  mIndex := AStop;
  while (mIndex <= Length(AText)) and IsNameChar(AText[mIndex]) and not CharInSet(AText[mIndex], cDelimiters) do
  begin
    mNoSlash := mNoSlash or CharInSet(AText[mIndex], [',', ';']);
    Inc(mIndex);
  end;
  if (mIndex <= Length(AText)) and CharInSet(AText[mIndex], cDelimiters) and
    not CharInSet(AText[mIndex - 1], cBeforeNewPath) and not (mNoSlash and (AText[mIndex] = '/')) then
  begin
    Result := mIndex + 1;
  end;
end;

/// <summary>Endet AName mit einer Dateiendung? Eine Zahl mit Einheit („12.5ms“) ist keine.</summary>
function HasFileExtension(const AName: string): Boolean;
var
  mExtension: string;
begin
  mExtension := FileExtensionOf(AName);
  Result := (mExtension <> '') and (LastDelimiter('0123456789', Copy(mExtension, 1, 2)) = 0);
end;

/// <summary>Ist AWord eine Abkürzung oder Ordnungszahl („Dr.“, „1.“), die in einem Dateinamen stehen kann?</summary>
function IsAbbreviation(const AWord: string): Boolean;
begin
  Result := (Length(AWord) > 1) and (Length(AWord) <= cMaxAbbreviationLength) and AWord.EndsWith('.') and
    (AWord[1].IsUpper or AWord[1].IsDigit);
end;

/// <summary>Stelle hinter dem ersten Wort mit Dateiendung ab AStop im selben Satzteil; sonst AStop.</summary>
function BehindFileName(const AText: string; AStop: Integer): Integer;
var
  mIndex, mStart: Integer;
  mWord: string;
begin
  mIndex := AStop;
  repeat
    while (mIndex <= Length(AText)) and (AText[mIndex] = ' ') do
    begin
      Inc(mIndex);
    end;
    mStart := mIndex;
    while (mIndex <= Length(AText)) and IsNameChar(AText[mIndex]) and not CharInSet(AText[mIndex], [' ', ',', ';']) do
    begin
      Inc(mIndex);
    end;
    mWord := Copy(AText, mStart, mIndex - mStart);
    if HasFileExtension(mWord) then
    begin
      Exit(mIndex);
    end;
  until (mWord = '') or (mWord.EndsWith('.') and not IsAbbreviation(mWord)) or mWord.EndsWith('!');
  Result := AStop;
end;

/// <summary>Stelle hinter dem Wort, das bei AStop hinter einem Leerzeichen folgt; AStop, wenn keins folgt.</summary>
function BehindWord(const AText: string; AStop: Integer): Integer;
begin
  Result := AStop;
  if (AStop >= Length(AText)) or (AText[AStop] <> ' ') or IsPathEnd(AText[AStop + 1]) then
  begin
    Exit;
  end;
  Inc(Result);
  while (Result <= Length(AText)) and not IsPathEnd(AText[Result]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Stelle hinter dem groß geschriebenen Wort, das bei AStop hinter einem Leerzeichen folgt („Vorname
/// Nachname“), auch mit Namenszusätzen davor („Vorname van der Nachname“); sonst AStop.</summary>
function BehindSurname(const AText: string; AStop: Integer): Integer;
var
  mFrom: Integer;
begin
  Result := AStop;
  repeat
    mFrom := Result;
    Result := BehindWord(AText, mFrom);
  until (Result = mFrom) or not MatchStr(Copy(AText, mFrom + 1, Result - mFrom - 1), cNameParticles);
  if (Result = mFrom) or not AText[mFrom + 1].IsUpper then
  begin
    Result := AStop;
  end;
end;

/// <summary>Stelle, bis zu der der Pfad ab AStart über das Endzeichen bei AStop hinaus reicht; AStop, wenn er dort
/// endet.</summary>
function ContinuedAt(const AText: string; AStart, AStop: Integer): Integer;
var
  mPath, mName, mFolder: string;
  mDelimiter: Integer;
begin
  mPath := Copy(AText, AStart, AStop - AStart);
  mDelimiter := LastDelimiter(cDelimiterChars, mPath);
  mName := Copy(mPath, mDelimiter + 1, MaxInt);
  // Hinter einem Doppelpunkt („a.pas:12 …“) ist der Pfad schon zu Ende.
  if (AStop > Length(AText)) or not IsNameChar(AText[AStop]) or (Pos(':', mName) > 0) then
  begin
    Exit(AStop);
  end;
  Result := BehindFolder(AText, AStop, Pos('/', mPath) > 0);
  if (Result = AStop) and not HasFileExtension(mName) then
  begin
    Result := BehindFileName(AText, AStop);
  end;
  mFolder := TrimDelimiters(Copy(mPath, 1, mDelimiter)).Replace('/', '\');
  if (Result = AStop) and mFolder.EndsWith(cUsersFolder, True) then
  begin
    Result := BehindSurname(AText, AStop);
  end;
end;

/// <summary>Stelle hinter dem Pfad, der bei AStart beginnt und mindestens bis vor AFrom reicht.</summary>
function PathEndAt(const AText: string; AStart, AFrom: Integer): Integer;
var
  mStop: Integer;
begin
  Result := QuotedPathEnd(AText, AStart);
  if Result >= AFrom then
  begin
    Exit;
  end;
  Result := AFrom;
  repeat
    mStop := Result;
    while (mStop <= Length(AText)) and not IsPathEnd(AText[mStop]) do
    begin
      Inc(mStop);
    end;
    Result := ContinuedAt(AText, AStart, mStop);
  until Result = mStop;
end;

/// <summary>Länge eines absoluten Pfads oder einer Datei-URI ab AIndex; 0, wenn dort keiner beginnt.</summary>
function PathLengthAt(const AText: string; AIndex: Integer): Integer;
var
  mStop: Integer;
begin
  Result := 0;
  // Nicht mitten im Wort und nicht direkt hinter einer Marke wie <ws>.
  if (AIndex > 1) and (IsWordChar(AText[AIndex - 1]) or CharInSet(AText[AIndex - 1], ['<', '>'])) then
  begin
    Exit;
  end;
  if (AIndex + 2 <= Length(AText)) and CharInSet(AText[AIndex], ['A'..'Z', 'a'..'z']) and
    (AText[AIndex + 1] = ':') and CharInSet(AText[AIndex + 2], ['\', '/']) then
  begin
    mStop := AIndex + cDriveRootLength;
  end
  else if (AIndex + 2 <= Length(AText)) and (AText[AIndex] = '\') and (AText[AIndex + 1] = '\') and
    TTextChars.IsIdentChar(AText[AIndex + 2]) then
  begin
    mStop := AIndex + 2;
  end
  else if SameText(Copy(AText, AIndex, Length(cFileScheme)), cFileScheme) then
  begin
    mStop := AIndex + Length(cFileScheme);
  end
  else
  begin
    Exit;
  end;
  Result := PathEndAt(AText, AIndex, mStop) - AIndex;
end;

function ReplaceAbsolutePaths(const AText: string): string;
var
  mBuilder: TStringBuilder;
  mIndex, mLen: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      mLen := PathLengthAt(AText, mIndex);
      if mLen > 0 then
      begin
        mBuilder.Append(TTextAnonymizer.cPathLabel);
        Inc(mIndex, mLen);
      end
      else
      begin
        mBuilder.Append(AText[mIndex]);
        Inc(mIndex);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

{ TTextAnonymizer }

class function TTextAnonymizer.AnonymizeLogLine(const ALine: string; const ARoots, AIdentity: TArray<string>): string;
begin
  Result := ReplaceQuoted(AnonymizePaths(ALine, ARoots, AIdentity));
end;

/// <summary>Ersatz für den Pfad aus der Marke &lt;ws&gt; bei AIndex und dem Rest dahinter; AIndex steht danach
/// hinter ihm. Ein Nachbarordner mit gleichem Anfang („&lt;ws&gt; Alt\…“) liegt nicht im Arbeitsbereich.</summary>
function WorkspacePath(const AText: string; var AIndex: Integer): string;
var
  mFrom, mStop: Integer;
  mRest: string;
begin
  mFrom := AIndex + Length(TTextAnonymizer.cWorkspaceLabel);
  AIndex := mFrom;
  Result := TTextAnonymizer.cWorkspaceLabel;
  mStop := PathEndAt(AText, mFrom - Length(Result), mFrom);
  mRest := Copy(AText, mFrom, mStop - mFrom);
  // Ein gekennzeichneter Pfad ist hier schon ersetzt.
  if (LastDelimiter(cDelimiterChars, mRest) = 0) or
    (Copy(AText, mFrom + 1, Length(TTextAnonymizer.cFileLabel)) = TTextAnonymizer.cFileLabel) then
  begin
    Exit;
  end;
  AIndex := mStop;
  if CharInSet(mRest[1], cDelimiters) then
  begin
    Result := Result + '/' + TTextAnonymizer.cFileLabel + FileExtensionOf(mRest);
  end
  else
  begin
    Result := TTextAnonymizer.cPathLabel;
  end;
end;

/// <summary>Hinter jeder Marke &lt;ws&gt; den Rest des Pfads (Unterordner, Dateiname) durch /&lt;datei&gt; mit
/// Endung ersetzen.</summary>
function HideWorkspaceRest(const AText: string): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      if Copy(AText, mIndex, Length(TTextAnonymizer.cWorkspaceLabel)) = TTextAnonymizer.cWorkspaceLabel then
      begin
        mBuilder.Append(WorkspacePath(AText, mIndex));
      end
      else
      begin
        mBuilder.Append(AText[mIndex]);
        Inc(mIndex);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

/// <summary>AItems, die längsten zuerst.</summary>
function LongestFirst(const AItems: TArray<string>): TArray<string>;
var
  mSwap: string;
  mIndex, mOther: Integer;
begin
  Result := Copy(AItems);
  for mIndex := 0 to High(Result) - 1 do
  begin
    for mOther := mIndex + 1 to High(Result) do
    begin
      if Length(Result[mOther]) > Length(Result[mIndex]) then
      begin
        mSwap := Result[mIndex];
        Result[mIndex] := Result[mOther];
        Result[mOther] := mSwap;
      end;
    end;
  end;
end;

/// <summary>Wurzeln ohne leere Einträge und Schlussstriche, die längste zuerst, damit verschachtelte Arbeitsbereiche
/// vollständig gekürzt werden.</summary>
function SortedRoots(const ARoots: TArray<string>): TArray<string>;
var
  mRoot: string;
begin
  Result := nil;
  for mRoot in ARoots do
  begin
    if TrimDelimiters(mRoot) <> '' then
    begin
      Result := Result + [TrimDelimiters(mRoot)];
    end;
  end;
  Result := LongestFirst(Result);
end;

/// <summary>Namen der Identität ab cMinIdentityLength Zeichen, die längsten zuerst: Der Vorname allein ließe sonst den
/// Nachnamen stehen.</summary>
function SortedNames(const AIdentity: TArray<string>): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AIdentity do
  begin
    if Length(mName.Trim) >= cMinIdentityLength then
    begin
      Result := Result + [mName.Trim];
    end;
  end;
  Result := LongestFirst(Result);
end;

/// <summary>Kann an AC ein längeres Wort weitergehen? Der Unterstrich trennt, sonst bliebe „name_alt“ stehen.</summary>
function IsInWord(AC: Char): Boolean;
begin
  Result := AC.IsLetterOrDigit;
end;

/// <summary>AText mit AReplacement statt jedem ganzen Wort AName, ohne Rücksicht auf die Schreibweise; mitten in einem
/// Wort bleibt es stehen („max“ in „Maximale“).</summary>
function ReplaceWord(const AText, AName, AReplacement: string): string;
var
  mText, mName: string;
  mFrom, mAt, mBehind: Integer;
begin
  Result := '';
  mText := AnsiLowerCase(AText);
  mName := AnsiLowerCase(AName);
  mFrom := 1;
  mAt := Pos(mName, mText);
  while mAt > 0 do
  begin
    mBehind := mAt + Length(mName);
    if ((mAt > 1) and IsInWord(mText[mAt - 1])) or ((mBehind <= Length(mText)) and IsInWord(mText[mBehind])) then
    begin
      mBehind := mAt + 1;
      Result := Result + Copy(AText, mFrom, mBehind - mFrom);
    end
    else
    begin
      Result := Result + Copy(AText, mFrom, mAt - mFrom) + AReplacement;
    end;
    mFrom := mBehind;
    mAt := PosEx(mName, mText, mFrom);
  end;
  Result := Result + Copy(AText, mFrom, MaxInt);
end;

/// <summary>AName mit cNameSpace statt der Leerzeichen.</summary>
function JoinedName(const AName: string): string;
begin
  Result := StringReplace(AName, ' ', cNameSpace, [rfReplaceAll]);
end;

/// <summary>Pfade unter ARoots → &lt;ws&gt;/&lt;datei&gt;, andere absolute Pfade → &lt;pfad&gt;. ANames mit
/// Leerzeichen unterbrechen einen Pfad nicht; außerhalb von Pfaden bleiben sie als JoinedName stehen.</summary>
function ReplacePaths(const AText: string; const ARoots, ANames: TArray<string>): string;
var
  mRoot, mSlashed, mName: string;
begin
  Result := AText;
  for mRoot in SortedRoots(ARoots) do
  begin
    mSlashed := StringReplace(mRoot, '\', '/', [rfReplaceAll]);
    Result := StringReplace(Result, 'file:///' + StringReplace(mSlashed, ':', '%3A', []),
      TTextAnonymizer.cWorkspaceLabel, [rfReplaceAll, rfIgnoreCase]);
    Result := StringReplace(Result, 'file:///' + mSlashed, TTextAnonymizer.cWorkspaceLabel,
      [rfReplaceAll, rfIgnoreCase]);
    Result := StringReplace(Result, mRoot, TTextAnonymizer.cWorkspaceLabel, [rfReplaceAll, rfIgnoreCase]);
    Result := StringReplace(Result, mSlashed, TTextAnonymizer.cWorkspaceLabel, [rfReplaceAll, rfIgnoreCase]);
    // In JSON stehen Backslashes verdoppelt.
    Result := StringReplace(Result, StringReplace(mRoot, '\', '\\', [rfReplaceAll]), TTextAnonymizer.cWorkspaceLabel,
      [rfReplaceAll, rfIgnoreCase]);
  end;
  for mName in ANames do
  begin
    if mName.Contains(' ') then
    begin
      Result := ReplaceWord(Result, mName, JoinedName(mName));
    end;
  end;
  Result := ReplaceAbsolutePaths(HideWorkspaceRest(Result));
end;

/// <summary>Gekennzeichneter Pfad: wie ReplacePaths; ohne erkennbaren Ort (Dateiname, relativer Pfad) &lt;datei&gt;
/// mit Endung.</summary>
function MarkedPath(const AValue: string; const ARoots: TArray<string>): string;
begin
  // In Anführungszeichen, damit der Wert auch mit Leerzeichen als ein Pfad zählt.
  Result := ReplacePaths('"' + AValue + '"', ARoots, nil);
  Result := Copy(Result, 2, Length(Result) - 2);
  if (Pos(TTextAnonymizer.cWorkspaceLabel, Result) = 0) and (Pos(TTextAnonymizer.cPathLabel, Result) = 0) then
  begin
    Result := TTextAnonymizer.cFileLabel + FileExtensionOf(AValue);
  end;
end;

class function TTextAnonymizer.RedactMarks(const AText: string; const ARoots: TArray<string>): string;
var
  mRoots: TArray<string>;
begin
  mRoots := ARoots;
  Result := TLogMarks.Resolve(AText,
    function(AKind: TLogMarkKind; const AValue: string): string
    begin
      case AKind of
        TLogMarkKind.Name:
          Result := cNameLabel;
        TLogMarkKind.Path:
          Result := MarkedPath(AValue, mRoots);
      else
        Result := cTextLabel;
      end;
    end);
end;

class function TTextAnonymizer.AnonymizePaths(const AText: string; const ARoots, AIdentity: TArray<string>): string;
var
  mName: string;
  mNames: TArray<string>;
begin
  mNames := SortedNames(AIdentity);
  Result := ReplacePaths(RedactMarks(AText, ARoots), ARoots, mNames);
  for mName in mNames do
  begin
    Result := ReplaceWord(Result, JoinedName(mName), cUserLabel);
  end;
end;

class function TTextAnonymizer.ReplaceQuoted(const AText: string): string;
var
  mBuilder: TStringBuilder;
  mIndex, mStop: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      mStop := QuoteEnd(AText, mIndex);
      if (mStop > mIndex + 1) and (Copy(AText, mIndex + 1, 1) <> '<') then
      begin
        mBuilder.Append(AText[mIndex]).Append(cValueLabel).Append(AText[mStop]);
        mIndex := mStop + 1;
      end
      else
      begin
        mBuilder.Append(AText[mIndex]);
        Inc(mIndex);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TTextAnonymizer.FenceSafe(const AText: string): string;
begin
  Result := StringReplace(AText, '```', '` ` `', [rfReplaceAll]);
end;

/// <summary>Klein geschriebenes Wort aus a-z und 0-9, Teile getrennt durch „-“, „_“ oder „.“.</summary>
function IsLowerWord(const AValue: string): Boolean;
var
  mIndex: Integer;
  mSeparator: Boolean;
begin
  Result := (AValue <> '') and CharInSet(AValue[1], ['a'..'z']) and
    not CharInSet(AValue[Length(AValue)], ['-', '_', '.']);
  mSeparator := False;
  mIndex := 2;
  while Result and (mIndex <= Length(AValue)) do
  begin
    if CharInSet(AValue[mIndex], ['-', '_', '.']) then
    begin
      Result := not mSeparator;
      mSeparator := True;
    end
    else
    begin
      Result := CharInSet(AValue[mIndex], ['a'..'z', '0'..'9']);
      mSeparator := False;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Zahl oder Version aus Ziffern und Punkten.</summary>
function IsVersion(const AValue: string): Boolean;
var
  mChar: Char;
begin
  Result := AValue <> '';
  for mChar in AValue do
  begin
    if not CharInSet(mChar, ['0'..'9', '.']) then
    begin
      Exit(False);
    end;
  end;
end;

class function TTextAnonymizer.FileExtension(const AName: string): string;
begin
  Result := FileExtensionOf(AName);
end;

/// <summary>Schon ersetzter Wert wie &lt;pfad&gt; oder &lt;wert&gt;.</summary>
function IsPlaceholder(const AValue: string): Boolean;
begin
  Result := (Length(AValue) > 2) and (AValue[1] = '<') and (AValue[Length(AValue)] = '>') and
    IsLowerWord(Copy(AValue, 2, Length(AValue) - 2));
end;

class function TTextAnonymizer.IsKeyword(const AValue: string): Boolean;
begin
  Result := (AValue = '') or IsLowerWord(AValue) or IsVersion(AValue) or MatchStr(AValue, cKeywords) or
    IsPlaceholder(AValue);
end;

/// <summary>Text, aber keine Zahl: TJSONNumber erbt von TJSONString.</summary>
function IsJsonText(AValue: TJSONValue): Boolean;
begin
  Result := (AValue is TJSONString) and not (AValue is TJSONNumber);
end;

/// <summary>Kopie von AValue mit &lt;wert&gt; statt jedem Text, der kein Schlüsselwort ist.</summary>
function ScrubbedJson(AValue: TJSONValue): TJSONValue;
var
  mPair: TJSONPair;
  mItem: TJSONValue;
  mObject: TJSONObject;
  mArray: TJSONArray;
begin
  if AValue is TJSONObject then
  begin
    mObject := TJSONObject.Create;
    for mPair in TJSONObject(AValue) do
    begin
      mObject.AddPair(mPair.JsonString.Value, ScrubbedJson(mPair.JsonValue));
    end;
    Exit(mObject);
  end;
  if AValue is TJSONArray then
  begin
    mArray := TJSONArray.Create;
    for mItem in TJSONArray(AValue) do
    begin
      mArray.AddElement(ScrubbedJson(mItem));
    end;
    Exit(mArray);
  end;
  if IsJsonText(AValue) and not TTextAnonymizer.IsKeyword(AValue.Value) then
  begin
    Exit(TJSONString.Create(TTextAnonymizer.cValueLabel));
  end;
  Result := TJSONValue(AValue.Clone);
end;

class function TTextAnonymizer.AnonymizeJsonValues(const AJson: string): string;
var
  mValue, mScrubbed: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  if mValue = nil then
  begin
    Exit('{}');
  end;
  try
    mScrubbed := ScrubbedJson(mValue);
    try
      Result := mScrubbed.Format(2);
    finally
      mScrubbed.Free;
    end;
  finally
    mValue.Free;
  end;
end;

end.
