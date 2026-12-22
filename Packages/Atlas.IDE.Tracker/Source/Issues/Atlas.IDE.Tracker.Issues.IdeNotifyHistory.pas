/// <summary>Verlauf der Meldungen zu meinen Issues in der Benachrichtigungszentrale, über Neustarts hinweg.</summary>
/// <remarks>
/// Verlauf der Meldungen zu meinen Issues (#3743, issues.notify.historyDays, Vorgabe 30 Tage). Hält den Stand
/// (TAtlasNotifyHistory), schreibt ihn bei jeder Änderung nach notify-history.json und zeigt ihn als Verlauf der Quelle
/// issues in der Zentrale (IAtlasNotificationHistory); die Zentrale meldet zurück, was gelesen oder geleert wurde.
/// - Speichern heißt unter einer Sperrdatei: Datei lesen, mit dem eigenen Stand vereinigen, begrenzen, ersetzen. So
///   verlieren zwei IDE-Fenster einander nichts, und die Zentrale zeigt danach auch, was das andere Fenster schrieb.
/// - Gelingt das Schreiben nicht (Sperre gehalten, Datei gerade nicht lesbar, kein Platz), bleibt die Änderung im
///   eigenen Stand; Tick versucht es wieder.
/// - Gespeichert wird auch, wenn die Zentrale aus ist oder die Quelle auf „aus“ steht. Apply reicht nach jeder Änderung
///   der Einstellungen alles neu hinein; so erscheint der Verlauf nach dem Einschalten.
/// - Unabhängig von issues.notify: Ohne neue Meldungen bleibt der Verlauf stehen, bis seine Frist abläuft.
/// - 0 Tage: kein Verlauf, die Datei wird gelöscht.
/// Nur im Hauptthread: Die Rückrufe der Zentrale kommen aus ihrem Fenster. Protokoll anonym.</remarks>
unit Atlas.IDE.Tracker.Issues.IdeNotifyHistory;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.NotifyHistory;

type
  /// <summary>Aktion „Öffnen“ einer Meldung: Issue AIssue bei ATarget am Kommentar zu AAnchor (UTC; 0 = oben).
  /// </summary>
  TAtlasNotifyHistoryOpenHook = reference to function(const ATarget: TAtlasTrackerTarget; const AIssue: string;
    AAnchor: TDateTime): TProc;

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
    /// <summary>Jetzt (UTC).</summary>
    FNow: TFunc<TDateTime>;
    /// <summary>Baut die Aktion „Öffnen“; nil = nicht gestartet.</summary>
    FOpen: TAtlasNotifyHistoryOpenHook;
    /// <summary>Frist in Tagen; 0 = aus, cNotApplied = noch keine Einstellung.</summary>
    FDays: Integer;
    /// <summary>Eigener Stand.</summary>
    FData: TAtlasNotifyHistory;
    /// <summary>FData enthält etwas, das die Datei noch nicht hat.</summary>
    FUnsaved: Boolean;
    /// <summary>Schlüssel der Einträge, die die Zentrale bekommen hat, mit ihrem Gelesen-Stand.</summary>
    FShown: TDictionary<string, Boolean>;
    /// <summary>Datei lesen, mit dem eigenen Stand vereinigen, begrenzen und bei Abweichung schreiben; False, wenn die
    /// Datei danach nicht den eigenen Stand hat.</summary>
    function Exchange: Boolean;
    /// <summary>Nach einer Änderung speichern (Exchange) und die Zentrale angleichen; AAll wie bei Present.</summary>
    procedure Update(AAll: Boolean);
    /// <summary>Zentrale an den eigenen Stand angleichen; AAll: auch hineinreichen, was sie schon bekommen hat.
    /// </summary>
    procedure Present(AAll: Boolean);
    /// <summary>AEntry der Verbindung AConnection für die Zentrale, mit „Öffnen“.</summary>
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
    /// <summary>AFolder: Ordner von notify.json; ANow: Jetzt in UTC, nil = Uhr des Rechners.</summary>
    constructor Create(const AFolder: string; const ANow: TFunc<TDateTime>);
    /// <summary>Hält an (Stop) und gibt den Stand frei.</summary>
    destructor Destroy; override;
    /// <summary>AOpen baut die Aktion „Öffnen“. Gezeigt wird erst mit Apply.</summary>
    procedure Start(const AOpen: TAtlasNotifyHistoryOpenHook);
    /// <summary>Verlauf aus der Zentrale nehmen; danach wirkungslos. Die Datei bleibt.</summary>
    procedure Stop;
    /// <summary>Einstellungen geändert: Frist ADays (0 = aus) übernehmen und den Verlauf neu in die Zentrale reichen.
    /// </summary>
    procedure Apply(ADays: Integer);
    /// <summary>Takt: Abgelaufenes entfernen und misslungenes Speichern nachholen.</summary>
    procedure Tick;
    /// <summary>Gibt es einen Verlauf (gestartet und Frist über 0)?</summary>
    function Active: Boolean;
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
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Files,
  Atlas.IDE.Tracker.Issues.Texts;

const
  /// <summary>FDays vor dem ersten Apply.</summary>
  cNotApplied = -1;

