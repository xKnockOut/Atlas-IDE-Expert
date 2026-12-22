/// <summary>Build-Ereignisse einer .dproj auswerten: absolute Pfade und Dateibefehle ohne Fehlerprüfung.</summary>
/// <remarks>
/// Gemeinsam für die Prüfregel release-build-events (Server) und den Release-Wächter der Build-Pipeline (Plugin,
/// #3950), rein auf Zeichenketten, ohne Dateisystem und ohne Windows:
/// - AbsolutePaths: Laufwerks- ("C:\", "C:/") und UNC-Pfade ("\\server") am Anfang eines Arguments; in
///   Anführungszeichen bis zum schließenden, sonst bis zum Leerraum, zu einem Operator der Kommandozeile
///   (&amp; | &lt; >) oder zum Semikolon einer Pfadliste. Makros wie $(OUTPUTPATH) zählen nicht.
/// - UncheckedCommands: copy, xcopy, del, erase, move oder robocopy ohne Auswertung. Geprüft gilt ein Befehl, wenn
///   dieselbe oder die nächste Zeile mit Befehl errorlevel prüft, die Zeile "||" enthält oder es der letzte Befehl
///   ist (dessen Rückgabewert bricht den Bau ab, außer mit IgnoreExitCode true bzw. CancelOnError false).
///   Heuristik: im Zweifel still.</remarks>
unit Atlas.Text.BuildEvents;

interface

