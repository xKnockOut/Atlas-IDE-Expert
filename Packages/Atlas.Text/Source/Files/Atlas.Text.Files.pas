/// <summary>Kleine, ausnahmefreie Dateiaktionen für Austausch-, Status- und Sperrdateien, die ein anderer Prozess
/// gerade löschen oder offen halten kann.</summary>
/// <remarks>
/// Kleine Dateiaktionen (gemeinsam für Server und Plugin) für Austausch-,
/// Status- und Sperrdateien, die ein anderer Prozess schon gelöscht oder
/// gerade offen haben kann:
/// - DeleteQuietly löscht ohne Fehlermeldung.
/// - OpenExclusive öffnet bzw. legt eine Datei so an, dass kein anderer sie
///   zugleich offen hat. Ohne Ausnahme: Das Ergebnis unterscheidet „ein anderer
///   hält sie“ (Locked, Warten lohnt) von „geht nie“ (Failed, z. B. kein
///   Schreibrecht, Ordner fehlt, Name ist ein Ordner; sofort aufgeben). Unter
///   Windows heißt Locked ERROR_SHARING_VIOLATION bzw. ERROR_LOCK_VIOLATION,
///   unter Linux EWOULDBLOCK von flock.
/// - DeleteLeftovers räumt Nachbardateien weg, die ein abgebrochener Schreiber
///   (Absturz, Prozess beendet) neben der Zieldatei liegen ließ; TidyLeftovers
///   tut das nach einem Schreiben für dessen Ordner, je Ordner nur ab und zu.
/// - FinalTarget nennt die Datei hinter einer Verknüpfung (Symlink): Wer eine
///   Datei durch eine neue ersetzt, muss das Ziel ersetzen, sonst tritt eine
///   gewöhnliche Datei an die Stelle der Verknüpfung.
/// - WriteReplacing ist der gemeinsame Ablauf des atomaren Schreibens (Nachbardatei schreiben, Ziel ersetzen, an
///   Ort und Stelle schreiben oder auslassen); TAtomicFile und TAtlasTextFile geben nur ihre Plattformwege dazu.
/// - KeepRecoverCopy benennt die Nachbardatei vor einem Schreiben an Ort und Stelle um (*.atlas-recover): Bricht
///   das Schreiben ab, ist sie die einzige vollständige Fassung, und das Aufräumen fasst diese Endung nicht an.
/// - WriteInPlace überschreibt eine Datei an Ort und Stelle, für Dateien mit
///   weiteren Namen (Hardlinks), die beim Ersetzen getrennt würden.
/// - IsFileError trennt Fehler des Dateisystems (fehlt, gesperrt, keine Rechte,
///   ungültiger Pfad, falsche Kodierung) von allem anderen: Wer „Datei nicht
///   lesbar“ als Ergebnis zurückgibt, fängt nur diese und lässt Programmfehler
///   weiter zur Fehlergrenze.</remarks>
unit Atlas.Text.Files;

interface

uses
  System.SysUtils,
  System.Classes;