/// <summary>Verlauf der Benachrichtigungszentrale.</summary>
function CenterHistory: IAtlasNotificationHistory;
begin
  Result := TAtlasNotificationCenter.Default as IAtlasNotificationHistory;
end;

{ TAtlasIdeIssueNotifyHistory }

constructor TAtlasIdeIssueNotifyHistory.Create(const AFolder: string; const ANow: TFunc<TDateTime>);
begin
  inherited Create;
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
  FShown := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasIdeIssueNotifyHistory.Destroy;
begin
  Stop;
  FShown.Free;
  inherited Destroy;
end;

procedure TAtlasIdeIssueNotifyHistory.Start(const AOpen: TAtlasNotifyHistoryOpenHook);
begin
  FOpen := AOpen;
end;

procedure TAtlasIdeIssueNotifyHistory.Stop;
begin
  if not Assigned(FOpen) then
  begin
    Exit;
  end;
  if Active and FUnsaved then
  begin
    Exchange;
  end;
  Detach;
  FDays := cNotApplied;
  FOpen := nil;
end;

procedure TAtlasIdeIssueNotifyHistory.Detach;
begin
  CenterHistory.Release(TAtlasNotificationSources.cIssues);
  FShown.Clear;
  FData := TAtlasNotifyHistory.Empty;
  FUnsaved := False;
end;

procedure TAtlasIdeIssueNotifyHistory.Forget;
var
  mFiles: IAtlasTrackerFiles;
  mLock: IInterface;
begin
  Detach;
  mFiles := TAtlasTrackerFiles.Files;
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
end;

function TAtlasIdeIssueNotifyHistory.Active: Boolean;
begin
  Result := Assigned(FOpen) and (FDays > 0);
end;

function TAtlasIdeIssueNotifyHistory.Add(const ATarget: TAtlasTrackerTarget;
  const AEntries: TArray<TAtlasNotifyHistoryEntry>): TAtlasNotificationMode;
begin
  if Active then
  begin
    FData.Add(ATarget, AEntries);
    Update(False);
  end;
  Result := TAtlasNotificationCenter.Default.ModeOf(TAtlasNotificationSources.cIssues);
end;

procedure TAtlasIdeIssueNotifyHistory.Seen(const ATarget: TAtlasTrackerTarget; const AIssue: string);
var
  mKeys: TArray<string>;
begin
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
  mSaved := Exchange;
  if not mSaved and not FUnsaved then
  begin
    TAtlasGuard.Log('Issue-Meldungen: Verlauf nicht gespeichert'); // german-ok Protokoll
  end;
  FUnsaved := not mSaved;
  Present(AAll);
end;

function TAtlasIdeIssueNotifyHistory.Exchange: Boolean;
var
  mFiles: IAtlasTrackerFiles;
  mLock: IInterface;
  mStored: TAtlasNotifyHistory;
  mText, mNew: string;
  mKnown: Boolean;
begin
  mFiles := TAtlasTrackerFiles.Files;
  if (FFolder = '') or ((FData.Connections = nil) and not mFiles.FileExists(FileName)) then
  begin
    FData.Limit(FNow(), FDays);
    Exit(True);
  end;
  mLock := mFiles.Lock(FileName + cLockExtension, cLockWaitMs);
  mText := '';
  // Eine Datei, die gerade nicht lesbar ist, enthält vielleicht Meldungen eines anderen Fensters: nicht ersetzen.
  Result := not mFiles.FileExists(FileName) or mFiles.ReadText(FileName, mText);
  mKnown := TAtlasNotifyHistory.FromJson(mText, mStored);
  FData.Merge(mStored);
  FData.Limit(FNow(), FDays);
  mNew := FData.ToJson;
  // Eine beschädigte oder fremde Fassung erst ersetzen, wenn es etwas zu speichern gibt.
  if Result and (mNew <> mText) and (mKnown or (FData.Connections <> nil)) then
  begin
    Result := (mLock <> nil) and mFiles.ReplaceText(FileName, mNew);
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
    FOpen(AConnection.TargetOf(AEntry), AEntry.Issue, AEntry.Anchor))];
end;

procedure TAtlasIdeIssueNotifyHistory.Present(AAll: Boolean);
var
  mConnection: TAtlasNotifyHistoryConnection;
  mEntry: TAtlasNotifyHistoryEntry;
  mBefore: TDictionary<string, Boolean>;
  mPut: TArray<TAtlasKeptNotification>;
  mRead, mGone: TArray<string>;
  mKey: string;
  mWasRead: Boolean;
begin
  mPut := nil;
  mRead := nil;
  mGone := nil;
  mBefore := FShown;
  FShown := TDictionary<string, Boolean>.Create;
  try
    for mConnection in FData.Connections do
    begin
      for mEntry in mConnection.Entries do
      begin
        if mEntry.Removed then
        begin
          Continue;
        end;
        FShown.AddOrSetValue(mEntry.Key, mEntry.Read);
        if not mBefore.TryGetValue(mEntry.Key, mWasRead) or AAll then
        begin
          mPut := mPut + [KeptOf(mConnection, mEntry)];
        end
        else if mEntry.Read and not mWasRead then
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
