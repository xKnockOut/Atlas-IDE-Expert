/// <summary>Quelltext auf der Platte lesen und ändern, ohne die Kodierung zu wechseln.</summary>
/// <remarks>
/// Quelltext auf der Platte ändern, ohne die Kodierung zu wechseln (#397):
/// Änderungen des Servers an Dateien, die in der IDE nicht offen sind, wenn
/// sie nicht im Editor geöffnet werden sollen. Erkannt werden UTF-8 mit BOM,
/// UTF-16 LE/BE mit BOM, UTF-8 ohne BOM (gültige Bytefolge) und sonst ANSI.
/// Zeilenenden bleiben, wie sie sind. Geschrieben wird erst in eine
/// Nachbardatei, die dann die alte ersetzt.
///
/// Atomar ersetzen (TAtlasAtomicReplace aus Atlas.WinBase.Files, wie beim
/// Server): Die Nachbardatei tritt mit POSIX-Semantik an die Stelle der alten.
/// Das gelingt auch, solange andere die alte Datei offen haben, wenn sie
/// Löschen teilen; Atlas liest darum selbst mit
/// TAtlasSharedRead (Atlas.WinBase.Files). Ein halber Stand ist nie
/// lesbar: Wer die alte Datei offen hat, liest sie zu Ende, wer danach öffnet,
/// bekommt die neue.
/// Was der Datei gehört, bleibt ihr, wie beim Server (TAtomicFile): Bei einer
/// Verknüpfung (Symlink) wird ihr Ziel geschrieben; Zugriffsrechte, Besitzer,
/// Attribute und benannte Datenströme gehen auf die neue Fassung über
/// (TAtlasAtomicReplace.Keep); eine schreibgeschützte Datei bleibt unverändert;
/// eine Datei mit weiteren Namen (Hardlinks) wird an Ort und Stelle geschrieben.
/// Reste abgebrochener Schreiber (*.atlas-tmp, älter als cLeftoverMinutes)
/// räumt das nächste Schreiben in denselben Ordner weg.
///
/// Vorgabe-Kodierung (#121): Dieselbe Einstellung "encoding" aus atlas.json wie
/// beim Server (TAtlasEncodingDefault liest sie). Eine ANSI-Codepage als Vorgabe
/// gilt für ungültiges UTF-8 und für reines ASCII; ohne Vorgabe oder mit
/// "utf-8" liest ANSI die Codepage des Systems, wie die IDE.
/// Binäre Formulare (TPF0) werden weder dekodiert noch überschrieben.
/// Die Prüfungen (BOM, UTF-8, Codepage, TPF0) kommen aus Atlas.Text.Encoding
/// und gelten gleich beim Server.
/// </remarks>
unit Atlas.Plugin.Files.TextFile;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Files.Contract;