type
{$SCOPEDENUMS ON}
  /// <summary>Ergebnis von TTextFiles.OpenExclusive.</summary>
  TTextExclusiveOpen = (
    /// <summary>Offen; der Aufrufer gibt den Stream frei.</summary>
    Opened,
    /// <summary>Datei fehlt und sollte nicht angelegt werden.</summary>
    Missing,
    /// <summary>Ein anderer hält die Datei offen; später neu versuchen.</summary>
    Locked,
    /// <summary>Geht nie (Rechte, Pfad); Warten hilft nicht.</summary>
    Failed);

  /// <summary>Wie ein vorhandenes Ziel beim Schreiben über eine Nachbardatei zu behandeln ist.</summary>
  TTextTargetKind = (
    /// <summary>Durch die Nachbardatei ersetzen.</summary>
    Replaceable,
    /// <summary>Hat weitere Namen (Hardlinks): an Ort und Stelle schreiben, damit sie zusammenbleiben.</summary>
    Linked,
    /// <summary>Schreibgeschützt: nicht schreiben.</summary>
    ReadOnly);

  /// <summary>Ausgang von TTextFiles.WriteReplacing.</summary>
  TTextWriteOutcome = (
    /// <summary>Die Nachbardatei ist an die Stelle des Ziels getreten.</summary>
    Replaced,
    /// <summary>Der Ersetzer hat das Ziel nicht ersetzt; es ist unverändert.</summary>
    NotReplaced,
    /// <summary>Das Ziel wurde an Ort und Stelle geschrieben.</summary>
    WrittenInPlace,
    /// <summary>Das Ziel ist schreibgeschützt und unverändert.</summary>
    ReadOnly);
{$SCOPEDENUMS OFF}

  /// <summary>Sagt, wie das vorhandene ATarget zu behandeln ist; ATemporary ist die fertige Nachbardatei, auf die
  /// Rechte und Attribute des Ziels übergehen können.</summary>
  TTextTargetKindOf = reference to function(const ATemporary, ATarget: string): TTextTargetKind;

  /// <summary>Ersetzt ATarget durch ATemporary; False, wenn es nicht gelang (gesperrt, keine Rechte).</summary>
  TTextReplace = reference to function(const ATemporary, ATarget: string): Boolean;

  TTextFiles = class
  public const
    /// <summary>FILE_ATTRIBUTE_REPARSE_POINT bzw. faSymLink; der Name faSymLink gäbe W1002.</summary>
    cLinkAttribute = $400;
    /// <summary>Merkmale für FindFirst, mit denen auch Verknüpfungen als solche erscheinen; unter Linux folgt die Suche
    /// ihnen sonst.</summary>
    cAnyEntry = faAnyFile or cLinkAttribute;
  public
    /// <summary>Ist der mit cAnyEntry gefundene Eintrag AEntry eine Verknüpfung (Junction, Symlink)? Platzhalter eines
    /// Cloud-Ordners (OneDrive) tragen unter Windows dasselbe Merkmal und sind keine.</summary>
    class function IsLink(const AEntry: TSearchRec): Boolean; static;
    /// <summary>Löscht AFileName, wenn es sie gibt; Dateifehler (gesperrt, keine Rechte) bleiben still.</summary>
    class procedure DeleteQuietly(const AFileName: string); static;
    /// <summary>Löscht den Ordner AFolder mit Inhalt, wenn es ihn gibt; von Verknüpfungen auf Ordner, auch AFolder
    /// selbst, nur die Verknüpfung. False bei einem Dateifehler (gesperrt, keine Rechte); andere Fehler gehen weiter.
    /// </summary>
    class function DeleteFolder(const AFolder: string): Boolean; static;
    /// <summary>Letzte Änderung der Datei oder des Ordners APath in UTC. False (AUtc 0), wenn es ihn nicht gibt
    /// oder er gerade gelöscht oder gesperrt ist.</summary>
    class function LastWriteUtc(const APath: string; out AUtc: TDateTime): Boolean; static;
    /// <summary>Datei, die beim Ersetzen von AFileName wirklich zu ersetzen ist: das Ziel hinter Verknüpfungen
    /// (auch mehreren hintereinander, relative ab dem Ordner der Verknüpfung) als voller Pfad, sonst AFileName
    /// selbst.</summary>
    class function FinalTarget(const AFileName: string): string; static;
    /// <summary>Schreibt ABytes an Ort und Stelle nach AFileName und kürzt die Datei auf diese Länge. AStarted,
    /// sobald die Datei offen ist: Ab da kann ein Abbruch sie unvollständig hinterlassen. Dateifehler als
    /// Ausnahme der RTL.</summary>
    class procedure WriteInPlace(const AFileName: string; const ABytes: TBytes; var AStarted: Boolean); static;
    /// <summary>Gemeinsamer Ablauf des atomaren Schreibens: schreibt ABytes vollständig nach ATemporary (im Ordner
    /// von ATarget) und fragt AKindOf, wie das vorhandene Ziel zu behandeln ist: ersetzen (AReplace), an Ort und
    /// Stelle schreiben (nach KeepRecoverCopy) oder unberührt lassen. Die Nachbardatei bleibt nie liegen, außer
    /// wenn das Schreiben an Ort und Stelle mittendrin abbricht: Dann ist sie die einzige vollständige Fassung,
    /// AInPlace bleibt True, und die Ausnahme geht an den Aufrufer (der den Grund meldet). Sonst ist AInPlace
    /// False. Aufräumen alter Reste und das Melden von Fehlern bleiben beim Aufrufer.</summary>
    class function WriteReplacing(const ATarget, ATemporary: string; const ABytes: TBytes;
      const AKindOf: TTextTargetKindOf; const AReplace: TTextReplace; var AInPlace: Boolean): TTextWriteOutcome;
      static;
    /// <summary>Endung der Nachbardatei, die ein Schreiben an Ort und Stelle als einzige vollständige Fassung
    /// aufhebt. TidyLeftovers und DeleteLeftovers räumen sie nur weg, wenn der Aufrufer sie ausdrücklich
    /// nennt.</summary>
    class function RecoverExtension: string; static;
    /// <summary>Benennt ATemporary auf die Endung RecoverExtension um und liefert den neuen Namen; gelingt das
    /// nicht, bleibt der Name ATemporary (dann gilt für die Datei das normale Aufräumen).</summary>
    class function KeepRecoverCopy(const ATemporary: string): string; static;
    /// <summary>Löscht die Dateien direkt in AFolder, deren Name auf eine der AExtensions endet (z. B.
    /// '.atlas-tmp') und die vor ANowUtc mehr als AMinutes Minuten nicht geändert wurden: Reste eines
    /// abgebrochenen Schreibers. Jüngere gehören vielleicht einem, der gerade schreibt, und bleiben. ANowUtc am
    /// besten aus LastWriteUtc einer eben geschriebenen Datei desselben Ordners: Dann zählt die Uhr des
    /// Dateisystems. Ergebnis: Zahl der gelöschten Dateien; Dateifehler bleiben still.</summary>
    class function DeleteLeftovers(const AFolder: string; const AExtensions: array of string;
      const ANowUtc: TDateTime; AMinutes: Integer): Integer; static;
    /// <summary>Nach dem Schreiben von AWrittenFile: DeleteLeftovers für ihren Ordner, gemessen an ihrer
    /// Änderungszeit. Je Ordner nur beim ersten Schreiben seit einer Weile: Ein Lauf über viele Dateien soll den
    /// Ordner nicht jedes Mal durchsehen. Ergebnis: Zahl der gelöschten Dateien.</summary>
    class function TidyLeftovers(const AWrittenFile: string; const AExtensions: array of string;
      AMinutes: Integer): Integer; static;
    /// <summary>Öffnet AFileName zum Lesen und Schreiben, ohne dass ein anderer sie zugleich offen haben darf;
    /// fehlt sie, legt ACreate sie leer an. AStream nur bei Opened, sonst nil. AError: Text des Betriebssystems
    /// bei Failed, sonst ''.</summary>
    class function OpenExclusive(const AFileName: string; ACreate: Boolean; out AStream: TStream;
      out AError: string): TTextExclusiveOpen; overload; static;
    /// <summary>Wie oben, wartet bei Locked aber bis zu AWaitMs in Schritten von AStepMs; Failed und Missing kehren
    /// sofort zurück.</summary>
    class function OpenExclusive(const AFileName: string; ACreate: Boolean; AWaitMs, AStepMs: Integer;
      out AStream: TStream; out AError: string): TTextExclusiveOpen; overload; static;
    /// <summary>Fehler beim Zugriff aufs Dateisystem: EInOutError (auch EDirectoryNotFoundException,
    /// EFileNotFoundException), EStreamError (EFOpenError, EFCreateError, EReadError, EWriteError), EOSError,
    /// EEncodingError und genau EArgumentException (TPath bei ungültigen Zeichen, nicht dessen Nachfahren wie
    /// EArgumentOutOfRangeException).</summary>
    class function IsFileError(AE: Exception): Boolean; static;
    /// <summary>Letzter Fehler des Betriebssystems (GetLastOSError gibt es nur unter FPC, Delphi kennt dafür
    /// System.GetLastError).</summary>
    class function LastOSError: Integer; static;
    /// <summary>Inhalt von AFileName als UTF-8; '' ohne Datei oder wenn sie nicht lesbar ist.</summary>
    class function ReadQuietly(const AFileName: string): string; static;
  end;

