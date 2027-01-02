/// <summary>Prüft und korrigiert Kodierung und Zeilenenden der Delphi-Dateien (#4055) unter Beachtung von
/// .editorconfig.</summary>
/// <remarks>
/// Dateiformat der Delphi-Dateien prüfen und korrigieren (#4055): .pas, .dpr, .dpk und .dproj sind UTF-8 mit BOM und
/// CRLF, .inc und .dfm UTF-8 (BOM freigestellt) mit CRLF; andere Endungen (Baseline-JSONs mit LF ohne BOM, Skripte)
/// prüft die Unit nicht. .editorconfig geht den Vorgaben vor: charset = utf-8 verlangt keinen BOM, ein anderer
/// Zeichensatz (latin1, utf-16…) schaltet die Prüfung der Kodierung ab, end_of_line = lf bzw. crlf setzt die
/// Zeilenenden. Für Quelltexte (.pas, .dpr, .dpk, .inc) gilt format.endOfLine wie beim Formatieren (TFormatStyles):
/// aus atlas.json vor .editorconfig, aus settings.json dahinter; sonst verlangten beide Prüfungen Gegensätzliches.
/// Gemeldet werden fehlender BOM, falsche oder gemischte Zeilenenden, ungültiges UTF-8 (mit Zeile),
/// UTF-16/UTF-32 und Binäres.
///
/// Die Korrektur arbeitet auf den Bytes: Sie ergänzt den BOM und setzt jeden Umbruch (CRLF, LF, CR) auf die Vorgabe,
/// sonst bleibt jedes Byte. Ungültiges UTF-8 und UTF-16/UTF-32 meldet sie nur; einer Datei mit ungültigem UTF-8
/// ergänzt sie keinen BOM, weil der Compiler sie dann anders läse (ohne BOM als ANSI).
///
/// Binäres (Formular mit TPF0 oder Ressourcen-Kopf, jede Datei mit einem NUL-Byte) hat keine Zeilen: 0A und 0D sind
/// dort Längen, Werte oder halbe Zeichen, und eine Korrektur zerstörte die Datei. Es ist deshalb ein eigener Befund
/// ohne weitere Prüfung. UTF-16 ohne BOM fällt darunter; verlangt .editorconfig kein UTF-8, ist es kein Befund.
///
/// TFileFormatScan ist der gemeinsame Lauf von AtlasServer --check-file-format und dem MCP-Werkzeug
/// check_file_format: Dateien und Ordner (rekursiv, ohne versteckte Ordner und Sicherungen der IDE mit "__" am
/// Anfang), Ausschlüsse relativ zu Root, Schreiben atomar über TAtomicFile, Ausgabe als Text oder JSON. Eine einzeln
/// genannte Datei anderer Art (Skript, Bild) nennt er als nicht geprüft und fasst sie nicht an.</remarks>
unit Atlas.Common.Formatting.FileFormat;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding;