type
  // Aliase für Bestandsnutzer; die Deklarationen stehen in Atlas.Plugin.Files.Contract.
  TAtlasTextEncoding = Atlas.Plugin.Files.Contract.TAtlasTextEncoding;
  TAtlasTextFileContent = Atlas.Plugin.Files.Contract.TAtlasTextFileContent;
  EAtlasTextFileError = Atlas.Plugin.Files.Contract.EAtlasTextFileError;

  TAtlasTextFile = class
  public const
    cUtf8CodePage = 65001;
    /// <summary>Endung der Nachbardatei, in die Replace erst vollständig schreibt.</summary>
    cTemporaryExtension = '.atlas-tmp';
    /// <summary>So alt muss ein Rest eines abgebrochenen Schreibers sein, bevor das nächste Schreiben in
    /// denselben Ordner ihn löscht.</summary>
    cLeftoverMinutes = 60;
  public
    /// <summary>Kodierung der Bytes und Text ohne BOM. ADefaultCodePage: Vorgabe aus atlas.json
    /// (0 oder 65001 = UTF-8, sonst eine ANSI-Codepage).</summary>
    class function Decode(const ABytes: TBytes; ADefaultCodePage: Integer): TAtlasTextFileContent; overload;
      static;
    /// <summary>Wie oben ohne Vorgabe (UTF-8, ANSI mit der Codepage des Systems).</summary>
    class function Decode(const ABytes: TBytes): TAtlasTextFileContent; overload; static;
    /// <summary>Bytes in derselben Kodierung, mit BOM, wenn sie eins hat.</summary>
    class function Encode(const AContent: TAtlasTextFileContent): TBytes; static;
    /// <summary>ABytes als ANSI in ACodePage (0 oder 65001 = Codepage des Systems).</summary>
    class function AnsiText(const ABytes: TBytes; ACodePage: Integer): string; static;
    /// <summary>AText als ANSI in ACodePage (0 oder 65001 = Codepage des Systems); was sie nicht kennt, wird zu einem
    /// Ersatzzeichen.</summary>
    class function AnsiBytes(const AText: string; ACodePage: Integer): TBytes; static;
    /// <summary>Löst EAtlasTextFileError aus, wenn die ANSI-Codepage von AContent Zeichen des Texts nicht kennt. Save
    /// prüft das selbst; wer mehrere Dateien schreibt, prüft vorher alle.</summary>
    class procedure RequireEncodable(const AContent: TAtlasTextFileContent); static;
    /// <summary>Gültiges UTF-8 (auch reines ASCII), strikt wie beim Server: keine überlangen Formen,
    /// keine Surrogate.</summary>
    class function IsUtf8(const ABytes: TBytes; AStart: Integer): Boolean; overload; static;
    /// <summary>Sind ABytes ab dem Anfang gültiges UTF-8?</summary>
    class function IsUtf8(const ABytes: TBytes): Boolean; overload; static;
    /// <summary>Binär gespeichertes Formular (TPF0, auch mit Ressourcenkopf).</summary>
    class function IsBinaryForm(const ABytes: TBytes): Boolean; static;
    /// <summary>"utf-8", "utf8", "65001", "1250", "windows-1250", "cp1250" wie beim Server;
    /// False für unbekannte Werte und Mehrbyte-Codepages.</summary>
    class function ParseCodePage(const AText: string; out ACodePage: Integer): Boolean; static;
    /// <summary>
    /// Liest die ganze Datei und teilt Lesen, Schreiben und Löschen, anders als TFile.ReadAllBytes (nur Lesen):
    /// Wer die Datei währenddessen speichert oder atomar ersetzt (Save, der Server, eine zweite IDE), scheitert
    /// nicht an diesem Leser. Liest über TAtlasSharedRead wie der Server. EFOpenError,
    /// wenn die Datei fehlt oder gesperrt ist; EReadError bei einem Lesefehler.
    /// </summary>
    class function ReadAllBytes(const AFileName: string): TBytes; static;
    /// <summary>Wie ReadAllBytes ohne Ausnahme: False, wenn die Datei fehlt, gesperrt oder nicht lesbar ist.
    /// </summary>
    class function TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean; static;
    /// <summary>Löst EAtlasTextFileError für ein binäres Formular aus.</summary>
    class function Load(const AFileName: string; ADefaultCodePage: Integer): TAtlasTextFileContent; overload;
      static;
    /// <summary>Wie oben mit Vorgabe-Kodierung UTF-8 für Dateien ohne BOM.</summary>
    class function Load(const AFileName: string): TAtlasTextFileContent; overload; static;
    /// <summary>Nur der Text von Load: für Dateien, die das Plugin bloß liest (Projekt, Gruppe, .map), statt
    /// TFile.ReadAllText, das ohne BOM immer ANSI annimmt (#1109).</summary>
    class function LoadText(const AFileName: string): string; static;
    /// <summary>LoadText für eine Einstellungsdatei, die fehlen darf: '' ohne Datei bzw. ohne Namen; AHasBom sagt, ob
    /// sie als UTF-8 mit BOM gespeichert ist.</summary>
    class function LoadIfExists(const AFileName: string; out AHasBom: Boolean): string; static;
    /// <summary>LoadText in Zeilen; ein Umbruch am Ende ergibt wie bei TFile.ReadAllLines keine leere letzte
    /// Zeile.</summary>
    class function LoadLines(const AFileName: string): TArray<string>; static;
    /// <summary>Überschreibt nie ein binäres Formular (EAtlasTextFileError). Ersetzt die Datei atomar;
    /// EAtlasTextFileError, wenn ein anderes Programm sie ohne FILE_SHARE_DELETE offen hält oder ihre ANSI-Codepage
    /// Zeichen des Texts nicht kennt.</summary>
    class procedure Save(const AFileName: string; const AContent: TAtlasTextFileContent); static;
    /// <summary>Ersetzt AFileName atomar durch ABytes wie Save, ohne die Prüfung auf binäre Formulare: für
    /// Datendateien des Plugins (TAtlasDataFile). Der Ordner muss vorhanden sein. Bei einer Verknüpfung wird ihr
    /// Ziel ersetzt; Rechte und Attribute der alten Datei bleiben. EAtlasTextFileError, wenn die Datei
    /// schreibgeschützt ist. Eine Datei mit weiteren Namen (Hardlinks) wird an Ort und Stelle geschrieben.
    /// </summary>
    class procedure Replace(const AFileName: string; const ABytes: TBytes); static;
    /// <summary>Benennt ASource in ATarget um und ersetzt eine vorhandene ATarget in einem Schritt; False, wenn
    /// es nicht ging (gesperrt, fort).</summary>
    class function MoveReplacing(const ASource, ATarget: string): Boolean; static;
    /// <summary>Ist die Datei schreibgeschützt? Dann scheitern Save und Replace. Bei einer Verknüpfung zählt ihr Ziel;
    /// False ohne Datei.</summary>
    class function IsReadOnly(const AFileName: string): Boolean; static;
    /// <summary>Fehler beim Lesen oder Schreiben einer Datei (fehlt, gesperrt, keine Rechte, nicht dekodierbar,
    /// binäres Formular)? Andere Fehler sind Programmfehler und gehen weiter.</summary>
    class function IsReadError(AE: Exception): Boolean; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.Encoding,
  Atlas.WinBase.Files,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Language,
  Atlas.Text.Files;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TTextFileText = (FileIsLockedByAnother, FormSavedAsBinaryPlease, FormSavedAsBinaryIs, FileIsReadOnly,
    TextNotInCodePage);