implementation

uses
  System.SyncObjs,
  System.IOUtils;

const
{$IFDEF MSWINDOWS}
  /// <summary>ERROR_SHARING_VIOLATION und ERROR_LOCK_VIOLATION (Winapi.Windows ist hier tabu).</summary>
  cLockedErrors: array[0..1] of Integer = (32, 33);
{$ELSE}
  /// <summary>EAGAIN bzw. EWOULDBLOCK von flock (Linux, gleicher Wert).</summary>
  cLockedErrors: array[0..0] of Integer = (11);
{$ENDIF}
  /// <summary>Rechte einer neuen Datei unter Linux (rw-rw-rw- vor umask, wie TFileStream); Windows übergeht sie.
  /// </summary>
  cNewFileRights = 438;
  cInvalidHandle = THandle(-1);

type
  /// <summary>Stream über einen eigenen Dateigriff; schließt ihn beim Freigeben.</summary>
  TTextExclusiveStream = class(THandleStream)
  public
    destructor Destroy; override;
  end;

  /// <summary>Merkt sich die Ordner, die zuletzt nach Resten durchgesehen wurden: feste Größe, kein Speicher zur
  /// Laufzeit. Ein Wettlauf zweier Threads kostet höchstens ein doppeltes Durchsehen, ein gleicher Hashwert
  /// zweier Ordner ein ausgelassenes.</summary>
  TLeftoverRounds = record
  private const
    cSlots = 64;
  private class var
    FSeen: array[0..cSlots - 1] of Cardinal;
    FSeenUtc: array[0..cSlots - 1] of TDateTime;
    FNext: Integer;
  public const
    /// <summary>Nach so vielen Minuten ist ein Ordner wieder fällig: Ein Rest, der beim ersten Durchsehen noch zu
    /// jung war, wird so im selben Prozess später doch geräumt.</summary>
    cRevisitMinutes = 60;
  public
    /// <summary>True beim ersten Mal für AFolder, seit er aus den letzten cSlots Ordnern gefallen ist oder seit
    /// cRevisitMinutes Minuten (gemessen an ANowUtc) nicht mehr durchgesehen wurde.</summary>
    class function Due(const AFolder: string; const ANowUtc: TDateTime): Boolean; static;
  end;

