/// <summary>Build-Ereignisse einer .dproj auswerten: absolute Pfade und Dateibefehle ohne Fehlerprüfung.</summary>
/// <remarks>
/// Gemeinsam für die Prüfregel release-build-events (Server) und den Release-Wächter der Build-Pipeline (Plugin,
/// #3950), rein auf Zeichenketten, ohne Dateisystem und ohne Windows:
/// - AbsolutePaths: Laufwerks- ("C:\", "C:/") und UNC-Pfade ("\\server") am Anfang eines Arguments; in
///   Anführungszeichen bis zum schließenden, sonst bis zum Leerraum, zu einem Operator der Kommandozeile
///   (&amp; | &lt; >) oder zum Semikolon einer Pfadliste. Makros wie $(OUTPUTPATH) zählen nicht.
/// - IsBelow, StartsAt: gehört ein Pfad zum Projektordner bzw. geht er von ihm aus? Server und Plugin entscheiden
///   damit gleich.
/// - UncheckedCommands: copy, xcopy, del, erase, move oder robocopy ohne Auswertung. Geprüft gilt ein Befehl, wenn
///   dieselbe oder die nächste Zeile mit Befehl errorlevel prüft, die Zeile "||" enthält oder es der letzte Befehl
///   ist (dessen Rückgabewert bricht den Bau ab, außer mit IgnoreExitCode true bzw. CancelOnError false).
///   Heuristik: im Zweifel still.
/// - Kommentarzeilen (rem, @rem, ::, @::) führt cmd nicht aus: Ihre Pfade zählen nicht, und sie sind kein Befehl.
/// </remarks>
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
    /// <summary>Absolute Pfade (Laufwerk oder UNC) im Befehlstext ACommand in der Reihenfolge des Vorkommens, ohne die
    /// in Kommentarzeilen.</summary>
    class function AbsolutePaths(const ACommand: string): TArray<string>; static;
    /// <summary>Liegt APath im Ordner AFolder oder darunter? Ganze Ordner, "/" und "\" gleich, "." und ".."
    /// aufgelöst, ohne Rücksicht auf Groß- und Kleinschreibung; ein leerer Ordner ergibt False.</summary>
    class function IsBelow(const APath, AFolder: string): Boolean; static;
    /// <summary>Geht APath vom Ordner AFolder aus: liegt er darin oder führt er wörtlich von dort nach oben
    /// (C:\P\..\tools, aufgelöst aus $(MSBuildProjectDirectory)\..\tools)? Er zieht dann mit dem Projekt um.</summary>
    class function StartsAt(const APath, AFolder: string): Boolean; static;
    /// <summary>Dateibefehle in ACommand, deren Fehler niemand prüft. ALastCounts: Der Rückgabewert des letzten
    /// Befehls bricht den Bau nicht ab, der letzte zählt dann auch.</summary>
    class function UncheckedCommands(const ACommand: string; ALastCounts: Boolean): TArray<TBuildEventCommand>;
      static;
    /// <summary>Bricht der Rückgabewert des letzten Befehls den Bau nicht ab? Werte von &lt;Ereignis>IgnoreExitCode
    /// (true) und &lt;Ereignis>CancelOnError (false); leer = nicht gesetzt.</summary>
    class function IgnoresExitCode(const AIgnoreExitCode, ACancelOnError: string): Boolean; static;
    /// <summary>Kommt der Name eines der Ereignisse (cEvents) in AText vor? Ohne ihn hat eine .dproj kein
    /// Build-Ereignis, und die Auswertung je Konfiguration und Plattform kann entfallen.</summary>
    class function Mentions(const AText: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.PathKeys;

const
  /// <summary>Befehle, deren Fehler sonst unbemerkt bleibt (Datei fehlt, Bau trotzdem grün).</summary>
  cFileCommands: array[0..5] of string = ('copy', 'xcopy', 'del', 'erase', 'move', 'robocopy');
  /// <summary>Zeichen vor einem Pfad: Anfang eines Arguments.</summary>
  cPathStarts = [' ', #9, '"', '''', '=', '(', ',', ';', '<', '>', '&', '|'];
  /// <summary>Ende eines Pfads ohne Anführungszeichen: Leerraum, Operator der Kommandozeile oder Pfadliste.</summary>
  cPathEnds = [' ', #9, '&', '|', '<', '>', ';'];
  /// <summary>Länge von "C:\" bzw. "\\s".</summary>
  cPathPrefixLength = 3;
  /// <summary>Teile von "\\server" beim Trennen an "\": zwei leere und der Server.</summary>
  cUncRootParts = 3;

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

/// <summary>Zeilen von ACommand ohne Leerraum an den Rändern; der Index + 1 ist die Zeile im Ereignis.</summary>
function TrimmedLines(const ACommand: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := StringReplace(ACommand, #13, '', [rfReplaceAll]).Split([#10]);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Trim(Result[mIndex]);
  end;
end;

/// <summary>Erstes Wort der Zeile ALine in Kleinschreibung, ohne führendes @ (cmd zeigt den Befehl dann nicht an).
/// </summary>
function FirstWord(const ALine: string): string;
var
  mEnd: Integer;
begin
  Result := LowerCase(TrimLeft(ALine));
  while StartsStr('@', Result) do
  begin
    Result := TrimLeft(Copy(Result, 2, MaxInt));
  end;
  mEnd := Result.IndexOfAny([' ', #9]);
  if mEnd >= 0 then
  begin
    Result := Copy(Result, 1, mEnd);
  end;
end;

/// <summary>Zeile ohne Befehl: leer oder Kommentar (rem, ::), auch mit @ davor?</summary>
function IsBlankLine(const ALine: string): Boolean;
var
  mWord: string;
begin
  mWord := FirstWord(ALine);
  Result := (mWord = '') or (mWord = 'rem') or StartsStr('::', mWord);
end;

/// <summary>Befehlswort der Zeile ALine in Kleinschreibung, ohne führendes @ und ohne .exe.</summary>
function CommandWord(const ALine: string): string;
begin
  Result := FirstWord(ALine);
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

/// <summary>APath mit "\" als Trenner, ohne "\" am Ende und ohne doppelte, "." und ".." aufgelöst; über Laufwerk
/// bzw. Server hinaus geht es nicht.</summary>
function Folded(const APath: string): string;
var
  mPart: string;
  mParts: TArray<string>;
  mRoot: Integer;
begin
  Result := StringReplace(Trim(APath), '/', '\', [rfReplaceAll]);
  // Fester Anfang: "C:" bzw. bei einem UNC-Pfad die zwei leeren Teile vor dem Server und der Server.
  mRoot := 1;
  if StartsStr('\\', Result) then
  begin
    mRoot := cUncRootParts;
  end;
  mParts := nil;
  for mPart in Result.Split(['\']) do
  begin
    if Length(mParts) < mRoot then
    begin
      mParts := mParts + [mPart];
    end
    else if (mPart = '..') and (Length(mParts) > mRoot) then
    begin
      SetLength(mParts, Length(mParts) - 1);
    end
    else if (mPart <> '') and (mPart <> '.') and (mPart <> '..') then
    begin
      mParts := mParts + [mPart];
    end;
  end;
  Result := string.Join('\', mParts);
end;

{ TBuildEventScan }

class function TBuildEventScan.AbsolutePaths(const ACommand: string): TArray<string>;
var
  mLine: string;
  mIndex: Integer;
begin
  Result := nil;
  for mLine in TrimmedLines(ACommand) do
  begin
    if IsBlankLine(mLine) then
    begin
      Continue;
    end;
    for mIndex := 1 to Length(mLine) do
    begin
      if IsAbsoluteAt(mLine, mIndex) then
      begin
        Result := Result + [PathAt(mLine, mIndex)];
      end;
    end;
  end;
end;

class function TBuildEventScan.IsBelow(const APath, AFolder: string): Boolean;
var
  mPath, mFolder: string;
begin
  mPath := Folded(APath);
  mFolder := Folded(AFolder);
  Result := (mFolder <> '') and (TPathKeys.Same(mPath, mFolder) or TPathKeys.IsInside(mPath, mFolder));
end;

class function TBuildEventScan.StartsAt(const APath, AFolder: string): Boolean;
var
  mFolder: string;
begin
  mFolder := StringReplace(AFolder, '/', '\', [rfReplaceAll]);
  while EndsStr('\', mFolder) do
  begin
    mFolder := Copy(mFolder, 1, Length(mFolder) - 1);
  end;
  Result := IsBelow(APath, AFolder) or
    ((mFolder <> '') and StartsText(mFolder + '\..\', StringReplace(APath, '/', '\', [rfReplaceAll])));
end;

class function TBuildEventScan.UncheckedCommands(const ACommand: string;
  ALastCounts: Boolean): TArray<TBuildEventCommand>;
var
  mLines: TArray<string>;
  mIndex: Integer;
  mItem: TBuildEventCommand;
begin
  Result := nil;
  mLines := TrimmedLines(ACommand);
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

class function TBuildEventScan.Mentions(const AText: string): Boolean;
var
  mEvent: string;
begin
  Result := False;
  for mEvent in cEvents do
  begin
    Result := Result or ContainsText(AText, mEvent);
  end;
end;

end.