const
  cTexts: array[TTextFileText] of TAtlasUiText = (
    (De: 'Datei ist von einem anderen Programm gesperrt und bleibt unverändert (%s)';
     En: 'File is locked by another program and stays unchanged (%s)'),
    (De: 'binär gespeichertes Formular; bitte in der IDE als Text speichern';
     En: 'form saved as binary; please save it as text in the IDE'),
    (De: 'binär gespeichertes Formular wird nicht überschrieben'; En: 'form saved as binary is not overwritten'),
    (De: 'Datei ist schreibgeschützt und bleibt unverändert'; En: 'File is read-only and stays unchanged'),
    (De: 'Der Text enthält Zeichen, die es in der ANSI-Kodierung der Datei nicht gibt; die Datei bleibt unverändert';
     En: 'The text contains characters that the ANSI encoding of the file does not have; the file stays unchanged'));

/// <summary>Ersetzt ATarget in einem Schritt durch ASource; EAtlasTextFileError, wenn ein fremdes Programm
/// die Zieldatei auch nach den Versuchen von TAtlasAtomicReplace noch sperrt.</summary>
procedure ReplaceWith(const ASource, ATarget: string);
var
  mError: Cardinal;
begin
  if not TAtlasAtomicReplace.Replace(ASource, ATarget, mError) then
  begin
    // Ohne Dateinamen: Die Meldung kann im Protokoll landen.
    raise EAtlasTextFileError.CreateFmt(cTexts[TTextFileText.FileIsLockedByAnother].Text, [SysErrorMessage(mError)]);
  end;
end;

{ TAtlasTextFile }

class function TAtlasTextFile.Decode(const ABytes: TBytes): TAtlasTextFileContent;
begin
  Result := Decode(ABytes, 0);
end;

class function TAtlasTextFile.IsUtf8(const ABytes: TBytes; AStart: Integer): Boolean;
begin
  Result := TTextEncodingProbe.IsValidUtf8(ABytes, AStart);
end;

class function TAtlasTextFile.IsUtf8(const ABytes: TBytes): Boolean;
begin
  Result := IsUtf8(ABytes, 0);
end;

function IsAnsiDefault(ACodePage: Integer): Boolean;
begin
  Result := (ACodePage > 0) and (ACodePage <> TAtlasTextFile.cUtf8CodePage);
end;

class function TAtlasTextFile.AnsiText(const ABytes: TBytes; ACodePage: Integer): string;
var
  mEncoding: TEncoding;
begin
  if not IsAnsiDefault(ACodePage) then
  begin
    Exit(TEncoding.ANSI.GetString(ABytes));
  end;
  mEncoding := TEncoding.GetEncoding(ACodePage);
  try
    Result := mEncoding.GetString(ABytes);
  finally
    mEncoding.Free;
  end;
end;

class function TAtlasTextFile.AnsiBytes(const AText: string; ACodePage: Integer): TBytes;
var
  mEncoding: TEncoding;
