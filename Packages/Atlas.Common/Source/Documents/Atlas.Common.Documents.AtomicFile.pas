unit Atlas.Common.Documents.AtomicFile;

// Ein Schreibweg für alle Dateien, die der Server schreibt: Quelltext des
// Anwenders (--fix, MCP, Code-Aktionen, Formatierung), Index-Cache, Baselines
// und Zustandsdateien. Geschrieben wird erst vollständig in eine Nachbardatei,
// die dann die alte in einem Schritt ersetzt. Ein Abbruch (Absturz, Strg+C,
// Platte voll) hinterlässt so nie eine leere oder halbe Datei, und ein Leser
// sieht entweder den alten oder den neuen Stand.
//
// Ersetzen: Die Plattform setzt über Replacer ihren Weg ein (unter Windows das
// POSIX-Ersetzen aus Atlas.WinBase.Files mit Rückfall und Wiederholungen, das
// auch gelingt, solange andere die Datei mit FILE_SHARE_DELETE lesen; siehe
// Atlas.Windows.Documents.AtomicReplace). Ohne Replacer (Tests, Hilfsprogramme)
// ersetzt RenameFile; unter POSIX ist das rename(2) und ersetzt ein vorhandenes
// Ziel atomar. Wo RenameFile ein vorhandenes Ziel ablehnt (Windows), ersetzt
// TFile.Replace (ReplaceFile) mit einer Sicherungsdatei, die danach verschwindet.
//
// Gemeldet wird ohne Dateinamen: Meldungen können im Protokoll landen.

interface

uses
  System.SysUtils;

type
  /// <summary>Datei ließ sich nicht schreiben oder nicht ersetzen; die alte Fassung ist unverändert. Ein-/Ausgabefehler
  /// wie die der RTL (TTextFiles.IsFileError).</summary>
  EAtomicFileError = class(EInOutError);

  /// <summary>Ersetzt ATarget in einem Schritt durch ASource (beide im selben Ordner); False, wenn es nicht
  /// gelang (gesperrt, keine Rechte). ASource bleibt dann liegen.</summary>
  TFileReplacer = reference to function(const ASource, ATarget: string): Boolean;

  TAtomicFile = class
  public const
    /// <summary>Endung der Nachbardatei; davor steht die Nummer des schreibenden Threads.</summary>
    cTemporaryExtension = '.atlas-tmp';
  private
    class var FReplacer: TFileReplacer;
  public
    /// <summary>Ersetzt ATarget durch ASource über Replacer bzw. den Rückfallweg; legt ATarget an, wenn es
    /// fehlt. False ohne ASource. Der Rückfallweg kann bei gesperrtem Ziel EInOutError auslösen.</summary>
    class function Replace(const ASource, ATarget: string): Boolean; static;
    /// <summary>Schreibt ABytes nach AFileName über eine Nachbardatei. False mit Grund ohne Pfad in AError, wenn
    /// es nicht ging; die alte Datei ist dann unverändert und keine Nachbardatei bleibt liegen. Der Ordner muss
    /// vorhanden sein.</summary>
    class function TryWriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
      static;
    /// <summary>Wie TryWriteBytes; EAtomicFileError, wenn es nicht ging.</summary>
    class procedure WriteBytes(const AFileName: string; const ABytes: TBytes); static;
    /// <summary>Schreibt AText in AEncoding mit deren Präambel (wie TFile.WriteAllText) über WriteBytes.</summary>
    class procedure WriteText(const AFileName, AText: string; AEncoding: TEncoding); static;
    /// <summary>Weg der Plattform zum Ersetzen; nil nimmt den Rückfallweg.</summary>
    class property Replacer: TFileReplacer read FReplacer write FReplacer;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TAtomicFileText = (TargetNotReplaced, NotWritten);

const
  cTexts: array[TAtomicFileText] of TAtlasText = (
    (De: 'Ziel nicht ersetzt'; En: 'Target not replaced'),
    (De: 'Datei nicht geschrieben, die alte Fassung bleibt (%s)'; En: 'File not written, the old version stays (%s)'));

{$SCOPEDENUMS OFF}

/// <summary>Grund ohne Pfad: Klasse, bei Ein-/Ausgabe- und Systemfehlern mit Fehlercode.</summary>
function ErrorReason(AE: Exception): string;
begin
  Result := AE.ClassName;
  if AE is EInOutError then
  begin
    Result := Format('%s %d', [Result, EInOutError(AE).ErrorCode]);
  end
  else if AE is EOSError then
  begin
    Result := Format('%s %d', [Result, EOSError(AE).ErrorCode]);
  end;