type
  /// <summary>Ein Dateibefehl in einem Build-Ereignis: Befehlswort (klein, ohne @ und .exe) und Zeile ab 1.</summary>
  TBuildEventCommand = record
    Name: string;
    Line: Integer;
  end;

  TBuildEventScan = class
  public const
    /// <summary>Eigenschaften der .dproj mit den Befehlen der Build-Ereignisse.</summary>
    cEvents: array[0..2] of string = ('PreBuildEvent', 'PreLinkEvent', 'PostBuildEvent');
    /// <summary>Endungen der Eigenschaften „Rückgabewert übergehen“ und „Bei Fehler abbrechen“ (an den Namen des
    /// Ereignisses angehängt).</summary>
    cIgnoreExitCode = 'IgnoreExitCode';
    cCancelOnError = 'CancelOnError';
  public
    /// <summary>Absolute Pfade (Laufwerk oder UNC) im Befehlstext ACommand in der Reihenfolge des Vorkommens.
    /// </summary>
    class function AbsolutePaths(const ACommand: string): TArray<string>; static;
    /// <summary>Liegt APath im Ordner AFolder oder darunter? Ganze Ordner, "/" und "\" gleich, ohne Rücksicht auf
    /// Groß- und Kleinschreibung; ".." im Pfad und ein leerer Ordner ergeben False.</summary>
    class function IsBelow(const APath, AFolder: string): Boolean; static;
    /// <summary>Dateibefehle in ACommand, deren Fehler niemand prüft. ALastCounts: Der Rückgabewert des letzten
    /// Befehls bricht den Bau nicht ab, der letzte zählt dann auch.</summary>
    class function UncheckedCommands(const ACommand: string; ALastCounts: Boolean): TArray<TBuildEventCommand>;
      static;
    /// <summary>Bricht der Rückgabewert des letzten Befehls den Bau nicht ab? Werte von &lt;Ereignis>IgnoreExitCode
    /// (true) und &lt;Ereignis>CancelOnError (false); leer = nicht gesetzt.</summary>
    class function IgnoresExitCode(const AIgnoreExitCode, ACancelOnError: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Befehle, deren Fehler sonst unbemerkt bleibt (Datei fehlt, Bau trotzdem grün).</summary>
  cFileCommands: array[0..5] of string = ('copy', 'xcopy', 'del', 'erase', 'move', 'robocopy');
  /// <summary>Zeichen vor einem Pfad: Anfang eines Arguments.</summary>
  cPathStarts = [' ', #9, '"', '''', '=', '(', ',', ';', '<', '>', '&', '|'];
  /// <summary>Ende eines Pfads ohne Anführungszeichen: Leerraum, Operator der Kommandozeile oder Pfadliste.</summary>
  cPathEnds = [' ', #9, #13, #10, '&', '|', '<', '>', ';'];
  /// <summary>Länge von "C:\" bzw. "\\s".</summary>
  cPathPrefixLength = 3;

/// <summary>Beginnt an AIndex von AText ein Laufwerkspfad ("C:\", "C:/") oder ein UNC-Pfad ("\\server")?</summary>
function IsAbsoluteAt(const AText: string; AIndex: Integer): Boolean;
var
  mFirst: Char;
begin
  if (AIndex + cPathPrefixLength - 1 > Length(AText)) or ((AIndex > 1) and not CharInSet(AText[AIndex - 1],
    cPathStarts)) then
  begin
    Exit(False);
  end;
  mFirst := AText[AIndex];
  if CharInSet(mFirst, ['A'..'Z', 'a'..'z']) and (AText[AIndex + 1] = ':') then
  begin
    Exit(CharInSet(AText[AIndex + 2], ['\', '/']));
  end;
  Result := (mFirst = '\') and (AText[AIndex + 1] = '\') and CharInSet(AText[AIndex + 2],
    ['A'..'Z', 'a'..'z', '0'..'9']);
end;

/// <summary>Der Pfad ab AIndex von AText: in Anführungszeichen bis zum schließenden, sonst bis zu einem
/// Zeichen aus cPathEnds.</summary>
function PathAt(const AText: string; AIndex: Integer): string;
var
  mEnd: Integer;
  mQuoted: Boolean;
begin
  mQuoted := (AIndex > 1) and (AText[AIndex - 1] = '"');
  mEnd := AIndex;
  while (mEnd <= Length(AText)) and (AText[mEnd] <> '"') and (mQuoted or not CharInSet(AText[mEnd],
    cPathEnds)) do
  begin
    Inc(mEnd);
  end;
  Result := Copy(AText, AIndex, mEnd - AIndex);
end;

/// <summary>Leerzeile, rem- oder ::-Kommentar?</summary>
function IsBlankLine(const ALine: string): Boolean;
begin
  Result := (ALine = '') or StartsStr('::', ALine) or SameText(ALine, 'rem') or StartsText('rem ', ALine);
end;

/// <summary>Befehlswort der Zeile ALine in Kleinschreibung, ohne führendes @ und ohne .exe.</summary>
function CommandWord(const ALine: string): string;
var
  mEnd: Integer;
begin
  Result := LowerCase(ALine);
  if StartsStr('@', Result) then
  begin
    Result := TrimLeft(Copy(Result, 2, MaxInt));
  end;
  mEnd := Pos(' ', Result);
  if mEnd > 0 then
  begin
    Result := Copy(Result, 1, mEnd - 1);
  end;
  if EndsStr('.exe', Result) then
  begin
    Result := Copy(Result, 1, Length(Result) - Length('.exe'));
  end;
end;

/// <summary>Index der nächsten Zeile mit Befehl nach AIndex in ALines; -1 ohne.</summary>
function NextCommand(const ALines: TArray<string>; AIndex: Integer): Integer;
begin
  Result := AIndex + 1;
  while (Result <= High(ALines)) and IsBlankLine(ALines[Result]) do
  begin
    Inc(Result);
  end;
  if Result > High(ALines) then
  begin
    Result := -1;
  end;
end;

/// <summary>Ist der Befehl in Zeile AIndex von ALines ungeprüft? ALastCounts: Der Rückgabewert des letzten Befehls
/// bricht den Bau nicht ab.</summary>
function IsUnchecked(const ALines: TArray<string>; AIndex: Integer; ALastCounts: Boolean): Boolean;
var
  mNext: Integer;
begin
  if (Pos('||', ALines[AIndex]) > 0) or ContainsText(ALines[AIndex], 'errorlevel') then
  begin
    Exit(False);
  end;
  mNext := NextCommand(ALines, AIndex);
  if mNext < 0 then
  begin
    Exit(ALastCounts);
  end;
  Result := not ContainsText(ALines[mNext], 'errorlevel');
end;

/// <summary>APath mit "\" als Trenner, ohne "\" am Ende.</summary>
function Folded(const APath: string): string;
begin
  Result := StringReplace(Trim(APath), '/', '\', [rfReplaceAll]);
  while EndsStr('\', Result) do
  begin
    Result := Copy(Result, 1, Length(Result) - 1);
  end;
end;

{ TBuildEventScan }

class function TBuildEventScan.AbsolutePaths(const ACommand: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 1 to Length(ACommand) do
  begin
    if IsAbsoluteAt(ACommand, mIndex) then
    begin
      Result := Result + [PathAt(ACommand, mIndex)];
    end;
  end;
end;

class function TBuildEventScan.IsBelow(const APath, AFolder: string): Boolean;
var
  mPath, mFolder: string;
begin
  mPath := Folded(APath);
  mFolder := Folded(AFolder);
  if (mFolder = '') or ContainsStr(mPath, '..') then
  begin
    Exit(False);
  end;
  Result := SameText(mPath, mFolder) or StartsText(mFolder + '\', mPath);
end;

class function TBuildEventScan.UncheckedCommands(const ACommand: string;
  ALastCounts: Boolean): TArray<TBuildEventCommand>;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mItem: TBuildEventCommand;
begin
  Result := nil;
  mLines := StringReplace(ACommand, #13, '', [rfReplaceAll]).Split([#10]);
  for mIndex := 0 to High(mLines) do
  begin
    mLines[mIndex] := Trim(mLines[mIndex]);
  end;
  for mIndex := 0 to High(mLines) do
  begin
    mItem.Name := CommandWord(mLines[mIndex]);
    mItem.Line := mIndex + 1;
    if (IndexStr(mItem.Name, cFileCommands) >= 0) and IsUnchecked(mLines, mIndex, ALastCounts) then
    begin
      Result := Result + [mItem];
    end;
  end;
end;

class function TBuildEventScan.IgnoresExitCode(const AIgnoreExitCode, ACancelOnError: string): Boolean;
begin
  Result := SameText(Trim(AIgnoreExitCode), 'true') or SameText(Trim(ACancelOnError), 'false');
end;

end.
