/// <summary>Übersetzt reguläre Ausdrücke der Suchleiste (PCRE) für git log -G (POSIX-ERE).</summary>
/// <remarks>
/// Übersetzung regulärer Ausdrücke für git (Suche im Verlauf, #2289). Suchleiste und Zählung lesen PCRE (TRegEx), git
/// erweiterte POSIX-Ausdrücke mit den GNU-Erweiterungen \w \W \s \S \b \B und \1 bis \9. Ohne Übersetzung fände
/// „\d“ still nichts, weil es dort der Buchstabe d ist.
///
///   \d \D \h \H \t \r \f \e \a \A \z \Z   Zeichenklasse, Zeichen bzw. Anker
///   (?:…)                              Gruppe; Rückverweise zählen neu
///   $                                  auch vor dem Wagenrücklauf: git sieht Zeilen aus Dateien mit CRLF samt CR
///   { } ]                              als Zeichen, wo PCRE sie so liest („{\$IFDEF“)
///   *? +? ?? {n,m}?                    ohne das Fragezeichen: Ob eine Zeile passt, hängt nicht davon ab
///   […]                                Klassen neu zusammengesetzt, POSIX kennt darin keinen Rückstrich
///
/// Was keine Entsprechung hat (Vorausschau, benannte Gruppen, \p, \x, Schalter wie (?i), besitzergreifende Mengen),
/// lehnt TryTranslate mit der Stelle ab. Das Ergebnis passt mindestens auf jede Zeile, auf die der Ausdruck passt; git
/// wählt damit nur aus, gezählt wird mit dem ursprünglichen Ausdruck.
///
/// Mit TryTranslateBytes und EscapeBytes passt das Muster auch auf Text in ANSI, wenn git einzelne Bytes vergleicht
/// (LC_ALL=C): Ein Zeichen außerhalb von ASCII ist dort ein Byte in ANSI und zwei bis vier in UTF-8. Dafür steht
/// cAnyBytes, auch in Klassen, Bereichen und beim Punkt; Wortgrenzen fallen weg, weil git an einem Umlaut keine
/// sieht. So passt das Muster auf mehr Zeilen, als gemeint sind.</remarks>
unit Atlas.Common.History.Internals.GitRegex;

interface

