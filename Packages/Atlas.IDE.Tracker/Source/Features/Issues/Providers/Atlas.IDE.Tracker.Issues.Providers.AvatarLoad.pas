/// <summary>Bilder von Personen (#2455) aus dem Netz holen: Verbindung zur Adresse wählen, laden, abbrechen.</summary>
/// <remarks>
/// Netzseite des Speichers für Bilder von Personen (#2455, TAtlasAvatarStore), ohne VCL und Open Tools API. Den Zugang
/// zum Tracker, die eingetragenen Tracker und den Hintergrund gibt Atlas.IDE.Tracker.Shell.Avatars herein.
/// - Gefragt wird nur, wer eingetragen ist: der Server eines Trackers und bei github.com dessen Bildserver
///   (TAtlasAvatars.Checked). Alles andere erreicht das Netz nicht, auch wenn eine alte Adresse im Fenster steht.
/// - Ohne gespeichertes Token kein Netz, wie überall im Tracker. Das Token schickt der Transport nur an den
///   eingetragenen Server; der Bildserver von GitHub bekommt keins.
/// - Die eingetragenen Tracker liest Run im Hauptthread, bevor ein Auftrag beginnt. Frühere gelten bis Forget weiter:
///   Ein Fenster zeigt noch Personen eines Trackers, wenn das Projekt schon gewechselt hat. Forget tauscht die Liste
///   in einem Schritt, damit ein laufender Auftrag nie ohne Tracker dasteht.
/// - Nach Stop beginnt kein Auftrag und geht keine Anfrage mehr hinaus; die laufende bricht ab.
/// Run, Forget und Stop nur im Hauptthread; Download läuft im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.AvatarLoad;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Avatars;

type
  /// <summary>Lädt Bilder über die eingetragenen Tracker.</summary>
  TAtlasAvatarLoader = class(TInterfacedObject, IAtlasAvatarLoader)
  public const
    /// <summary>Zeitgrenze für ein Bild.</summary>
    cTimeoutMs = 10000;
  private
    /// <summary>Zugang zum Tracker; nil nach Stop.</summary>
    FAccess: IAtlasTrackerAccess;
    /// <summary>Eingetragene Tracker, im Hauptthread.</summary>
    FTargetsNow: TFunc<TArray<TAtlasTrackerTarget>>;
    /// <summary>Hintergrund.</summary>
    FRun: TAtlasAvatarRun;
    /// <summary>Schützt FAccess, FTargets und FCancel zwischen Hauptthread und Hintergrund.</summary>
    FLock: TCriticalSection;
    /// <summary>Tracker, die gelten: je Anbieter und Server einer.</summary>
    FTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Abbruch der laufenden Anfrage; nil ohne.</summary>
    FCancel: IAtlasCiCancel;
    /// <summary>Die eingetragenen Tracker zu FTargets nehmen, ohne AKeepsOld an ihre Stelle; scheitert die Frage,
    /// bleiben die bisherigen.</summary>
    procedure Remember(AKeepsOld: Boolean);
    /// <summary>Tracker, die ein Bild von AUrl liefern dürfen, und der Zugang dazu; leer nach Stop.</summary>
    function SourcesOf(const AUrl: string; out AAccess: IAtlasTrackerAccess): TArray<TAtlasTrackerTarget>;
    /// <summary>Die Anfrage von ATransport ist die laufende (nil = keine mehr); False nach Stop.</summary>
    function Watch(const ATransport: IAtlasCiTransport): Boolean;
    /// <summary>Bild AUrl über ATransport; False ohne Status 200.</summary>
    function Fetch(const ATransport: IAtlasCiTransport; const AUrl: string; out AData: TBytes): Boolean;
  public
    /// <summary>Lader mit dem Zugang AAccess. ATargets: eingetragene Tracker, im Hauptthread; ARun: Hintergrund.
    /// </summary>
    constructor Create(const AAccess: IAtlasTrackerAccess; const ATargets: TFunc<TArray<TAtlasTrackerTarget>>;
      const ARun: TAtlasAvatarRun);
    /// <summary>Gibt die Sperre frei.</summary>
    destructor Destroy; override;
    /// <summary>AWork im Hintergrund, danach ADone; liest vorher die eingetragenen Tracker. Wirft nie, weil der
    /// Speicher beim Zeichnen startet; False nach Stop.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Bild AUrl laden (Hintergrund); False ohne passenden Tracker, Token, Netz oder Bild.</summary>
    function Download(const AUrl: string; out AData: TBytes): Boolean;
    /// <summary>Frühere Tracker vergessen: Ab jetzt gelten die eingetragenen (geänderte Einstellungen).</summary>
    procedure Forget;
    /// <summary>Anhalten: keine Aufträge und Anfragen mehr, die laufende abbrechen. Endgültig.</summary>
    procedure Stop;
    /// <summary>Hooks für den Speicher; sie halten den Lader. ANow: jetzt in UTC.</summary>
    function Hooks(const ANow: TFunc<TDateTime>): TAtlasAvatarHooks;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Avatars,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

/// <summary>ATargets, je Anbieter und Server nur der erste; mehrere Projekte eines Servers haben dasselbe Token.
/// </summary>
function OnePerServer(const ATargets: TArray<TAtlasTrackerTarget>): TArray<TAtlasTrackerTarget>;
var
  mTarget: TAtlasTrackerTarget;
  mKnown: TArray<string>;
  mKey: string;
