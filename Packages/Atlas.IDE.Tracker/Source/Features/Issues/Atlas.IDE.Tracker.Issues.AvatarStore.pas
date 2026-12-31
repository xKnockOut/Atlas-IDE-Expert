/// <summary>Speicher für Bilder von Personen (#2455): im Hintergrund laden, im Speicher und auf der Platte
/// behalten.</summary>
/// <remarks>
/// Bilder von Personen (#2455), ohne VCL und Open Tools API. TryGet antwortet sofort aus dem Speicher; fehlt das
/// Bild oder ist es alt, kommt die Adresse in eine Warteschlange. Alles Fremde (Netz, Hintergrund, Uhr) kommt über
/// TAtlasAvatarHooks.
/// - Ein Auftrag zur Zeit arbeitet die Schlange in Portionen ab (cBatch), damit die ersten Bilder früh erscheinen;
///   dieselbe Adresse steht nur einmal darin.
/// - Platte: &lt;Ordner&gt;\avatars\&lt;Prüfwert der Adresse&gt;.img, sieben Tage ohne Rückfrage. Danach lädt
///   Atlas neu; bis dahin und ohne Netz gilt das alte Bild. Der erste Auftrag löscht Dateien, die älter als 30 Tage
///   sind.
/// - Keine Antwort, kein PNG, JPEG oder GIF, zu groß: eine Stunde lang nicht noch einmal. Das steht nur im Speicher
///   und endet mit RetryAll (neues Token, geänderte Einstellungen).
/// - Kommt das Ende eines Auftrags nicht an (Feature inzwischen abgeschaltet), gilt er nach cMaxRunMinutes als beendet.
/// - Protokoll nur mit Zahlen; eine Adresse verrät, wer im Projekt arbeitet.
/// Nur im Hauptthread; Prune und das Laden fassen nur Netz und Dateien an und laufen im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.AvatarStore;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Contract.Avatars;