type
{$SCOPEDENUMS ON}
  TFileFormatIssue = (MissingBom, LineBreaks, MixedLineBreaks, InvalidUtf8, NotUtf8, Binary);
{$SCOPEDENUMS OFF}
  TFileFormatIssues = set of TFileFormatIssue;

  /// <summary>Was für eine Datei gilt.</summary>
  TFileFormatExpectation = record
    /// <summary>Wird die Dateiart überhaupt geprüft?</summary>
    Checked: Boolean;
    /// <summary>UTF-8-BOM verlangt.</summary>
    Bom: Boolean;
    /// <summary>Gültiges UTF-8 verlangt (sonst bleibt die Kodierung ungeprüft).</summary>
    Utf8: Boolean;
    LineBreak: TLineBreakStyle;
    /// <summary>Vorgabe nach der Endung von AFileName.</summary>
    class function ForFile(const AFileName: string): TFileFormatExpectation; static;
    /// <summary>Mit charset und end_of_line aus AStyle (.editorconfig).</summary>
    function WithStyle(const AStyle: TFormatStyle): TFileFormatExpectation;
  end;

  /// <summary>Ergebnis der Prüfung einer Datei.</summary>
  TFileFormatResult = record
    Issues: TFileFormatIssues;
    /// <summary>Zahl der Umbrüche je Art.</summary>
    Crlf: Integer;
    Lf: Integer;
    Cr: Integer;
    /// <summary>Erstes Byte (ab 0) der ersten ungültigen UTF-8-Folge; -1 ohne.</summary>
    InvalidOffset: Integer;
    /// <summary>Zeile (ab 1) dazu; 0 ohne.</summary>
    InvalidLine: Integer;
    /// <summary>Befunde, die TFileFormatCheck.Fix behebt.</summary>
    function Fixable: TFileFormatIssues;
  end;

  TFileFormatCheck = class
  public
    /// <summary>Prüft ABytes gegen AExpect: BOM, gültiges UTF-8 (mit erster ungültiger Stelle) und Zeilenenden;
    /// UTF-16/32 meldet nur NotUtf8, wenn UTF-8 verlangt ist, Binäres nur Binary.</summary>
    class function Check(const ABytes: TBytes; const AExpect: TFileFormatExpectation): TFileFormatResult; static;
    /// <summary>AFixed: ABytes mit BOM und Zeilenenden nach AExpect; False (AFixed = ABytes), wenn nichts zu
    /// korrigieren ist.</summary>
    class function Fix(const ABytes: TBytes; const AExpect: TFileFormatExpectation; out AFixed: TBytes): Boolean;
      static;
    /// <summary>Meldung zum Befund AIssue in der Sprache der Oberfläche.</summary>
    class function Describe(AIssue: TFileFormatIssue; const AResult: TFileFormatResult;
      const AExpect: TFileFormatExpectation): string; static;
    /// <summary>Name des Befunds in JSON (missingBom, lineBreaks, mixedLineBreaks, invalidUtf8, notUtf8, binary).
    /// </summary>
    class function Key(AIssue: TFileFormatIssue): string; static;
  end;

  /// <summary>Ist der Pfad relativ zu TFileFormatScanOptions.Root ausgeschlossen?</summary>
  TFileFormatExcluded = reference to function(const ARelativePath: string): Boolean;

  /// <summary>Grund, die Datei AFileName nicht zu korrigieren; '' ohne.</summary>
  TFileFormatHold = reference to function(const AFileName: string): string;

  TFileFormatScanOptions = record
    /// <summary>Bezug der Pfade in der Ausgabe und der Ausschlüsse.</summary>
    Root: string;
    /// <summary>nil = nichts ausgeschlossen.</summary>
    Excluded: TFileFormatExcluded;
    /// <summary>"format" aus atlas.json und settings.json; daraus gilt endOfLine für Quelltexte. Ohne Angabe nur
    /// .editorconfig und die Vorgaben.</summary>
    Formatting: TFormatStyle;
    /// <summary>Korrigierbare Befunde beheben und die Dateien schreiben.</summary>
    Fix: Boolean;
    /// <summary>Nimmt Dateien vom Beheben aus, die gerade jemand anderem gehören (in der IDE offen); nil = keine.
    /// </summary>
    Hold: TFileFormatHold;
  end;

  /// <summary>Eine Datei mit Befund oder Fehler.</summary>
  TFileFormatEntry = record
    /// <summary>Relativ zu Root mit "/", sonst der volle Pfad.</summary>
    Path: string;
    FileName: string;
    Expectation: TFileFormatExpectation;
    Found: TFileFormatResult;
    /// <summary>Behobene Befunde (nur mit Fix).</summary>
    Fixed: TFileFormatIssues;
    /// <summary>Fehler beim Lesen oder Schreiben; '' ohne.</summary>
    Error: string;
    /// <summary>Grund aus TFileFormatScanOptions.Hold, warum nichts behoben wurde; '' ohne.</summary>
    NotCorrected: string;
    /// <summary>Befunde, die nach dem Beheben noch offen sind.</summary>
    function Remaining: TFileFormatIssues;
  end;

  TFileFormatReport = record
    /// <summary>Zahl der geprüften Dateien.</summary>
    Files: Integer;
    Entries: TArray<TFileFormatEntry>;
    /// <summary>Einzeln genannte Dateien einer Art, die die Unit nicht prüft (Pfade wie TFileFormatEntry.Path); in
    /// Files nicht gezählt.</summary>
    Unchecked: TArray<string>;
    /// <summary>Dateien mit verbliebenem Befund oder Fehler.</summary>
    function Remaining: Integer;
    /// <summary>Zahl der Dateien, bei denen etwas behoben wurde.</summary>
    function FixedFiles: Integer;
    /// <summary>Gab es einen Fehler beim Lesen oder Schreiben? Der Lauf ist dann unvollständig.</summary>
    function Failed: Boolean;
  end;

  TFileFormatScan = class
  public
    /// <summary>Prüft (und korrigiert) die Dateien bzw. Ordner ATargets.</summary>
    class function Run(const ATargets: TArray<string>; const AOptions: TFileFormatScanOptions): TFileFormatReport;
      static;
    /// <summary>Je Befund eine Zeile "Pfad[:Zeile]: Meldung", je nicht geprüfter Datei eine, am Ende die
    /// Zusammenfassung.</summary>
    class function Text(const AReport: TFileFormatReport): string; static;
    /// <summary>Bericht als JSON-Text mit files, remaining, fixedFiles, unchecked (Pfade) und findings (je Datei ein
    /// Eintrag).</summary>
    class function Json(const AReport: TFileFormatReport): string; static;
    /// <summary>Ausschlüsse ("exclude") aus ASettings, Pfade relativ zum Ordner der atlas.json.</summary>
    class function ExcludedBy(const ASettings: TServerSettings): TFileFormatExcluded; static;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Configuration.Exclusions,
  Atlas.Text.Encoding,
  Atlas.Text.Json,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Formatting.EditorConfig,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TFileFormatText = (MissingBom, LineBreaks, MixedLineBreaks, InvalidUtf8, NotUtf8, Binary, Corrected, NotCorrected,
    Unchecked, Summary);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TFileFormatText] of TAtlasText = (
    (De: 'UTF-8-BOM fehlt'; En: 'UTF-8 BOM is missing'),
    (De: 'Zeilenenden %s statt %s'; En: 'line breaks %s instead of %s'),
    (De: 'gemischte Zeilenenden (%d CRLF, %d LF, %d CR) statt nur %s';
    En: 'mixed line breaks (%d CRLF, %d LF, %d CR) instead of only %s'),
    (De: 'ungültiges UTF-8 ab Byte %d; wird nicht korrigiert'; En: 'invalid UTF-8 from byte %d on; not corrected'),
    (De: 'kein UTF-8 (UTF-16 oder UTF-32); wird nicht korrigiert';
    En: 'not UTF-8 (UTF-16 or UTF-32); not corrected'),
    (De: 'binär (Formular, UTF-16 ohne BOM oder NUL-Bytes); wird nicht korrigiert';
    En: 'binary (form, UTF-16 without a BOM or NUL bytes); not corrected'),
    (De: '%s (korrigiert)'; En: '%s (corrected)'),
    (De: '%s: nicht korrigiert, %s'; En: '%s: not corrected, %s'),
    (De: '%s: Dateiart wird nicht geprüft'; En: '%s: file type is not checked'),
    (De: 'Dateiformat: %d Dateien geprüft, %d mit Befunden, %d korrigiert';
    En: 'File format: %d files checked, %d with findings, %d corrected'));

  cKeys: array[TFileFormatIssue] of string = ('missingBom', 'lineBreaks', 'mixedLineBreaks', 'invalidUtf8',
    'notUtf8', 'binary');
  cStyleNames: array[TLineBreakStyle] of string = ('CRLF', 'LF', 'CR');
  cUtf8Bom: array[0..2] of Byte = ($EF, $BB, $BF);
  cCr = 13;
  cLf = 10;

