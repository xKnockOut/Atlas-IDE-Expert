/// <summary>Benachrichtigungszentrale ohne VCL: threadsichere Liste der Hinweise der IDE-Sitzung mit
/// Beobachtern.</summary>
/// <remarks>
/// Benachrichtigungszentrale (#601), ohne VCL:
/// - TAtlasNotificationCenter: threadsichere Liste der Einträge der IDE-Sitzung,
///   neueste zuerst, höchstens MaxEntries (Vorgabe 200, ältere fallen weg), mit
///   Beobachtern für Änderungen (TAtlasNotificationListeners). Default ist die Zentrale des Plugins; Tests
///   legen eigene mit eigener Uhr an. Die Liste selbst hält TAtlasNotificationEntries.
/// - Verlauf je Quelle (#3743, TAtlasNotificationHistory): Einträge, die eine Sitzung überleben; sie werden weder
///   zusammengefasst noch gekürzt.
/// - Zusammenfassen: Ein Hinweis mit derselben Quelle und demselben Titel
///   innerhalb von 10 s (TAtlasNotificationEntries.cMergeSeconds) nach dem letzten gleichartigen erhöht
///   dessen Zähler („3 × Server neu gestartet“), übernimmt Text, Aktionen und
///   die höhere Schwere, wird wieder ungelesen und rückt nach oben.
/// - Verhalten je Quelle (notifications.sources): Show (Vorgabe) und Collect
///   legen einen Eintrag an, Off nicht; die meldende Funktion zeigt ihre eigene
///   Einblendung nur bei Show. Ausgeschaltet (Enabled = False, Vorgabe bis das
///   Plugin sie einschaltet) gilt für alle Quellen Show und es entsteht kein
///   Eintrag: Alles verhält sich wie vor #601.
/// - Aktionen, Bilder, Beobachter und Rückrufe eines Verlaufs gehören oft einem Modul. ReleaseOwned nimmt beim
///   Abmelden eines Moduls alle heraus, deren Code ihm gehört (Regel 3): Die
///   Einträge bleiben mit Titel und Text stehen, nur ohne seine Aktionen und
///   sein Bild. Alle Kopien eines Eintrags (gelesen, zusammengefasst, in der
///   offenen Liste) teilen dieselben Aktionen und dasselbe Bild; so erreicht
///   das Abmelden auch die Kopien, und keine ruft oder gibt später Code des
///   entladenen Moduls frei.
/// </remarks>
unit Atlas.Plugin.Notifications.Center;

interface

uses
  System.SysUtils,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Contract.Kept,
  Atlas.Plugin.Notifications.Entries,
  Atlas.Plugin.Notifications.Kept,
  Atlas.Plugin.Notifications.Listeners;

