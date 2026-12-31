/// <summary>Kopfzeilen im Quelltext, an denen Marken offener Issues stehen.</summary>
/// <remarks>
/// Für die Marken hinter Methoden und Klassen (#2139): Der Editor fragt beim
/// Zeichnen je Zeile, deshalb wird nur diese Zeile gelesen, ohne Puffer, Parser
/// und Zeilennummern. So bleibt eine Marke an ihrer Methode, auch wenn darüber
/// Zeilen dazukommen, und jede Überladung bekommt sie.
/// - Methoden nur am Kopf im Implementierungsteil („procedure TKlasse.Methode“);
///   die Deklaration in der Klasse nennt den Klassennamen nicht.
/// - Typen an ihrer Deklaration („TKlasse = class(…)“, „TFarbe = (Rot, Gruen)“,
///   „TName = type string“), nicht an einer Vorwärtsdeklaration und nicht an
///   „class of“. Ein benannter Wert hinter „=“ sieht aus wie ein Typ; das Buch
///   der Nennungen kennt seinen Namen nicht, er bekommt also keine Marke.
/// - Generische Parameter entfallen: „TListe&lt;T&gt;.Add“ ist „TListe.Add“. Bei
///   verschachtelten Klassen zählen die letzten beiden Teile.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MentionHeads;

interface