{ TFileFormatExpectation }

class function TFileFormatExpectation.ForFile(const AFileName: string): TFileFormatExpectation;
var
  mExt: string;
begin
  mExt := LowerCase(ExtractFileExt(AFileName));
  Result.Bom := MatchStr(mExt, ['.pas', '.dpr', '.dpk', '.dproj']);
  Result.Checked := Result.Bom or MatchStr(mExt, ['.inc', '.dfm']);
  Result.Utf8 := Result.Checked;
  Result.LineBreak := TLineBreakStyle.CRLF;
end;

function TFileFormatExpectation.WithStyle(const AStyle: TFormatStyle): TFileFormatExpectation;
begin
  Result := Self;
  if AStyle.Charset = 'utf-8' then
  begin
    Result.Bom := False;
  end
  else if (AStyle.Charset <> '') and (AStyle.Charset <> 'utf-8-bom') then
  begin
    Result.Bom := False;
    Result.Utf8 := False;
  end;
  if AStyle.EndOfLine = #10 then
  begin
    Result.LineBreak := TLineBreakStyle.LF;
  end
  else if AStyle.EndOfLine = #13#10 then
  begin
    Result.LineBreak := TLineBreakStyle.CRLF;
  end;
end;

{ TFileFormatResult }

function TFileFormatResult.Fixable: TFileFormatIssues;
begin
  Result := Issues * [TFileFormatIssue.LineBreaks, TFileFormatIssue.MixedLineBreaks];
  if (TFileFormatIssue.MissingBom in Issues) and not (TFileFormatIssue.InvalidUtf8 in Issues) then
  begin
    Include(Result, TFileFormatIssue.MissingBom);
  end;
