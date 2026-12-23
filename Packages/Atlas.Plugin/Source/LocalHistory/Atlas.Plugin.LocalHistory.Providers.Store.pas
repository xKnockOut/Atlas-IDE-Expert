/// <summary>Ablage des lokalen Verlaufs eines Ordners auf der Platte.</summary>
/// <remarks>
/// Umsetzung von IAtlasLocalHistory (#4005). Unter TAtlasLocalHistorySources.Base hat jeder Ordner einen eigenen mit
/// - index.json: Stände und Versionen (TAtlasLocalHistoryModel),
/// - contents: die gepackten Inhalte (TAtlasLocalHistoryContents),
/// - index.lock: Sperrdatei, die offen ist, solange jemand schreibt,
/// - root.txt: der Ordner, zu dem der Verlauf gehört (TAtlasLocalHistoryAbandoned).
/// Zwei IDEs können denselben Ordner offen haben: Vor jeder Änderung wird die Sperrdatei geholt und der Index neu
/// gelesen, wenn ihn die andere IDE geschrieben hat. Geschrieben wird erst der Inhalt, dann der Index; ein Abbruch
/// dazwischen lässt nur einen Inhalt übrig, den das Aufräumen später löscht.
/// Ein beschädigter Index kommt als .defekt beiseite. Was im Speicher ist, gilt weiter, sonst beginnt der Verlauf neu;
/// die Inhalte bleiben noch cLeftoverDays Tage liegen. Lässt er sich gar nicht lesen (gesperrt), wird nichts
/// geschrieben.
/// Zwei Sperren im Speicher: FWork hält Änderungen auseinander und kann lange dauern, FState schützt Index, Regeln und
/// Fehler und dauert nur beim Lesen eines fremden Index länger. So wartet das Fenster nicht auf das Packen.
/// </remarks>
unit Atlas.Plugin.LocalHistory.Providers.Store;

interface

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Plugin.LocalHistory.Contents,
  Atlas.Plugin.LocalHistory.Capture;