type
  /// <summary>Uhr der Zentrale (Ortszeit).</summary>
  TAtlasNotificationClock = reference to function: TDateTime;

  /// <summary>Benachrichtigungszentrale: nimmt Hinweise auf, kennt Verhalten und Verlauf je Quelle und meldet
  /// Änderungen.</summary>
  TAtlasNotificationCenter = class(TInterfacedObject, IAtlasNotificationCenter, IAtlasNotificationHistory)
  public const
    /// <summary>Vorgabe für MaxEntries.</summary>
    cDefaultMaxEntries = 200;
    /// <summary>Kleinster Wert für MaxEntries.</summary>
    cMinEntries = 10;
    /// <summary>Größter Wert für MaxEntries.</summary>
    cMaxMaxEntries = 1000;
  private
    /// <summary>Einträge und Verhalten je Quelle.</summary>
    FEntries: TAtlasNotificationEntries;
    /// <summary>Beobachter und Version (Zahl der Änderungen).</summary>
    FListeners: TAtlasNotificationListeners;
    /// <summary>Verlauf je Quelle.</summary>
    FHistory: TAtlasNotificationHistory;
    /// <summary>Zeit neuer Hinweise; nil = Now.</summary>
    FClock: TAtlasNotificationClock;
    /// <summary>Schaltet die Zentrale ein oder aus; ausgeschaltet leert sie die Liste.</summary>
    procedure SetEnabled(AValue: Boolean);
    /// <summary>Ist die Zentrale eingeschaltet?</summary>
    function GetEnabled: Boolean;
  public
    /// <summary>Zentrale mit der Uhr Now.</summary>
    constructor Create; overload;
    /// <summary>AClock liefert die Zeit (Tests); nil = Now.</summary>
    [TestSeam]
    constructor Create(const AClock: TAtlasNotificationClock); overload;
    /// <summary>Gibt Einträge, Beobachter und Verlauf frei.</summary>
    destructor Destroy; override;
    { IAtlasNotificationCenter }
    /// <inheritdoc/>
    function Notify(const ASource: string; ASeverity: TAtlasNotificationSeverity;
      const ATitle, AText: string): TAtlasNotificationMode; overload;
    /// <inheritdoc/>
    function Notify(const ASource: string; ASeverity: TAtlasNotificationSeverity; const ATitle, AText: string;
      const AActions: TArray<TAtlasNotificationAction>): TAtlasNotificationMode; overload;
    /// <inheritdoc/>
    function ModeOf(const ASource: string): TAtlasNotificationMode;
    /// <inheritdoc/>
    procedure SetMode(const ASource: string; AMode: TAtlasNotificationMode);
    /// <inheritdoc/>
    function Items: TArray<IAtlasNotification>; overload;
    /// <inheritdoc/>
    function Items(const ASource: string): TArray<IAtlasNotification>; overload;
    /// <inheritdoc/>
    function Find(AId: Integer): IAtlasNotification;
    /// <inheritdoc/>
    function Sources: TArray<string>;
    /// <inheritdoc/>
    procedure MarkRead(AId: Integer);
    /// <inheritdoc/>
    procedure MarkAllRead;
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function RunAction(AId, AIndex: Integer): Boolean;
    /// <inheritdoc/>
    function UnreadCount: Integer;
    /// <inheritdoc/>
    function WorstUnread(out ASeverity: TAtlasNotificationSeverity): Boolean;
    /// <inheritdoc/>
    function MaxEntries: Integer;
    /// <inheritdoc/>
    procedure SetMaxEntries(AValue: Integer);
    /// <inheritdoc/>
    function Version: Integer;
    /// <inheritdoc/>
    function AddListener(const AListener: TProc): Integer;
    /// <inheritdoc/>
    procedure RemoveListener(AHandle: Integer);
    /// <summary>Aktionen, Bilder, Beobachter und Rückrufe eines Verlaufs, deren Code AOwned gehört (ein Modul meldet
    /// sich ab), aus allen Einträgen und ihren Kopien nehmen; Ergebnis: ihre Zahl. Mit einer Änderung meldet die
    /// Zentrale sie.</summary>
    function ReleaseOwned(const AOwned: TAtlasOwnedCode): Integer;
    /// <summary>Alle Verhalten aus notifications.sources setzen; nicht genannte Quellen zeigen wieder (Show).
    /// </summary>
    procedure ApplyModes(const ASpec: string);
    /// <summary>Zentrale an (Plugin-Einstellung Notifications); aus = kein Sammeln, alle Quellen zeigen.</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <summary>IAtlasNotificationHistory: Verlauf je Quelle (#3743).</summary>
    property History: TAtlasNotificationHistory read FHistory implements IAtlasNotificationHistory;
    /// <summary>Zentrale des Plugins; andere Funktionen melden hier ihre Hinweise.</summary>
    class function Default: IAtlasNotificationCenter; static;
    /// <summary>Dieselbe Zentrale als Objekt (Einschalten, Verhalten setzen); nur für die Komposition.</summary>
    class function DefaultCenter: TAtlasNotificationCenter; static;
    /// <summary>Gibt die Zentrale des Plugins frei (Entladen).</summary>
    class procedure ReleaseDefault; static;
    /// <summary>Aktion mit Beschriftung.</summary>
    class function Action(const ACaption: string; const ARun: TProc): TAtlasNotificationAction; static;
  end;

/// <summary>Wie TAtlasNotificationCenter.ReleaseOwned an der Zentrale des Plugins, falls es sie gibt; legt keine an.
/// </summary>
function ReleaseOwnedNotifications(const AOwned: TAtlasOwnedCode): Integer;

implementation

uses
  System.Math;