{ TTextExclusiveStream }

destructor TTextExclusiveStream.Destroy;
begin
  FileClose(Handle);
  inherited;
end;

function IsLockedError(AError: Integer): Boolean;
var
  mLocked: Integer;
begin
  Result := False;
  for mLocked in cLockedErrors do
  begin
    if AError = mLocked then
    begin
      Exit(True);
    end;
  end;
end;

{ TTextFiles }

class function TTextFiles.IsFileError(AE: Exception): Boolean;
begin
  Result := (AE is EInOutError) or (AE is EStreamError) or (AE is EOSError) or (AE is EEncodingError) or
    (AE.ClassType = EArgumentException);
end;

class function TTextFiles.LastOSError: Integer;
begin
{$IFDEF FPC}
  Result := GetLastOSError;
{$ELSE}
  Result := Integer(System.GetLastError);
{$ENDIF}
end;

class function TTextFiles.OpenExclusive(const AFileName: string; ACreate: Boolean; out AStream: TStream;
  out AError: string): TTextExclusiveOpen;
var
  mHandle: THandle;
  mError: Integer;
begin
  AStream := nil;
  AError := '';
  if FileExists(AFileName) then
  begin
    mHandle := FileOpen(AFileName, fmOpenReadWrite or fmShareExclusive);
  end
  else if ACreate then
  begin
    mHandle := FileCreate(AFileName, fmShareExclusive, cNewFileRights);
  end
  else
  begin
    Exit(TTextExclusiveOpen.Missing);
  end;
  if mHandle <> cInvalidHandle then
  begin
    AStream := TTextExclusiveStream.Create(mHandle);
    Exit(TTextExclusiveOpen.Opened);
  end;
  mError := LastOSError;
  if IsLockedError(mError) then
  begin
    Exit(TTextExclusiveOpen.Locked);
  end;
  AError := SysErrorMessage(mError);
  Result := TTextExclusiveOpen.Failed;