end;

procedure DeleteIfExists(const AFileName: string);
begin
  if FileExists(AFileName) then
  begin
    System.SysUtils.DeleteFile(AFileName);
  end;
end;

/// <summary>Rückfallweg ohne Replacer; Ausnahmen von TFile.Replace (Ziel gesperrt) gehen an den Aufrufer.</summary>
function ReplaceWithoutPlatform(const ASource, ATarget: string): Boolean;
var
  mBackup: string;
begin
  if not FileExists(ASource) then
  begin
    Exit(False);
  end;
  // POSIX: rename(2) ersetzt ein vorhandenes Ziel atomar; ein fehlendes Ziel legt es überall an.
  if RenameFile(ASource, ATarget) then // lsp-ignore: inline-not-expanded -- Common ohne Winapi
  begin
    Exit(True);
  end;
  if not FileExists(ATarget) then
  begin
    Exit(False);
  end;
  // Windows: ReplaceFile. TFile.Replace braucht eine Sicherungsdatei: Mit '' scheitert es an
  // TPath.GetFullPath('') ("Pfad ist leer").
  mBackup := ChangeFileExt(ASource, '.atlas-bak');
  try
    TFile.Replace(ASource, ATarget, mBackup);
  finally
    // TFile.Replace wertet das Ergebnis von ReplaceFile nicht aus und wirft bei einem Fehler nichts (etwa ein
    // Ziel, das ein fremdes Programm ohne FILE_SHARE_DELETE offen hält). Gelungen ist es genau dann, wenn die
    // Nachbardatei an die Stelle des Ziels getreten ist. ReplaceFile kann das alte Ziel schon zur Sicherung
    // umbenannt haben, ohne die neue Datei nachzuschieben (ERROR_UNABLE_TO_MOVE_REPLACEMENT_2): Die
    // Nachbardatei ist vollständig, also an ihre Stelle setzen.
    if FileExists(ASource) and not FileExists(ATarget) then
    begin
      RenameFile(ASource, ATarget); // lsp-ignore: inline-not-expanded -- Common ohne Winapi
    end;
    DeleteIfExists(mBackup);
  end;
  Result := not FileExists(ASource);
end;

{ TAtomicFile }

class function TAtomicFile.Replace(const ASource, ATarget: string): Boolean;
var
  mReplacer: TFileReplacer;
begin
  mReplacer := FReplacer;
  if Assigned(mReplacer) then
  begin
    Result := mReplacer(ASource, ATarget);
  end
  else
  begin
    Result := ReplaceWithoutPlatform(ASource, ATarget);
  end;
end;

class function TAtomicFile.TryWriteBytes(const AFileName: string; const ABytes: TBytes;
  out AError: string): Boolean;
var
  mTemporary: string;
begin
  AError := '';
  Result := False;
  // Name je Thread: Auch zwei Schreiber derselben Datei überschreiben keine fremde Nachbardatei.
  mTemporary := Format('%s.%d%s', [AFileName, TThread.CurrentThread.ThreadID, cTemporaryExtension]);
  try
    try
      TFile.WriteAllBytes(mTemporary, ABytes);
      Result := Replace(mTemporary, AFileName);
    except
      // Gemeldet, nicht verschluckt: Der Aufrufer meldet oder protokolliert den Grund.
      on E: Exception do
        AError := ErrorReason(E);
    end;
    if not Result and (AError = '') then
    begin
      AError := cTexts[TAtomicFileText.TargetNotReplaced].Text;
    end;
  finally
    // Keine Reste, weder bei Erfolg noch bei Fehler.
    DeleteIfExists(mTemporary);
  end;
end;

class procedure TAtomicFile.WriteBytes(const AFileName: string; const ABytes: TBytes);
var
  mError: string;
begin
  if not TryWriteBytes(AFileName, ABytes, mError) then
  begin
    raise EAtomicFileError.Create(cTexts[TAtomicFileText.NotWritten].Fmt([mError]));
  end;
end;

class procedure TAtomicFile.WriteText(const AFileName, AText: string; AEncoding: TEncoding);
begin
  WriteBytes(AFileName, AEncoding.GetPreamble + AEncoding.GetBytes(AText));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Documents.AtomicFile', cTexts);

end.