begin
  Result := nil;
  mKnown := nil;
  for mTarget in ATargets do
  begin
    mKey := LowerCase(mTarget.Provider) + ' ' + mTarget.Server;
    if not MatchStr(mKey, mKnown) then
    begin
      mKnown := mKnown + [mKey];
      Result := Result + [mTarget];
    end;
  end;
end;

{ TAtlasAvatarLoader }

constructor TAtlasAvatarLoader.Create(const AAccess: IAtlasTrackerAccess;
  const ATargets: TFunc<TArray<TAtlasTrackerTarget>>; const ARun: TAtlasAvatarRun);
begin
  inherited Create;
  FAccess := AAccess;
  FTargetsNow := ATargets;
  FRun := ARun;
  FLock := TCriticalSection.Create;
end;

destructor TAtlasAvatarLoader.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TAtlasAvatarLoader.Remember(AKeepsOld: Boolean);
var
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  try
    mTargets := FTargetsNow();
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Tracker: connections for avatars not read, ' + E.ClassName);
      Exit;
    end;
  end;
  FLock.Enter;
  try
    if AKeepsOld then
    begin
      mTargets := mTargets + FTargets;
    end;
    FTargets := OnePerServer(mTargets);
  finally
    FLock.Leave;
  end;
end;

function TAtlasAvatarLoader.Run(const AWork, ADone: TProc): Boolean;
begin
  Result := False;
  // FAccess ändert nur der Hauptthread.
  if FAccess <> nil then
  begin
    Remember(True);
    Result := FRun(AWork, ADone);
  end;
end;

function TAtlasAvatarLoader.SourcesOf(const AUrl: string; out AAccess: IAtlasTrackerAccess):
  TArray<TAtlasTrackerTarget>;
var
  mTarget: TAtlasTrackerTarget;
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := nil;
  FLock.Enter;
  try
    AAccess := FAccess;
    mTargets := FTargets;
  finally
    FLock.Leave;
  end;
  if (AAccess = nil) or (AUrl = '') then
  begin
    Exit;
  end;
  for mTarget in mTargets do
  begin
    if TAtlasAvatars.Checked(AUrl, mTarget.Server) = AUrl then
    begin
      Result := Result + [mTarget];
    end;
  end;
end;

function TAtlasAvatarLoader.Watch(const ATransport: IAtlasCiTransport): Boolean;
begin
  FLock.Enter;
  try
    Result := FAccess <> nil;
    if not Result or not Supports(ATransport, IAtlasCiCancel, FCancel) then
    begin
      FCancel := nil;
    end;
  finally
    FLock.Leave;
  end;
end;

function TAtlasAvatarLoader.Fetch(const ATransport: IAtlasCiTransport; const AUrl: string; out AData: TBytes):
  Boolean;
var
  mDownload: IAtlasCiDownload;
  mStatus: Integer;
  mError: TAtlasCiFetchError;
begin
  AData := nil;
  Result := False;
  if not Supports(ATransport, IAtlasCiDownload, mDownload) or not Watch(ATransport) then
  begin
    Exit;
  end;
  try
    Result := mDownload.GetBytes(AUrl, cTimeoutMs, cAtlasAvatarMaxBytes, mStatus, AData, mError) and
      (mStatus = TAtlasHttpStatus.cOk);
  finally
    Watch(nil);
  end;
  if not Result then
  begin
    AData := nil;
  end;
end;

function TAtlasAvatarLoader.Download(const AUrl: string; out AData: TBytes): Boolean;
var
  mAccess: IAtlasTrackerAccess;
  mTarget: TAtlasTrackerTarget;
  mTransport: IAtlasCiTransport;
begin
  AData := nil;
  Result := False;
  mTransport := nil;
  for mTarget in SourcesOf(AUrl, mAccess) do
  begin
    // Ohne Token kein Transport; dann hilft vielleicht eine andere Verbindung zum selben Rechner.
    if mTransport = nil then
    begin
      mTransport := mAccess.Transport(mAccess.Provider(mTarget.Provider), mTarget);
    end;
  end;
  if mTransport <> nil then
  begin
    Result := Fetch(mTransport, AUrl, AData);
  end;
end;

procedure TAtlasAvatarLoader.Forget;
begin
  Remember(False);
end;

procedure TAtlasAvatarLoader.Stop;
var
  mCancel: IAtlasCiCancel;
begin
  FLock.Enter;
  try
    FAccess := nil;
    mCancel := FCancel;
  finally
    FLock.Leave;
  end;
  TAtlasCiCancels.Cancel(mCancel);
end;

function TAtlasAvatarLoader.Hooks(const ANow: TFunc<TDateTime>): TAtlasAvatarHooks;
var
  mKeep: IInterface;
begin
  mKeep := Self;
  Result.Download :=
    function(const AUrl: string; out AData: TBytes): Boolean
    begin
      AData := nil;
      Result := (mKeep <> nil) and Download(AUrl, AData);
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := (mKeep <> nil) and Run(AWork, ADone);
    end;
  Result.Now := ANow;
end;

end.