end;

class function TTextFiles.OpenExclusive(const AFileName: string; ACreate: Boolean; AWaitMs, AStepMs: Integer;
  out AStream: TStream; out AError: string): TTextExclusiveOpen;
var
  mWaited: Integer;
begin
  mWaited := 0;
  repeat
    Result := OpenExclusive(AFileName, ACreate, AStream, AError);
    if (Result <> TTextExclusiveOpen.Locked) or (mWaited >= AWaitMs) then
    begin
      Exit;
    end;
    Sleep(AStepMs);
    Inc(mWaited, AStepMs);
  until False;
end;

class procedure TTextFiles.DeleteQuietly(const AFileName: string);
begin
  try
    if TFile.Exists(AFileName) then
    begin
      TFile.Delete(AFileName);
    end;
  except
    // Austausch- und Statusdateien nach Kräften.
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
    end;
  end;
end;

class function TTextFiles.LastWriteUtc(const APath: string; out AUtc: TDateTime): Boolean;
begin
  Result := False;
  AUtc := 0;
  try
    if FileExists(APath) then
    begin
      AUtc := TFile.GetLastWriteTimeUtc(APath);
      Result := True;
    end
    else if DirectoryExists(APath) then
    begin
      AUtc := TDirectory.GetLastWriteTimeUtc(APath);
      Result := True;
    end;
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      AUtc := 0;
      Result := False;
    end;
  end;
end;

/// <summary>Ziel der Verknüpfung AFileName als voller Pfad; False, wenn AFileName keine Verknüpfung ist.
/// </summary>
function LinkTarget(const AFileName: string; out ATarget: string): Boolean;
const
  // Vorsatz langer Pfade unter Windows.
  cLongPathPrefix = '\\?\';
var
  mTarget: string;
{$IF not Defined(FPC) and Defined(MSWINDOWS)}
  mAttributes: Integer;
{$IFEND}
begin
  ATarget := '';
  mTarget := '';
  // Nur echte Verknüpfungen nachschlagen: Delphis FileGetSymLinkTarget prüft unter Windows nur, ob das Laufwerk
  // Analysepunkte kennt (fsSymLink in FileSystemAttributes), und liefert auch für gewöhnliche Dateien einen
  // Endpfad, aus dem hier ein Pfad ohne Laufwerk wurde (EDirectoryNotFoundException beim Schreiben).
  // FPC kennt FileGetAttr ohne FollowLink nicht und prüft die Datei selbst.
{$IF not Defined(FPC) and Defined(MSWINDOWS)}
  // Bewusst nur für Windows (faSymLink = Analysepunkt der Datei): W1002 hier ohne Aussage.
  {$WARN SYMBOL_PLATFORM OFF}
  mAttributes := FileGetAttr(AFileName, False);
  if (mAttributes = -1) or (mAttributes and faSymLink = 0) then
  begin
    Exit(False);
  end;
  {$WARN SYMBOL_PLATFORM DEFAULT}
{$IFEND}
  Result := FileGetSymLinkTarget(AFileName, mTarget) and (mTarget <> '');
  if not Result then
  begin
    Exit;
  end;
  if mTarget.StartsWith(cLongPathPrefix) then
  begin
    mTarget := mTarget.Substring(Length(cLongPathPrefix));
  end;
  // Relative Ziele gelten ab dem Ordner der Verknüpfung, nicht ab dem Arbeitsverzeichnis.
  if (ExtractFileDrive(mTarget) = '') and not mTarget.StartsWith(PathDelim) then
  begin
    mTarget := ExtractFilePath(AFileName) + mTarget;
  end;
  ATarget := ExpandFileName(mTarget);