var
  /// <summary>Zentrale des Plugins (Default) und dieselbe als Objekt (DefaultCenter).</summary>
  GDefaultCenter: IAtlasNotificationCenter;
  GDefaultCenterObject: TAtlasNotificationCenter;

{ TAtlasNotificationCenter }

constructor TAtlasNotificationCenter.Create;
begin
  Create(nil);
end;

constructor TAtlasNotificationCenter.Create(const AClock: TAtlasNotificationClock);
begin
  inherited Create;
  FClock := AClock;
  FEntries := TAtlasNotificationEntries.Create(cDefaultMaxEntries);
  FListeners := TAtlasNotificationListeners.Create;
  FHistory := TAtlasNotificationHistory.Create(Self, FEntries, FListeners);
end;

destructor TAtlasNotificationCenter.Destroy;
begin
  FHistory.Free;
  FListeners.Free;
  FEntries.Free;
  inherited;
end;

function TAtlasNotificationCenter.GetEnabled: Boolean;
begin
  Result := FEntries.Enabled;
end;

procedure TAtlasNotificationCenter.SetEnabled(AValue: Boolean);
begin
  if FEntries.SetEnabled(AValue) then
  begin
    FListeners.Changed;
  end;
end;

function TAtlasNotificationCenter.Notify(const ASource: string; ASeverity: TAtlasNotificationSeverity;
  const ATitle, AText: string): TAtlasNotificationMode;
begin
  Result := Notify(ASource, ASeverity, ATitle, AText, nil);
end;

function TAtlasNotificationCenter.Notify(const ASource: string; ASeverity: TAtlasNotificationSeverity;
  const ATitle, AText: string; const AActions: TArray<TAtlasNotificationAction>): TAtlasNotificationMode;
var
  mTime: TDateTime;
begin
  mTime := Now;
  if Assigned(FClock) then
  begin
    mTime := FClock();
  end;
  if FEntries.Add(TAtlasNotificationData.Notice(ASource, ASeverity, ATitle, AText, mTime), AActions, Result) then
  begin
    FListeners.Changed;
  end;
end;

function TAtlasNotificationCenter.ModeOf(const ASource: string): TAtlasNotificationMode;
begin
  Result := FEntries.ModeOf(ASource);
end;

procedure TAtlasNotificationCenter.SetMode(const ASource: string; AMode: TAtlasNotificationMode);
begin
  if Trim(ASource) = '' then
  begin
    Exit;
  end;
  FEntries.SetMode(ASource, AMode);
  FListeners.Changed;
end;

procedure TAtlasNotificationCenter.ApplyModes(const ASpec: string);
begin
  FEntries.ApplyModes(ASpec);
  FListeners.Changed;
end;

function TAtlasNotificationCenter.Items: TArray<IAtlasNotification>;
begin
  Result := FEntries.ToArray;
end;

function TAtlasNotificationCenter.Items(const ASource: string): TArray<IAtlasNotification>;
var
  mEntry: IAtlasNotification;
begin
  if ASource = '' then
  begin
    Exit(Items);
  end;
  Result := nil;
  for mEntry in Items do
  begin
    if SameText(mEntry.Source, ASource) then
    begin
      Result := Result + [mEntry];
    end;
  end;
end;

function TAtlasNotificationCenter.Find(AId: Integer): IAtlasNotification;
var
  mEntry: IAtlasNotification;
begin
  for mEntry in Items do
  begin
    if mEntry.Id = AId then
    begin
      Exit(mEntry);
    end;
  end;
  Result := nil;
end;

function TAtlasNotificationCenter.Sources: TArray<string>;
var
  mEntry: IAtlasNotification;
  mSource: string;
  mKnown: Boolean;
begin
  Result := nil;
  for mEntry in Items do
  begin
    mKnown := False;
    for mSource in Result do
    begin
      if SameText(mSource, mEntry.Source) then
      begin
        mKnown := True;
      end;
    end;
    if not mKnown then
    begin
      Result := Result + [mEntry.Source];
    end;
  end;
end;

procedure TAtlasNotificationCenter.MarkRead(AId: Integer);
begin
  FHistory.MarkRead(TAtlasNotificationMatches.ById(AId));
end;

