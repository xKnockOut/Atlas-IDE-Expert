/// <summary>Dienst zum Beobachten von Issues: setzt und entfernt den Stern im Hintergrund (#2435).</summary>
/// <remarks>
/// Fenster und „Meine Issues“ kennen den Stern aus ihrer letzten Abfrage. Nach dem Umschalten merkt sich der Dienst den
/// neuen Stand mit der Zeit; er gilt überall, bis eine jüngere Abfrage antwortet. So stimmen auch Zwischenspeicher und
/// Liste, ohne neu zu laden. Im Protokoll steht nur, dass geschrieben wurde, nie Kennung oder Adresse.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeStars;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Internals.IdeRights;

type
  /// <summary>Zugänge des Dienstes.</summary>
  TAtlasTrackerStarHooks = record
    /// <summary>Anbieter, Transport, Hintergrundarbeit; Changed nach jedem Umschalten.</summary>
    Access: TAtlasTrackerRightsHooks;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    Rights: TFunc<IAtlasTrackerRights>;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
  end;

  /// <summary>Stern eines Issues, wie ihn die letzte Abfrage kannte.</summary>
  TAtlasTrackerStarAsk = record
    /// <summary>Tracker-Projekt.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Kennung des Issues.</summary>
    Key: string;
    /// <summary>Anmeldename des Verfassers; '' = unbekannt.</summary>
    Author: string;
    /// <summary>Stand aus der Abfrage.</summary>
    Star: TAtlasTrackerStar;
    /// <summary>Zeitpunkt der Abfrage (UTC).</summary>
    Fetched: TDateTime;
    /// <summary>Die Zeile kommt nicht aus der Abfrage um Fetched: Ein eigenes Umschalten geht ihr immer vor.</summary>
    RowOnly: Boolean;
    /// <summary>Stern von AIssue bei ATarget aus einer Abfrage um AFetched.</summary>
    class function ForIssue(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue;
      AFetched: TDateTime): TAtlasTrackerStarAsk; static;
    /// <summary>Stern der Zeile ARow von ATarget. AListed ist die Projektabfrage um AFetched.</summary>
    /// <remarks>Unter einem Filter (Sprint-Kachel, Issues einer Unit) kommt die Zeile aus einer anderen Abfrage: Karten
    /// kennen keinen Stern, und eine ältere Zeile gälte sonst als so jung wie die Projektabfrage. Kennt nur die Zeile
    /// das Issue, geht ein eigenes Umschalten ihr deshalb immer vor.</remarks>
    class function ForRow(const ATarget: TAtlasTrackerTarget; const ARow: TAtlasTrackerIssue;
      const AListed: TArray<TAtlasTrackerIssue>; AFetched: TDateTime): TAtlasTrackerStarAsk; static;
  end;

  /// <summary>Stand und Umschalten des Sterns je Verbindung. Nur im Hauptthread.</summary>
  TAtlasIdeStars = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze für das Umschalten.</summary>
    cTimeoutMs = 15000;
  strict private type
    /// <summary>Selbst gesetzter Stand eines Issues.</summary>
    TKnown = record
      /// <summary>Der Stand.</summary>
      Star: TAtlasTrackerStar;
      /// <summary>Zeitpunkt des Umschaltens (UTC).</summary>
      Changed: TDateTime;
    end;
  strict private
    /// <summary>Zugänge; leer nach Stop.</summary>
    FHooks: TAtlasTrackerStarHooks;
    /// <summary>Selbst gesetzte Sterne je Issue.</summary>
    FKnown: TDictionary<string, TKnown>;
    /// <summary>Issues, deren Stern gerade geschrieben wird.</summary>
    FBusy: TList<string>;
    /// <summary>Zählt die Wechsel des Zugangs; ein Auftrag aus der Zeit davor merkt sich nichts.</summary>
    FAccess: Integer;
    /// <summary>Letzter Wechsel des Zugangs (UTC); ältere Abfragen nennen den Stern des alten Benutzers.</summary>
    FAccessAt: TDateTime;
    /// <summary>Grund, warum der Benutzer AAsk nicht beobachten darf: weder kommentieren noch bearbeiten; '' = frei.
    /// </summary>
    function LockOf(const AAsk: TAtlasTrackerStarAsk): string;
    /// <summary>Neuen Stand AStarred von AId merken.</summary>
    procedure Remember(const AId: string; AStarred: Boolean);
    /// <summary>Antwort AResult auf AStarred für AId: merken, wenn sie noch zum Zugang AAccess gehört, melden und an
    /// ADone geben; nach Stop nichts mehr.</summary>
    procedure Answered(AAccess: Integer; const AId: string; AStarred: Boolean;
      const AResult: TAtlasTrackerWriteResult; const ADone: TAtlasTrackerSendDone);
    /// <summary>Im Hintergrund schreiben; False, wenn keine Hintergrundarbeit mehr läuft.</summary>
    function Send(const AAsk: TAtlasTrackerStarAsk; AStarred: Boolean; const ADone: TAtlasTrackerSendDone): Boolean;
  public
    /// <summary>Dienst mit den Zugängen AHooks.</summary>
    constructor Create(const AHooks: TAtlasTrackerStarHooks);
    /// <summary>Gibt die gemerkten Sterne frei.</summary>
    destructor Destroy; override;
    /// <summary>Löst die Hooks: Laufendes meldet nichts mehr.</summary>
    procedure Stop;
    /// <summary>Anderer Zugang (Token): Die Sterne gehören zum alten Benutzer und gelten nicht mehr, weder gemerkte
    /// noch die aus laufenden Aufträgen und älteren Abfragen.</summary>
    procedure AccessChanged;
    /// <summary>Stand für AAsk.</summary>
    function StateOf(const AAsk: TAtlasTrackerStarAsk): TAtlasTrackerStarState;
    /// <summary>Umschalten: aus „beobachtet“ wird „nicht beobachtet“ und umgekehrt. ADone genau einmal im Hauptthread,
    /// nach Stop nie; gesperrt oder während eines Umschaltens geschieht nichts.</summary>
    procedure Toggle(const AAsk: TAtlasTrackerStarAsk; const ADone: TAtlasTrackerSendDone);
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.Notify,
  Atlas.IDE.Tracker.Issues.Internals.Rights;