end;

{ TFileFormatCheck }

/// <summary>Zählt die Umbrüche ab AStart je Art; CRLF zählt einmal.</summary>
procedure CountLineBreaks(const ABytes: TBytes; AStart: Integer; var AResult: TFileFormatResult);
var
  mIndex: Integer;
begin
  mIndex := AStart;
  while mIndex < Length(ABytes) do
  begin
    if (ABytes[mIndex] = cCr) and (mIndex < High(ABytes)) and (ABytes[mIndex + 1] = cLf) then
    begin
      Inc(AResult.Crlf);
      Inc(mIndex);
    end
    else if ABytes[mIndex] = cCr then
    begin
      Inc(AResult.Cr);
    end
    else if ABytes[mIndex] = cLf then
    begin
      Inc(AResult.Lf);
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Zeile (ab 1) des Bytes AOffset.</summary>
function LineAt(const ABytes: TBytes; AOffset: Integer): Integer;
var
  mCounts: TFileFormatResult;
begin
  mCounts := Default(TFileFormatResult);
  CountLineBreaks(Copy(ABytes, 0, AOffset), 0, mCounts);
  Result := 1 + mCounts.Crlf + mCounts.Lf + mCounts.Cr;
end;

/// <summary>Befund zu den Zeilenenden: mehr als eine Art oder eine andere als die verlangte.</summary>
procedure AddLineBreakIssue(var AResult: TFileFormatResult; AExpected: TLineBreakStyle);
var
  mCounts: array[TLineBreakStyle] of Integer;
  mStyle: TLineBreakStyle;
  mKinds: Integer;
begin
  mCounts[TLineBreakStyle.CRLF] := AResult.Crlf;
  mCounts[TLineBreakStyle.LF] := AResult.Lf;
  mCounts[TLineBreakStyle.CR] := AResult.Cr;
  mKinds := 0;
  for mStyle := Low(TLineBreakStyle) to High(TLineBreakStyle) do
  begin
    if mCounts[mStyle] > 0 then
    begin
      Inc(mKinds);
    end;
  end;
  if mKinds > 1 then
  begin
    Include(AResult.Issues, TFileFormatIssue.MixedLineBreaks);
  end
  else if (mKinds = 1) and (mCounts[AExpected] = 0) then
  begin
    Include(AResult.Issues, TFileFormatIssue.LineBreaks);
  end;
end;

/// <summary>Steht ein NUL-Byte in ABytes? In UTF-8 und ANSI kommt es nicht vor, in Binärem und UTF-16 fast immer.
/// </summary>
function HasNulByte(const ABytes: TBytes): Boolean;
var
  mByte: Byte;
begin
  Result := False;
  for mByte in ABytes do
  begin
    if mByte = 0 then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>ABytes ohne Zeilen, die sich prüfen ließen: UTF-16/UTF-32 und Binäres. AResult bekommt den Befund dazu;
/// ohne verlangtes UTF-8 ist nur ein binäres Formular einer.</summary>
function IsWithoutLines(const ABytes: TBytes; ABom: TTextBom; const AExpect: TFileFormatExpectation;
  var AResult: TFileFormatResult): Boolean;
begin
  Result := True;
  if (ABom in [TTextBom.Utf16LE, TTextBom.Utf16BE]) or TFileEncoding.HasUtf32Bom(ABytes) then
  begin
    if AExpect.Utf8 then
    begin
      Include(AResult.Issues, TFileFormatIssue.NotUtf8);
    end;
  end
  else if TFileEncoding.IsBinaryForm(ABytes) then
  begin
    Include(AResult.Issues, TFileFormatIssue.Binary);
  end
  else if not HasNulByte(ABytes) then
  begin
    Result := False;
  end
  else if AExpect.Utf8 then
  begin
    Include(AResult.Issues, TFileFormatIssue.Binary);
  end;