type
  /// <summary>Bild AUrl laden; läuft im Hintergrund. False ohne Antwort. Das Token darf nur mit, wenn
  /// TAtlasAvatars.NeedsToken es erlaubt.</summary>
  TAtlasAvatarDownload = reference to function(const AUrl: string; out AData: TBytes): Boolean;
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread, auch nach einer Ausnahme in AWork (nicht mehr nach
  /// dem Anhalten); False, wenn nichts startet.</summary>
  TAtlasAvatarRun = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was der Speicher von außen braucht; alle gesetzt.</summary>
  TAtlasAvatarHooks = record
    /// <summary>Netz.</summary>
    Download: TAtlasAvatarDownload;
    /// <summary>Hintergrund.</summary>
    Run: TAtlasAvatarRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
  end;

  /// <summary>Ergebnis zu einer Adresse aus dem Hintergrund.</summary>
  TAtlasAvatarLoad = record
    /// <summary>Adresse.</summary>
    Url: string;
    /// <summary>Kam der Auftrag bis zu ihr? Bricht er vorher ab, bleibt sie in der Schlange.</summary>
    Attempted: Boolean;
    /// <summary>Weder eine frische Datei noch ein Bild aus dem Netz; Data kann das alte Bild sein.</summary>
    Failed: Boolean;
    /// <summary>Bild; leer ohne.</summary>
    Data: TBytes;
    /// <summary>Zeit, zu der es geladen wurde.</summary>
    Stamp: TDateTime;
  end;

  /// <summary>Bilder von Personen im Speicher und auf der Platte.</summary>
  TAtlasAvatarStore = class(TInterfacedObject, IAtlasAvatars)
  public const
    /// <summary>Höchstens so viele Bilder im Speicher und Adressen in der Schlange.</summary>
    cMaxImages = 200;
    /// <summary>Größere Bilder zählen nicht.</summary>
    cMaxBytes = 256 * 1024;
    /// <summary>Kantenlänge, um die Atlas den Server bittet: genug für 32 Pixel bei 300 %.</summary>
    cPixels = 96;
    /// <summary>So viele Adressen lädt ein Auftrag.</summary>
    cBatch = 8;
    /// <summary>So viele Tage gilt ein Bild ohne Rückfrage.</summary>
    cFreshDays = 7;
    /// <summary>So viele Tage bleiben unbenutzte Dateien liegen.</summary>
    cMaxAgeDays = 30;
    /// <summary>So viele Stunden ruht eine Adresse nach einem vergeblichen Versuch.</summary>
    cRetryHours = 1;
    /// <summary>So viele Minuten nach dem Start gilt ein Auftrag ohne Ende als beendet; länger als jede Anfrage einer
    /// Portion zusammen.</summary>
    cMaxRunMinutes = 5;
  private type
    /// <summary>Stand zu einer Adresse.</summary>
    TEntry = record
      /// <summary>Bild; leer ohne.</summary>
      Data: TBytes;
      /// <summary>Zeit, zu der es geladen wurde.</summary>
      Stamp: TDateTime;
      /// <summary>Vor dieser Zeit kein neuer Versuch; 0 = sofort.</summary>
      Retry: TDateTime;
      /// <summary>Zuletzt gebraucht (FClock).</summary>
      Used: Int64;
    end;
    /// <summary>Ein Auftrag für den Hintergrund.</summary>
    TBatch = record
      /// <summary>Nummer des Auftrags (FBatch).</summary>
      Id: Integer;
      /// <summary>FRound beim Start.</summary>
      Round: Integer;
      /// <summary>Adressen und Ergebnisse.</summary>
      Loads: TArray<TAtlasAvatarLoad>;
    end;
  private
    /// <summary>Netz, Hintergrund, Uhr.</summary>
    FHooks: TAtlasAvatarHooks;
    /// <summary>Ordner, in dem „avatars“ liegt; '' = nur im Speicher.</summary>
    FFolder: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    /// <summary>Stand je Adresse.</summary>
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Zähler für Used.</summary>
    FClock: Int64;
    /// <summary>Adressen, die noch zu laden sind; vorn die des laufenden Auftrags.</summary>
    FQueue: TList<string>;
    /// <summary>Läuft ein Auftrag?</summary>
    FBusy: Boolean;
    /// <summary>Beginn des laufenden Auftrags.</summary>
    FStarted: TDateTime;
    /// <summary>Nummer des letzten Auftrags.</summary>
    FBatch: Integer;
    /// <summary>Zählt RetryAll: Was ein früher begonnener Auftrag nicht bekam, ist noch einmal zu versuchen.</summary>
    FRound: Integer;
    /// <summary>Alte Dateien sind gelöscht bzw. ein Auftrag dafür läuft.</summary>
    FPruned: Boolean;
    /// <summary>Empfänger der Meldungen nach ihrem Griff.</summary>
    FListeners: TDictionary<Integer, TProc<string>>;
    /// <summary>Zuletzt vergebener Griff.</summary>
    FLastHandle: Integer;
    /// <summary>Ist AEntry jetzt zu laden?</summary>
    function Due(const AEntry: TEntry): Boolean;
    /// <summary>AEntry als zuletzt gebraucht unter AUrl ablegen.</summary>
    procedure Touch(const AUrl: string; var AEntry: TEntry);
    /// <summary>Am längsten nicht gebrauchte Einträge entfernen, bis höchstens cMaxImages bleiben.</summary>
    procedure Shrink;
    /// <summary>Läuft noch ein Auftrag? Nach cMaxRunMinutes nicht mehr.</summary>
    function Running: Boolean;
    /// <summary>Nächste Portion der Schlange; vermerkt den Auftrag als laufend.</summary>
    function NextBatch: TBatch;
    /// <summary>Nächsten Auftrag starten, wenn keiner läuft und etwas zu laden ist.</summary>
    procedure Start;
    /// <summary>Ergebnis ALoad übernehmen; True, wenn ein anderes Bild als bisher da ist.</summary>
    function Keep(const ALoad: TAtlasAvatarLoad): Boolean;
    /// <summary>Ergebnisse von ABatch übernehmen, den nächsten Auftrag starten und melden.</summary>
    procedure Finished(const ABatch: TBatch);
    /// <summary>Das Bild zu AUrl den Empfängern melden.</summary>
    procedure NotifyChanged(const AUrl: string);
  public
    /// <summary>AFolder: Ordner, in dem „avatars“ angelegt wird; '' = nur im Speicher.</summary>
    constructor Create(const AHooks: TAtlasAvatarHooks; const AFolder: string; const AFiles: IAtlasTrackerFiles);
    /// <summary>Gibt Bilder, Schlange und Empfänger frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function TryGet(const AUrl: string; out AData: TBytes): Boolean;
    /// <inheritdoc/>
    function Subscribe(const AChanged: TProc<string>): Integer;
    /// <inheritdoc/>
    procedure Unsubscribe(AHandle: Integer);
    /// <summary>Ruhezeiten beenden: Vergeblich Versuchtes lädt beim nächsten TryGet wieder.</summary>
    procedure RetryAll;
    /// <summary>Datei zu AUrl unter AFolder; '' ohne Ordner.</summary>
    class function FileName(const AFolder, AUrl: string): string; static;
    /// <summary>Bilder unter AFolder löschen, die älter als cMaxAgeDays sind.</summary>
    class procedure Prune(const AFiles: IAtlasTrackerFiles; const AFolder: string; ANow: TDateTime); static;
  end;

implementation

uses
  System.Hash,
  System.Math,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Internals.Avatars,
  Atlas.IDE.Tracker.Issues.Files;

const
  cAvatarsFolder = 'avatars';
  cImageSuffix = '.img';
  cHoursPerDay = 24;
  cMinutesPerDay = 24 * 60;
  /// <summary>So viele Hexziffern des Prüfwerts nennt der Dateiname (128 Bit).</summary>
  cNameLength = 32;

/// <summary>AData ist ein PNG, JPEG oder GIF und nicht zu groß.</summary>
function IsUsable(const AData: TBytes): Boolean;
begin
  Result := (Length(AData) <= TAtlasAvatarStore.cMaxBytes) and TAtlasAvatarData.IsImage(AData);
end;

/// <summary>Gleicher Inhalt?</summary>
function SameBytes(const ALeft, ARight: TBytes): Boolean;
begin
  Result := (Length(ALeft) = Length(ARight)) and ((Length(ALeft) = 0) or
    CompareMem(@ALeft[0], @ARight[0], Length(ALeft)));
end;

/// <summary>Bild zu ALoad.Url aus der Datei AFile, wenn sie frisch ist, sonst über ADownload; gelingt das nicht, gilt
/// die alte Datei. Läuft im Hintergrund.</summary>
procedure Load(const AFiles: IAtlasTrackerFiles; const AFile: string; const ADownload: TAtlasAvatarDownload;
  ANow: TDateTime; var ALoad: TAtlasAvatarLoad);
var
  mData: TBytes;
begin
  // Bricht ADownload mit einer Ausnahme ab, zählt die Adresse als vergeblich versucht. Dateien nennen Ortszeit, ANow
  // ist UTC; bei Fristen in Tagen fällt das nicht ins Gewicht.
  ALoad.Attempted := True;
  ALoad.Failed := True;
  if (AFile <> '') and AFiles.ReadHead(AFile, TAtlasAvatarStore.cMaxBytes + 1, mData) and IsUsable(mData) then
  begin
    ALoad.Data := mData;
    ALoad.Stamp := AFiles.WriteTime(AFile);
    ALoad.Failed := Abs(ANow - ALoad.Stamp) > TAtlasAvatarStore.cFreshDays;
  end;
  if ALoad.Failed and ADownload(TAtlasAvatars.Sized(ALoad.Url, TAtlasAvatarStore.cPixels), mData) and
    IsUsable(mData) then
  begin
    ALoad.Data := mData;
    ALoad.Stamp := ANow;
    ALoad.Failed := False;
    if AFile <> '' then
    begin
      AFiles.WriteBytes(AFile, mData);
    end;
  end;
end;

{ TAtlasAvatarStore }

constructor TAtlasAvatarStore.Create(const AHooks: TAtlasAvatarHooks; const AFolder: string;
  const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FHooks := AHooks;
  FFolder := AFolder;
  FFiles := AFiles;
  FEntries := TDictionary<string, TEntry>.Create;
  FQueue := TList<string>.Create;
  FListeners := TDictionary<Integer, TProc<string>>.Create;
end;

destructor TAtlasAvatarStore.Destroy;
begin
  FListeners.Free;
  FQueue.Free;
  FEntries.Free;
  inherited;
end;

class function TAtlasAvatarStore.FileName(const AFolder, AUrl: string): string;
begin
  Result := '';
  if AFolder <> '' then
  begin
    Result := TAtlasTrackerFiles.Join(TAtlasTrackerFiles.Join(AFolder, cAvatarsFolder),
      Copy(THashSHA2.GetHashString(AUrl), 1, cNameLength) + cImageSuffix);
  end;
end;

class procedure TAtlasAvatarStore.Prune(const AFiles: IAtlasTrackerFiles; const AFolder: string; ANow: TDateTime);
var
  mFolder, mFile: string;
begin
  mFolder := TAtlasTrackerFiles.Join(AFolder, cAvatarsFolder);
  if (AFolder = '') or not AFiles.FolderExists(mFolder) then
  begin
    Exit;
  end;
  for mFile in AFiles.Files(mFolder, '*' + cImageSuffix) do
  begin
    if ANow - AFiles.WriteTime(mFile) > cMaxAgeDays then
    begin
      AFiles.DeleteFile(mFile);
    end;
  end;
end;

function TAtlasAvatarStore.Due(const AEntry: TEntry): Boolean;
var
  mNow: TDateTime;
begin
  mNow := FHooks.Now();
  Result := (mNow >= AEntry.Retry) and ((Length(AEntry.Data) = 0) or (Abs(mNow - AEntry.Stamp) > cFreshDays));
end;

procedure TAtlasAvatarStore.Touch(const AUrl: string; var AEntry: TEntry);
begin
  Inc(FClock);
  AEntry.Used := FClock;
  FEntries.AddOrSetValue(AUrl, AEntry);
end;

procedure TAtlasAvatarStore.Shrink;
var
  mPair: TPair<string, TEntry>;
  mOldest: string;
  mUsed: Int64;
begin
  while FEntries.Count > cMaxImages do
  begin
    mOldest := '';
    mUsed := High(Int64);
    for mPair in FEntries do
    begin
      if mPair.Value.Used < mUsed then
      begin
        mOldest := mPair.Key;
        mUsed := mPair.Value.Used;
      end;
    end;
    FEntries.Remove(mOldest);
  end;
end;

function TAtlasAvatarStore.TryGet(const AUrl: string; out AData: TBytes): Boolean;
var
  mEntry: TEntry;
begin
  AData := nil;
  Result := False;
  if AUrl = '' then
  begin
    Exit;
  end;
  if FEntries.TryGetValue(AUrl, mEntry) then
  begin
    Touch(AUrl, mEntry);
    AData := mEntry.Data;
    Result := Length(AData) > 0;
  end
  else
  begin
    mEntry := Default(TEntry);
  end;
  if Due(mEntry) then
  begin
    // Volle Schlange: Wer noch zu sehen ist, fragt nach dem nächsten Bild beim Zeichnen wieder.
    if (FQueue.Count < cMaxImages) and not FQueue.Contains(AUrl) then
    begin
      FQueue.Add(AUrl);
    end;
    Start;
  end;
end;

function TAtlasAvatarStore.Running: Boolean;
begin
  Result := FBusy and (Abs(FHooks.Now() - FStarted) * cMinutesPerDay < cMaxRunMinutes);
end;

function TAtlasAvatarStore.NextBatch: TBatch;
var
  mIndex: Integer;
begin
  Inc(FBatch);
  FBusy := True;
  FStarted := FHooks.Now();
  Result.Id := FBatch;
  Result.Round := FRound;
  Result.Loads := nil;
  SetLength(Result.Loads, Min(FQueue.Count, cBatch));
  for mIndex := 0 to High(Result.Loads) do
  begin
    Result.Loads[mIndex] := Default(TAtlasAvatarLoad);
    Result.Loads[mIndex].Url := FQueue[mIndex];
  end;
end;

procedure TAtlasAvatarStore.Start;
var
  mKeep: IAtlasAvatars;
  mBatch: TBatch;
  mFiles: IAtlasTrackerFiles;
  mDownload: TAtlasAvatarDownload;
  mFolder: string;
  mNow: TDateTime;
  mPrune: Boolean;
begin
  if Running or (FQueue.Count = 0) then
  begin
    Exit;
  end;
  // Der Hintergrund hält das Objekt; nach dem Anhalten kommt nur das Ende nicht mehr.
  mKeep := Self;
  mFiles := FFiles;
  mDownload := FHooks.Download;
  mFolder := FFolder;
  mNow := FHooks.Now();
  mPrune := not FPruned;
  mBatch := NextBatch;
  FPruned := True;
  if not FHooks.Run(
    procedure
    var
      mItem: Integer;
    begin
      if mPrune then
      begin
        Prune(mFiles, mFolder, mNow);
      end;
      for mItem := 0 to High(mBatch.Loads) do
      begin
        // Die IDE wartet beim Schließen auf den Hintergrund.
        if TAtlasShutdown.Signalled then
        begin
          Break;
        end;
        Load(mFiles, FileName(mFolder, mBatch.Loads[mItem].Url), mDownload, mNow, mBatch.Loads[mItem]);
      end;
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        Finished(mBatch);
      end;
    end) then
  begin
    FBusy := False;
    FPruned := not mPrune;
  end;
end;

function TAtlasAvatarStore.Keep(const ALoad: TAtlasAvatarLoad): Boolean;
var
  mEntry: TEntry;
begin
  Result := False;
  if not FEntries.TryGetValue(ALoad.Url, mEntry) then
  begin
    mEntry := Default(TEntry);
  end;
  if Length(ALoad.Data) > 0 then
  begin
    Result := not SameBytes(mEntry.Data, ALoad.Data);
    mEntry.Data := ALoad.Data;
    mEntry.Stamp := ALoad.Stamp;
  end;
  mEntry.Retry := 0;
  if ALoad.Failed then
  begin
    mEntry.Retry := FHooks.Now() + cRetryHours / cHoursPerDay;
  end;
  Touch(ALoad.Url, mEntry);
end;

procedure TAtlasAvatarStore.Finished(const ABatch: TBatch);
var
  mLoad: TAtlasAvatarLoad;
  mArrived: TArray<string>;
  mUrl: string;
  mFailed: Integer;
begin
  // Ein aufgegebener Auftrag kann doch noch enden, während schon der nächste läuft.
  FBusy := FBusy and (ABatch.Id <> FBatch);
  mArrived := nil;
  mFailed := 0;
  for mLoad in ABatch.Loads do
  begin
    // Vor RetryAll begonnen und gescheitert: bleibt in der Schlange, der nächste Auftrag versucht es noch einmal.
    if mLoad.Attempted and not (mLoad.Failed and (ABatch.Round <> FRound)) then
    begin
      FQueue.Remove(mLoad.Url);
      if Keep(mLoad) then
      begin
        mArrived := mArrived + [mLoad.Url];
      end;
      Inc(mFailed, Ord(mLoad.Failed));
    end;
  end;
  Shrink;
  if mFailed > 0 then
  begin
    TAtlasGuard.Log(Format('Tracker: %d of %d avatars could not be loaded', [mFailed, Length(ABatch.Loads)]));
  end;
  Start;
  for mUrl in mArrived do
  begin
    NotifyChanged(mUrl);
  end;
end;

procedure TAtlasAvatarStore.NotifyChanged(const AUrl: string);
var
  mHandle: Integer;
  mChanged: TProc<string>;
begin
  // Kopie der Griffe: Ein Empfänger darf in der Meldung sich und andere abmelden.
  for mHandle in FListeners.Keys.ToArray do
  begin
    if FListeners.TryGetValue(mHandle, mChanged) then
    begin
      mChanged(AUrl);
    end;
  end;
end;

function TAtlasAvatarStore.Subscribe(const AChanged: TProc<string>): Integer;
begin
  Inc(FLastHandle);
  FListeners.Add(FLastHandle, AChanged);
  Result := FLastHandle;
end;

procedure TAtlasAvatarStore.Unsubscribe(AHandle: Integer);
begin
  FListeners.Remove(AHandle);
end;

procedure TAtlasAvatarStore.RetryAll;
var
  mUrl: string;
  mEntry: TEntry;
begin
  Inc(FRound);
  for mUrl in FEntries.Keys.ToArray do
  begin
    mEntry := FEntries[mUrl];
    mEntry.Retry := 0;
    FEntries[mUrl] := mEntry;
  end;
end;

end.