type
  /// <summary>Liest die Kopfzeilen von Units, Typen und Methoden.</summary>
  TAtlasMentionHeads = class
  public
    /// <summary>„TKlasse.Methode“ bzw. „TKlasse“, wenn ALine der Kopf davon ist; sonst ''.</summary>
    class function SymbolOf(const ALine: string): string; static;
    /// <summary>ALine ist die Zeile „unit AUnitName“.</summary>
    class function IsUnitHead(const ALine, AUnitName: string): Boolean; static;
    /// <summary>Die letzten beiden Teile von AName („TOuter.TInner.Run“ wird „TInner.Run“); '' ohne Punkt.</summary>
    class function MemberOf(const AName: string): string; static;
    /// <summary>Zeile (ab 1) in AText, an der die Marke von ASymbol steht; 0 ohne. ASymbol '': 1.</summary>
    class function LineOf(const AText, ASymbol: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Chars,
  Atlas.Text.Lines;

const
  /// <summary>Wörter, mit denen der Kopf einer Methode beginnt.</summary>
  cRoutineWords: array[0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');
  /// <summary>Wörter, hinter denen auch eine Vorwärtsdeklaration oder „class of“ stehen kann.</summary>
  cForwardWords: array[0..2] of string = ('class', 'interface', 'dispinterface');

type
  /// <summary>Zerlegt eine Zeile von links in Wörter und Zeichen.</summary>
  THeadReader = record
  strict private
    /// <summary>Gelesene Zeile.</summary>
    FLine: string;
    /// <summary>Nächstes Zeichen (ab 1).</summary>
    FPos: Integer;
    /// <summary>Überspringt Leerzeichen und Tabulatoren.</summary>
    procedure SkipBlanks;
    /// <summary>Überspringt „&lt;…&gt;“ samt Verschachtelung an der Stelle FPos.</summary>
    procedure SkipTypeParameters;
  public
    /// <summary>Beginnt am Anfang von ALine.</summary>
    procedure Start(const ALine: string);
    /// <summary>Nächstes Wort; '' ohne (die Stelle bleibt stehen).</summary>
    function Word: string;
    /// <summary>Nächster Name mit Punkten, ohne generische Parameter.</summary>
    function QualifiedName: string;
    /// <summary>Überspringt AChar, wenn es als Nächstes kommt.</summary>
    function Take(AChar: Char): Boolean;
    /// <summary>Nichts mehr außer Leerraum.</summary>
    function AtEnd: Boolean;
  end;

/// <summary>Steht AWord in AWords (ohne Groß-/Kleinschreibung)?</summary>
function IsOneOf(const AWord: string; const AWords: array of string): Boolean;
var
  mWord: string;
begin
  for mWord in AWords do
  begin
    if SameText(mWord, AWord) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ THeadReader }

procedure THeadReader.Start(const ALine: string);
begin
  FLine := ALine;
  FPos := 1;
end;

procedure THeadReader.SkipBlanks;
begin
  while (FPos <= Length(FLine)) and (FLine[FPos] <= ' ') do
  begin
    Inc(FPos);
  end;
end;

procedure THeadReader.SkipTypeParameters;
var
  mDepth: Integer;
begin
  mDepth := 0;
  while FPos <= Length(FLine) do
  begin
    if FLine[FPos] = '<' then
    begin
      Inc(mDepth);
    end
    else if FLine[FPos] = '>' then
    begin
      Dec(mDepth);
    end;
    if mDepth = 0 then
    begin
      Exit;
    end;
    Inc(FPos);
  end;
end;

function THeadReader.Word: string;
var
  mStart: Integer;
begin
  SkipBlanks;
  mStart := FPos;
  while (FPos <= Length(FLine)) and TTextChars.IsIdentChar(FLine[FPos]) do
  begin
    Inc(FPos);
  end;
  Result := Copy(FLine, mStart, FPos - mStart);
end;

function THeadReader.QualifiedName: string;
begin
  Result := Word;
  if (Result <> '') and Take('<') then
  begin
    Dec(FPos);
    SkipTypeParameters;
    Inc(FPos);
  end;
  while (Result <> '') and Take('.') do
  begin
    Result := Result + '.' + QualifiedName;
  end;
end;

function THeadReader.Take(AChar: Char): Boolean;
begin
  SkipBlanks;
  Result := (FPos <= Length(FLine)) and (FLine[FPos] = AChar);
  if Result then
  begin
    Inc(FPos);
  end;
end;

function THeadReader.AtEnd: Boolean;
begin
  SkipBlanks;
  Result := FPos > Length(FLine);
end;

/// <summary>Beginnt an AReader (hinter „=“) ein Typ? Zahlen, Texte, Vorwärtsdeklarationen und „class of“ sind keiner.
/// </summary>
function StartsType(var AReader: THeadReader): Boolean;
var
  mWord: string;
begin
  if AReader.AtEnd or AReader.Take('(') or AReader.Take('^') then
  begin
    Exit(True);
  end;
  mWord := AReader.Word;
  Result := (mWord <> '') and not CharInSet(mWord[1], ['0'..'9']);
  if Result and IsOneOf(mWord, cForwardWords) then
  begin
    Result := not AReader.Take(';') and not SameText(AReader.Word, 'of');
  end;
end;

/// <summary>Typ, dessen Deklaration mit AName beginnt; AReader steht hinter dem Namen. '' ohne Typ.</summary>
function TypeOf(var AReader: THeadReader; const AName: string): string;
begin
  Result := '';
  if AReader.Take('=') and StartsType(AReader) then
  begin
    Result := AName;
  end;
end;

{ TAtlasMentionHeads }

class function TAtlasMentionHeads.SymbolOf(const ALine: string): string;
var
  mReader: THeadReader;
  mWord: string;
begin
  mReader.Start(ALine);
  mWord := mReader.QualifiedName;
  if SameText(mWord, 'class') then
  begin
    mWord := mReader.Word;
  end;
  if mWord = '' then
  begin
    Exit('');
  end;
  if IsOneOf(mWord, cRoutineWords) then
  begin
    Exit(MemberOf(mReader.QualifiedName));
  end;
  Result := TypeOf(mReader, mWord);
end;

class function TAtlasMentionHeads.IsUnitHead(const ALine, AUnitName: string): Boolean;
var
  mReader: THeadReader;
begin
  mReader.Start(ALine);
  Result := SameText(mReader.Word, 'unit') and SameText(mReader.QualifiedName, AUnitName);
end;

class function TAtlasMentionHeads.MemberOf(const AName: string): string;
var
  mParts: TArray<string>;
begin
  Result := '';
  mParts := AName.Split(['.']);
  if Length(mParts) >= 2 then
  begin
    Result := mParts[High(mParts) - 1] + '.' + mParts[High(mParts)];
  end;
end;

class function TAtlasMentionHeads.LineOf(const AText, ASymbol: string): Integer;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  if ASymbol = '' then
  begin
    Exit(1);
  end;
  mLines := TTextLines.SplitLines(AText);
  for mIndex := 0 to High(mLines) do
  begin
    if SameText(SymbolOf(mLines[mIndex]), ASymbol) then
    begin
      Exit(mIndex + 1);
    end;
  end;
  Result := 0;
end;

end.
