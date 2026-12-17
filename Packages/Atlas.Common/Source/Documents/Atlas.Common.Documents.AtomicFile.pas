/// <summary>Schreibt Dateien des Servers atomar über eine Nachbardatei, sodass ein Abbruch nie eine leere oder halbe
/// Datei hinterlässt.</summary>
/// <remarks>
/// Ein Schreibweg für alle Dateien, die der Server schreibt: Quelltext des
/// Anwenders (--fix, MCP, Code-Aktionen, Formatierung), Index-Cache, Baselines
/// und Zustandsdateien. Geschrieben wird erst vollständig in eine Nachbardatei,
/// die dann die alte in einem Schritt ersetzt. Ein Abbruch (Absturz, Strg+C,
/// Platte voll) hinterlässt so nie eine leere oder halbe Datei, und ein Leser
/// sieht entweder den alten oder den neuen Stand.
///
/// Ersetzen: Die Plattform setzt über Replacer ihren Weg ein (unter Windows das
/// POSIX-Ersetzen aus Atlas.WinBase.Files mit Rückfall und Wiederholungen, das
/// auch gelingt, solange andere die Datei mit FILE_SHARE_DELETE lesen; siehe
/// Atlas.Windows.Documents.AtomicReplace). Ohne Replacer (Tests, Hilfsprogramme)
/// ersetzt RenameFile; unter POSIX ist das rename(2) und ersetzt ein vorhandenes
/// Ziel atomar. Wo RenameFile ein vorhandenes Ziel ablehnt (Windows), ersetzt
/// TFile.Replace (ReplaceFile) mit einer Sicherungsdatei, die danach verschwindet.
///
/// Was der Datei gehört, bleibt ihr:
/// - Verknüpfung (Symlink): Geschrieben wird ihr Ziel, die Verknüpfung bleibt. Die Nachbardatei liegt neben dem
///   Ziel, sonst wäre das Umbenennen kein Schritt im selben Ordner.
/// - Rechte, Besitzer und Attribute der alten Datei überträgt die Plattform über Keeper auf die fertige
///   Nachbardatei, bevor diese an ihre Stelle tritt (unter Windows Atlas.WinBase.Files, unter Linux
///   Atlas.Linux.Documents.AtomicReplace). Eine neue Datei bekäme sonst nur, was der Ordner vererbt.
/// - Schreibgeschützt (Keeper meldet ReadOnly): Es wird nicht geschrieben. Umbenennen überginge den Schutz, weil
///   dafür nur das Recht am Ordner zählt.
/// - Weitere Namen (Hardlinks, Keeper meldet Linked): Umbenennen trennte die Namen, die anderen zeigten weiter auf
///   den alten Inhalt. Hier wird an Ort und Stelle geschrieben, also nicht in einem Schritt. Die Nachbardatei ist
///   vorher fertig: Platz und Rechte reichen. Sie wird vor dem Schreiben auf *.atlas-recover umbenannt, damit das
///   Aufräumen sie nicht anfasst; bricht das Schreiben mittendrin ab, bleibt sie als vollständige neue Fassung liegen.
///
/// Reste: Wird der Prozess zwischen Schreiben und Ersetzen beendet, bleibt die Nachbardatei liegen. Das nächste
/// Schreiben in denselben Ordner räumt solche Reste weg, wenn sie älter als cLeftoverMinutes sind (jüngere
/// gehören vielleicht einem zweiten Server, der gerade schreibt; TTextFiles.TidyLeftovers).
///
/// Gemeldet wird ohne Dateinamen: Meldungen können im Protokoll landen.</remarks>
unit Atlas.Common.Documents.AtomicFile;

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

{$SCOPEDENUMS ON}
  /// <summary>Wie ein vorhandenes Ziel zu ersetzen ist.</summary>
  TAtomicTargetKind = (
    /// <summary>Durch die Nachbardatei ersetzen.</summary>
    Replaceable,
    /// <summary>Hat weitere Namen (Hardlinks): an Ort und Stelle schreiben, damit sie zusammenbleiben.</summary>
    Linked,
    /// <summary>Schreibgeschützt: nicht schreiben.</summary>
    ReadOnly);
{$SCOPEDENUMS OFF}

  /// <summary>Überträgt Rechte, Besitzer und Attribute des vorhandenen ATarget auf die fertige Nachbardatei
  /// ASource, soweit die Plattform das kann, und sagt, wie ATarget zu ersetzen ist.</summary>
  TFileKeeper = reference to function(const ASource, ATarget: string): TAtomicTargetKind;

  TAtomicFile = class
  public const
    /// <summary>Endung der Nachbardatei; davor steht die Nummer des schreibenden Threads.</summary>
    cTemporaryExtension = '.atlas-tmp';
    /// <summary>Endung der Sicherungsdatei des Rückfallwegs (ReplaceFile unter Windows).</summary>
    cBackupExtension = '.atlas-bak';
    /// <summary>So alt muss ein Rest eines abgebrochenen Schreibers sein, bevor das nächste Schreiben in
    /// denselben Ordner ihn löscht.</summary>
    cLeftoverMinutes = 60;
  private
    class var FReplacer: TFileReplacer;
    class var FKeeper: TFileKeeper;
  public
    /// <summary>Ersetzt ATarget durch ASource über Replacer bzw. den Rückfallweg; legt ATarget an, wenn es
    /// fehlt. False ohne ASource. Der Rückfallweg kann bei gesperrtem Ziel EInOutError auslösen.</summary>
    class function Replace(const ASource, ATarget: string): Boolean; static;
    /// <summary>Schreibt ABytes nach AFileName über eine Nachbardatei (bei einer Verknüpfung in ihr Ziel). False
    /// mit Grund ohne Pfad in AError, wenn es nicht ging; die alte Datei ist dann unverändert und keine
    /// Nachbardatei bleibt liegen. Ausnahme: Bricht das Schreiben an Ort und Stelle (Ziel mit weiteren Namen)
    /// mittendrin ab, bleibt die Nachbardatei als vollständige neue Fassung liegen. Der Ordner muss vorhanden
    /// sein.</summary>
    class function TryWriteBytes(const AFileName: string; const ABytes: TBytes; out AError: string): Boolean;
      static;
    /// <summary>Wie TryWriteBytes; EAtomicFileError, wenn es nicht ging.</summary>
    class procedure WriteBytes(const AFileName: string; const ABytes: TBytes); static;
    /// <summary>Schreibt AText in AEncoding mit deren Präambel (wie TFile.WriteAllText) über WriteBytes.</summary>
    class procedure WriteText(const AFileName, AText: string; AEncoding: TEncoding); static;
    /// <summary>Weg der Plattform zum Ersetzen; nil nimmt den Rückfallweg.</summary>
    class property Replacer: TFileReplacer read FReplacer write FReplacer;
    /// <summary>Weg der Plattform, Rechte und Attribute des Ziels zu erhalten; nil ersetzt jedes Ziel.</summary>
    class property Keeper: TFileKeeper read FKeeper write FKeeper;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Files;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TAtomicFileText = (TargetNotReplaced, NotWritten, TargetReadOnly, InPlaceInterrupted);