const
  /// <summary>Protokollzeile nach einer Ausnahme beim Schreiben; %s = ihre Klasse.</summary>
  cSendFailed = 'Stern im Tracker: Schreiben mit %s abgebrochen'; // german-ok: Protokollzeile
  /// <summary>Protokollzeile, wenn der Tracker den Stern ablehnt; %s = Fehlerart.</summary>
  cRefused = 'Stern im Tracker: Schreiben nicht möglich (%s)'; // german-ok: Protokollzeile

/// <summary>Stern des Anbieters AProvider; nil, wenn er keinen kennt.</summary>
function StarsOf(const AProvider: IAtlasTrackerProvider): IAtlasTrackerStars;
begin
  if not Supports(AProvider, IAtlasTrackerStars, Result) then
  begin
    Result := nil;
  end;
end;

/// <summary>Schlüssel eines Issues über alle Verbindungen, gleich mit welcher Abfrage es kam. Das Projekt zählt nur, wo
/// die Kennung allein nicht eindeutig ist.</summary>
function IdOf(const AAsk: TAtlasTrackerStarAsk): string;
begin
  Result := TAtlasTrackerNotify.ConnectionId(AAsk.Target) + #9 + LowerCase(TAtlasTrackerNotify.UnseenProject(
    AAsk.Target)) + #9 + UpperCase(Trim(AAsk.Key));
end;

/// <summary>Im Hintergrund: Stern von AAsk über ATransport schreiben; eine Ausnahme gilt als Netzfehler.</summary>
function SendStar(const AProvider: IAtlasTrackerProvider; const ATransport: TAtlasTrackerTransportHook;
  const AAsk: TAtlasTrackerStarAsk; AStarred: Boolean): TAtlasTrackerWriteResult;
var
  mTransport: IAtlasCiTransport;
begin
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
  try
    mTransport := ATransport(AProvider, AAsk.Target);
    if mTransport <> nil then
    begin
      Result := StarsOf(AProvider).SetStar(TAtlasTrackerCall.Create(AAsk.Target, mTransport,
        TAtlasIdeStars.cTimeoutMs), AAsk.Key, AStarred);
    end;
  except
    on E: Exception do
    begin
      Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
      // Nur die Klasse, nie die Meldung: Sie könnte eine Adresse nennen.
      TAtlasGuard.Log(Format(cSendFailed, [E.ClassName]));
    end;
  end;
end;

{ TAtlasTrackerStarAsk }

class function TAtlasTrackerStarAsk.ForIssue(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue;
  AFetched: TDateTime): TAtlasTrackerStarAsk;
begin
  Result.Target := ATarget;
  Result.Key := AIssue.Key;
  Result.Author := AIssue.Author;
  Result.Star := AIssue.Star;
  Result.Fetched := AFetched;
  Result.RowOnly := False;
end;

class function TAtlasTrackerStarAsk.ForRow(const ATarget: TAtlasTrackerTarget; const ARow: TAtlasTrackerIssue;
  const AListed: TArray<TAtlasTrackerIssue>; AFetched: TDateTime): TAtlasTrackerStarAsk;
var
  mListed: TAtlasTrackerIssue;
begin
  Result := ForIssue(ATarget, ARow, AFetched);
  Result.RowOnly := True;
  for mListed in AListed do
  begin
    if SameText(mListed.Key, ARow.Key) then
    begin
      Result := ForIssue(ATarget, mListed, AFetched);
    end;
  end;
end;

{ TAtlasIdeStars }

