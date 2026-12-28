/// <summary>Merkt die Treffer der Prüfregeln je Datei und Text, damit Code-Aktionen die Regeln nicht erneut
/// rechnen.</summary>
/// <remarks>
/// Treffer der Prüfregeln je Datei und Text, damit textDocument/codeAction die Regeln nicht noch einmal rechnet
/// (2.0-stable: Die Atlas-Spalte fragt bei jeder Cursorbewegung nach der Glühbirne; jede Anfrage rechnete alle
/// Regeln der Datei neu, stand dabei hinter dem Prüflauf an und lief in den Wächter des Servers).
/// - Put: Die Diagnose legt nach jedem vollständigen Lauf die Treffer ab (vor der Baseline, wie
///   TRuleCheckContext.Findings), die Code-Aktion nach einem eigenen Lauf ebenso. Ein abgebrochener Lauf legt nichts
///   ab.
/// - TryGet: nur bei genau demselben Text. Ändern sich Einstellungen oder Index, prüft die Diagnose die offenen
///   Dokumente ohnehin neu (RefreshLater) und ersetzt den Eintrag; bis dahin zeigen Glühbirne und Diagnose
///   denselben Stand.
/// - Expire: sagt, dass sich Einstellungen, Index oder andere Dateien geändert haben. Obtain rechnet danach neu, auch
///   wenn der Text der Datei gleich blieb; TryGet und Await liefern den alten Eintrag, bis der neue da ist. Ein Lauf,
///   der bei Expire schon rechnet, zählt zum alten Stand.
/// - Obtain: Je Datei und Text rechnet nur ein Lauf (#1761). Diagnose und Glühbirne warten auf einen laufenden
///   Lauf am selben Text, statt die Regeln daneben noch einmal zu rechnen; bei großen Units liefen sonst je
///   Cursorbewegung weitere volle Läufe parallel (Speicher, CPU, Zeitlimit).
///   Wartende schlafen auf der Sperre (TMonitor.Wait); das Ende eines Laufs weckt
///   sie sofort (PulseAll), den Abbruch prüfen sie im Takt WaitSliceMs.
/// - Await: nur abgelegte Treffer oder die eines laufenden Laufs am selben Text, nie ein eigener Lauf. Die
///   Glühbirne fragt so (ein eigener Lauf aller Regeln dauert in einer Unit mit 27.000
///   Zeilen rund 9 s); den Lauf übernimmt die Diagnose, die bei jeder Änderung ohnehin prüft.
/// - Höchstens MaxEntries Dateien; der am längsten nicht benutzte Eintrag fällt heraus, zuerst einer nicht
///   geöffneten Datei (CreateForOpenFiles). Die Projektprüfung legt die Treffer vieler ungeöffneter Units ab; sie
///   verdrängten sonst die geöffnete Datei, deren Befunde der Editor weiter zeigt, und die Korrektur aus dem
///   Befund-Hover fand danach nichts mehr (Glühbirne und Hover rechnen nicht selbst).
/// - Threadsicher; Treffer gehen als Kopie hinein und heraus.</remarks>
unit Atlas.Common.Findings.Memo;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Findings.Contract;

