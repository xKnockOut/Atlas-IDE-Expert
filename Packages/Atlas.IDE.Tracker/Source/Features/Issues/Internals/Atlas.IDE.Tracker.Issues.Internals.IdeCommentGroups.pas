/// <summary>Dienst für die Sichtbarkeit neuer Kommentare: gibt jedem Kommentarfeld seine Auswahl und liest die Gruppen
/// dafür im Hintergrund (#2436).</summary>
/// <remarks>
/// Die Gruppen einer Verbindung werden gelesen, sobald ein Feld sie zeigt, und gelten cFreshMs lang für alle weiteren
/// Felder. Ein Fehler wird nicht gemerkt: Das nächste Feld fragt neu. Im Protokoll steht nur die Zahl der Gruppen, nie
/// Namen oder Adressen.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeCommentGroups;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Internals.IdeRights;

type
  /// <summary>Auswahl je Kommentarfeld und die gelesenen Gruppen je Verbindung. Nur im Hauptthread.</summary>
  TAtlasIdeCommentGroups = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze für das Lesen der Gruppen.</summary>
    cTimeoutMs = 10000;
    /// <summary>So lange gelten gelesene Gruppen.</summary>
    cFreshMs = 10 * 60 * 1000;
  strict private type
    /// <summary>Gelesene Gruppen einer Verbindung.</summary>
    TStored = record
      /// <summary>Die Gruppen.</summary>
      Groups: TArray<TAtlasCommentGroup>;
      /// <summary>Uhr beim Lesen.</summary>
      Ticks: UInt64;
    end;
  strict private
    /// <summary>Anbieter, Transport, Hintergrundarbeit und Uhr; leer nach Stop.</summary>
    FHooks: TAtlasTrackerRightsHooks;
    /// <summary>Gelesene Gruppen je Verbindung (TAtlasTrackerTarget.Key).</summary>
    FStored: TDictionary<string, TStored>;
    /// <summary>Zählt die Wechsel des Zugangs; eine Antwort aus der Zeit davor zählt nicht.</summary>
    FAccess: Integer;
    /// <summary>Gruppen bei ATarget aus dem Speicher oder vom Tracker an ADone.</summary>
    procedure Read(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasCommentGroupsDone);
    /// <summary>Gruppen bei ATarget im Hintergrund lesen; ohne Hintergrundarbeit kommt ADone sofort mit einem Fehler.
    /// </summary>
    procedure Fetch(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasCommentGroupsDone);
    /// <summary>Antwort zu AKey merken und an ADone geben; gilt der Zugang AAccess der Abfrage nicht mehr, ist sie ein
    /// Fehler. Nach Stop nichts mehr.</summary>
    procedure Answered(AAccess: Integer; const AKey: string; ASucceeded: Boolean;
      const AGroups: TArray<TAtlasCommentGroup>; const ADone: TAtlasCommentGroupsDone);
  public
    /// <summary>Dienst mit den Zugängen AHooks (dieselben wie für die Rechte).</summary>
    constructor Create(const AHooks: TAtlasTrackerRightsHooks);
    /// <summary>Gibt die gelesenen Gruppen frei.</summary>
    destructor Destroy; override;
    /// <summary>Löst die Hooks: keine Auswahl mehr, laufende Abfragen melden nichts.</summary>
    procedure Stop;
    /// <summary>Anderer Zugang (Token): Die gelesenen Gruppen gehören zum alten Benutzer, das nächste Feld fragt neu.
    /// </summary>
    procedure AccessChanged;
    /// <summary>Auswahl für Kommentare an AKey bei ATarget, mit der Vorgabe des Projekts; nil, wenn der Tracker keine
    /// Sichtbarkeit kennt.</summary>
    function Choice(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Access,
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

const
  /// <summary>Protokollzeile nach einer Ausnahme beim Lesen; %s = ihre Klasse.</summary>
  cReadFailed = 'Gruppen im Tracker: Lesen mit %s abgebrochen'; // german-ok: Protokollzeile
  /// <summary>Protokollzeile, wenn der Tracker die Gruppen nicht liefert.</summary>
  cUnreadable = 'Gruppen im Tracker: nicht lesbar'; // german-ok: Protokollzeile

/// <summary>Gruppen des Anbieters AProvider; nil, wenn er keine Sichtbarkeit kennt.</summary>
function GroupsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerCommentGroups;
begin
  if not Supports(AProvider, IAtlasTrackerCommentGroups, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Im Hintergrund: Gruppen bei ATarget über ATransport lesen; False ohne Token und bei einem Fehler, auch bei
/// einer Ausnahme.</summary>
function ReadGroups(const AProvider: IAtlasTrackerProvider; const ATransport: TAtlasTrackerTransportHook;
  const ATarget: TAtlasTrackerTarget; out AGroups: TArray<TAtlasCommentGroup>): Boolean;
var
  mTransport: IAtlasCiTransport;
  mIgnored: TAtlasCiFetchError;
begin
  Result := False;
  AGroups := nil;
  try
    mTransport := ATransport(AProvider, ATarget);
    Result := (mTransport <> nil) and GroupsOf(AProvider).CommentGroups(
      TAtlasTrackerCall.Create(ATarget, mTransport, TAtlasIdeCommentGroups.cTimeoutMs), AGroups, mIgnored);
  except
    on E: Exception do
    begin
      // Nur die Klasse, nie die Meldung: Sie könnte eine Adresse nennen.
      TAtlasGuard.Log(Format(cReadFailed, [E.ClassName]));
    end;
  end;
end;

{ TAtlasIdeCommentGroups }

constructor TAtlasIdeCommentGroups.Create(const AHooks: TAtlasTrackerRightsHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FStored := TDictionary<string, TStored>.Create;
end;

destructor TAtlasIdeCommentGroups.Destroy;
begin
  FStored.Free;
  inherited Destroy;
end;

procedure TAtlasIdeCommentGroups.Stop;
begin
  FHooks := Default(TAtlasTrackerRightsHooks);
end;

procedure TAtlasIdeCommentGroups.AccessChanged;
begin
  Inc(FAccess);
  FStored.Clear;
end;

function TAtlasIdeCommentGroups.Choice(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
var
  mGroups: IAtlasTrackerCommentGroups;
  mKeep: IInterface;
  mTarget: TAtlasTrackerTarget;
  mKey: string;
begin
  Result := nil;
  if not Assigned(FHooks.Provider) or (AKey = '') then
  begin
    Exit;
  end;
  mGroups := GroupsOf(FHooks.Provider(ATarget.Provider));
  if mGroups = nil then
  begin
    Exit;
  end;
  mKeep := Self;
  // Gelesen und gemerkt wird für das Projekt des Issues: Ohne Recht auf die Gruppen zählt dessen Team.
  mTarget := TAtlasYouTrackApi.TargetOfKey(ATarget, AKey);
  mKey := AKey;
  Result := TAtlasAudienceChoice.Create(
    function: string
    begin
      Result := mGroups.DefaultGroup(mTarget, mKey);
    end,
    procedure(const ADone: TAtlasCommentGroupsDone)
    begin
      if mKeep <> nil then
      begin
        Read(mTarget, ADone);
      end;
    end);
end;

procedure TAtlasIdeCommentGroups.Read(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasCommentGroupsDone);
var
  mStored: TStored;
begin
  if not Assigned(FHooks.Run) then
  begin
    Exit;
  end;
  if FStored.TryGetValue(ATarget.Key, mStored) and (FHooks.Ticks() - mStored.Ticks < cFreshMs) then
  begin
    ADone(True, mStored.Groups);
    Exit;
  end;
  Fetch(ATarget, ADone);
end;

procedure TAtlasIdeCommentGroups.Fetch(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasCommentGroupsDone);
var
  mKeep: IInterface;
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasTrackerTransportHook;
  mTarget: TAtlasTrackerTarget;
  mDone: TAtlasCommentGroupsDone;
  mSucceeded: Boolean;
  mGroups: TArray<TAtlasCommentGroup>;
  mAccess: Integer;
begin
  // Die Schnittstelle hält das Objekt bis zum Ende der Abfrage.
  mKeep := Self;
  mProvider := FHooks.Provider(ATarget.Provider);
  mTransport := FHooks.Transport;
  mTarget := ATarget;
  mDone := ADone;
  mSucceeded := False;
  mGroups := nil;
  mAccess := FAccess;
  if not FHooks.Run(
    procedure
    begin
      mSucceeded := ReadGroups(mProvider, mTransport, mTarget, mGroups);
    end,
    procedure
    begin
      Answered(mAccess, mTarget.Key, mSucceeded, mGroups, mDone);
      mKeep := nil;
    end) then
  begin
    ADone(False, nil);
  end;
end;

procedure TAtlasIdeCommentGroups.Answered(AAccess: Integer; const AKey: string; ASucceeded: Boolean;
  const AGroups: TArray<TAtlasCommentGroup>; const ADone: TAtlasCommentGroupsDone);
var
  mStored: TStored;
begin
  if not Assigned(FHooks.Ticks) then
  begin
    Exit;
  end;
  // Gruppen des alten Benutzers gehen niemanden mehr etwas an.
  if AAccess <> FAccess then
  begin
    ADone(False, nil);
    Exit;
  end;
  if ASucceeded then
  begin
    mStored.Groups := AGroups;
    mStored.Ticks := FHooks.Ticks();
    FStored.AddOrSetValue(AKey, mStored);
    TAtlasGuard.Log(Format('Gruppen im Tracker: %d gelesen', [Integer(Length(AGroups))]));
  end
  else
  begin
    TAtlasGuard.Log(cUnreadable);
  end;
  ADone(ASucceeded, AGroups);
end;

end.
