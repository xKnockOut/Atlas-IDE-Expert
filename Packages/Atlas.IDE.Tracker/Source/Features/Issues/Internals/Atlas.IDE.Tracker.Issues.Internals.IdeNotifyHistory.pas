/// <summary>Verlauf der Meldungen zu meinen Issues in der Benachrichtigungszentrale, über Neustarts hinweg.</summary>
/// <remarks>
/// Verlauf der Meldungen zu meinen Issues (#3743, issues.notify.historyDays, Vorgabe 30 Tage). Hält den Stand
/// (TAtlasNotifyHistory), schreibt ihn bei jeder Änderung nach notify-history.json und zeigt ihn als Verlauf der Quelle
/// issues in der Zentrale (IAtlasNotificationHistory); die Zentrale meldet zurück, was gelesen oder geleert wurde.
/// - Speichern heißt unter einer Sperrdatei: Datei lesen, mit dem eigenen Stand vereinigen, begrenzen, ersetzen. So
///   verlieren zwei IDE-Fenster einander nichts, und die Zentrale zeigt danach auch, was das andere Fenster schrieb.
/// - Hat ein anderes Fenster die Datei geschrieben (Zeitpunkt der letzten Änderung), übernimmt Tick sie auch ohne
///   eigene Änderung; vor einer neuen Meldung und beim Öffnen eines Issues geschieht das sofort (Follow). Das liest
///   nur: Mit verschiedenen Fristen schrieben zwei Fenster die Datei sonst im Takt gegeneinander um.
/// - Hat ein anderes Fenster die Datei gelöscht (dort 0 Tage), gilt auch hier alles Gespeicherte als gelöscht. Neue
///   Meldungen legen sie wieder an, solange hier noch eine Frist gilt.
/// - Gelingt das Schreiben nicht (Sperre gehalten, Datei gerade nicht lesbar, kein Platz), bleibt die Änderung im
///   eigenen Stand; Tick versucht es wieder.
/// - Gespeichert wird auch, wenn die Zentrale aus ist oder die Quelle auf „aus“ steht. Apply reicht nach jeder Änderung
///   der Einstellungen alles neu hinein; so erscheint der Verlauf nach dem Einschalten.
/// - Unabhängig von issues.notify: Ohne neue Meldungen bleibt der Verlauf stehen, bis seine Frist abläuft.
/// - 0 Tage: kein Verlauf, die Datei wird gelöscht.
/// - Das Bild der Person an einem Eintrag liefert die Ansicht (Start). Sehen Bilder anders aus, reicht PicturesChanged
///   die Einträge neu hinein; ihre Liste zeichnet sich damit neu.
/// Nur im Hauptthread: Die Rückrufe der Zentrale kommen aus ihrem Fenster. Protokoll anonym.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNotifyHistory;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.NotifyHistory,
  Atlas.IDE.Tracker.Issues.Contract.Files;

