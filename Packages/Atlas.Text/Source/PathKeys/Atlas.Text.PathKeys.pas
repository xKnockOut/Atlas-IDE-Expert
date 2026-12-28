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

class function TPathKeys.KeyOf(const APath: string): string;
var
  mLength: Integer;
begin
  Result := AnsiUpperCase(StringReplace(Trim(APath), '/', cSeparator, [rfReplaceAll]));
  mLength := Length(Result);
  // Auch Leerraum vor dem Trenner am Ende: Der Schlüssel eines Schlüssels ist er selbst.
  while (mLength > 1) and ((Result[mLength] <= ' ') or (Result[mLength] = cSeparator) and
    (Result[mLength - 1] <> ':')) do
  begin
    Dec(mLength);
  end;
  SetLength(Result, mLength);
end;

/// <summary>Druckbares ASCII-Zeichen: Nur solche fallen beim Schlüssel nie am Rand weg und haben eine feste
/// Schreibweise groß.</summary>
function IsPlain(AChar: Char): Boolean;
begin
  Result := (AChar > ' ') and (AChar < #$007F);
end;

/// <summary>AChar (ASCII) wie im Schlüssel: groß, „/“ als „\“.</summary>
function PlainKey(AChar: Char): Char;
begin
  Result := UpCase(AChar);
  if Result = '/' then
  begin
    Result := cSeparator;
  end;
end;

/// <summary>Verschieden schon am Ende? Verglichen wird von hinten, wo sich Dateinamen unterscheiden, ohne einen Text
/// anzulegen; False heißt nur: Darüber entscheidet erst der Schlüssel.</summary>
function EndsDiffer(const ALeft, ARight: string): Boolean;
var
  mLeft, mRight: Integer;
begin
  mLeft := Length(ALeft);
  mRight := Length(ARight);
  // Leerraum und Trenner am Ende zählen nicht: Dann stehen die Zeichen beider Pfade nicht untereinander.
  if (mLeft = 0) or (mRight = 0) or not IsPlain(ALeft[mLeft]) or not IsPlain(ARight[mRight]) or
    (PlainKey(ALeft[mLeft]) = cSeparator) or (PlainKey(ARight[mRight]) = cSeparator) then
  begin
    Exit(False);
  end;
  while (mLeft > 0) and (mRight > 0) and ((ALeft[mLeft] = ARight[mRight]) or
    (IsPlain(ALeft[mLeft]) and IsPlain(ARight[mRight]) and (PlainKey(ALeft[mLeft]) = PlainKey(ARight[mRight])))) do
  begin
    Dec(mLeft);
    Dec(mRight);
  end;
  Result := (mLeft > 0) and (mRight > 0) and IsPlain(ALeft[mLeft]) and IsPlain(ARight[mRight]);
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