begin
  if not IsAnsiDefault(ACodePage) then
  begin
    Exit(TEncoding.ANSI.GetBytes(AText));
  end;
  mEncoding := TEncoding.GetEncoding(ACodePage);
  try
    Result := mEncoding.GetBytes(AText);
  finally
    mEncoding.Free;
  end;
end;

class function TAtlasTextFile.Decode(const ABytes: TBytes; ADefaultCodePage: Integer): TAtlasTextFileContent;
var
  mCount, mStart: Integer;
  mBom: TTextBom;
begin
  Result.CodePage := 0;
  mCount := Length(ABytes);
  mBom := TTextEncodingProbe.BomOf(ABytes);
  mStart := TTextEncodingProbe.BomLength(mBom);
  if mBom = TTextBom.Utf8 then
  begin
    Result.Encoding := TAtlasTextEncoding.Utf8Bom;
    Result.Text := TEncoding.UTF8.GetString(ABytes, mStart, mCount - mStart);
  end
  else if mBom = TTextBom.Utf16LE then
  begin
    Result.Encoding := TAtlasTextEncoding.Utf16LE;
    Result.Text := TEncoding.Unicode.GetString(ABytes, mStart, mCount - mStart);
  end
  else if mBom = TTextBom.Utf16BE then
  begin
    Result.Encoding := TAtlasTextEncoding.Utf16BE;
    Result.Text := TEncoding.BigEndianUnicode.GetString(ABytes, mStart, mCount - mStart);
  end
  else if IsAnsiDefault(ADefaultCodePage) and TTextEncodingProbe.IsAscii(ABytes) then
  begin
    // Reines ASCII passt zu jeder Kodierung: Eingefügte Umlaute landen in der Vorgabe-Codepage.
    Result.Encoding := TAtlasTextEncoding.Ansi;
    Result.CodePage := ADefaultCodePage;
    Result.Text := TEncoding.ASCII.GetString(ABytes);
  end
  else if IsUtf8(ABytes) then
  begin
    Result.Encoding := TAtlasTextEncoding.Utf8;
    Result.Text := TEncoding.UTF8.GetString(ABytes);
  end
  else
  begin
    Result.Encoding := TAtlasTextEncoding.Ansi;
    if IsAnsiDefault(ADefaultCodePage) then
    begin
      Result.CodePage := ADefaultCodePage;
    end;
    Result.Text := AnsiText(ABytes, Result.CodePage);
  end;
end;

class function TAtlasTextFile.Encode(const AContent: TAtlasTextFileContent): TBytes;
begin
  case AContent.Encoding of
    TAtlasTextEncoding.Utf8Bom:
      Result := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AContent.Text);
    TAtlasTextEncoding.Utf16LE:
      Result := TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(AContent.Text);
    TAtlasTextEncoding.Utf16BE:
      Result := TEncoding.BigEndianUnicode.GetPreamble + TEncoding.BigEndianUnicode.GetBytes(AContent.Text);
    TAtlasTextEncoding.Utf8:
      Result := TEncoding.UTF8.GetBytes(AContent.Text);
  else
    Result := AnsiBytes(AContent.Text, AContent.CodePage);
  end;
end;

class function TAtlasTextFile.IsBinaryForm(const ABytes: TBytes): Boolean;
begin
  Result := TTextEncodingProbe.IsBinaryForm(ABytes);
end;

class function TAtlasTextFile.ParseCodePage(const AText: string; out ACodePage: Integer): Boolean;
begin
  Result := TTextEncodingProbe.ParseCodePage(AText, ACodePage);
end;

class function TAtlasTextFile.ReadAllBytes(const AFileName: string): TBytes;
begin
  Result := TAtlasSharedRead.ReadAllBytes(AFileName);
end;

class function TAtlasTextFile.TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  Result := TAtlasSharedRead.TryReadAllBytes(AFileName, ABytes);
end;

class function TAtlasTextFile.MoveReplacing(const ASource, ATarget: string): Boolean;
var
  mError: Cardinal;
begin
  Result := TAtlasAtomicReplace.TryReplace(ASource, ATarget, mError);
end;

class function TAtlasTextFile.Load(const AFileName: string; ADefaultCodePage: Integer): TAtlasTextFileContent;
var
  mBytes: TBytes;
begin
  mBytes := ReadAllBytes(AFileName);
  if IsBinaryForm(mBytes) then
  begin
    raise EAtlasTextFileError.Create(cTexts[TTextFileText.FormSavedAsBinaryPlease].Text);
  end;
  Result := Decode(mBytes, ADefaultCodePage);