type
  /// <summary>Aktion „Öffnen“ einer Meldung: Issue AIssue bei ATarget am Kommentar zu AAnchor (UTC; 0 = oben);
  /// mit AExact genau dort, auch wenn ein älterer Kommentar ungesehen ist.</summary>
  TAtlasNotifyHistoryOpenHook = reference to function(const ATarget: TAtlasTrackerTarget; const AIssue: string;
    AAnchor: TDateTime; AExact: Boolean): TProc;

  /// <summary>Bild zu der Person APerson einer Meldung; nil = keins.</summary>
  TAtlasNotifyHistoryPictureHook = reference to function(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;

  /// <summary>Verlauf der Meldungen: Datei, Zentrale und Aktionen.</summary>
  TAtlasIdeIssueNotifyHistory = class
  public const
    /// <summary>Endung der Sperrdatei neben der Datei.</summary>
    cLockExtension = '.lock';
    /// <summary>So lange wartet das Speichern auf ein anderes IDE-Fenster. Kurz, denn es läuft im Hauptthread; danach
    /// holt Tick es nach.</summary>
    cLockWaitMs = 300;
  private
    /// <summary>Ordner von notify.json; '' = nichts speichern.</summary>
    FFolder: string;
    /// <summary>Dateizugriff.</summary>
    FFiles: IAtlasTrackerFiles;
    /// <summary>Jetzt (UTC).</summary>
    FNow: TFunc<TDateTime>;
    /// <summary>Baut die Aktion „Öffnen“; nil = nicht gestartet.</summary>
    FOpen: TAtlasNotifyHistoryOpenHook;
    /// <summary>Liefert die Bilder der Personen; nil = keine.</summary>
    FPicture: TAtlasNotifyHistoryPictureHook;
    /// <summary>Frist in Tagen; 0 = aus, cNotApplied = noch keine Einstellung.</summary>
    FDays: Integer;
    /// <summary>Eigener Stand.</summary>
    FData: TAtlasNotifyHistory;
    /// <summary>FData enthält etwas, das die Datei noch nicht hat.</summary>
    FUnsaved: Boolean;
    /// <summary>Letzte Änderung der Datei, deren Inhalt in FData steckt; 0 ohne.</summary>
    FFileTime: TDateTime;
    /// <summary>Einträge, die die Zentrale bekommen hat, nach Schlüssel.</summary>
    FShown: TDictionary<string, TAtlasNotifyHistoryEntry>;
    /// <summary>Datei lesen, mit dem eigenen Stand vereinigen, begrenzen und mit ASave bei Abweichung schreiben; False,
    /// wenn das Lesen oder Schreiben nicht gelang.</summary>
    function Exchange(ASave: Boolean): Boolean;
    /// <summary>Hat ein anderes IDE-Fenster die Datei seitdem geschrieben oder gelöscht?</summary>
    function Outdated: Boolean;
    /// <summary>Den Stand eines anderen IDE-Fensters übernehmen und zeigen, wenn es einen neuen gibt; schreibt nicht.
    /// </summary>
    procedure Follow;
    /// <summary>Nach einer Änderung speichern (Exchange) und die Zentrale angleichen; AAll wie bei Present.</summary>
    procedure Update(AAll: Boolean);
    /// <summary>Zentrale an den eigenen Stand angleichen; AAll: auch hineinreichen, was sie schon bekommen hat.
    /// </summary>
    procedure Present(AAll: Boolean);
    /// <summary>AEntry der Verbindung AConnection für die Zentrale, mit „Öffnen“ und dem Bild der Person.</summary>
    function KeptOf(const AConnection: TAtlasNotifyHistoryConnection;
      const AEntry: TAtlasNotifyHistoryEntry): TAtlasKeptNotification;
    /// <summary>Verlauf abschalten: aus der Zentrale nehmen, Stand leeren, Datei löschen.</summary>
    procedure Forget;
    /// <summary>Aus der Zentrale nehmen und den Stand leeren.</summary>
    procedure Detach;
    /// <summary>Rückruf der Zentrale: gelesen.</summary>
    procedure MarkedRead(AKeys: TArray<string>);
    /// <summary>Rückruf der Zentrale: geleert.</summary>
    procedure Removed(AKeys: TArray<string>);
    /// <summary>Voller Name der Datei; '' ohne Ordner.</summary>
    function FileName: string;
  public
    /// <summary>AFolder: Ordner von notify.json; ANow: Jetzt in UTC, nil = Uhr des Rechners. AFiles:
    /// Dateizugriff.</summary>
    constructor Create(const AFolder: string; const ANow: TFunc<TDateTime>; const AFiles: IAtlasTrackerFiles);
    /// <summary>Hält an (Stop) und gibt den Stand frei.</summary>
    destructor Destroy; override;
    /// <summary>AOpen baut die Aktion „Öffnen“, APicture liefert das Bild der Person (nil = keine Bilder). Gezeigt
    /// wird erst mit Apply.</summary>
    procedure Start(const AOpen: TAtlasNotifyHistoryOpenHook; const APicture: TAtlasNotifyHistoryPictureHook);
    /// <summary>Verlauf aus der Zentrale nehmen; danach wirkungslos. Die Datei bleibt.</summary>
    procedure Stop;
    /// <summary>Einstellungen geändert: Frist ADays (0 = aus) übernehmen und den Verlauf neu in die Zentrale reichen.
    /// </summary>
    procedure Apply(ADays: Integer);
    /// <summary>Takt: Abgelaufenes entfernen, misslungenes Speichern nachholen und den Stand eines anderen
    /// IDE-Fensters übernehmen.</summary>
    procedure Tick;
    /// <summary>Bilder der Personen sehen anders aus oder sind jetzt ein- bzw. ausgeschaltet: alle Einträge damit neu
    /// zeigen.</summary>
    procedure PicturesChanged;
    /// <summary>Gibt es einen Verlauf (gestartet und Frist über 0)?</summary>
    function Active: Boolean;
    /// <summary>Änderungen aus AChanges bei ATarget, die noch keine Meldung enthält, auch keine eines anderen
    /// IDE-Fensters.</summary>
    function Missing(const ATarget: TAtlasTrackerTarget;
      const AChanges: TArray<TAtlasTrackerChange>): TArray<TAtlasTrackerChange>;
    /// <summary>Meldungen der Verbindung von ATarget aufnehmen, speichern und zeigen; Ergebnis: Verhalten der Quelle.
    /// </summary>
    function Add(const ATarget: TAtlasTrackerTarget;
      const AEntries: TArray<TAtlasNotifyHistoryEntry>): TAtlasNotificationMode;
    /// <summary>Issue AIssue bei ATarget wurde geöffnet: seine Meldungen gelten als gelesen.</summary>
    procedure Seen(const ATarget: TAtlasTrackerTarget; const AIssue: string);
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Tracker.Issues.Internals.Files,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  /// <summary>FDays vor dem ersten Apply.</summary>
  cNotApplied = -1;

/// <summary>Verlauf der Benachrichtigungszentrale.</summary>
function CenterHistory: IAtlasNotificationHistory;
begin
  Result := TAtlasNotificationCenter.Default as IAtlasNotificationHistory;
end;

{ TAtlasIdeIssueNotifyHistory }

constructor TAtlasIdeIssueNotifyHistory.Create(const AFolder: string; const ANow: TFunc<TDateTime>;
  const AFiles: IAtlasTrackerFiles);
begin
  inherited Create;
  FFiles := AFiles;
  FFolder := AFolder;
  FNow := ANow;
  if not Assigned(FNow) then
  begin
    FNow :=
      function: TDateTime
      begin
        Result := TTimeZone.Local.ToUniversalTime(Now);
      end;
  end;
  FDays := cNotApplied;
  FData := TAtlasNotifyHistory.Empty;
  FShown := TDictionary<string, TAtlasNotifyHistoryEntry>.Create;
end;

destructor TAtlasIdeIssueNotifyHistory.Destroy;
begin
  Stop;
  FShown.Free;
  inherited Destroy;
end;

procedure TAtlasIdeIssueNotifyHistory.Start(const AOpen: TAtlasNotifyHistoryOpenHook;
  const APicture: TAtlasNotifyHistoryPictureHook);
begin
  FOpen := AOpen;
  FPicture := APicture;
end;

procedure TAtlasIdeIssueNotifyHistory.Stop;
begin
  if not Assigned(FOpen) then
  begin
    Exit;
  end;
  if Active and FUnsaved then
  begin
    Exchange(True);
  end;
  Detach;
  FDays := cNotApplied;
  FOpen := nil;
  FPicture := nil;
end;

procedure TAtlasIdeIssueNotifyHistory.Detach;
begin
  CenterHistory.Release(TAtlasNotificationSources.cIssues);
  FShown.Clear;
  FData := TAtlasNotifyHistory.Empty;
  FUnsaved := False;
  FFileTime := 0;
end;

procedure TAtlasIdeIssueNotifyHistory.Forget;
var
  mFiles: IAtlasTrackerFiles;
  mLock: IInterface;
begin
  Detach;
  mFiles := FFiles;
  if not mFiles.FileExists(FileName) then
  begin
    Exit;
  end;
  // Auch ohne Sperre löschen: Der Benutzer will den Verlauf nicht mehr.
  mLock := mFiles.Lock(FileName + cLockExtension, cLockWaitMs);
  if not mFiles.DeleteFile(FileName) then
  begin
    TAtlasGuard.Log(Format('Issue-Meldungen: Verlauf nicht gelöscht (Sperre: %s)', // german-ok Protokoll
      [BoolToStr(mLock <> nil, True)]));
  end;
end;

procedure TAtlasIdeIssueNotifyHistory.Apply(ADays: Integer);
var
  mOwner: TAtlasKeptNotificationOwner;
  mBefore: Integer;
begin
  if not Assigned(FOpen) then
  begin
    Exit;
  end;
  mBefore := FDays;
  FDays := ADays;
  if not Active then
  begin
    if mBefore <> ADays then
    begin
      Forget;
    end;
    Exit;
  end;
  if mBefore = cNotApplied then
  begin
    // Einträge, die ein entladenes Modul ohne Rückrufe und Aktionen stehen ließ.
    CenterHistory.Release(TAtlasNotificationSources.cIssues);
  end;
  if mBefore <> ADays then
  begin
    mOwner := Default(TAtlasKeptNotificationOwner);
    mOwner.Days := ADays;
    mOwner.MarkedRead := MarkedRead;
    mOwner.Removed := Removed;
    CenterHistory.Keep(TAtlasNotificationSources.cIssues, mOwner);
  end;
  Update(True);
end;

procedure TAtlasIdeIssueNotifyHistory.Tick;
begin
  if Active and (FUnsaved or FData.Expired(FNow(), FDays)) then
  begin
    Update(False);
  end;
  Follow;
end;

procedure TAtlasIdeIssueNotifyHistory.PicturesChanged;
begin
  if Active then
  begin
    Present(True);
  end;
end;

function TAtlasIdeIssueNotifyHistory.Active: Boolean;
begin
  Result := Assigned(FOpen) and (FDays > 0);
end;

function TAtlasIdeIssueNotifyHistory.Outdated: Boolean;
begin
  Result := (FFolder <> '') and (FFiles.WriteTime(FileName) <> FFileTime);
end;

procedure TAtlasIdeIssueNotifyHistory.Follow;
begin
  if Active and Outdated and Exchange(False) then
  begin
    Present(False);
  end;
end;

function TAtlasIdeIssueNotifyHistory.Missing(const ATarget: TAtlasTrackerTarget;
  const AChanges: TArray<TAtlasTrackerChange>): TArray<TAtlasTrackerChange>;
begin
  Follow;
  Result := FData.Missing(ATarget, AChanges);
end;

function TAtlasIdeIssueNotifyHistory.Add(const ATarget: TAtlasTrackerTarget;
  const AEntries: TArray<TAtlasNotifyHistoryEntry>): TAtlasNotificationMode;
begin
  if Active then
  begin
    // Vorher: Ist die Datei gelöscht, fällt nur der Altbestand weg, nicht die neue Meldung.
    Follow;
    FData.Add(ATarget, AEntries);
    Update(False);
  end;
  Result := TAtlasNotificationCenter.Default.ModeOf(TAtlasNotificationSources.cIssues);
end;

procedure TAtlasIdeIssueNotifyHistory.Seen(const ATarget: TAtlasTrackerTarget; const AIssue: string);
var
  mKeys: TArray<string>;
begin
  // Vielleicht hat erst ein anderes IDE-Fenster die Meldung gespeichert.
  Follow;
  mKeys := FData.UnreadOf(ATarget, AIssue);
  if mKeys <> nil then
  begin
    MarkedRead(mKeys);
  end;
end;

procedure TAtlasIdeIssueNotifyHistory.MarkedRead(AKeys: TArray<string>);
begin
  FData.MarkRead(AKeys);
  Update(False);
end;

procedure TAtlasIdeIssueNotifyHistory.Removed(AKeys: TArray<string>);
begin
  FData.Remove(AKeys);
  Update(False);
end;

function TAtlasIdeIssueNotifyHistory.FileName: string;
begin
  Result := '';
  if FFolder <> '' then
  begin
    Result := TAtlasTrackerFiles.Join(FFolder, TAtlasNotifyHistory.cFileName);
  end;
end;

procedure TAtlasIdeIssueNotifyHistory.Update(AAll: Boolean);
var
  mSaved: Boolean;
begin
  mSaved := Exchange(True);
  if not mSaved and not FUnsaved then
  begin
    TAtlasGuard.Log('Issue-Meldungen: Verlauf nicht gespeichert'); // german-ok Protokoll
  end;
  FUnsaved := not mSaved;
  Present(AAll);
end;

function TAtlasIdeIssueNotifyHistory.Exchange(ASave: Boolean): Boolean;
var
  mFiles: IAtlasTrackerFiles;
  mLock: IInterface;
  mStored: TAtlasNotifyHistory;
  mText, mNew: string;
  mKnown: Boolean;
  mTime: TDateTime;
begin
  mFiles := FFiles;
  if (FFolder = '') or ((FData.Connections = nil) and not mFiles.FileExists(FileName)) then
  begin
    FFileTime := 0;
    FData.Limit(FNow(), FDays);
    Exit(True);
  end;
  mLock := mFiles.Lock(FileName + cLockExtension, cLockWaitMs);
  if (FFileTime > 0) and not mFiles.FileExists(FileName) then
  begin
    // Ein anderes IDE-Fenster hat den Verlauf gelöscht: Was in der Datei stand, nicht zurückbringen. Ohne Sperre steht
    // das nicht fest; vielleicht ersetzt es die Datei gerade.
    Result := mLock <> nil;
    if Result then
    begin
      FFileTime := 0;
      FData := TAtlasNotifyHistory.Empty;
    end;
    Exit;
  end;
  // Vor dem Lesen: Was danach noch jemand ohne Sperre schreibt, fällt beim nächsten Vergleich auf.
  mTime := mFiles.WriteTime(FileName);
  mText := '';
  // Eine Datei, die gerade nicht lesbar ist, enthält vielleicht Meldungen eines anderen Fensters: nicht ersetzen.
  Result := not mFiles.FileExists(FileName) or mFiles.ReadText(FileName, mText);
  if Result then
  begin
    FFileTime := mTime;
  end;
  mKnown := TAtlasNotifyHistory.FromJson(mText, mStored);
  FData.Merge(mStored);
  FData.Limit(FNow(), FDays);
  mNew := FData.ToJson;
  // Eine beschädigte oder fremde Fassung erst ersetzen, wenn es etwas zu speichern gibt.
  if ASave and Result and (mNew <> mText) and (mKnown or (FData.Connections <> nil)) then
  begin
    Result := (mLock <> nil) and mFiles.ReplaceText(FileName, mNew);
    if Result then
    begin
      FFileTime := mFiles.WriteTime(FileName);
    end;
  end;
end;

function TAtlasIdeIssueNotifyHistory.KeptOf(const AConnection: TAtlasNotifyHistoryConnection;
  const AEntry: TAtlasNotifyHistoryEntry): TAtlasKeptNotification;
begin
  Result := Default(TAtlasKeptNotification);
  Result.Key := AEntry.Key;
  Result.Severity := TAtlasNotificationSeverity.Info;
  Result.Title := AEntry.Title;
  Result.Text := AEntry.Text;
  Result.Time := TTimeZone.Local.ToLocalTime(AEntry.Time);
  Result.Read := AEntry.Read;
  Result.Actions := [TAtlasNotificationCenter.Action(
    TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.IssueNotifyOpen),
    FOpen(AConnection.TargetOf(AEntry), AEntry.Issue, AEntry.Anchor, AEntry.Mention))];
  if Assigned(FPicture) then
  begin
    Result.Picture := FPicture(AEntry.Person);
  end;