procedure TAtlasNotificationCenter.MarkAllRead;
begin
  FHistory.MarkRead(TAtlasNotificationMatches.All());
end;

procedure TAtlasNotificationCenter.Clear;
begin
  FHistory.ClearSource('');
end;

function TAtlasNotificationCenter.RunAction(AId, AIndex: Integer): Boolean;
var
  mEntry: IAtlasNotification;
  mActions: TArray<TAtlasNotificationAction>;
  mRun: TProc;
begin
  mEntry := Find(AId);
  Result := False;
  if mEntry = nil then
  begin
    Exit;
  end;
  mActions := mEntry.Actions;
  if (AIndex < 0) or (AIndex > High(mActions)) then
  begin
    Exit;
  end;
  mRun := mActions[AIndex].Run;
  // Erst gelesen, dann die Aktion: Sie kann ein Fenster öffnen oder die Liste ändern.
  MarkRead(AId);
  if Assigned(mRun) then
  begin
    mRun();
  end;
  Result := True;
end;

function TAtlasNotificationCenter.UnreadCount: Integer;
var
  mEntry: IAtlasNotification;
begin
  Result := 0;
  for mEntry in Items do
  begin
    if not mEntry.Read then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasNotificationCenter.WorstUnread(out ASeverity: TAtlasNotificationSeverity): Boolean;
var
  mEntry: IAtlasNotification;
begin
  Result := False;
  // Kleinste Schwere: Jeder ungelesene Eintrag ist mindestens so schwer.
  ASeverity := TAtlasNotificationSeverity.Info;
  for mEntry in Items do
  begin
    if not mEntry.Read then
    begin
      ASeverity := WorseSeverity(ASeverity, mEntry.Severity);
      Result := True;
    end;
  end;
end;

function TAtlasNotificationCenter.MaxEntries: Integer;
begin
  Result := FEntries.MaxEntries;
end;

procedure TAtlasNotificationCenter.SetMaxEntries(AValue: Integer);
begin
  if FEntries.SetMaxEntries(EnsureRange(AValue, cMinEntries, cMaxMaxEntries)) then
  begin
    FListeners.Changed;
  end;
end;

function TAtlasNotificationCenter.Version: Integer;
begin
  Result := FListeners.Version;
end;

function TAtlasNotificationCenter.AddListener(const AListener: TProc): Integer;
begin
  Result := FListeners.Add(AListener);
end;

procedure TAtlasNotificationCenter.RemoveListener(AHandle: Integer);
begin
  FListeners.Remove(AHandle);
end;

function TAtlasNotificationCenter.ReleaseOwned(const AOwned: TAtlasOwnedCode): Integer;
begin
  Result := FListeners.RemoveOwned(AOwned) + FHistory.RemoveOwned(AOwned) + FEntries.DropOwned(AOwned);
  if Result > 0 then
  begin
    FListeners.Changed;
  end;
end;

function ReleaseOwnedNotifications(const AOwned: TAtlasOwnedCode): Integer;
var
  mCenter: IAtlasNotificationCenter;
begin
  Result := 0;
  mCenter := GDefaultCenter;
  if mCenter <> nil then
  begin
    Result := GDefaultCenterObject.ReleaseOwned(AOwned);
  end;
end;

class function TAtlasNotificationCenter.Default: IAtlasNotificationCenter;
begin
  if GDefaultCenter = nil then
  begin
    GDefaultCenterObject := TAtlasNotificationCenter.Create;
    // Bis das Plugin sie nach seinen Einstellungen einschaltet, verhält sich alles wie vor #601.
    GDefaultCenterObject.Enabled := False;
    GDefaultCenter := GDefaultCenterObject;
  end;
  Result := GDefaultCenter;
end;

class function TAtlasNotificationCenter.DefaultCenter: TAtlasNotificationCenter;
begin
  Default;
  Result := GDefaultCenterObject;
end;

class procedure TAtlasNotificationCenter.ReleaseDefault;
begin
  GDefaultCenterObject := nil;
  GDefaultCenter := nil;
end;

class function TAtlasNotificationCenter.Action(const ACaption: string; const ARun: TProc): TAtlasNotificationAction;
begin
  Result.Caption := ACaption;
  Result.Run := ARun;
end;

end.