end;

class function TTextFiles.FinalTarget(const AFileName: string): string;
const
  // Wie tief das System Verknüpfungen folgt, ist begrenzt (Linux 40, Windows 63); tiefer ist ein Kreis.
  cMaxLinks = 40;
var
  mCurrent, mNext: string;
  mLevel: Integer;
begin
  Result := AFileName;
  mCurrent := ExpandFileName(AFileName);
  for mLevel := 1 to cMaxLinks do
  begin
    if not LinkTarget(mCurrent, mNext) or SameFileName(mNext, mCurrent) then
    begin
      Exit;
    end;
    mCurrent := mNext;
    Result := mCurrent;
  end;
  // Kreis: Es gibt kein Ziel. AFileName selbst; das Öffnen meldet den Fehler.
  Result := AFileName;
end;

class procedure TTextFiles.WriteInPlace(const AFileName: string; const ABytes: TBytes; var AStarted: Boolean);
var
  mStream: TFileStream;
begin
  mStream := TFileStream.Create(AFileName, fmOpenReadWrite or fmShareDenyWrite);
  try
    AStarted := True;
    if Length(ABytes) > 0 then
    begin
      mStream.WriteBuffer(ABytes[0], Length(ABytes));
    end;
    mStream.Size := Length(ABytes);
  finally
    mStream.Free;
  end;
end;

class function TLeftoverRounds.Due(const AFolder: string; const ANowUtc: TDateTime): Boolean;
const
  cMinutesPerDay = 24 * 60;
var
  mHash: Cardinal;
  mIndex, mSlot: Integer;
begin
  // Nie 0: So sieht ein freier Platz aus.
  mHash := Cardinal(AFolder.GetHashCode) or 1;
  for mIndex := 0 to cSlots - 1 do
  begin
    if FSeen[mIndex] = mHash then
    begin
      Result := (ANowUtc - FSeenUtc[mIndex]) * cMinutesPerDay >= cRevisitMinutes;
      if Result then
      begin
        FSeenUtc[mIndex] := ANowUtc;
      end;
      Exit;
    end;
  end;
  mSlot := Integer(Cardinal(TInterlocked.Increment(FNext)) mod cSlots);
  FSeenUtc[mSlot] := ANowUtc;
  FSeen[mSlot] := mHash;
  Result := True;
end;

/// <summary>Endet AName auf eine der AExtensions (ohne Groß- und Kleinschreibung)?</summary>
function EndsWithAny(const AName: string; const AExtensions: array of string): Boolean;
var
  mExtension: string;
begin
  Result := False;
  for mExtension in AExtensions do
  begin
    if (mExtension <> '') and AName.EndsWith(mExtension, True) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Löscht AFile, wenn es bei ANowUtc länger als AMinutes Minuten unverändert ist; True, wenn es danach
/// fort ist.</summary>
function DeleteIfOlder(const AFile: string; const ANowUtc: TDateTime; AMinutes: Integer): Boolean;
const
  cMinutesPerDay = 24 * 60;
var
  mUtc: TDateTime;