const
  cTexts: array[TAtomicFileText] of TAtlasText = (
    (De: 'Ziel nicht ersetzt'; En: 'Target not replaced'),
    (De: 'Datei nicht geschrieben, die alte Fassung bleibt (%s)'; En: 'File not written, the old version stays (%s)'),
    (De: 'Ziel ist schreibgeschützt'; En: 'Target is read-only'),
    (De: 'Schreiben abgebrochen, die Datei ist unvollständig; die neue Fassung liegt als *.atlas-recover daneben (%s)';
     En: 'Writing interrupted, the file is incomplete; the new version lies next to it as *.atlas-recover (%s)'));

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
  mBackup := ChangeFileExt(ASource, TAtomicFile.cBackupExtension);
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
    TTextFiles.DeleteQuietly(mBackup);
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

/// <summary>Was die Plattform zum vorhandenen ATarget meldet; ohne Bewahrer oder ohne Ziel Replaceable.</summary>
function KindOf(const ASource, ATarget: string): TAtomicTargetKind;
var
  mKeeper: TFileKeeper;
begin
  Result := TAtomicTargetKind.Replaceable;
  mKeeper := TAtomicFile.Keeper;
  if Assigned(mKeeper) and FileExists(ATarget) then
  begin
    Result := mKeeper(ASource, ATarget);
  end;
end;

/// <summary>KindOf für TTextFiles.WriteReplacing; eigene Routine, damit die Methodenreferenz nur das Nötige
/// einfängt.</summary>
function KindFunction: TTextTargetKindOf;
begin
  Result :=
    function(const ATemporary, ATarget: string): TTextTargetKind
    begin
      case KindOf(ATemporary, ATarget) of
        TAtomicTargetKind.Linked:
          Result := TTextTargetKind.Linked;
        TAtomicTargetKind.ReadOnly:
          Result := TTextTargetKind.ReadOnly;
      else
        Result := TTextTargetKind.Replaceable;
      end;
    end;
end;

/// <summary>Replace für TTextFiles.WriteReplacing.</summary>
function ReplaceFunction: TTextReplace;
begin
  Result :=
    function(const ATemporary, ATarget: string): Boolean
    begin
      Result := TAtomicFile.Replace(ATemporary, ATarget);
    end;
end;

class function TAtomicFile.TryWriteBytes(const AFileName: string; const ABytes: TBytes;
  out AError: string): Boolean;
var
  mTarget, mTemporary: string;
  mInPlace: Boolean;
begin
  AError := '';
  Result := False;
  mInPlace := False;
  // Verknüpfung: ihr Ziel schreiben, sonst träte eine gewöhnliche Datei an ihre Stelle.
  mTarget := TTextFiles.FinalTarget(AFileName);
  // Name je Thread: Auch zwei Schreiber derselben Datei überschreiben keine fremde Nachbardatei.
  mTemporary := Format('%s.%d%s', [mTarget, TThread.CurrentThread.ThreadID, cTemporaryExtension]);
  try
    case TTextFiles.WriteReplacing(mTarget, mTemporary, ABytes, KindFunction(), ReplaceFunction(), mInPlace) of
      TTextWriteOutcome.Replaced, TTextWriteOutcome.WrittenInPlace:
        Result := True;
      TTextWriteOutcome.ReadOnly:
        AError := cTexts[TAtomicFileText.TargetReadOnly].Text;
      TTextWriteOutcome.NotReplaced:
        AError := cTexts[TAtomicFileText.TargetNotReplaced].Text;
    end;
  except
    // Gemeldet, nicht verschluckt: Der Aufrufer meldet oder protokolliert den Grund.
    on E: Exception do
      AError := ErrorReason(E);
  end;
  if not Result and mInPlace then
  begin
    AError := cTexts[TAtomicFileText.InPlaceInterrupted].Fmt([AError]);
  end
  else if not Result and (AError = '') then
  begin
    AError := cTexts[TAtomicFileText.TargetNotReplaced].Text;
  end;
  if Result then
  begin
    // Reste abgebrochener Schreiber aus dem Ordner räumen.
    TTextFiles.TidyLeftovers(mTarget, [cTemporaryExtension, cBackupExtension], cLeftoverMinutes);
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