type
  TGitRegex = class
  public const
    /// <summary>Ein Zeichen außerhalb von ASCII, gleich in welcher Kodierung: ein bis vier Bytes, für git mit
    /// LC_ALL=C.</summary>
    cAnyBytes = '[^[:cntrl:] -~]{1,4}';
  public
    /// <summary>AText als wörtliches Muster in POSIX-ERE.</summary>
    class function Escape(const AText: string): string; static;
    /// <summary>Wie Escape; jedes Zeichen außerhalb von ASCII passt in jeder Kodierung.</summary>
    class function EscapeBytes(const AText: string): string; static;
    /// <summary>Enthält AText ein Zeichen außerhalb von ASCII, das je nach Kodierung andere Bytes hat?</summary>
    class function HasNonAscii(const AText: string): Boolean; static;
    /// <summary>APattern (PCRE, gültig) als Muster AGitPattern für git. False, wenn git etwas daraus nicht kennt;
    /// ARejected nennt es dann, z. B. "(?=".</summary>
    class function TryTranslate(const APattern: string; out AGitPattern, ARejected: string): Boolean; static;
    /// <summary>Wie TryTranslate; das Muster passt auch auf Text in ANSI, wenn git einzelne Bytes vergleicht.
    /// </summary>
    class function TryTranslateBytes(const APattern: string; out AGitPattern: string): Boolean; static;
    /// <summary>Kann APattern auf ein Zeichen außerhalb von ASCII passen, auch ohne eins zu nennen (Punkt, „[^…]“,
    /// \w, \S)? In einer ANSI-Unit findet git eine solche Stelle nur beim Vergleich einzelner Bytes. False auch, wenn
    /// sich APattern nicht übersetzen lässt.</summary>
    class function MatchesNonAscii(const APattern: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Encoding;

const
  /// <summary>Zeichen, die in POSIX-ERE eine Bedeutung haben.</summary>
  cPosixSpecial = '.[]{}()\*+?^$|';
  /// <summary>Zeilenende in einer Datei mit CRLF oder LF.</summary>
  cLineEnd = #13'?$';
  /// <summary>Höchste Nummer eines Rückverweises in POSIX.</summary>
  cMaxReference = 9;

type
  /// <summary>Inhalt einer Zeichenklasse, getrennt nach Zeichen, deren Platz in POSIX festliegt.</summary>
  TBracketContent = record
    /// <summary>Zeichen außerhalb von ASCII kommen nicht in Body, sondern setzen HasWide.</summary>
    Bytes: Boolean;
    /// <summary>Auch Zeichen außerhalb von ASCII gehören dazu bzw. sind ausgenommen (Negated).</summary>
    HasWide: Boolean;
    Body: string;
    Negated: Boolean;
    HasClose: Boolean;
    HasOpen: Boolean;
    HasCaret: Boolean;
    HasHyphen: Boolean;
    /// <summary>Nimmt ein Zeichen auf.</summary>
    procedure Add(AChar: Char);
    /// <summary>Nimmt eine Menge oder einen Bereich auf („0-9“, „[:space:]“).</summary>
    procedure AddSet(const ASet: string);
    /// <summary>Nimmt den Bereich AFirst bis ALast auf.</summary>
    procedure AddRange(AFirst, ALast: Char);
    /// <summary>Klasse in POSIX: "]" vorn, "[", "^" und "-" hinten; '' ohne Inhalt.</summary>
    function Text: string;
  end;

  /// <summary>Liest ein Muster von vorn nach hinten und schreibt es für git.</summary>
  TPatternTranslator = class
  private
    FPattern: string;
    FPos: Integer;
    FGit: TStringBuilder;
    FRejected: string;
    /// <summary>Nummer jeder erfassenden Gruppe im Muster für git.</summary>
    FGroups: TArray<Integer>;
    /// <summary>Gruppen im Muster für git, auch die aus „(?:“.</summary>
    FOpened: Integer;
    /// <summary>Zeichen außerhalb von ASCII passen in jeder Kodierung (cAnyBytes).</summary>
    FBytes: Boolean;
    /// <summary>Eine Stelle des Musters passt auch auf Zeichen außerhalb von ASCII.</summary>
    FWide: Boolean;
    /// <summary>Zeichen AOffset hinter der aktuellen Stelle; #0 hinter dem Ende.</summary>
    function Ahead(AOffset: Integer): Char;
    /// <summary>Hält die nächsten ALength Zeichen als unbekannt fest; die Übersetzung endet.</summary>
    procedure Reject(ALength: Integer);
    procedure Literal(AChar: Char);
    /// <summary>Menge ASet, die auch alle Zeichen außerhalb von ASCII enthält; AAnyByte: ASet passt schon auf jedes
    /// ihrer Bytes. ANext: Abstand zum nächsten Zeichen im Muster.</summary>
    procedure WideSet(const ASet: string; AAnyByte: Boolean; ANext: Integer);
    /// <summary>Zeichen bzw. Menge hinter einem Rückstrich.</summary>
    procedure TakeEscape;
    procedure TakeReference;
    /// <summary>\b oder \B.</summary>
    procedure TakeBoundary;
    procedure TakeGroup;
    /// <summary>„{“: Menge oder Zeichen.</summary>
    procedure TakeBrace;
    /// <summary>„?“ (träge) bzw. „+“ (besitzergreifend) hinter einer Menge.</summary>
    procedure TakeQuantifierMode;
    procedure TakeBracket;
    /// <summary>Ein Eintrag einer Zeichenklasse: Zeichen AChar oder, mit AChar = #0, der Text ASet einer Menge
    /// („[:alpha:]“, \d; '' für \n, das in keiner Zeile steht).</summary>
    procedure ReadBracketItem(out AChar: Char; out ASet: string);
    procedure ReadBracketEscape(out AChar: Char; out ASet: string);
    /// <summary>Bereich ab AFirst („a-z“) in AContent aufnehmen; False ohne Bereich an der aktuellen
    /// Stelle.</summary>
    function TakeRange(AFirst: Char; var AContent: TBracketContent): Boolean;
    procedure Step;
  public
    /// <summary>Übersetzung von APattern; ABytes: Zeichen außerhalb von ASCII passen in jeder Kodierung.</summary>
    constructor Create(const APattern: string; ABytes: Boolean);
    destructor Destroy; override;
    /// <summary>Übersetzt das ganze Muster; False mit der Stelle in ARejected.</summary>
    function Run(out AGitPattern, ARejected: string): Boolean;
    /// <summary>Nach Run: Passt das Muster auch auf Zeichen außerhalb von ASCII?</summary>
    property Wide: Boolean read FWide;
  end;

{ TBracketContent }

procedure TBracketContent.Add(AChar: Char);
begin
  case AChar of
    ']':
      HasClose := True;
    '[':
      HasOpen := True;
    '^':
      HasCaret := True;
    '-':
      HasHyphen := True;
  else
    if Bytes and TGitRegex.HasNonAscii(AChar) then
    begin
      HasWide := True;
    end
    else
    begin
      Body := Body + AChar;
    end;
  end;
end;

procedure TBracketContent.AddSet(const ASet: string);
begin
  Body := Body + ASet;
  // „[:alpha:]“ und \w: Ob Umlaute dazugehören, entscheidet erst die Zählung.
  HasWide := HasWide or (Bytes and ContainsStr(ASet, '[:'));
end;

procedure TBracketContent.AddRange(AFirst, ALast: Char);
const
  /// <summary>Letztes druckbares Zeichen von ASCII.</summary>
  cLastAscii = '~';
begin
  if not Bytes or not TGitRegex.HasNonAscii(ALast) then
  begin
    Body := Body + AFirst + '-' + ALast;
    Exit;
  end;
  HasWide := True;
  if not TGitRegex.HasNonAscii(AFirst) then
  begin
    Body := Body + AFirst + '-' + cLastAscii;
  end;
end;

function TBracketContent.Text: string;
begin
  Result := IfThen(HasClose, ']') + Body + IfThen(HasOpen, '[');
  if (Result = '') and HasCaret and not Negated then
  begin
    // Vorn hieße „^“ „nicht“.
    Exit(IfThen(HasHyphen, '[-^]', '\^'));
  end;
  Result := Result + IfThen(HasCaret, '^') + IfThen(HasHyphen, '-');
  if Result <> '' then
  begin
    Result := '[' + IfThen(Negated, '^') + Result + ']';
  end;
end;

{ TPatternTranslator }

constructor TPatternTranslator.Create(const APattern: string; ABytes: Boolean);
begin
  inherited Create;
  FPattern := APattern;
  FBytes := ABytes;
  FPos := 1;
  FGit := TStringBuilder.Create;
end;

destructor TPatternTranslator.Destroy;
begin
  FGit.Free;
  inherited;
end;

function TPatternTranslator.Ahead(AOffset: Integer): Char;
begin
  Result := #0;
  if FPos + AOffset <= Length(FPattern) then
  begin
    Result := FPattern[FPos + AOffset];
  end;
end;

procedure TPatternTranslator.Reject(ALength: Integer);
begin
  FRejected := Copy(FPattern, FPos, ALength);
end;

procedure TPatternTranslator.Literal(AChar: Char);
begin
  if FBytes and TGitRegex.HasNonAscii(AChar) then
  begin
    WideSet('', False, 0);
    Exit;
  end;
  if Pos(AChar, cPosixSpecial) > 0 then
  begin
    FGit.Append('\');
  end;
  FGit.Append(AChar);
end;

procedure TPatternTranslator.WideSet(const ASet: string; AAnyByte: Boolean; ANext: Integer);
begin
  FWide := True;
  // „.*“ läuft auch ohne die Bytes eines Zeichens zusammenzuhalten darüber und kostet git viel weniger Zeit.
  if not FBytes or (AAnyByte and CharInSet(Ahead(ANext), ['*', '+'])) then
  begin
    FGit.Append(ASet);
    Exit;
  end;
  FGit.Append('(');
  Inc(FOpened);
  if ASet <> '' then
  begin
    FGit.Append(ASet).Append('|');
  end;
  FGit.Append(TGitRegex.cAnyBytes).Append(')');
end;

procedure TPatternTranslator.TakeReference;
var
  mEnd, mNumber: Integer;
begin
  mEnd := FPos + 1;
  while (mEnd <= Length(FPattern)) and CharInSet(FPattern[mEnd], ['0'..'9']) do
  begin
    Inc(mEnd);
  end;
  if not TryStrToInt(Copy(FPattern, FPos + 1, mEnd - FPos - 1), mNumber) or (mNumber < 1) or
    (mNumber > Length(FGroups)) or (FGroups[mNumber - 1] > cMaxReference) then
  begin
    Reject(mEnd - FPos);
    Exit;
  end;
  FGit.Append('\').Append(IntToStr(FGroups[mNumber - 1]));
  FPos := mEnd;
end;

/// <summary>Steuerzeichen, für das \t, \r, \f, \e oder \a steht; AChar ist der Buchstabe.</summary>
function ControlChar(AChar: Char): Char;
begin
  case AChar of
    't':
      Result := #9;
    'r':
      Result := #13;
    'f':
      Result := #12;
    'e':
      Result := #27;
  else
    Result := #7;
  end;
end;

procedure TPatternTranslator.TakeEscape;
var
  mChar: Char;
begin
  mChar := Ahead(1);
  case mChar of
    'd':
      FGit.Append('[0-9]');
    'D':
      WideSet('[^0-9]', True, 2);
    'h':
      FGit.Append('[ '#9']');
    'H':
      WideSet('[^ '#9']', True, 2);
    'w':
      WideSet('\w', False, 2);
    'W', 'S':
      WideSet('\' + mChar, True, 2);
    'b', 'B':
      TakeBoundary;
    's':
      FGit.Append('\s');
    't', 'r', 'f', 'e', 'a':
      FGit.Append(ControlChar(mChar));
    'A':
      FGit.Append('^');
    'z', 'Z':
      FGit.Append(cLineEnd);
    '0'..'9':
      begin
        TakeReference;
        Exit;
      end;
    #0, 'c', 'g', 'i'..'q', 'u', 'v', 'x', 'y', 'C', 'E'..'G', 'I'..'R', 'T'..'V', 'X', 'Y':
      begin
        Reject(2);
        Exit;
      end;
  else
    // „\<“ hieße bei git Wortanfang, in PCRE ist es das Zeichen.
    Literal(mChar);
  end;
  Inc(FPos, 2);
end;

procedure TPatternTranslator.TakeBoundary;
begin
  if FBytes then
  begin
    // Leere Gruppe statt gar nichts: Dahinter oder daneben („\b|x“) braucht git einen Ausdruck.
    FGit.Append('()');
    Inc(FOpened);
  end
  else
  begin
    FGit.Append('\').Append(Ahead(1));
  end;
end;

procedure TPatternTranslator.TakeGroup;
begin
  if (Ahead(1) = '*') or ((Ahead(1) = '?') and (Ahead(2) <> ':')) then
  begin
    // „(?<=“, „(?<!“ und „(?P<“ sind ein Zeichen länger als „(?=“.
    Reject(2 + Ord(Ahead(1) = '?') + Ord(CharInSet(Ahead(2), ['<', 'P']) and CharInSet(Ahead(3), ['=', '!', '<'])));
    Exit;
  end;
  FGit.Append('(');
  Inc(FOpened);
  if Ahead(1) = '?' then
  begin
    Inc(FPos, 3);
  end
  else
  begin
    FGroups := FGroups + [FOpened];
    Inc(FPos);
  end;
end;

procedure TPatternTranslator.TakeBrace;
var
  mEnd, mCommas: Integer;
begin
  mEnd := FPos + 1;
  mCommas := 0;
  while (mEnd <= Length(FPattern)) and CharInSet(FPattern[mEnd], ['0'..'9', ',']) do
  begin
    Inc(mCommas, Ord(FPattern[mEnd] = ','));
    Inc(mEnd);
  end;
  if CharInSet(Ahead(1), ['0'..'9']) and (mCommas <= 1) and (mEnd <= Length(FPattern)) and (FPattern[mEnd] = '}') then
  begin
    FGit.Append(Copy(FPattern, FPos, mEnd - FPos + 1));
    FPos := mEnd + 1;
    TakeQuantifierMode;
  end
  else
  begin
    Literal('{');
    Inc(FPos);
  end;
end;

procedure TPatternTranslator.TakeQuantifierMode;
begin
  if Ahead(0) = '?' then
  begin
    Inc(FPos);
  end
  else if Ahead(0) = '+' then
  begin
    Dec(FPos);
    Reject(2);
  end;
end;

procedure TPatternTranslator.ReadBracketEscape(out AChar: Char; out ASet: string);
begin
  AChar := #0;
  ASet := '';
  case Ahead(1) of
    'd':
      ASet := '0-9';
    'w':
      ASet := '[:alnum:]_';
    's':
      ASet := '[:space:]';
    'h':
      ASet := ' '#9;
    'n':
      ;
    't':
      AChar := #9;
    'r':
      AChar := #13;
    'f':
      AChar := #12;
    'e':
      AChar := #27;
    'a':
      AChar := #7;
    'b':
      AChar := #8;
    #0, '0'..'9', 'c', 'g', 'i'..'m', 'o'..'q', 'u', 'v', 'x'..'z', 'A'..'Z':
      Reject(2);
  else
    AChar := Ahead(1);
  end;
  Inc(FPos, 2);
end;

procedure TPatternTranslator.ReadBracketItem(out AChar: Char; out ASet: string);
var
  mEnd: Integer;
begin
  AChar := Ahead(0);
  ASet := '';
  if AChar = '\' then
  begin
    ReadBracketEscape(AChar, ASet);
    Exit;
  end;
  mEnd := 0;
  if (AChar = '[') and (Ahead(1) = ':') then
  begin
    mEnd := PosEx(':]', FPattern, FPos + 2);
  end;
  if mEnd = 0 then
  begin
    Inc(FPos);
    Exit;
  end;
  AChar := #0;
  ASet := Copy(FPattern, FPos, mEnd + 2 - FPos);
  if Ahead(2) = '^' then
  begin
    Reject(Length(ASet));
  end;
  FPos := mEnd + 2;
end;

function TPatternTranslator.TakeRange(AFirst: Char; var AContent: TBracketContent): Boolean;
const
  /// <summary>Als Grenze eines Bereichs in POSIX nicht darstellbar.</summary>
  cNoLimit = [#0, '[', ']', '^', '-'];
var
  mStart: Integer;
  mLast: Char;
  mSet: string;
begin
  Result := (AFirst <> #0) and (Ahead(0) = '-') and (Ahead(1) <> ']');
  if not Result then
  begin
    Exit;
  end;
  mStart := FPos - 1;
  Inc(FPos);
  ReadBracketItem(mLast, mSet);
  if CharInSet(AFirst, cNoLimit) or CharInSet(mLast, cNoLimit) then
  begin
    FRejected := Copy(FPattern, mStart, FPos - mStart);
    Exit;
  end;
  AContent.AddRange(AFirst, mLast);
end;

procedure TPatternTranslator.TakeBracket;
var
  mContent: TBracketContent;
  mStart: Integer;
  mFirst: Boolean;
  mChar: Char;
  mSet: string;
begin
  mStart := FPos;
  mContent := Default(TBracketContent);
  mContent.Bytes := FBytes;
  mContent.Negated := Ahead(1) = '^';
  Inc(FPos, 1 + Ord(mContent.Negated));
  mFirst := True;
  // Ein „]“ an erster Stelle ist ein Zeichen.
  while (FRejected = '') and (FPos <= Length(FPattern)) and (mFirst or (FPattern[FPos] <> ']')) do
  begin
    mFirst := False;
    ReadBracketItem(mChar, mSet);
    if TakeRange(mChar, mContent) then
    begin
      Continue;
    end;
    if mChar = #0 then
    begin
      mContent.AddSet(mSet);
    end
    else
    begin
      mContent.Add(mChar);
    end;
  end;
  Inc(FPos);
  if (FRejected = '') and (mContent.Text = '') and not mContent.Negated and not mContent.HasWide then
  begin
    // Nur „\n“: Eine Zeile enthält kein Zeilenende.
    FRejected := Copy(FPattern, mStart, FPos - mStart);
  end;
  mSet := mContent.Text;
  if mContent.Negated then
  begin
    WideSet(IfThen(mSet = '', '.', mSet), True, 0);
  end
  else if mContent.HasWide then
  begin
    WideSet(mSet, False, 0);
  end
  else
  begin
    FGit.Append(mSet);
  end;
end;

procedure TPatternTranslator.Step;
var
  mChar: Char;
begin
  mChar := FPattern[FPos];
  case mChar of
    '\':
      TakeEscape;
    '[':
      TakeBracket;
    '(':
      TakeGroup;
    '{':
      TakeBrace;
    '*', '+', '?':
      begin
        FGit.Append(mChar);
        Inc(FPos);
        TakeQuantifierMode;
      end;
    '$':
      begin
        FGit.Append(cLineEnd);
        Inc(FPos);
      end;
    '^', '|', ')':
      begin
        FGit.Append(mChar);
        Inc(FPos);
      end;
    '.':
      begin
        WideSet('.', True, 1);
        Inc(FPos);
      end;
  else
    Literal(mChar);
    Inc(FPos);
  end;
end;

function TPatternTranslator.Run(out AGitPattern, ARejected: string): Boolean;
begin
  while (FRejected = '') and (FPos <= Length(FPattern)) do
  begin
    Step;
  end;
  AGitPattern := FGit.ToString;
  ARejected := FRejected;
  Result := FRejected = '';
end;

{ TGitRegex }

/// <summary>AText als wörtliches Muster; mit ABytes steht für jedes Zeichen außerhalb von ASCII cAnyBytes.</summary>
function Escaped(const AText: string; ABytes: Boolean): string;
var
  mBuilder: TStringBuilder;
  mChar: Char;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mChar in AText do
    begin
      if ABytes and TGitRegex.HasNonAscii(mChar) then
      begin
        mBuilder.Append(TGitRegex.cAnyBytes);
        Continue;
      end;
      if Pos(mChar, cPosixSpecial) > 0 then
      begin
        mBuilder.Append('\');
      end;
      mBuilder.Append(mChar);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TGitRegex.Escape(const AText: string): string;
begin
  Result := Escaped(AText, False);
end;

class function TGitRegex.HasNonAscii(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := False;
  for mChar in AText do
  begin
    Result := Result or (Ord(mChar) >= TTextEncodingProbe.cFirstNonAscii);
  end;
end;

class function TGitRegex.EscapeBytes(const AText: string): string;
begin
  Result := Escaped(AText, True);
end;

/// <summary>Übersetzt APattern; ABytes wie im Konstruktor des Übersetzers.</summary>
function Translated(const APattern: string; ABytes: Boolean; out AGitPattern, ARejected: string): Boolean;
var
  mTranslator: TPatternTranslator;
begin
  mTranslator := TPatternTranslator.Create(APattern, ABytes);
  try
    Result := mTranslator.Run(AGitPattern, ARejected);
  finally
    mTranslator.Free;
  end;
end;

class function TGitRegex.TryTranslate(const APattern: string; out AGitPattern, ARejected: string): Boolean;
begin
  Result := Translated(APattern, False, AGitPattern, ARejected);
end;

class function TGitRegex.TryTranslateBytes(const APattern: string; out AGitPattern: string): Boolean;
var
  mRejected: string;
begin
  Result := Translated(APattern, True, AGitPattern, mRejected);
end;

class function TGitRegex.MatchesNonAscii(const APattern: string): Boolean;
var
  mTranslator: TPatternTranslator;
  mPattern, mRejected: string;
begin
  mTranslator := TPatternTranslator.Create(APattern, True);
  try
    Result := mTranslator.Run(mPattern, mRejected) and mTranslator.Wide;
  finally
    mTranslator.Free;
  end;
end;

end.