constructor TAtlasIdeStars.Create(const AHooks: TAtlasTrackerStarHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FKnown := TDictionary<string, TKnown>.Create;
  FBusy := TList<string>.Create;
end;

destructor TAtlasIdeStars.Destroy;
begin
  FBusy.Free;
  FKnown.Free;
  inherited Destroy;
end;

procedure TAtlasIdeStars.Stop;
begin
  FHooks := Default(TAtlasTrackerStarHooks);
end;

procedure TAtlasIdeStars.AccessChanged;
begin
  Inc(FAccess);
  FKnown.Clear;
  if Assigned(FHooks.Now) then
  begin
    FAccessAt := FHooks.Now();
  end;
end;

function TAtlasIdeStars.LockOf(const AAsk: TAtlasTrackerStarAsk): string;
var
  mAsk: TAtlasTrackerRightAsk;
begin
  // Ein eigenes Recht zum Beobachten kennt YouTrack nicht: Wer kommentieren oder bearbeiten darf, darf es auch.
  mAsk := TAtlasTrackerRightAsk.ForIssue(AAsk.Target, AAsk.Key, AAsk.Author);
  Result := TAtlasTrackerRightsPlan.Lock(FHooks.Rights(), mAsk, TAtlasTrackerRight.UpdateIssue);
  if TAtlasTrackerRightsPlan.Lock(FHooks.Rights(), mAsk, TAtlasTrackerRight.Comment) = '' then
  begin
    Result := '';
  end;
end;

function TAtlasIdeStars.StateOf(const AAsk: TAtlasTrackerStarAsk): TAtlasTrackerStarState;
var
  mKnown: TKnown;
begin
  Result := Default(TAtlasTrackerStarState);
  if not Assigned(FHooks.Access.Provider) or (AAsk.Key = '') or
    (StarsOf(FHooks.Access.Provider(AAsk.Target.Provider)) = nil) then
  begin
    Exit;
  end;
  Result.Available := True;
  Result.Starred := (AAsk.Star = TAtlasTrackerStar.Starred) and (AAsk.Fetched >= FAccessAt);
  if FKnown.TryGetValue(IdOf(AAsk), mKnown) and (AAsk.RowOnly or (mKnown.Changed >= AAsk.Fetched)) then
  begin
    Result.Starred := mKnown.Star = TAtlasTrackerStar.Starred;
  end;
  Result.Busy := FBusy.Contains(IdOf(AAsk));
  Result.Lock := LockOf(AAsk);
end;

procedure TAtlasIdeStars.Toggle(const AAsk: TAtlasTrackerStarAsk; const ADone: TAtlasTrackerSendDone);
var
  mState: TAtlasTrackerStarState;
begin
  mState := StateOf(AAsk);
  if not mState.CanToggle then
  begin
    Exit;
  end;
  FBusy.Add(IdOf(AAsk));
  if Send(AAsk, not mState.Starred, ADone) then
  begin
    // Sofort zeigen, dass geschrieben wird.
    FHooks.Access.Changed();
  end
  else
  begin
    Answered(FAccess, IdOf(AAsk), not mState.Starred,
      TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Cancelled, 0, ''), ADone);
  end;
end;

function TAtlasIdeStars.Send(const AAsk: TAtlasTrackerStarAsk; AStarred: Boolean;
  const ADone: TAtlasTrackerSendDone): Boolean;
var
  mKeep: IInterface;
  mProvider: IAtlasTrackerProvider;
  mTransport: TAtlasTrackerTransportHook;
  mAsk: TAtlasTrackerStarAsk;
  mStarred: Boolean;
  mDone: TAtlasTrackerSendDone;
  mResult: TAtlasTrackerWriteResult;
  mAccess: Integer;
begin
  // Die Schnittstelle hält das Objekt bis zum Ende des Auftrags.
  mKeep := Self;
  mProvider := FHooks.Access.Provider(AAsk.Target.Provider);
  mTransport := FHooks.Access.Transport;
  mAsk := AAsk;
  mStarred := AStarred;
  mDone := ADone;
  mAccess := FAccess;
  mResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  Result := FHooks.Access.Run(
    procedure
    begin
      mResult := SendStar(mProvider, mTransport, mAsk, mStarred);
    end,
    procedure
    begin
      Answered(mAccess, IdOf(mAsk), mStarred, mResult, mDone);
      mKeep := nil;
    end);
end;

procedure TAtlasIdeStars.Remember(const AId: string; AStarred: Boolean);
var
  mKnown: TKnown;
begin
  mKnown.Star := TAtlasTrackerStar.Off;
  if AStarred then
  begin
    mKnown.Star := TAtlasTrackerStar.Starred;
  end;
  mKnown.Changed := FHooks.Now();
  FKnown.AddOrSetValue(AId, mKnown);
end;

procedure TAtlasIdeStars.Answered(AAccess: Integer; const AId: string; AStarred: Boolean;
  const AResult: TAtlasTrackerWriteResult; const ADone: TAtlasTrackerSendDone);
begin
  FBusy.Remove(AId);
  if not Assigned(FHooks.Now) then
  begin
    Exit;
  end;
  if AResult.Succeeded then
  begin
    if AAccess = FAccess then
    begin
      Remember(AId, AStarred);
    end;
    TAtlasGuard.Log('Stern im Tracker: geschrieben');
  end
  else
  begin
    TAtlasGuard.Log(Format(cRefused, [TAtlasCiBuild.ErrorKey(AResult.Error)]));
  end;
  FHooks.Access.Changed();
  ADone(AResult);
end;

end.
