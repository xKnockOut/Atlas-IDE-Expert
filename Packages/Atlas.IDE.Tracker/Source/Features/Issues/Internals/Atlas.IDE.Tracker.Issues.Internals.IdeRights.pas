/// <summary>Dienst für Rechte im Issue-Tracker: liest sie im Hintergrund und gibt der Oberfläche Auskunft.</summary>
/// <remarks>
/// Rechte vorab kennen (#2437): Die erste Frage zu einer Verbindung liest die
/// Rechte im Hintergrund, bis dahin ist alles erlaubt; danach meldet Changed,
/// dass sich Sperren geändert haben können. Je Verbindung (YouTrack je Server,
/// GitHub je Repository) ein Stand, siehe TAtlasTrackerRightsCache. Mit
/// issues.rights aus wird nichts gelesen und nichts gesperrt. Im Protokoll steht
/// nur die Zahl der Projekte, nie Namen oder Adressen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeRights;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.Rights;

type
  /// <summary>Anbieter zum Namen; nil ohne.</summary>
  TAtlasRightsProviderHook = reference to function(const AName: string): IAtlasTrackerProvider;
  /// <summary>Transport mit Token (im Hintergrund); nil ohne Token.</summary>
  TAtlasRightsTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  /// <summary>AWork im Hintergrund, danach ADone im Hauptthread; False, wenn nichts gestartet wurde.</summary>
  TAtlasRightsRunHook = reference to function(const AWork, ADone: TProc): Boolean;

  /// <summary>Was der Dienst von „Meine Issues“ braucht.</summary>
  TAtlasTrackerRightsHooks = record
    /// <summary>Anbieter zum Namen.</summary>
    Provider: TAtlasRightsProviderHook;
    /// <summary>Transport mit Token.</summary>
    Transport: TAtlasRightsTransportHook;
    /// <summary>Hintergrundarbeit.</summary>
    Run: TAtlasRightsRunHook;
    /// <summary>issues.rights.</summary>
    Enabled: TFunc<Boolean>;
    /// <summary>Uhr in Millisekunden (GetTickCount64).</summary>
    Ticks: TFunc<UInt64>;
    /// <summary>Rechte gelesen: Sperren neu berechnen.</summary>
    Changed: TProc;
  end;

  /// <summary>Auskunft über Rechte aus dem Zwischenspeicher; liest nach, was fehlt oder alt ist.</summary>
  TAtlasIdeTrackerRights = class(TInterfacedObject, IAtlasTrackerRights)
  public const
    /// <summary>Zeitgrenze für eine Abfrage samt Anmeldename.</summary>
    cTimeoutMs = 10000;
  strict private
    /// <summary>Zugänge; leer nach Stop.</summary>
    FHooks: TAtlasTrackerRightsHooks;
    /// <summary>Gelesene Rechte.</summary>
    FCache: TAtlasTrackerRightsCache;
    /// <summary>Kennung im Zwischenspeicher je Ziel, damit nicht jede Zeile einer Liste einen Anbieter anlegt.
    /// </summary>
    FIds: TDictionary<string, string>;
    /// <summary>Zahl der Wechsel des Zugangs; eine Antwort gilt nur für den, mit dem sie gelesen wurde.</summary>
    FAccess: Integer;
    /// <summary>Kennung zu ATarget; '' ohne Leser, ohne Server oder abgeschaltet.</summary>
    function IdOf(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>Liest AId bei ATarget im Hintergrund, wenn es fällig ist.</summary>
    procedure ReadIfDue(const AId: string; const ATarget: TAtlasTrackerTarget);
    /// <summary>Ergebnis übernehmen: ARights bzw. ein Fehler. Nach Stop bewirkt es nichts.</summary>
    procedure Done(const AId: string; ASucceeded: Boolean; const ARights: TAtlasTrackerRights);
    /// <summary>Rechte zu AAsk, bei Bedarf wird nachgelesen.</summary>
    function RightsFor(const AAsk: TAtlasTrackerRightAsk): TAtlasTrackerRights;
  public
    /// <summary>Dienst mit den Zugängen AHooks.</summary>
    constructor Create(const AHooks: TAtlasTrackerRightsHooks);
    /// <summary>Gibt Zwischenspeicher und Kennungen frei.</summary>
    destructor Destroy; override;
    /// <summary>Löst die Hooks; danach ist alles erlaubt, laufende Abfragen melden nichts mehr.</summary>
    procedure Stop;
    /// <summary>Token eingetragen oder entfernt: Alle Rechte sind wieder unbekannt, und Antworten auf laufende
    /// Abfragen gelten nicht mehr. Meldet Changed; die nächste Frage liest mit dem neuen Zugang.</summary>
    procedure AccessChanged;
    { IAtlasTrackerRights }
    /// <inheritdoc/>
    function Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
    /// <inheritdoc/>
    function Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
    /// <inheritdoc/>
    procedure Reload(const ATarget: TAtlasTrackerTarget);
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.NotifyPlan;

const
  cLogAborted = 'Rechte im Tracker: Lesen mit %s abgebrochen'; // german-ok: Protokollzeile
  cLogUnreadable = 'Rechte im Tracker: nicht lesbar, alles gilt als erlaubt'; // german-ok: Protokollzeile
  cLogRead = 'Rechte im Tracker: gelesen für %d Projekte'; // german-ok: Protokollzeile

/// <summary>Leser der Rechte beim Anbieter AProvider; nil, wenn er keine nennt.</summary>
function ReaderOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerRightsReader;
begin
  if not Supports(AProvider, IAtlasTrackerRightsReader, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Im Hintergrund: Rechte bei ATarget über ATransport lesen, samt Anmeldename, wenn sie davon abhängen.
/// </summary>
function ReadRights(const AProvider: IAtlasTrackerProvider; const ATransport: IAtlasCiTransport;
  const ATarget: TAtlasTrackerTarget; out ARights: TAtlasTrackerRights): Boolean;
var
  mReader: IAtlasTrackerRightsReader;
  mIgnored: TAtlasCiFetchError;
begin
  ARights := TAtlasTrackerRights.Unknown;
  mReader := ReaderOf(AProvider);
  // Token aus dem Anmeldespeicher ohne Dialog; ohne Token nichts lesen.
  Result := (mReader <> nil) and (ATransport <> nil) and
    mReader.ReadRights(TAtlasTrackerCall.Create(ATarget, ATransport, TAtlasIdeTrackerRights.cTimeoutMs), ARights,
    mIgnored);
  if Result and ARights.NeedsMe then
  begin
    ARights.Me := TAtlasNotifyPlan.AskLogin('', AProvider.ProbeUrl(ATarget), ATransport);
  end;
end;

{ TAtlasIdeTrackerRights }

constructor TAtlasIdeTrackerRights.Create(const AHooks: TAtlasTrackerRightsHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FCache := TAtlasTrackerRightsCache.Create;
  FIds := TDictionary<string, string>.Create;
end;

destructor TAtlasIdeTrackerRights.Destroy;
begin
  FIds.Free;
  FCache.Free;
  inherited Destroy;
end;

procedure TAtlasIdeTrackerRights.Stop;
begin
  FHooks := Default(TAtlasTrackerRightsHooks);
end;

procedure TAtlasIdeTrackerRights.AccessChanged;
begin
  Inc(FAccess);
  FCache.Clear;
  if Assigned(FHooks.Changed) then
  begin
    FHooks.Changed();
  end;
end;

function TAtlasIdeTrackerRights.IdOf(const ATarget: TAtlasTrackerTarget): string;
var
  mKey: string;
  mReader: IAtlasTrackerRightsReader;
begin
  if not Assigned(FHooks.Provider) or not FHooks.Enabled() then
  begin
    Exit('');
  end;
  mKey := ATarget.Key;
  if FIds.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := '';
  mReader := ReaderOf(FHooks.Provider(ATarget.Provider));
  if mReader <> nil then
  begin
    Result := mReader.RightsId(ATarget);
  end;
  FIds.Add(mKey, Result);
end;

procedure TAtlasIdeTrackerRights.ReadIfDue(const AId: string; const ATarget: TAtlasTrackerTarget);
var
  mKeep: IAtlasTrackerRights;
  mOwner: TAtlasIdeTrackerRights;
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasRightsTransportHook;
  mTarget: TAtlasTrackerTarget;
  mId: string;
  mAccess: Integer;
  mRead: Boolean;
  mRights: TAtlasTrackerRights;
begin
  if (AId = '') or not FCache.TakeDue(AId, FHooks.Ticks()) then
  begin
    Exit;
  end;
  // Die Schnittstelle hält das Objekt bis zum Ende der Abfrage.
  mKeep := Self;
  mOwner := Self;
  mProvider := FHooks.Provider(ATarget.Provider);
  mTransport := FHooks.Transport;
  mTarget := ATarget;
  mId := AId;
  mAccess := FAccess;
  mRead := False;
  mRights := TAtlasTrackerRights.Unknown;
  if not FHooks.Run(
    procedure
    begin
      try
        mRead := ReadRights(mProvider, mTransport(mProvider, mTarget), mTarget, mRights);
      except
        on E: Exception do
        begin
          // Nur die Klasse, nie die Meldung: Sie könnte eine Adresse nennen.
          TAtlasGuard.Log(Format(cLogAborted, [E.ClassName]));
        end;
      end;
    end,
    procedure
    begin
      if mAccess = mOwner.FAccess then
      begin
        mOwner.Done(mId, mRead, mRights);
      end;
      mKeep := nil;
    end) then
  begin
    Done(AId, False, mRights);
  end;
end;

procedure TAtlasIdeTrackerRights.Done(const AId: string; ASucceeded: Boolean; const ARights: TAtlasTrackerRights);
begin
  if not Assigned(FHooks.Ticks) then
  begin
    Exit;
  end;
  if not ASucceeded then
  begin
    FCache.Failed(AId, FHooks.Ticks());
    TAtlasGuard.Log(cLogUnreadable);
    Exit;
  end;
  FCache.Loaded(AId, ARights, FHooks.Ticks());
  TAtlasGuard.Log(Format(cLogRead, [Integer(Length(ARights.Projects))]));
  FHooks.Changed();
end;

function TAtlasIdeTrackerRights.RightsFor(const AAsk: TAtlasTrackerRightAsk): TAtlasTrackerRights;
var
  mId: string;
begin
  mId := IdOf(AAsk.Target);
  ReadIfDue(mId, AAsk.Target);
  Result := FCache.RightsOf(mId);
end;

function TAtlasIdeTrackerRights.Can(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): Boolean;
begin
  Result := TAtlasTrackerRightsPlan.Can(RightsFor(AAsk), AAsk, ARight);
end;

function TAtlasIdeTrackerRights.Hint(const AAsk: TAtlasTrackerRightAsk; ARight: TAtlasTrackerRight): string;
begin
  Result := TAtlasTrackerRightsPlan.Hint(RightsFor(AAsk), AAsk, ARight);
end;

procedure TAtlasIdeTrackerRights.Reload(const ATarget: TAtlasTrackerTarget);
var
  mId: string;
begin
  mId := IdOf(ATarget);
  if mId <> '' then
  begin
    FCache.Expire(mId, FHooks.Ticks());
    ReadIfDue(mId, ATarget);
  end;
end;

end.
