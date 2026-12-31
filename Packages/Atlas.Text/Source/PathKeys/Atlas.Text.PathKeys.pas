/// <summary>Schlüssel für Datei- und Ordnerpfade: entscheidet als einzige Stelle, ob zwei Pfade dieselbe Datei
/// meinen.</summary>
/// <remarks>
/// Verglichen wird wie unter Windows, auf jedem System gleich: Atlas prüft Delphi-Projekte, deren Projektdateien
/// dieselbe Unit oft verschieden geschrieben nennen, und Baselines entstehen unter Windows und werden unter Linux
/// gelesen. "." und ".." sowie relative Pfade löst der Aufrufer vorher auf (TTextUris.NormalizePath).</remarks>
unit Atlas.Text.PathKeys;

interface

type
  TPathKeys = record
  public
    /// <summary>Schlüssel von APath für Wörterbücher, Mengen und Vergleiche: „\“ als Trenner, ohne Trenner am Ende
    /// (außer bei „\“ und „C:\“) und ohne Leerraum am Rand, Groß-/Kleinschreibung aller Buchstaben (auch Umlaute)
    /// angeglichen. Nicht zum Anzeigen oder Öffnen gedacht.</summary>
    class function KeyOf(const APath: string): string; static;
    /// <summary>Schlüssel der Zeile ALine in der Datei APath (KeyOf, „|“, Zeilennummer), etwa für Haltepunkte.</summary>
    class function LineKey(const APath: string; ALine: Integer): string; static;
    /// <summary>Meinen ALeft und ARight dieselbe Datei oder denselben Ordner?</summary>
    class function Same(const ALeft, ARight: string): Boolean; static;
    /// <summary>Liegt APath unterhalb des Ordners AFolder, gleich wie tief? False für den Ordner selbst und bei leerem
    /// AFolder.</summary>
    class function IsInside(const APath, AFolder: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Trenner im Schlüssel, unter jedem System.</summary>
  cSeparator = '\';

/// <summary>AChar (ASCII) wie im Schlüssel: groß, „/“ als „\“.</summary>
function PlainKey(AChar: Char): Char;
begin
  Result := AChar;
  if (AChar >= 'a') and (AChar <= 'z') then
  begin
    Result := Char(Ord(AChar) - (Ord('a') - Ord('A')));
  end
  else if AChar = '/' then
  begin
    Result := cSeparator;
  end;
end;

/// <summary>Letztes Zeichen von APath ab AFirst, das im Schlüssel bleibt: Leerraum und Trenner am Ende zählen nicht,
/// außer dem einzelnen „\“ und dem hinter dem Laufwerk („C:\“).</summary>
function LastOf(const APath: string; AFirst: Integer): Integer;
begin
  Result := Length(APath);
  while (Result > AFirst) and ((APath[Result] <= ' ') or CharInSet(APath[Result], [cSeparator, '/']) and
    (APath[Result - 1] <> ':')) do
  begin
    Dec(Result);
  end;
end;

/// <summary>ASCII-Pfad als Schlüssel in einem Durchgang; False, wenn ein anderes Zeichen vorkommt. Schlüssel werden bei
/// jeder Suche nach einer Datei gebildet, und ein Schlüssel bleibt hier ohne neuen Text er selbst.</summary>
function AsciiKey(const APath: string; AFirst, ALast: Integer; out AKey: string): Boolean;
var
  mIndex: Integer;
  mIsKey: Boolean;
begin
  Result := True;
  mIsKey := (AFirst = 1) and (ALast = Length(APath));
  for mIndex := AFirst to ALast do
  begin
    if APath[mIndex] > #$007E then
    begin
      Exit(False);
    end;
    mIsKey := mIsKey and (APath[mIndex] = PlainKey(APath[mIndex]));
  end;
  if mIsKey then
  begin
    AKey := APath;
    Exit;
  end;
  AKey := Copy(APath, AFirst, ALast - AFirst + 1);
  for mIndex := 1 to Length(AKey) do
  begin
    AKey[mIndex] := PlainKey(AKey[mIndex]);
  end;
end;

class function TPathKeys.KeyOf(const APath: string): string;
var
  mFirst, mLast: Integer;
begin
  mFirst := 1;
  while (mFirst <= Length(APath)) and (APath[mFirst] <= ' ') do
  begin
    Inc(mFirst);
  end;
  if mFirst > Length(APath) then
  begin
    Exit('');
  end;
  // Der Schlüssel eines Schlüssels ist er selbst.
  mLast := LastOf(APath, mFirst);
  if not AsciiKey(APath, mFirst, mLast, Result) then
  begin
    Result := AnsiUpperCase(StringReplace(Copy(APath, mFirst, mLast - mFirst + 1), '/', cSeparator, [rfReplaceAll]));
  end;
end;

/// <summary>Druckbares ASCII-Zeichen: Nur solche fallen beim Schlüssel nie am Rand weg und haben eine feste
/// Schreibweise groß.</summary>
function IsPlain(AChar: Char): Boolean;
begin
  Result := (AChar > ' ') and (AChar < #$007F);
end;

/// <summary>Zählt das letzte Zeichen von APath im Schlüssel, und zwar als gewöhnliches Zeichen? Leerraum und Trenner am
/// Ende fallen weg.</summary>
function EndCounts(const APath: string): Boolean;
var
  mLast: Integer;
begin
  mLast := Length(APath);
  Result := (mLast > 0) and IsPlain(APath[mLast]) and (PlainKey(APath[mLast]) <> cSeparator);
end;

/// <summary>Stehen beide Zeichen sicher für dasselbe Zeichen des Schlüssels?</summary>
function SameKeyChar(ALeft, ARight: Char): Boolean;
begin
  Result := (ALeft = ARight) or (IsPlain(ALeft) and IsPlain(ARight) and (PlainKey(ALeft) = PlainKey(ARight)));
end;

/// <summary>Verschieden schon am Ende? Verglichen wird von hinten, wo sich Dateinamen unterscheiden, ohne einen Text
/// anzulegen; False heißt nur: Darüber entscheidet erst der Schlüssel.</summary>
function EndsDiffer(const ALeft, ARight: string): Boolean;
var
  mLeft, mRight: Integer;
begin
  // Sonst stehen die Zeichen beider Pfade nicht untereinander.
  if not EndCounts(ALeft) or not EndCounts(ARight) then
  begin
    Exit(False);
  end;
  mLeft := Length(ALeft);
  mRight := Length(ARight);
  while (mLeft > 0) and (mRight > 0) and SameKeyChar(ALeft[mLeft], ARight[mRight]) do
  begin
    Dec(mLeft);
    Dec(mRight);
  end;
  Result := (mLeft > 0) and (mRight > 0) and IsPlain(ALeft[mLeft]) and IsPlain(ARight[mRight]);
end;

class function TPathKeys.LineKey(const APath: string; ALine: Integer): string;
begin
  Result := KeyOf(APath) + '|' + IntToStr(ALine);
end;

class function TPathKeys.Same(const ALeft, ARight: string): Boolean;
begin
  // Beide Abkürzungen ändern das Ergebnis nicht; die Namensauflösung vergleicht Dateien sehr oft.
  Result := (ALeft = ARight) or (not EndsDiffer(ALeft, ARight) and (KeyOf(ALeft) = KeyOf(ARight)));
end;

class function TPathKeys.IsInside(const APath, AFolder: string): Boolean;
var
  mPath, mFolder: string;
begin
  mFolder := KeyOf(AFolder);
  if mFolder = '' then
  begin
    Exit(False);
  end;
  if mFolder[Length(mFolder)] <> cSeparator then
  begin
    mFolder := mFolder + cSeparator;
  end;
  mPath := KeyOf(APath);
  Result := (Length(mPath) > Length(mFolder)) and mPath.StartsWith(mFolder);
end;

end.