end;

class function TFileFormatCheck.Check(const ABytes: TBytes; const AExpect: TFileFormatExpectation):
  TFileFormatResult;
var
  mBom: TTextBom;
  mStart: Integer;
begin
  Result := Default(TFileFormatResult);
  Result.InvalidOffset := -1;
  mBom := TTextEncodingProbe.BomOf(ABytes);
  if IsWithoutLines(ABytes, mBom, AExpect, Result) then
  begin
    Exit;
  end;
  mStart := TTextEncodingProbe.BomLength(mBom);
  CountLineBreaks(ABytes, mStart, Result);
  AddLineBreakIssue(Result, AExpect.LineBreak);
  if AExpect.Utf8 then
  begin
    Result.InvalidOffset := TTextEncodingProbe.FirstInvalidUtf8(ABytes, mStart);
  end;
  if Result.InvalidOffset >= 0 then
  begin
    Include(Result.Issues, TFileFormatIssue.InvalidUtf8);
    Result.InvalidLine := LineAt(ABytes, Result.InvalidOffset);
  end;
  if AExpect.Bom and (mBom = TTextBom.None) and (Length(ABytes) > 0) then
  begin
    Include(Result.Issues, TFileFormatIssue.MissingBom);
  end;
end;

/// <summary>Hängt den Umbruch AStyle an ATarget[ACount..] an.</summary>
procedure AppendLineBreak(var ATarget: TBytes; var ACount: Integer; AStyle: TLineBreakStyle);
begin
  if AStyle <> TLineBreakStyle.LF then
  begin
    ATarget[ACount] := cCr;
    Inc(ACount);
  end;
  if AStyle <> TLineBreakStyle.CR then
  begin
    ATarget[ACount] := cLf;
    Inc(ACount);
  end;
end;

/// <summary>ABytes mit jedem Umbruch als AStyle; alle anderen Bytes bleiben.</summary>
function NormalizedLineBreaks(const ABytes: TBytes; AStyle: TLineBreakStyle): TBytes;
var
  mIndex, mCount: Integer;
begin
  // Höchstens doppelt so lang: jedes Byte ein Umbruch aus zwei Bytes.
  SetLength(Result, 2 * Length(ABytes));
  mCount := 0;
  mIndex := 0;
  while mIndex < Length(ABytes) do
  begin
    if (ABytes[mIndex] = cCr) or (ABytes[mIndex] = cLf) then
    begin
      if (ABytes[mIndex] = cCr) and (mIndex < High(ABytes)) and (ABytes[mIndex + 1] = cLf) then
      begin
        Inc(mIndex);
      end;
      AppendLineBreak(Result, mCount, AStyle);
    end
    else
    begin
      Result[mCount] := ABytes[mIndex];
      Inc(mCount);
    end;
    Inc(mIndex);
  end;
  SetLength(Result, mCount);
end;

class function TFileFormatCheck.Fix(const ABytes: TBytes; const AExpect: TFileFormatExpectation;
  out AFixed: TBytes): Boolean;
var
  mFixable: TFileFormatIssues;
begin
  AFixed := ABytes;
  mFixable := Check(ABytes, AExpect).Fixable;
  if mFixable * [TFileFormatIssue.LineBreaks, TFileFormatIssue.MixedLineBreaks] <> [] then
  begin
    AFixed := NormalizedLineBreaks(AFixed, AExpect.LineBreak);
  end;
  if TFileFormatIssue.MissingBom in mFixable then
  begin
    AFixed := TBytes.Create(cUtf8Bom[0], cUtf8Bom[1], cUtf8Bom[2]) + AFixed;
  end;
  Result := mFixable <> [];
end;

/// <summary>Häufigste Art der Umbrüche.</summary>
function FoundStyle(const AResult: TFileFormatResult): TLineBreakStyle;
begin
  Result := TLineBreakStyle.CRLF;
  if (AResult.Lf > AResult.Crlf) and (AResult.Lf >= AResult.Cr) then
  begin
    Result := TLineBreakStyle.LF;
  end
  else if (AResult.Cr > AResult.Crlf) and (AResult.Cr > AResult.Lf) then
  begin
    Result := TLineBreakStyle.CR;
  end;
end;