end;

procedure TAtlasIdeIssueNotifyHistory.Present(AAll: Boolean);
var
  mConnection: TAtlasNotifyHistoryConnection;
  mEntry, mWas: TAtlasNotifyHistoryEntry;
  mBefore: TDictionary<string, TAtlasNotifyHistoryEntry>;
  mPut: TArray<TAtlasKeptNotification>;
  mRead, mGone: TArray<string>;
  mKey: string;
begin
  mPut := nil;
  mRead := nil;
  mGone := nil;
  mBefore := FShown;
  FShown := TDictionary<string, TAtlasNotifyHistoryEntry>.Create;
  try
    for mConnection in FData.Connections do
    begin
      for mEntry in mConnection.Entries do
      begin
        if mEntry.Removed then
        begin
          Continue;
        end;
        FShown.AddOrSetValue(mEntry.Key, mEntry);
        if AAll or not mBefore.TryGetValue(mEntry.Key, mWas) or not mEntry.SameContent(mWas) then
        begin
          mPut := mPut + [KeptOf(mConnection, mEntry)];
        end
        else if mEntry.Read and not mWas.Read then
        begin
          mRead := mRead + TArray<string>.Create(mEntry.Key);
        end;
      end;
    end;
    for mKey in mBefore.Keys do
    begin
      if not FShown.ContainsKey(mKey) then
      begin
        mGone := mGone + TArray<string>.Create(mKey);
      end;
    end;
  finally
    mBefore.Free;
  end;
  CenterHistory.Drop(TAtlasNotificationSources.cIssues, mGone);
  CenterHistory.SetRead(TAtlasNotificationSources.cIssues, mRead);
  CenterHistory.Put(TAtlasNotificationSources.cIssues, mPut);
end;

end.