type
  /// <summary>Ordner und Uhr einer Ablage.</summary>
  TAtlasLocalHistorySources = record
    /// <summary>Ordner, unter dem alle Verläufe liegen.</summary>
    Base: string;
    /// <summary>Ordner, dessen Dateien der Verlauf festhält.</summary>
    Root: string;
    /// <summary>Uhrzeit.</summary>
    UtcNow: TFunc<TDateTime>;
    /// <summary>So lange wartet eine Änderung auf eine andere IDE.</summary>
    LockWaitMs: Integer;
    /// <summary>Quellen für den Betrieb: Uhr des Rechners, übliche Wartezeit.</summary>
    class function Standard(const ABase, ARoot: string): TAtlasLocalHistorySources; static;
  end;

  /// <summary>Fehler der Ablage mit fertigem Text für den Benutzer, ohne Pfad.</summary>
  EAtlasLocalHistoryError = class(EAtlasTextFileError);

  /// <summary>Ablage des Verlaufs eines Ordners.</summary>
  TAtlasLocalHistoryStore = class(TInterfacedObject, IAtlasLocalHistory)
  private type
    /// <summary>Arbeit unter der Sperre; liefert die Kennung des neuen Stands, 0 ohne.</summary>
    TWork = reference to function: Integer;
    /// <summary>Ein Vorgang auf dem Index.</summary>
    TCaptureWork = reference to function(ACapture: TAtlasLocalHistoryCapture): Integer;
  private
    FSources: TAtlasLocalHistorySources;
    /// <summary>Ordner dieses Verlaufs mit Trenner am Ende.</summary>
    FFolder: string;
    FContents: TAtlasLocalHistoryContents;
    FWork: TCriticalSection;
    FState: TCriticalSection;
    FIndex: TAtlasLocalHistoryIndex;
    /// <summary>Stempel der Indexdatei, aus der FIndex stammt.</summary>
    FStamp: TAtlasLocalHistoryStamp;
    FRules: TAtlasLocalHistoryRules;
    FError: string;
    /// <summary>Zeit des letzten Aufräumens; 0 = noch nie.</summary>
    FCleanedUtc: TDateTime;
    /// <summary>Indexdatei.</summary>
    function IndexFile: string;
    /// <summary>Jetzt auf Millisekunden.</summary>
    function NowUtc: TDateTime;
    /// <summary>Regeln für einen Vorgang.</summary>
    function Rules: TAtlasLocalHistoryRules;
    /// <summary>Übernimmt AIndex aus der Indexdatei mit dem Stempel AStamp; nur mit FState.</summary>
    procedure Publish(const AIndex: TAtlasLocalHistoryIndex; const AStamp: TAtlasLocalHistoryStamp);
    /// <summary>Holt die Sperrdatei; EAtlasLocalHistoryError, wenn sie nicht zu haben ist.</summary>
    function OpenLock: TStream;
    /// <summary>Die beschädigte Indexdatei ist beiseitegelegt: schreibt den Index im Speicher gleich zurück oder
    /// beginnt ohne einen neu; nur mit FState.</summary>
    procedure RenewIndex;
    /// <summary>Index für eine Änderung, neu gelesen, wenn die Datei sich geändert hat.</summary>
    function IndexForChange: TAtlasLocalHistoryIndex;
    /// <summary>Schreibt AIndex und übernimmt ihn.</summary>
    procedure Save(const AIndex: TAtlasLocalHistoryIndex);
    /// <summary>Führt AWork unter beiden Sperren aus; Fehler stehen im Ergebnis.</summary>
    function Attempt(const AWork: TWork): TAtlasLocalHistoryOutcome;
    /// <summary>Merkt AError für LastError.</summary>
    procedure NoteError(const AError: string);
    /// <summary>Führt den Vorgang AWork aus und schreibt den Index, wenn er ihn geändert hat.</summary>
    function Capture(const AWork: TCaptureWork): TAtlasLocalHistoryOutcome;
    /// <summary>Liest die Indexdatei; False, wenn sie unbrauchbar oder nicht lesbar ist. Gemeldet wird das erst beim
    /// nächsten Schreiben.</summary>
    function TryReadIndex(out AIndex: TAtlasLocalHistoryIndex): Boolean;
    /// <summary>Ist das letzte Aufräumen zur Zeit ANowUtc lange genug her?</summary>
    function CleanUpIsDue(const ANowUtc: TDateTime): Boolean;
    /// <summary>Räumt auf; unter beiden Sperren.</summary>
    procedure Tidy(const ANowUtc: TDateTime);
    /// <summary>Löscht daneben die Verläufe von Ordnern, die es nicht mehr gibt; ohne Sperre dieser Ablage.</summary>
    procedure DropAbandoned(const ANowUtc: TDateTime);
  public
    /// <summary>Ablage nach ASources; liest und schreibt noch nichts.</summary>
    constructor Create(const ASources: TAtlasLocalHistorySources);
    destructor Destroy; override;
    { IAtlasLocalHistory }
    /// <inheritdoc/>
    function Root: string;
    /// <inheritdoc/>
    procedure UseRules(const ARules: TAtlasLocalHistoryRules);
    /// <inheritdoc/>
    function RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    /// <inheritdoc/>
    function Accepts(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    /// <inheritdoc/>
    function RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    /// <inheritdoc/>
    function SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
    /// <inheritdoc/>
    function Index: TAtlasLocalHistoryIndex;
    /// <inheritdoc/>
    function FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
    /// <inheritdoc/>
    function FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
    /// <inheritdoc/>
    function ReadContent(const AFileName: string;
      const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
    /// <inheritdoc/>
    function CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
    /// <inheritdoc/>
    function SizeBytes: Int64;
    /// <inheritdoc/>
    function LastError: string;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  System.Generics.Collections,
  Atlas.Text.Files,
  Atlas.Plugin.Build.TwinSnapshot,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Files.EncodingDefault,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.LocalHistory.Filter,
  Atlas.Plugin.LocalHistory.Model,
  Atlas.Plugin.LocalHistory.Providers.Abandoned,
  Atlas.Plugin.LocalHistory.Retention;

const
  cContentsName = 'contents';
  /// <summary>Name der Ablage im Protokoll.</summary>
  cKind = 'Lokaler Verlauf';
  /// <summary>Übliche Wartezeit auf eine andere IDE und Abstand der Versuche.</summary>
  cLockWaitMs = 5000;
  cLockStepMs = 50;
  /// <summary>Abstand zwischen zwei Läufen des Aufräumens (eine Stunde).</summary>
  cCleanUpPause = 1 / HoursPerDay;
  /// <summary>So lange bleiben Inhalte ohne Index und ein beschädigter Index liegen, gerechnet ab dem Beginn des
  /// neuen.</summary>
  cLeftoverDays = 30;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit.</summary>
  TStoreText = (Busy, NotWritten, IndexUnreadable, NoContent, NoText, NoFile);

const
  cTexts: array[TAtlasLanguage, TStoreText] of string = (
    ('Eine andere IDE schreibt gerade in den lokalen Verlauf',
     'Der lokale Verlauf lässt sich nicht schreiben: %s',
     'Der Index des lokalen Verlaufs ist nicht lesbar; er bleibt unverändert',
     'Der Inhalt fehlt im lokalen Verlauf oder ist beschädigt',
     'Der Inhalt ist kein lesbarer Text: %s',
     'Die Datei gab es zu diesem Zeitpunkt nicht'),
    ('Another IDE is writing to the local history',
     'The local history cannot be written: %s',
     'The index of the local history cannot be read; it stays unchanged',
     'The content is missing in the local history or damaged',
     'The content is no readable text: %s',
     'The file did not exist at that time'));

/// <summary>Text AId in der Sprache der Oberfläche.</summary>
function UiText(AId: TStoreText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

/// <summary>Meldung zu AE für den Benutzer.</summary>
function ErrorText(AE: Exception): string;
begin
  Result := AE.Message;
  if not (AE is EAtlasLocalHistoryError) then
  begin
    Result := Format(UiText(TStoreText.NotWritten), [AE.Message]);
  end;
end;

/// <summary>Legt AFolder mit seinen Eltern an; True auch, wenn eine andere IDE im selben Moment dasselbe tut.</summary>
function TryCreateFolder(const AFolder: string): Boolean;
var
  mParent: string;
begin
  mParent := ExtractFileDir(AFolder);
  Result := DirectoryExists(AFolder) or ((mParent <> AFolder) and TryCreateFolder(mParent) and
    (CreateDir(AFolder) or DirectoryExists(AFolder)));
end;

{ TAtlasLocalHistorySources }

class function TAtlasLocalHistorySources.Standard(const ABase, ARoot: string): TAtlasLocalHistorySources;
begin
  Result.Base := ABase;
  Result.Root := ARoot;
  Result.LockWaitMs := cLockWaitMs;
  Result.UtcNow :=
    function: TDateTime
    begin
      Result := TTimeZone.Local.ToUniversalTime(Now);
    end;
end;

{ TAtlasLocalHistoryStore }

constructor TAtlasLocalHistoryStore.Create(const ASources: TAtlasLocalHistorySources);
begin
  inherited Create;
  FSources := ASources;
  FSources.Root := ExcludeTrailingPathDelimiter(ASources.Root.Replace('/', PathDelim));
  FFolder := IncludeTrailingPathDelimiter(TAtlasTwinSnapshot.TargetFolder(ASources.Base, FSources.Root));
  FContents := TAtlasLocalHistoryContents.Create(FFolder + cContentsName);
  FWork := TCriticalSection.Create;
  FState := TCriticalSection.Create;
end;

destructor TAtlasLocalHistoryStore.Destroy;
begin
  FState.Free;
  FWork.Free;
  FContents.Free;
  inherited Destroy;
end;

function TAtlasLocalHistoryStore.IndexFile: string;
begin
  Result := FFolder + TAtlasLocalHistoryAbandoned.cIndexName;
end;

function TAtlasLocalHistoryStore.NowUtc: TDateTime;
begin
  Result := TAtlasLocalHistoryModel.Normalized(FSources.UtcNow());
end;

function TAtlasLocalHistoryStore.Root: string;
begin
  Result := FSources.Root;
end;

function TAtlasLocalHistoryStore.Rules: TAtlasLocalHistoryRules;
begin
  FState.Enter;
  try
    Result := FRules;
  finally
    FState.Leave;
  end;
end;

procedure TAtlasLocalHistoryStore.UseRules(const ARules: TAtlasLocalHistoryRules);
begin
  FState.Enter;
  try
    FRules := ARules;
    // Eigene Listen: Der Aufrufer darf seine weiter ändern.
    FRules.Exclude := Copy(ARules.Exclude);
    FRules.OutputFolders := Copy(ARules.OutputFolders);
  finally
    FState.Leave;
  end;
end;

function TAtlasLocalHistoryStore.Accepts(const AFileName: string): Boolean;
var
  mFilter: TAtlasLocalHistoryFilter;
begin
  mFilter := TAtlasLocalHistoryFilter.Create(FSources.Root, Rules);
  try
    Result := mFilter.Accepts(AFileName);
  finally
    mFilter.Free;
  end;
end;

procedure TAtlasLocalHistoryStore.Publish(const AIndex: TAtlasLocalHistoryIndex;
  const AStamp: TAtlasLocalHistoryStamp);
var
  mRevision: Int64;
begin
  mRevision := FIndex.Revision + 1;
  FIndex := AIndex;
  FIndex.Revision := mRevision;
  FStamp := AStamp;
end;

function TAtlasLocalHistoryStore.OpenLock: TStream;
var
  mError: string;
begin
  if not TryCreateFolder(ExcludeTrailingPathDelimiter(FFolder)) then
  begin
    // Noch einmal über die RTL: Ihre Ausnahme nennt den Grund.
    TDirectory.CreateDirectory(FFolder);
  end;
  case TTextFiles.OpenExclusive(FFolder + TAtlasLocalHistoryAbandoned.cLockName, True, FSources.LockWaitMs,
    cLockStepMs, Result, mError) of
    TTextExclusiveOpen.Opened:
      Exit;
    TTextExclusiveOpen.Locked:
      raise EAtlasLocalHistoryError.Create(UiText(TStoreText.Busy));
  else
    raise EAtlasLocalHistoryError.CreateFmt(UiText(TStoreText.NotWritten), [mError]);
  end;
end;

procedure TAtlasLocalHistoryStore.RenewIndex;
begin
  if FIndex.StartedUtc = 0 then
  begin
    Publish(TAtlasLocalHistoryModel.NewIndex(NowUtc), Default(TAtlasLocalHistoryStamp));
  end
  else
  begin
    // Nicht erst mit der nächsten Änderung: Ohne Datei gälte der Verlauf bis dahin als gelöscht.
    TAtlasDataFile.Write(IndexFile, TAtlasLocalHistoryModel.ToJson(FIndex, FSources.Root));
    FStamp := TAtlasLocalHistoryStamp.Look(IndexFile);
  end;
end;

function TAtlasLocalHistoryStore.IndexForChange: TAtlasLocalHistoryIndex;
var
  mStamp: TAtlasLocalHistoryStamp;
  mRead: TAtlasLocalHistoryIndex;
  mLoad: TAtlasDataLoad;
begin
  FState.Enter;
  try
    mStamp := TAtlasLocalHistoryStamp.Look(IndexFile);
    if not mStamp.Exists or not mStamp.SameAs(FStamp) then
    begin
      mLoad := TAtlasDataFile.Load(IndexFile, cKind,
        function(const AText: string): Boolean
        begin
          Result := TAtlasLocalHistoryModel.TryParse(AText, FSources.Root, mRead);
        end);
      case mLoad of
        TAtlasDataLoad.Loaded:
          Publish(mRead, mStamp);
        TAtlasDataLoad.Missing:
          Publish(TAtlasLocalHistoryModel.NewIndex(NowUtc), mStamp);
        TAtlasDataLoad.Kept:
          raise EAtlasLocalHistoryError.Create(UiText(TStoreText.IndexUnreadable));
      else
        RenewIndex;
      end;
    end;
    Result := FIndex;
  finally
    FState.Leave;
  end;
end;

procedure TAtlasLocalHistoryStore.Save(const AIndex: TAtlasLocalHistoryIndex);
var
  mIndex: TAtlasLocalHistoryIndex;
begin
  mIndex := TAtlasLocalHistoryModel.Detached(AIndex);
  TAtlasLocalHistoryModel.CountFiles(mIndex);
  TAtlasLocalHistoryAbandoned.NoteRoot(FFolder, FSources.Root);
  TAtlasDataFile.Write(IndexFile, TAtlasLocalHistoryModel.ToJson(mIndex, FSources.Root));
  FState.Enter;
  try
    Publish(mIndex, TAtlasLocalHistoryStamp.Look(IndexFile));
  finally
    FState.Leave;
  end;
end;

procedure TAtlasLocalHistoryStore.NoteError(const AError: string);
begin
  FState.Enter;
  try
    FError := AError;
  finally
    FState.Leave;
  end;
end;

function TAtlasLocalHistoryStore.Attempt(const AWork: TWork): TAtlasLocalHistoryOutcome;
var
  mLock: TStream;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
  FWork.Enter;
  try
    try
      mLock := OpenLock;
      try
        Result.EntryId := AWork();
      finally
        mLock.Free;
      end;
    except
      on E: Exception do
      begin
        Result.Error := ErrorText(E);
        TAtlasDataFile.ReportNotWritten(cKind, E);
      end;
    end;
  finally
    FWork.Leave;
  end;
end;

function TAtlasLocalHistoryStore.Capture(const AWork: TCaptureWork): TAtlasLocalHistoryOutcome;
begin
  Result := Attempt(
    function: Integer
    var
      mScope: TAtlasLocalHistoryScope;
      mCapture: TAtlasLocalHistoryCapture;
    begin
      mScope.Root := FSources.Root;
      mScope.Rules := Rules;
      mScope.NowUtc := NowUtc;
      mCapture := TAtlasLocalHistoryCapture.Create(mScope, IndexForChange, FContents);
      try
        Result := AWork(mCapture);
        if mCapture.Changed then
        begin
          Save(mCapture.Index);
        end;
      finally
        mCapture.Free;
      end;
    end);
  NoteError(Result.Error);
end;

function TAtlasLocalHistoryStore.RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  Result := Capture(
    function(ACapture: TAtlasLocalHistoryCapture): Integer
    begin
      ACapture.Open(AFiles);
      Result := 0;
    end);
end;

function TAtlasLocalHistoryStore.SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  Result := Capture(
    function(ACapture: TAtlasLocalHistoryCapture): Integer
    begin
      Result := ACapture.Secure(AFiles);
    end);
end;

function TAtlasLocalHistoryStore.RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  Result := Capture(
    function(ACapture: TAtlasLocalHistoryCapture): Integer
    begin
      Result := ACapture.Save(AFiles);
    end);
end;

function TAtlasLocalHistoryStore.SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
begin
  Result := Capture(
    function(ACapture: TAtlasLocalHistoryCapture): Integer
    begin
      Result := ACapture.Mark(AMark);
    end);
end;

function TAtlasLocalHistoryStore.TryReadIndex(out AIndex: TAtlasLocalHistoryIndex): Boolean;
var
  mText: string;
begin
  Result := TAtlasDataFile.TryRead(IndexFile, mText) and
    TAtlasLocalHistoryModel.TryParse(mText, FSources.Root, AIndex);
end;

function TAtlasLocalHistoryStore.Index: TAtlasLocalHistoryIndex;
var
  mStamp: TAtlasLocalHistoryStamp;
  mRead: TAtlasLocalHistoryIndex;
begin
  FState.Enter;
  try
    mStamp := TAtlasLocalHistoryStamp.Look(IndexFile);
    if not mStamp.SameAs(FStamp) then
    begin
      if not mStamp.Exists then
      begin
        Publish(Default(TAtlasLocalHistoryIndex), mStamp);
      end
      else if TryReadIndex(mRead) then
      begin
        Publish(mRead, mStamp);
      end;
    end;
    Result := FIndex;
  finally
    FState.Leave;
  end;
end;

function TAtlasLocalHistoryStore.FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
begin
  Result := TAtlasLocalHistoryModel.FilesAt(Index, ATimeUtc);
end;

function TAtlasLocalHistoryStore.FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
begin
  Result := TAtlasLocalHistoryModel.FilesOf(Index, AEntryId);
end;

function TAtlasLocalHistoryStore.ReadContent(const AFileName: string;
  const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
begin
  Result := Default(TAtlasLocalHistoryContent);
  if AVersion.Deleted then
  begin
    Result.Error := UiText(TStoreText.NoFile);
  end
  else if FContents.TryGet(AVersion.Hash, Result.Bytes) then
  begin
    try
      Result.Decoded := TAtlasTextFile.Decode(Result.Bytes, TAtlasEncodingDefault.CodePageFor(AFileName));
    except
      on E: Exception do
      begin
        // BOM, aber kein gültiges UTF-8, oder kein gültiger Dateiname; die Bytes stimmen trotzdem.
        Result.Error := Format(UiText(TStoreText.NoText), [E.Message]);
      end;
    end;
  end
  else
  begin
    Result.Error := UiText(TStoreText.NoContent);
  end;
end;

procedure TAtlasLocalHistoryStore.Tidy(const ANowUtc: TDateTime);
var
  mBefore, mAfter: TAtlasLocalHistoryIndex;
  mDropped: TArray<string>;
  mKnown: TDictionary<string, Int64>;
begin
  mBefore := IndexForChange;
  mAfter := TAtlasLocalHistoryRetention.Reduce(mBefore, FSources.Root, ANowUtc, Rules, mDropped);
  if (mDropped <> nil) or (Length(mAfter.Entries) <> Length(mBefore.Entries)) or
    (Length(mAfter.Files) <> Length(mBefore.Files)) then
  begin
    // Erst der Index: Er darf nie auf gelöschte Inhalte zeigen.
    Save(mAfter);
    FContents.Remove(mDropped);
  end;
  if ANowUtc - mAfter.StartedUtc > cLeftoverDays then
  begin
    mKnown := TAtlasLocalHistoryModel.Contents(mAfter);
    try
      FContents.RemoveUnknown(mKnown);
    finally
      mKnown.Free;
    end;
    TTextFiles.DeleteQuietly(IndexFile + TAtlasDataFile.cDefectExtension);
  end;
  FState.Enter;
  try
    FCleanedUtc := ANowUtc;
  finally
    FState.Leave;
  end;
end;

procedure TAtlasLocalHistoryStore.DropAbandoned(const ANowUtc: TDateTime);
begin
  try
    TAtlasLocalHistoryAbandoned.DeleteOld(FSources.Base, ANowUtc, Rules.Days);
  except
    on E: Exception do
    begin
      // Betrifft nur fremde Ablagen: Der eigene Verlauf hat keinen Fehler.
      TAtlasDataFile.ReportNotWritten(cKind, E);
    end;
  end;
end;

function TAtlasLocalHistoryStore.CleanUpIsDue(const ANowUtc: TDateTime): Boolean;
begin
  FState.Enter;
  try
    Result := Abs(ANowUtc - FCleanedUtc) >= cCleanUpPause;
  finally
    FState.Leave;
  end;
end;

function TAtlasLocalHistoryStore.CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
var
  mNow: TDateTime;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
  mNow := NowUtc;
  if TFile.Exists(IndexFile) and (AForced or CleanUpIsDue(mNow)) then
  begin
    Result := Attempt(
      function: Integer
      begin
        Tidy(mNow);
        Result := 0;
      end);
    if Result.Error <> '' then
    begin
      // Ein gelungenes Aufräumen sagt nichts über die Aufzeichnung davor: Deren Fehler bleibt stehen.
      NoteError(Result.Error);
    end;
    DropAbandoned(mNow);
  end;
end;

function TAtlasLocalHistoryStore.SizeBytes: Int64;
begin
  Result := TAtlasLocalHistoryModel.TotalBytes(Index);
end;

function TAtlasLocalHistoryStore.LastError: string;
begin
  FState.Enter;
  try
    Result := FError;
  finally
    FState.Leave;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.LocalHistory.Providers.Store', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