class function TFileFormatCheck.Describe(AIssue: TFileFormatIssue; const AResult: TFileFormatResult;
  const AExpect: TFileFormatExpectation): string;
begin
  case AIssue of
    TFileFormatIssue.LineBreaks:
      Result := cTexts[TFileFormatText.LineBreaks].Fmt([cStyleNames[FoundStyle(AResult)],
        cStyleNames[AExpect.LineBreak]]);
    TFileFormatIssue.MixedLineBreaks:
      Result := cTexts[TFileFormatText.MixedLineBreaks].Fmt([AResult.Crlf, AResult.Lf, AResult.Cr,
        cStyleNames[AExpect.LineBreak]]);
    TFileFormatIssue.InvalidUtf8:
      Result := cTexts[TFileFormatText.InvalidUtf8].Fmt([AResult.InvalidOffset]);
    TFileFormatIssue.NotUtf8:
      Result := cTexts[TFileFormatText.NotUtf8].Text;
    TFileFormatIssue.Binary:
      Result := cTexts[TFileFormatText.Binary].Text;
  else
    Result := cTexts[TFileFormatText.MissingBom].Text;
  end;
end;

class function TFileFormatCheck.Key(AIssue: TFileFormatIssue): string;
begin
  Result := cKeys[AIssue];
end;

{ TFileFormatEntry }

function TFileFormatEntry.Remaining: TFileFormatIssues;
begin
  Result := Found.Issues - Fixed;
end;

{ TFileFormatReport }

function TFileFormatReport.Remaining: Integer;
var
  mEntry: TFileFormatEntry;
begin
  Result := 0;
  for mEntry in Entries do
  begin
    if (mEntry.Remaining <> []) or (mEntry.Error <> '') then
    begin
      Inc(Result);
    end;
  end;
end;

function TFileFormatReport.FixedFiles: Integer;
var
  mEntry: TFileFormatEntry;
begin
  Result := 0;
  for mEntry in Entries do
  begin
    if mEntry.Fixed <> [] then
    begin
      Inc(Result);
    end;
  end;
end;

function TFileFormatReport.Failed: Boolean;
var
  mEntry: TFileFormatEntry;
begin
  Result := False;
  for mEntry in Entries do
  begin
    Result := Result or (mEntry.Error <> '');
  end;
end;

{ TFileFormatScan }

/// <summary>Pfad relativ zu ARoot mit "/"; liegt AFileName nicht darunter, der volle Pfad.</summary>
function RelativeOf(const ARoot, AFileName: string): string;
var
  mRoot: string;