end;

class function TAtlasTextFile.Load(const AFileName: string): TAtlasTextFileContent;
begin
  Result := Load(AFileName, 0);
end;

class function TAtlasTextFile.LoadText(const AFileName: string): string;
begin
  Result := Load(AFileName).Text;
end;

class function TAtlasTextFile.LoadIfExists(const AFileName: string; out AHasBom: Boolean): string;
var
  mContent: TAtlasTextFileContent;
begin
  Result := '';
  AHasBom := False;
  if (AFileName = '') or not FileExists(AFileName) then
  begin
    Exit;
  end;
  mContent := Load(AFileName);
  AHasBom := mContent.Encoding = TAtlasTextEncoding.Utf8Bom;
  Result := mContent.Text;
end;

class function TAtlasTextFile.IsReadError(AE: Exception): Boolean;
begin
  Result := TTextFiles.IsFileError(AE) or (AE is EAtlasTextFileError);
end;

class function TAtlasTextFile.IsReadOnly(const AFileName: string): Boolean;
begin
  Result := FileExists(AFileName) and FileIsReadOnly(TTextFiles.FinalTarget(AFileName));
end;

class function TAtlasTextFile.LoadLines(const AFileName: string): TArray<string>;
begin
  Result := TTextLines.SplitLikeStrings(LoadText(AFileName));
end;

class procedure TAtlasTextFile.RequireEncodable(const AContent: TAtlasTextFileContent);
begin
  if (AContent.Encoding = TAtlasTextEncoding.Ansi) and
    (AnsiText(AnsiBytes(AContent.Text, AContent.CodePage), AContent.CodePage) <> AContent.Text) then
  begin
    raise EAtlasTextFileError.Create(cTexts[TTextFileText.TextNotInCodePage].Text);
  end;
end;

class procedure TAtlasTextFile.Save(const AFileName: string; const AContent: TAtlasTextFileContent);
begin
  RequireEncodable(AContent);
  if TFile.Exists(AFileName) and IsBinaryForm(ReadAllBytes(AFileName)) then
  begin
    raise EAtlasTextFileError.Create(cTexts[TTextFileText.FormSavedAsBinaryIs].Text);
  end;
  Replace(AFileName, Encode(AContent));
end;

/// <summary>KindOf für TTextFiles.WriteReplacing: was die Plattform zum vorhandenen Ziel meldet.</summary>
function KindFunction: TTextTargetKindOf;
begin
  Result :=
    function(const ATemporary, ATarget: string): TTextTargetKind
    begin
      case TAtlasAtomicReplace.Keep(ATemporary, ATarget) of
        TAtlasReplaceTarget.Linked:
          // Weitere Namen (Hardlinks): Umbenennen trennte sie.
          Result := TTextTargetKind.Linked;
        TAtlasReplaceTarget.ReadOnly:
          Result := TTextTargetKind.ReadOnly;
      else
        Result := TTextTargetKind.Replaceable;
      end;
    end;
end;

/// <summary>Replace für TTextFiles.WriteReplacing; ein gesperrtes Ziel meldet ReplaceWith als Ausnahme.</summary>
function ReplaceFunction: TTextReplace;
begin
  Result :=
    function(const ATemporary, ATarget: string): Boolean
    begin
      ReplaceWith(ATemporary, ATarget);
      Result := True;
    end;
end;

class procedure TAtlasTextFile.Replace(const AFileName: string; const ABytes: TBytes);
var
  mTarget: string;
  mInPlace: Boolean;
begin
  // Verknüpfung: ihr Ziel schreiben, sonst träte eine gewöhnliche Datei an ihre Stelle.
  mTarget := TTextFiles.FinalTarget(AFileName);
  // Erst vollständig daneben schreiben: Ein Abbruch hinterlässt nie eine halbe Datei.
  mInPlace := False;
  if TTextFiles.WriteReplacing(mTarget, mTarget + cTemporaryExtension, ABytes, KindFunction(), ReplaceFunction(),
    mInPlace) = TTextWriteOutcome.ReadOnly then
  begin
    // Ohne Dateinamen: Die Meldung kann im Protokoll landen.
    raise EAtlasTextFileError.Create(cTexts[TTextFileText.FileIsReadOnly].Text);
  end;
  TTextFiles.TidyLeftovers(mTarget, [cTemporaryExtension], cLeftoverMinutes);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Files.TextFile', cTexts);

end.