type
  /// <summary>Rechnet die Treffer der Prüfregeln einer Datei.</summary>
  TRuleFindingsRun = reference to function: TArray<TRuleFinding>;

  /// <summary>Ist AFileName im Editor geöffnet? Darf andere Sperren nehmen; das Memo fragt nie unter seiner Sperre.
  /// </summary>
  TRuleFindingsOpenFile = reference to function(const AFileName: string): Boolean;

  /// <summary>Zuletzt gerechnete Treffer der Prüfregeln je Datei und Text.</summary>
  IRuleFindingsMemo = interface
    ['{4C7E9A21-6B3D-4F85-A0C2-9E1D7B53F468}']
    /// <summary>Treffer für AFileName mit genau dem Text AText ablegen.</summary>
    procedure Put(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>);
    /// <summary>Abgelegte Treffer, wenn der Eintrag zu AFileName genau zu AText gehört.</summary>
    function TryGet(const AFileName, AText: string; out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>Treffer für AFileName mit dem Text AText: abgelegte, die eines laufenden Laufs am selben Text
    /// (wartet darauf) oder mit ARun selbst gerechnete (legt sie ab). ACancelled (nil = nie) beendet das Warten
    /// mit ERuleCheckCancelled.</summary>
    function Obtain(const AFileName, AText: string; const ARun: TRuleFindingsRun;
      const ACancelled: TRuleCancelled): TArray<TRuleFinding>;
    /// <summary>Wie Obtain, aber ohne eigenen Lauf: abgelegte Treffer oder die eines laufenden Laufs am selben Text
    /// (wartet darauf). False, wenn weder abgelegt ist noch ein Lauf rechnet oder der Lauf scheitert; ACancelled
    /// beendet das Warten mit ERuleCheckCancelled.</summary>
    function Await(const AFileName, AText: string; const ACancelled: TRuleCancelled;
      out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>Einstellungen, Index oder andere Dateien haben sich geändert: Obtain rechnet jede Datei beim nächsten
    /// Mal neu; TryGet und Await liefern bis dahin die alten Treffer.</summary>
    procedure Expire;
  end;

  TRuleFindingsMemo = class(TInterfacedObject, IRuleFindingsMemo)
  public const
    cMaxEntries = 32;
    /// <summary>Takt, in dem Obtain beim Warten auf einen laufenden Lauf den Abbruch prüft; das Ende des Laufs weckt
    /// sofort.</summary>
    cWaitSliceMs = 100;
  private type
    TEntry = record
      Text: string;
      Findings: TArray<TRuleFinding>;
      Used: Int64;
      /// <summary>Die Datei war beim Ablegen geöffnet: fällt erst heraus, wenn kein ungeöffneter Eintrag mehr da ist.
      /// </summary>
      Open: Boolean;
      /// <summary>FEpoch zu Beginn des Laufs, der die Treffer gerechnet hat.</summary>
      Epoch: Integer;
    end;
  private
    FLock: TObject;
    FEntries: TDictionary<string, TEntry>;
    FClock: Int64;
    /// <summary>Steigt mit Expire; Einträge mit kleinerer Nummer gelten für Obtain nicht mehr. Nur unter FLock.
    /// </summary>
    FEpoch: Integer;
    /// <summary>Laufende Läufe: Schlüssel der Datei -> Text. Unter FLock; Release weckt Wartende mit PulseAll.
    /// </summary>
    FRunning: TDictionary<string, string>;
    /// <summary>nil: Alle Einträge zählen als ungeöffnet (reine Reihenfolge der Benutzung).</summary>
    FIsOpen: TRuleFindingsOpenFile;
    /// <summary>Den am längsten nicht benutzten Eintrag entfernen, zuerst unter den ungeöffneten; nur unter FLock.
    /// </summary>
    procedure DropOldest;
    /// <summary>Ältester Eintrag mit Open = AOpen; '' ohne.</summary>
    function OldestKey(AOpen: Boolean): string;
    /// <summary>True, wenn der Eintrag zu AKey aus der Zeit vor dem letzten Expire stammt; nur unter FLock.</summary>
    function IsExpired(const AKey: string): Boolean;
    /// <summary>FEpoch unter der Sperre gelesen.</summary>
    function CurrentEpoch: Integer;
    /// <summary>Legt AFindings für AFileName und AText ab, gerechnet zum Stand AEpoch.</summary>
    procedure Keep(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>; AEpoch: Integer);
    /// <summary>Abgelegte Treffer zu AKey und AText; nur unter FLock.</summary>
    function Lookup(const AKey, AText: string; out AFindings: TArray<TRuleFinding>): Boolean;
    /// <summary>True: Der Aufrufer rechnet AKey/AText jetzt selbst. False mit ACached: abgelegte, noch gültige
    /// Treffer. False ohne: Ein anderer Lauf rechnet denselben Text.</summary>
    function Claim(const AKey, AText: string; out AFindings: TArray<TRuleFinding>; out ACached: Boolean): Boolean;
    /// <summary>Beendet den vermerkten Lauf zu AKey, wenn er noch zu AText gehört, und weckt alle Wartenden; ein
    /// neuerer Lauf mit anderem Text bleibt vermerkt.</summary>
    procedure Release(const AKey, AText: string);
  public
    /// <summary>Leerer Speicher für höchstens 32 Dateien, ohne Vorrang geöffneter Dateien.</summary>
    constructor Create;
    /// <summary>Wie Create; Einträge der Dateien, für die AIsOpen beim Ablegen True liefert, bleiben vor allen
    /// anderen.</summary>
    constructor CreateForOpenFiles(const AIsOpen: TRuleFindingsOpenFile);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Expire;
    /// <inheritdoc/>
    procedure Put(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>);
    /// <inheritdoc/>
    function TryGet(const AFileName, AText: string; out AFindings: TArray<TRuleFinding>): Boolean;
    /// <inheritdoc/>
    function Obtain(const AFileName, AText: string; const ARun: TRuleFindingsRun;
      const ACancelled: TRuleCancelled): TArray<TRuleFinding>;
    /// <inheritdoc/>
    function Await(const AFileName, AText: string; const ACancelled: TRuleCancelled;
      out AFindings: TArray<TRuleFinding>): Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TRuleFindingsMemo }

constructor TRuleFindingsMemo.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FEntries := TDictionary<string, TEntry>.Create;
  FRunning := TDictionary<string, string>.Create;
end;

constructor TRuleFindingsMemo.CreateForOpenFiles(const AIsOpen: TRuleFindingsOpenFile);
begin
  Create;
  FIsOpen := AIsOpen;
end;

destructor TRuleFindingsMemo.Destroy;
begin
  FRunning.Free;
  FEntries.Free;
  FLock.Free;
  inherited;
end;

function TRuleFindingsMemo.OldestKey(AOpen: Boolean): string;
var
  mPair: TPair<string, TEntry>;
  mUsed: Int64;
begin
  Result := '';
  mUsed := High(Int64);
  for mPair in FEntries do
  begin
    // Bei Gleichstand der kleinere Schlüssel: Die Reihenfolge des Wörterbuchs ist nicht festgelegt.
    if (mPair.Value.Open = AOpen) and ((mPair.Value.Used < mUsed) or ((mPair.Value.Used = mUsed) and
      (mPair.Key < Result))) then
    begin
      Result := mPair.Key;
      mUsed := mPair.Value.Used;
    end;
  end;
end;

procedure TRuleFindingsMemo.DropOldest;
var
  mOldest: string;
begin
  mOldest := OldestKey(False);
  if mOldest = '' then
  begin
    mOldest := OldestKey(True);
  end;
  FEntries.Remove(mOldest);
end;

function TRuleFindingsMemo.IsExpired(const AKey: string): Boolean;
var
  mEntry: TEntry;
begin
  Result := FEntries.TryGetValue(AKey, mEntry) and (mEntry.Epoch <> FEpoch);
end;

procedure TRuleFindingsMemo.Expire;
begin
  System.TMonitor.Enter(FLock);
  try
    Inc(FEpoch);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TRuleFindingsMemo.CurrentEpoch: Integer;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := FEpoch;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TRuleFindingsMemo.Lookup(const AKey, AText: string; out AFindings: TArray<TRuleFinding>): Boolean;
var
  mEntry: TEntry;
begin
  AFindings := nil;
  Result := FEntries.TryGetValue(AKey, mEntry) and (mEntry.Text = AText);
  if Result then
  begin
    Inc(FClock);
    mEntry.Used := FClock;
    FEntries[AKey] := mEntry;
    AFindings := Copy(mEntry.Findings);
  end;
end;

function TRuleFindingsMemo.Claim(const AKey, AText: string; out AFindings: TArray<TRuleFinding>;
  out ACached: Boolean): Boolean;
var
  mText: string;
begin
  System.TMonitor.Enter(FLock);
  try
    ACached := not IsExpired(AKey) and Lookup(AKey, AText, AFindings);
    Result := not ACached and not (FRunning.TryGetValue(AKey, mText) and (mText = AText));
    if Result then
    begin
      FRunning.AddOrSetValue(AKey, AText);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TRuleFindingsMemo.Release(const AKey, AText: string);
var
  mText: string;
begin
  System.TMonitor.Enter(FLock);
  try
    // Ein neuerer Lauf mit anderem Text bleibt vermerkt.
    if FRunning.TryGetValue(AKey, mText) and (mText = AText) then
    begin
      FRunning.Remove(AKey);
    end;
    // Wartende auf denselben Text finden jetzt die Treffer (oder rechnen selbst, wenn der Lauf scheiterte).
    System.TMonitor.PulseAll(FLock);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TRuleFindingsMemo.Put(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>);
begin
  Keep(AFileName, AText, AFindings, CurrentEpoch);
end;

procedure TRuleFindingsMemo.Keep(const AFileName, AText: string; const AFindings: TArray<TRuleFinding>;
  AEpoch: Integer);
var
  mKey: string;
  mEntry: TEntry;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  mEntry.Text := AText;
  mEntry.Findings := Copy(AFindings);
  mEntry.Epoch := AEpoch;
  // Außerhalb der Sperre fragen: AIsOpen darf die Sperre des Dokumentspeichers nehmen.
  mEntry.Open := Assigned(FIsOpen) and FIsOpen(AFileName);
  System.TMonitor.Enter(FLock);
  try
    Inc(FClock);
    mEntry.Used := FClock;
    if not FEntries.ContainsKey(mKey) and (FEntries.Count >= cMaxEntries) then
    begin
      DropOldest;
    end;
    FEntries.AddOrSetValue(mKey, mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TRuleFindingsMemo.TryGet(const AFileName, AText: string; out AFindings: TArray<TRuleFinding>): Boolean;
begin
  System.TMonitor.Enter(FLock);
  try
    Result := Lookup(TPathKeys.KeyOf(AFileName), AText, AFindings);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TRuleFindingsMemo.Obtain(const AFileName, AText: string; const ARun: TRuleFindingsRun;
  const ACancelled: TRuleCancelled): TArray<TRuleFinding>;
var
  mKey: string;
  mEpoch: Integer;
  mCached, mClaimed: Boolean;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  repeat
    System.TMonitor.Enter(FLock);
    try
      mEpoch := FEpoch;
      mClaimed := Claim(mKey, AText, Result, mCached);
      if not mClaimed and not mCached then
      begin
        // Gibt die Sperre frei, bis Release weckt oder der Takt für die Abbruchprüfung abläuft. Claim und Wait
        // stehen unter derselben Sperre: Ein Release dazwischen geht nicht verloren.
        System.TMonitor.Wait(FLock, cWaitSliceMs);
      end;
    finally
      System.TMonitor.Exit(FLock);
    end;
    if mCached then
    begin
      Exit;
    end;
    // Abbruch außerhalb der Sperre fragen: ACancelled darf andere Sperren nehmen (Dokumentspeicher).
    if not mClaimed and Assigned(ACancelled) and ACancelled() then
    begin
      raise ERuleCheckCancelled.Create(AFileName);
    end;
  until mClaimed;
  try
    Result := ARun();
    Keep(AFileName, AText, Result, mEpoch);
  finally
    Release(mKey, AText);
  end;
end;

function TRuleFindingsMemo.Await(const AFileName, AText: string; const ACancelled: TRuleCancelled;
  out AFindings: TArray<TRuleFinding>): Boolean;
var
  mKey, mText: string;
  mRunning: Boolean;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  repeat
    System.TMonitor.Enter(FLock);
    try
      Result := Lookup(mKey, AText, AFindings);
      mRunning := not Result and FRunning.TryGetValue(mKey, mText) and (mText = AText);
      if mRunning then
      begin
        // Release weckt; Lookup und Wait unter derselben Sperre.
        System.TMonitor.Wait(FLock, cWaitSliceMs);
      end;
    finally
      System.TMonitor.Exit(FLock);
    end;
    if mRunning and Assigned(ACancelled) and ACancelled() then
    begin
      raise ERuleCheckCancelled.Create(AFileName);
    end;
  until not mRunning;
end;

end.