begin
  Result := False;
  if TTextFiles.LastWriteUtc(AFile, mUtc) and ((ANowUtc - mUtc) * cMinutesPerDay > AMinutes) then
  begin
    TTextFiles.DeleteQuietly(AFile);
    Result := not FileExists(AFile);
  end;
end;

class function TTextFiles.DeleteLeftovers(const AFolder: string; const AExtensions: array of string;
  const ANowUtc: TDateTime; AMinutes: Integer): Integer;
var
  mFolder: string;
  mSearch: TSearchRec;
begin
  Result := 0;
  if (AFolder = '') or (Length(AExtensions) = 0) then
  begin
    Exit;
  end;
  mFolder := IncludeTrailingPathDelimiter(AFolder);
  // Alle Namen und selbst vergleichen: Eine Maske mit '*' vergleicht je System anders (kurze Namen, Punkte).
  if FindFirst(mFolder + '*', faAnyFile, mSearch) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      if ((mSearch.Attr and faDirectory) = 0) and EndsWithAny(mSearch.Name, AExtensions) and
        DeleteIfOlder(mFolder + mSearch.Name, ANowUtc, AMinutes) then
      begin
        Inc(Result);
      end;
    until FindNext(mSearch) <> 0;
  finally
    FindClose(mSearch);
  end;
end;

class function TTextFiles.WriteReplacing(const ATarget, ATemporary: string; const ABytes: TBytes;
  const AKindOf: TTextTargetKindOf; const AReplace: TTextReplace; var AInPlace: Boolean): TTextWriteOutcome;
var
  mTemporary: string;
begin
  mTemporary := ATemporary;
  AInPlace := False;
  Result := TTextWriteOutcome.NotReplaced;
  try
    TFile.WriteAllBytes(mTemporary, ABytes);
    case AKindOf(mTemporary, ATarget) of
      TTextTargetKind.Replaceable:
        if AReplace(mTemporary, ATarget) then
        begin
          Result := TTextWriteOutcome.Replaced;
        end;
      TTextTargetKind.Linked:
        begin
          // Die Nachbardatei ist ab hier die einzige vollständige Fassung: unter einer Endung, die das Aufräumen
          // nicht anfasst.
          mTemporary := KeepRecoverCopy(mTemporary);
          WriteInPlace(ATarget, ABytes, AInPlace);
          AInPlace := False;
          Result := TTextWriteOutcome.WrittenInPlace;
        end;
      TTextTargetKind.ReadOnly:
        Result := TTextWriteOutcome.ReadOnly;
    end;
  finally
    // Keine Reste, weder bei Erfolg noch bei Fehler; nur ein abgebrochenes Schreiben an Ort und Stelle lässt die
    // Nachbardatei als einzige vollständige Fassung liegen.
    if not AInPlace then
    begin
      DeleteQuietly(mTemporary);
    end;
  end;
end;

class function TTextFiles.RecoverExtension: string;
const
  cRecoverExtension = '.atlas-recover';
begin
  Result := cRecoverExtension;
end;

class function TTextFiles.KeepRecoverCopy(const ATemporary: string): string;
var
  mRecover: string;
begin
  Result := ATemporary;
  mRecover := ChangeFileExt(ATemporary, RecoverExtension);
  // Eine alte Datei gleichen Namens stammt von einem früheren Abbruch desselben Schreibers und wird ersetzt.
  DeleteQuietly(mRecover);
  if RenameFile(ATemporary, mRecover) then
  begin
    Result := mRecover;
  end;
end;

class function TTextFiles.TidyLeftovers(const AWrittenFile: string; const AExtensions: array of string;
  AMinutes: Integer): Integer;
var
  mFolder: string;
  mNowUtc: TDateTime;
begin
  Result := 0;
  mFolder := ExtractFilePath(ExpandFileName(AWrittenFile));
  if LastWriteUtc(AWrittenFile, mNowUtc) and TLeftoverRounds.Due(mFolder, mNowUtc) then
  begin
    Result := DeleteLeftovers(mFolder, AExtensions, mNowUtc, AMinutes);
  end;
