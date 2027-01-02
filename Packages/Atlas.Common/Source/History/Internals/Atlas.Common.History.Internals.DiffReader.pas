/// <summary>Gemeinsamer Leser für Unterschiede im Format „unified diff“ von git und svn: Dateikopf, Abschnitte und
/// ihre Zeilen.</summary>
/// <remarks>
/// Ein Leser für --changed-lines (TChangedFiles), die Symbolhistorie (TSymbolCommits) und die Suche im Verlauf
/// (TTextHistory), damit alle denselben Dateikopf und dieselben Zeilennummern sehen.
///
///   diff --git a/Src/A.pas b/Src/A.pas     neue Datei, die Namen gelten nicht mehr
///   --- a/Src/A.pas                        alter Name, bei svn ohne „a/“ und mit „(revision 12)“ hinter dem Tabulator
///   +++ b/Src/A.pas                        neuer Name; /dev/null bei gelöschten Dateien
///   Binary files a/A.dcu and b/A.dcu differ
///   @@ -10,2 +12,3 @@ procedure X;         Abschnitt: 2 Zeilen ab 10 im alten, 3 Zeilen ab 12 im neuen Stand
///
/// Wo ein Abschnitt endet, sagen seine Zeilenzahlen: Die entfernte Zeile „-- x“ steht als „--- x“ im Unterschied, die
/// neue Zeile „++ x“ als „+++ x“, und beide sind kein Dateikopf. Eine Zeile, die in keinen Abschnitt passt, beendet ihn
/// auch vorzeitig.
///
/// Namen mit Sonderzeichen setzt git in Anführungszeichen, an Namen mit Leerzeichen hängt es einen Tabulator; beides
/// ist in OldName und NewName weg. Die Vorsätze „a/“ und „b/“ gibt es nur mit den Optionen TSymbolCommits.PatchOptions
/// sicher.</remarks>
unit Atlas.Common.History.Internals.DiffReader;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Zeile. FileStart: „diff --git …“; OldName, NewName: „--- …“, „+++ …“; Binary: „Binary files …
  /// differ“; Hunk: „@@ …“; Added, Removed, Context: Zeile eines Abschnitts; Other: alles andere.</summary>
  TDiffLineKind = (Other, FileStart, OldName, NewName, Binary, Hunk, Added, Removed, Context);
{$SCOPEDENUMS OFF}

  /// <summary>Kopf eines Abschnitts „@@ -a[,b] +c[,d] @@“; eine fehlende Zahl der Zeilen heißt 1.</summary>
  TDiffHunk = record
    /// <summary>Erste Zeile (ab 1) im alten Stand; ohne Zeilen dort die Zeile davor.</summary>
    OldStart: Integer;
    /// <summary>Zeilen im alten Stand.</summary>
    OldCount: Integer;
    /// <summary>Erste Zeile (ab 1) im neuen Stand; ohne Zeilen dort die Zeile davor.</summary>
    NewStart: Integer;
    /// <summary>Zeilen im neuen Stand.</summary>
    NewCount: Integer;
    /// <summary>Liest ALine; False, wenn sie kein Kopf eines Abschnitts ist.</summary>
    class function TryParse(const ALine: string; out AHunk: TDiffHunk): Boolean; static;
  end;

  /// <summary>Liest einen Unterschied Zeile für Zeile; Anfangszustand ist Default(TDiffReader).</summary>
  TDiffReader = record
  private
    /// <summary>Alter Name ohne Anführungszeichen, mit Vorsatz.</summary>
    FOldName: string;
    /// <summary>Neuer Name ohne Anführungszeichen, mit Vorsatz.</summary>
    FNewName: string;
    /// <summary>Kopf des letzten Abschnitts.</summary>
    FHunk: TDiffHunk;
    /// <summary>Zeilen des alten Stands, die im Abschnitt noch fehlen.</summary>
    FOldLeft: Integer;
    /// <summary>Zeilen des neuen Stands, die im Abschnitt noch fehlen.</summary>
    FNewLeft: Integer;
    /// <summary>Zeile (ab 0) des neuen Stands, an der die zuletzt gelesene steht.</summary>
    FNewLine: Integer;
    /// <summary>Zeile (ab 0) des neuen Stands, an der die nächste Zeile des Abschnitts steht.</summary>
    FNextLine: Integer;
    /// <summary>Liest ALine als Zeile des laufenden Abschnitts; False, wenn sie nicht dazugehört.</summary>
    function ReadBody(const ALine: string; out AKind: TDiffLineKind): Boolean;
    /// <summary>Beginnt den Abschnitt AHunk.</summary>
    procedure StartHunk(const AHunk: TDiffHunk);
    /// <summary>Übernimmt die Namen aus „Binary files … and … differ“; False bei jeder anderen Zeile.</summary>
    function ReadBinary(const ALine: string): Boolean;
  public
    /// <summary>Liest die nächste Zeile ALine (ohne Zeilenende) und nennt ihre Art.</summary>
    function Read(const ALine: string): TDiffLineKind;
    /// <summary>Pfad im alten Stand ohne „a/“; '' ohne diesen Vorsatz, also auch bei einer neuen Datei.</summary>
    function OldPath: string;
    /// <summary>Pfad im neuen Stand ohne „b/“; '' ohne diesen Vorsatz, also auch bei einer gelöschten Datei.</summary>
    function NewPath: string;
    /// <summary>Pfad im neuen Stand, bei einer gelöschten Datei der im alten.</summary>
    function Path: string;
    /// <summary>Alter Name mit Vorsatz, wie git oder svn ihn schreibt.</summary>
    property OldName: string read FOldName;
    /// <summary>Neuer Name mit Vorsatz, wie git oder svn ihn schreibt.</summary>
    property NewName: string read FNewName;
    /// <summary>Kopf des letzten Abschnitts.</summary>
    property Hunk: TDiffHunk read FHunk;
    /// <summary>Zeile (ab 0) des neuen Stands nach Added und Context; nach Removed die, vor der die entfernte stand.
    /// </summary>
    property NewLine: Integer read FNewLine;
    /// <summary>Pfad aus Git ohne Anführungszeichen; "\303\244" wird zu "ä".</summary>
    class function UnquotePath(const APath: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  System.SysUtils,
  Atlas.Text.Encoding;

const
  /// <summary>Beginn der Zeile, mit der git den Unterschied einer Datei einleitet.</summary>
  cFileStart = 'diff --git ';
  /// <summary>Beginn der Zeile mit dem alten Namen.</summary>
  cOldName = '--- ';
  /// <summary>Beginn der Zeile mit dem neuen Namen.</summary>
  cNewName = '+++ ';
  /// <summary>Vorsatz im alten Stand.</summary>
  cOldPrefix = 'a/';
  /// <summary>Vorsatz im neuen Stand.</summary>
  cNewPrefix = 'b/';
  /// <summary>Beginn eines Abschnitts.</summary>
  cHunkStart = '@@ -';
  /// <summary>Ende der Zeilenangaben eines Abschnitts.</summary>
  cHunkEnd = ' @@';

/// <summary>Byte einer Escape-Folge ab AIndex (Zeichen nach dem Backslash): drei Oktalziffern, \t, \n, \r oder
/// das Zeichen selbst. AIndex steht danach auf dem letzten Zeichen der Folge.</summary>
function EscapedByte(const APath: string; var AIndex: Integer): Byte;
begin
  if CharInSet(APath[AIndex], ['0'..'7']) and (AIndex + 2 < Length(APath)) then
  begin
    Result := (Ord(APath[AIndex]) - Ord('0')) * 64 + (Ord(APath[AIndex + 1]) - Ord('0')) * 8 +
      Ord(APath[AIndex + 2]) - Ord('0');
    Inc(AIndex, 2);
    Exit;
  end;
  case APath[AIndex] of
    't':
      Result := 9;
    'n':
      Result := 10;
    'r':
      Result := 13;
  else
    Result := Byte(Ord(APath[AIndex]));
  end;
end;

/// <summary>Zeilenangabe „-a[,b]“ bzw. „+c[,d]“ mit dem Vorzeichen ASign.</summary>
function TryRange(const AText, ASign: string; out AStart, ACount: Integer): Boolean;
var
  mParts: TArray<string>;
begin
  AStart := 0;
  ACount := 1;
  mParts := AText.Substring(1).Split([',']);
  Result := StartsStr(ASign, AText) and (Length(mParts) in [1, 2]) and TryStrToInt(mParts[0], AStart) and
    ((Length(mParts) = 1) or TryStrToInt(mParts[1], ACount));
end;

/// <summary>Name aus dem Rest einer Kopfzeile: bis zum Tabulator, ohne Anführungszeichen.</summary>
function NameOf(const AText: string): string;
begin
  Result := '';
  // Zu einem leeren Text liefert Split unter Delphi kein Element.
  if AText <> '' then
  begin
    Result := TDiffReader.UnquotePath(AText.Split([#9])[0].TrimRight([#13]));
  end;
end;

/// <summary>AName ohne den Vorsatz APrefix; '' ohne diesen Vorsatz.</summary>
function WithoutPrefix(const AName, APrefix: string): string;
begin
  Result := '';
  if StartsStr(APrefix, AName) then
  begin
    Result := AName.Substring(Length(APrefix));
  end;
end;

{ TDiffHunk }

class function TDiffHunk.TryParse(const ALine: string; out AHunk: TDiffHunk): Boolean;
var
  mParts: TArray<string>;
  mStart: Integer;
begin
  AHunk := Default(TDiffHunk);
  mStart := Length(cHunkStart);
  Result := StartsStr(cHunkStart, ALine) and (PosEx(cHunkEnd, ALine, mStart) > 0);
  if Result then
  begin
    mParts := Copy(ALine, mStart, PosEx(cHunkEnd, ALine, mStart) - mStart).Split([' ']);
    Result := (Length(mParts) = 2) and TryRange(mParts[0], '-', AHunk.OldStart, AHunk.OldCount) and
      TryRange(mParts[1], '+', AHunk.NewStart, AHunk.NewCount);
  end;
end;

{ TDiffReader }

class function TDiffReader.UnquotePath(const APath: string): string;
var
  mBytes: TBytes;
  mIndex: Integer;
begin
  if (Length(APath) < 2) or (APath[1] <> '"') or (APath[Length(APath)] <> '"') then
  begin
    Exit(APath);
  end;
  mBytes := nil;
  mIndex := 2;
  while mIndex < Length(APath) do
  begin
    if (APath[mIndex] = '\') and (mIndex + 1 < Length(APath)) then
    begin
      Inc(mIndex);
      mBytes := mBytes + [EscapedByte(APath, mIndex)];
    end
    else if Ord(APath[mIndex]) < 128 then
    begin
      mBytes := mBytes + [Byte(Ord(APath[mIndex]))];
    end
    else
    begin
      // Zeichen außerhalb von ASCII ohne Oktalfolge: als UTF-8 übernehmen.
      mBytes := mBytes + TEncoding.UTF8.GetBytes(string(APath[mIndex]));
    end;
    Inc(mIndex);
  end;
  // Ein Name in der Codepage des Systems ist kein UTF-8; Delphi bräche mit EEncodingError ab.
  if TTextEncodingProbe.IsValidUtf8(mBytes, 0) then
  begin
    Result := TEncoding.UTF8.GetString(mBytes);
  end
  else
  begin
    Result := TEncoding.ANSI.GetString(mBytes);
  end;
end;

function TDiffReader.OldPath: string;
begin
  Result := WithoutPrefix(FOldName, cOldPrefix);
end;

function TDiffReader.NewPath: string;
begin
  Result := WithoutPrefix(FNewName, cNewPrefix);
end;

function TDiffReader.Path: string;
begin
  Result := NewPath;
  if Result = '' then
  begin
    Result := OldPath;
  end;
end;

function TDiffReader.ReadBody(const ALine: string; out AKind: TDiffLineKind): Boolean;
begin
  AKind := TDiffLineKind.Other;
  // Mit diff.suppressBlankEmpty schreibt git leere unveränderte Zeilen ohne das Leerzeichen davor.
  case ALine.PadRight(1)[1] of
    '+':
      AKind := TDiffLineKind.Added;
    '-':
      AKind := TDiffLineKind.Removed;
    ' ':
      AKind := TDiffLineKind.Context;
    '\':
      // „\ No newline at end of file“ steht zwischen den Zeilen und zählt nicht mit.
      Exit(True);
  end;
  Dec(FOldLeft, Ord(AKind in [TDiffLineKind.Removed, TDiffLineKind.Context]));
  Dec(FNewLeft, Ord(AKind in [TDiffLineKind.Added, TDiffLineKind.Context]));
  Result := (AKind <> TDiffLineKind.Other) and (FOldLeft >= 0) and (FNewLeft >= 0);
  FNewLine := FNextLine;
  if Result then
  begin
    Inc(FNextLine, Ord(AKind <> TDiffLineKind.Removed));
  end
  else
  begin
    FOldLeft := 0;
    FNewLeft := 0;
  end;
end;

procedure TDiffReader.StartHunk(const AHunk: TDiffHunk);
begin
  FHunk := AHunk;
  FOldLeft := AHunk.OldCount;
  FNewLeft := AHunk.NewCount;
  // „+7,0“: Im neuen Stand steht nichts, die entfernten Zeilen standen hinter Zeile 7.
  FNextLine := AHunk.NewStart - Ord(AHunk.NewCount > 0);
  FNewLine := FNextLine;
end;

function TDiffReader.ReadBinary(const ALine: string): Boolean;
const
  cStart = 'Binary files ';
  cEnd = ' differ';
  /// <summary>Womit der neue Name beginnen kann.</summary>
  cNewNames: array[0..2] of string = (' and b/', ' and "b/', ' and /dev/null');
var
  mNames, mNew: string;
  mPos: Integer;
begin
  mNames := TrimRight(ALine);
  mPos := -1;
  if StartsStr(cStart, mNames) and EndsStr(cEnd, mNames) then
  begin
    mNames := mNames.Substring(Length(cStart), Length(mNames) - Length(cStart) - Length(cEnd));
    for mNew in cNewNames do
    begin
      if mPos < 0 then
      begin
        mPos := mNames.LastIndexOf(mNew);
      end;
    end;
  end;
  Result := mPos >= 0;
  if Result then
  begin
    FOldName := NameOf(mNames.Substring(0, mPos));
    FNewName := NameOf(mNames.Substring(mPos + Length(' and ')));
  end;
end;

function TDiffReader.Read(const ALine: string): TDiffLineKind;
var
  mHunk: TDiffHunk;
begin
  if ((FOldLeft > 0) or (FNewLeft > 0)) and ReadBody(ALine, Result) then
  begin
    Exit;
  end;
  Result := TDiffLineKind.Other;
  if StartsStr(cFileStart, ALine) then
  begin
    FOldName := '';
    FNewName := '';
    Result := TDiffLineKind.FileStart;
  end
  else if StartsStr(cOldName, ALine) then
  begin
    FOldName := NameOf(ALine.Substring(Length(cOldName)));
    Result := TDiffLineKind.OldName;
  end
  else if StartsStr(cNewName, ALine) then
  begin
    FNewName := NameOf(ALine.Substring(Length(cNewName)));
    Result := TDiffLineKind.NewName;
  end
  else if TDiffHunk.TryParse(ALine, mHunk) then
  begin
    StartHunk(mHunk);
    Result := TDiffLineKind.Hunk;
  end
  else if ReadBinary(ALine) then
  begin
    Result := TDiffLineKind.Binary;
  end;
end;

end.