begin
  Result := AFileName;
  if ARoot <> '' then
  begin
    mRoot := IncludeTrailingPathDelimiter(TPath.GetFullPath(ARoot));
    if StartsText(mRoot, AFileName) then
    begin
      Result := Copy(AFileName, Length(mRoot) + 1, MaxInt);
    end;
  end;
  Result := Result.Replace('\', '/');
end;

/// <summary>Versteckter Ordner (.git) oder Sicherung der IDE (__history, __recovery)?</summary>
function IsSkippedFolder(const AFolder: string): Boolean;
var
  mName: string;
begin
  mName := ExtractFileName(ExcludeTrailingPathDelimiter(AFolder));
  Result := StartsStr('.', mName) or StartsStr('__', mName);
end;

/// <summary>Geprüfte Dateien unter AFolder, ohne übersprungene Ordner.</summary>
procedure AddFolder(const AFolder: string; AFiles: TList<string>);
var
  mName: string;
begin
  for mName in TDirectory.GetFiles(AFolder) do
  begin
    if TFileFormatExpectation.ForFile(mName).Checked then
    begin
      AFiles.Add(mName);
    end;
  end;
  for mName in TDirectory.GetDirectories(AFolder) do
  begin
    if not IsSkippedFolder(mName) then
    begin
      AddFolder(mName, AFiles);
    end;
  end;
end;

/// <summary>Alle Dateien der Ziele, sortiert, jede nur einmal, ohne Ausschlüsse.</summary>
function FilesOf(const ATargets: TArray<string>; const AOptions: TFileFormatScanOptions): TArray<string>;
var
  mFiles: TList<string>;
  mSeen: TDictionary<string, Boolean>;
  mTarget, mFileName: string;
begin
  mFiles := TList<string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mTarget in ATargets do
    begin
      if TDirectory.Exists(mTarget) then
      begin
        AddFolder(TPath.GetFullPath(mTarget), mFiles);
      end
      else
      begin
        mFiles.Add(TPath.GetFullPath(mTarget));
      end;
    end;
    mFiles.Sort;
    Result := nil;
    for mFileName in mFiles do
    begin
      // Eine Datei kann selbst und über ihren Ordner genannt sein.
      if mSeen.ContainsKey(TPathKeys.KeyOf(mFileName)) then
      begin
        Continue;
      end;
      mSeen.Add(TPathKeys.KeyOf(mFileName), True);
      if not Assigned(AOptions.Excluded) or not AOptions.Excluded(RelativeOf(AOptions.Root, mFileName)) then
      begin
        Result := Result + [mFileName];
      end;
    end;
  finally
    mSeen.Free;
    mFiles.Free;
  end;
end;

/// <summary>Liest .editorconfig; ohne Vorgabe-Codepage, weil darin nur ASCII zählt.</summary>
function EditorConfigReader: TEditorConfigReadFile;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TFileEncoding.TryLoadText(AFileName, nil, AText);
    end;
end;

/// <summary>Was für AFileName gilt: Vorgaben der Endung, .editorconfig und bei Quelltexten AConfigured. Formulare und
/// Projektdateien schreibt der Formatierer nicht, für sie gilt format.* deshalb auch hier nicht.</summary>
function ExpectationOf(const AFileName: string; const AConfigured: TFormatStyle): TFileFormatExpectation;
var
  mConfigured: TFormatStyle;
begin
  mConfigured := TFormatStyle.Default;
  if TTextNames.IsPascalFile(AFileName) or SameText(ExtractFileExt(AFileName), '.inc') then
  begin
    mConfigured := AConfigured;
  end;
  Result := TFileFormatExpectation.ForFile(AFileName).WithStyle(
    TFormatStyles.Resolve(nil, AFileName, mConfigured, EditorConfigReader()));
end;

/// <summary>Prüft AEntry.FileName und schreibt mit AOptions.Fix die korrigierte Fassung.</summary>
procedure CheckFile(var AEntry: TFileFormatEntry; const AOptions: TFileFormatScanOptions);
var
  mBytes, mFixed: TBytes;
begin
  AEntry.Expectation := ExpectationOf(AEntry.FileName, AOptions.Formatting);
  try
    mBytes := TFileEncoding.ReadAllBytes(AEntry.FileName);
  except
    on E: Exception do
    begin
      AEntry.Error := E.Message;
      Exit;
    end;
  end;
  AEntry.Found := TFileFormatCheck.Check(mBytes, AEntry.Expectation);
  if AOptions.Fix and TFileFormatCheck.Fix(mBytes, AEntry.Expectation, mFixed) then
  begin
    if Assigned(AOptions.Hold) then
    begin
      AEntry.NotCorrected := AOptions.Hold(AEntry.FileName);
    end;
    if (AEntry.NotCorrected = '') and TAtomicFile.TryWriteBytes(AEntry.FileName, mFixed, AEntry.Error) then
    begin
      AEntry.Fixed := AEntry.Found.Fixable;
    end;
  end;
end;

class function TFileFormatScan.Run(const ATargets: TArray<string>; const AOptions: TFileFormatScanOptions):
  TFileFormatReport;
var
  mFileName: string;
  mEntry: TFileFormatEntry;
begin
  Result := Default(TFileFormatReport);
  for mFileName in FilesOf(ATargets, AOptions) do
  begin
    if not TFileFormatExpectation.ForFile(mFileName).Checked then
    begin
      Result.Unchecked := Result.Unchecked + [RelativeOf(AOptions.Root, mFileName)];
      Continue;
    end;
    mEntry := Default(TFileFormatEntry);
    mEntry.FileName := mFileName;
    mEntry.Path := RelativeOf(AOptions.Root, mFileName);
    CheckFile(mEntry, AOptions);
    Inc(Result.Files);
    if (mEntry.Found.Issues <> []) or (mEntry.Error <> '') then
    begin
      Result.Entries := Result.Entries + [mEntry];
    end;
  end;
end;

/// <summary>Zeilen eines Eintrags: Fehler, Grund des Auslassens, dann je Befund, behobene mit Zusatz.</summary>
function EntryLines(const AEntry: TFileFormatEntry): string;
var
  mIssue: TFileFormatIssue;
  mLine, mPrefix: string;
begin
  Result := '';
  if AEntry.Error <> '' then
  begin
    Result := AEntry.Path + ': ' + AEntry.Error + sLineBreak;
  end;
  if AEntry.NotCorrected <> '' then
  begin
    Result := Result + cTexts[TFileFormatText.NotCorrected].Fmt([AEntry.Path, AEntry.NotCorrected]) + sLineBreak;
  end;
  for mIssue in AEntry.Found.Issues do
  begin
    mLine := TFileFormatCheck.Describe(mIssue, AEntry.Found, AEntry.Expectation);
    if mIssue in AEntry.Fixed then
    begin
      mLine := cTexts[TFileFormatText.Corrected].Fmt([mLine]);
    end;
    mPrefix := AEntry.Path + ':';
    if mIssue = TFileFormatIssue.InvalidUtf8 then
    begin
      mPrefix := mPrefix + IntToStr(AEntry.Found.InvalidLine) + ':';
    end;
    Result := Result + mPrefix + ' ' + mLine + sLineBreak;
  end;
end;

class function TFileFormatScan.Text(const AReport: TFileFormatReport): string;
var
  mEntry: TFileFormatEntry;
  mPath: string;
begin
  Result := '';
  for mEntry in AReport.Entries do
  begin
    Result := Result + EntryLines(mEntry);
  end;
  for mPath in AReport.Unchecked do
  begin
    Result := Result + cTexts[TFileFormatText.Unchecked].Fmt([mPath]) + sLineBreak;
  end;
  Result := Result + cTexts[TFileFormatText.Summary].Fmt([AReport.Files, AReport.Remaining, AReport.FixedFiles]);
end;

function KeysOf(AIssues: TFileFormatIssues): TJSONArray;
var
  mIssue: TFileFormatIssue;
  mKeys: TArray<string>;
begin
  mKeys := nil;
  for mIssue in AIssues do
  begin
    mKeys := mKeys + [TFileFormatCheck.Key(mIssue)];
  end;
  Result := TJsonBuild.Strings(mKeys);
end;

function EntryJson(const AEntry: TFileFormatEntry): TJSONObject;
var
  mIssue: TFileFormatIssue;
  mMessages: TArray<string>;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'path', AEntry.Path);
  Result.AddPair('issues', KeysOf(AEntry.Found.Issues));
  Result.AddPair('fixed', KeysOf(AEntry.Fixed));
  Result.AddPair('remaining', KeysOf(AEntry.Remaining));
  TJsonBuild.AddNumber(Result, 'line', AEntry.Found.InvalidLine);
  mMessages := nil;
  for mIssue in AEntry.Remaining do
  begin
    mMessages := mMessages + [TFileFormatCheck.Describe(mIssue, AEntry.Found, AEntry.Expectation)];
  end;
  Result.AddPair('messages', TJsonBuild.Strings(mMessages));
  TJsonBuild.AddText(Result, 'notCorrected', AEntry.NotCorrected);
  TJsonBuild.AddText(Result, 'error', AEntry.Error);
end;

class function TFileFormatScan.Json(const AReport: TFileFormatReport): string;
var
  mRoot: TJSONObject;
  mFindings: TJSONArray;
  mEntry: TFileFormatEntry;
begin
  mRoot := TJSONObject.Create;
  mRoot.AddPair('files', TJSONNumber.Create(AReport.Files));
  mRoot.AddPair('remaining', TJSONNumber.Create(AReport.Remaining));
  mRoot.AddPair('fixedFiles', TJSONNumber.Create(AReport.FixedFiles));
  mRoot.AddPair('unchecked', TJsonBuild.Strings(AReport.Unchecked));
  mFindings := TJSONArray.Create;
  mRoot.AddPair('findings', mFindings);
  for mEntry in AReport.Entries do
  begin
    mFindings.AddElement(EntryJson(mEntry));
  end;
  Result := TJsonBuild.TextAndFree(mRoot);
end;

class function TFileFormatScan.ExcludedBy(const ASettings: TServerSettings): TFileFormatExcluded;
begin
  Result :=
    function(const ARelativePath: string): Boolean
    begin
      Result := TExclusions.Contains(ASettings.Exclude, ARelativePath);
    end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Formatting.FileFormat', cTexts);

end.