end;

class function TTextFiles.IsLink(const AEntry: TSearchRec): Boolean;
{$IFDEF MSWINDOWS}
const
  /// <summary>IO_REPARSE_TAG_SYMLINK (Winapi.Windows ist hier tabu).</summary>
  cSymlinkTag = Cardinal($A000000C);
  /// <summary>IO_REPARSE_TAG_MOUNT_POINT: Junction oder eingehängtes Laufwerk.</summary>
  cMountPointTag = Cardinal($A0000003);
{$ENDIF}
begin
  Result := (AEntry.Attr and cLinkAttribute) <> 0;
{$IFDEF MSWINDOWS}
  // Bewusst nur für Windows (FindData): W1002 hier ohne Aussage.
  {$WARN SYMBOL_PLATFORM OFF}
  Result := Result and ((AEntry.FindData.dwReserved0 = cSymlinkTag) or
    (AEntry.FindData.dwReserved0 = cMountPointTag));
  {$WARN SYMBOL_PLATFORM DEFAULT}
{$ENDIF}
end;

/// <summary>Entfernt die Verknüpfung AFileName auf einen Ordner; das Ziel bleibt.</summary>
function RemoveFolderLink(const AFileName: string): Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := RemoveDir(AFileName);
{$ELSE}
  Result := System.SysUtils.DeleteFile(AFileName);
{$ENDIF}
end;

/// <summary>Entfernt alle Verknüpfungen auf Ordner unter AFolder; False, wenn eine bleibt.</summary>
function RemoveFolderLinks(const AFolder: string): Boolean;
var
  mSearch: TSearchRec;
  mEntry: string;
begin
  Result := True;
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', TTextFiles.cAnyEntry, mSearch) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      mEntry := IncludeTrailingPathDelimiter(AFolder) + mSearch.Name;
      if ((mSearch.Attr and faDirectory) = 0) or (mSearch.Name = '.') or (mSearch.Name = '..') then
      begin
        Continue;
      end;
      if TTextFiles.IsLink(mSearch) then
      begin
        Result := RemoveFolderLink(mEntry) and Result;
      end
      else
      begin
        Result := RemoveFolderLinks(mEntry) and Result;
      end;
    until FindNext(mSearch) <> 0;
  finally
    FindClose(mSearch);
  end;
end;

/// <summary>Ist der Ordner AFolder (ohne Trennzeichen am Ende) selbst eine Verknüpfung?</summary>
function IsFolderLink(const AFolder: string): Boolean;
var
  mSearch: TSearchRec;
begin
  Result := FindFirst(AFolder, TTextFiles.cAnyEntry, mSearch) = 0;
  if Result then
  begin
    Result := TTextFiles.IsLink(mSearch);
    FindClose(mSearch);
  end;
end;

class function TTextFiles.DeleteFolder(const AFolder: string): Boolean;
var
  mFolder: string;
begin
  mFolder := ExcludeTrailingPathDelimiter(AFolder);
  Result := True;
  try
    // Delphis TDirectory.Delete folgt Verknüpfungen und löschte den Inhalt ihres Ziels.
    if IsFolderLink(mFolder) then
    begin
      Result := RemoveFolderLink(mFolder);
    end
    else if TDirectory.Exists(AFolder) then
    begin
      Result := RemoveFolderLinks(AFolder);
      if Result then
      begin
        TDirectory.Delete(AFolder, True);
      end;
    end;
  except
    on E: Exception do
    begin
      if not IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

class function TTextFiles.ReadQuietly(const AFileName: string): string;
begin
  Result := '';
  try
    if (AFileName <> '') and TFile.Exists(AFileName) then
    begin
      Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
    end;
  except
    // lsp-ignore: catch-all-without-raise -- unlesbare Datei gilt als leer; der Aufrufer nimmt dann Vorgaben
    on Exception do
      Result := '';
  end;
end;

end.
