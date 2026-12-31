/// <summary>Auskunft über Rechte im Issue-Tracker ohne Netz und IDE: Zwischenspeicher je Verbindung, Erlaubnis und
/// Tooltip.</summary>
/// <remarks>
/// Rechte vorab kennen (#2437). Der Zwischenspeicher sagt nur, wann neu gelesen
/// wird; das Lesen selbst macht Atlas.IDE.Tracker.Issues.Internals.IdeRights. Bis eine
/// Antwort da ist, gilt der bisherige Stand, ohne einen ist alles erlaubt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.Rights;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
  /// <summary>Gelesene Rechte je Verbindung (Kennung aus IAtlasTrackerRightsReader.RightsId) mit ihrem Alter.
  /// </summary>
  TAtlasTrackerRightsCache = class
  public const
    /// <summary>So lange gelten gelesene Rechte.</summary>
    cKeepMs = 30 * 60 * 1000;
    /// <summary>Nächster Versuch nach einem Fehler.</summary>
    cRetryMs = 5 * 60 * 1000;
    /// <summary>So bald nach dem Lesen bewirkt „Aktualisieren“ nichts.</summary>
    cReloadMs = 10 * 1000;
  strict private type
    /// <summary>Stand einer Verbindung.</summary>
    TEntry = record
      /// <summary>Zuletzt gelesene Rechte.</summary>
      Rights: TAtlasTrackerRights;
      /// <summary>Ende des letzten Lesens.</summary>
      Tick: UInt64;
      /// <summary>So lange nach Tick gilt der Stand.</summary>
      KeepMs: UInt64;
      /// <summary>Das Lesen läuft gerade.</summary>
      Reading: Boolean;
    end;
  strict private
    /// <summary>Stand je Kennung.</summary>
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Das Lesen zu AId ist beendet; der Stand gilt ab ANow für AKeepMs.</summary>
    procedure Finish(const AId: string; const ARights: TAtlasTrackerRights; ANow, AKeepMs: UInt64);
  public
    /// <summary>Leerer Zwischenspeicher.</summary>
    constructor Create;
    /// <summary>Gibt die Tabelle frei.</summary>
    destructor Destroy; override;
    /// <summary>Zuletzt gelesene Rechte zu AId; ohne einen Stand unbekannt.</summary>
    function RightsOf(const AId: string): TAtlasTrackerRights;
    /// <summary>Muss AId zum Zeitpunkt ANow gelesen werden? True nur einmal: Der Aufrufer liest dann und meldet
    /// Loaded oder Failed.</summary>
    function TakeDue(const AId: string; ANow: UInt64): Boolean;
    /// <summary>Gelesen: ARights gelten ab ANow.</summary>
    procedure Loaded(const AId: string; const ARights: TAtlasTrackerRights; ANow: UInt64);
    /// <summary>Lesen gescheitert: Der bisherige Stand bleibt, der nächste Versuch kommt nach cRetryMs.</summary>
    procedure Failed(const AId: string; ANow: UInt64);
    /// <summary>„Aktualisieren“: AId beim nächsten TakeDue neu lesen, wenn das letzte Lesen scheiterte oder vor ANow
    /// mindestens cReloadMs her ist.</summary>
    procedure Expire(const AId: string; ANow: UInt64);
    /// <summary>Anderer Zugang: Der Stand aller Verbindungen ist wieder unbekannt.</summary>
    procedure Clear;
  end;

  /// <summary>Erlaubt oder gesperrt, samt Grund.</summary>
  TAtlasTrackerRightsPlan = class
  public
    /// <summary>Darf der Benutzer nach ARights ARight an AAsk? Unbekanntes ist erlaubt; „nur eigene“ sperrt nur, wenn
    /// das Issue sicher von jemand anderem stammt.</summary>
    class function Can(const ARights: TAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
      ARight: TAtlasTrackerRight): Boolean; static;
    /// <summary>Tooltip der Sperre; '' = erlaubt.</summary>
    class function Hint(const ARights: TAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
      ARight: TAtlasTrackerRight): string; static;
    /// <summary>Tooltip der Sperre vom Dienst ARights; '' = erlaubt, auch ohne Dienst (nil).</summary>
    class function Lock(const ARights: IAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
      ARight: TAtlasTrackerRight): string; static;
    /// <summary>Recht zum Zuweisen und für einen Zustand, der bei ATarget als Label am Issue steht.</summary>
    /// <remarks>GitHub lässt jeden sein eigenes Issue bearbeiten und schließen, übergeht Labels, Zuständige und
    /// Meilenstein ohne die Rolle Triage aber still. Die Rolle verlangt es auch zum Verknüpfen, dort ohne Ausnahme
    /// für eigene Issues.</remarks>
    class function AssignRight(const ATarget: TAtlasTrackerTarget): TAtlasTrackerRight; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

{ TAtlasTrackerRightsCache }

constructor TAtlasTrackerRightsCache.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TAtlasTrackerRightsCache.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

procedure TAtlasTrackerRightsCache.Finish(const AId: string; const ARights: TAtlasTrackerRights; ANow,
  AKeepMs: UInt64);
var
  mEntry: TEntry;
begin
  mEntry := Default(TEntry);
  mEntry.Rights := ARights;
  mEntry.Tick := ANow;
  mEntry.KeepMs := AKeepMs;
  FEntries.AddOrSetValue(AId, mEntry);
end;

function TAtlasTrackerRightsCache.RightsOf(const AId: string): TAtlasTrackerRights;
var
  mEntry: TEntry;
begin
  Result := TAtlasTrackerRights.Unknown;
  if FEntries.TryGetValue(AId, mEntry) then
  begin
    Result := mEntry.Rights;
  end;
end;

function TAtlasTrackerRightsCache.TakeDue(const AId: string; ANow: UInt64): Boolean;
var
  mEntry: TEntry;
begin
  if AId = '' then
  begin
    Exit(False);
  end;
  Result := True;
  if FEntries.TryGetValue(AId, mEntry) then
  begin
    Result := not mEntry.Reading and (ANow - mEntry.Tick >= mEntry.KeepMs);
  end
  else
  begin
    mEntry := Default(TEntry);
  end;
  if Result then
  begin
    mEntry.Reading := True;
    FEntries.AddOrSetValue(AId, mEntry);
  end;
end;

procedure TAtlasTrackerRightsCache.Loaded(const AId: string; const ARights: TAtlasTrackerRights; ANow: UInt64);
begin
  Finish(AId, ARights, ANow, cKeepMs);
end;

procedure TAtlasTrackerRightsCache.Failed(const AId: string; ANow: UInt64);
begin
  Finish(AId, RightsOf(AId), ANow, cRetryMs);
end;

procedure TAtlasTrackerRightsCache.Expire(const AId: string; ANow: UInt64);
var
  mEntry: TEntry;
begin
  if FEntries.TryGetValue(AId, mEntry) and ((mEntry.KeepMs < cKeepMs) or (ANow - mEntry.Tick >= cReloadMs)) then
  begin
    mEntry.KeepMs := 0;
    FEntries.AddOrSetValue(AId, mEntry);
  end;
end;

procedure TAtlasTrackerRightsCache.Clear;
begin
  FEntries.Clear;
end;

{ TAtlasTrackerRightsPlan }

class function TAtlasTrackerRightsPlan.Can(const ARights: TAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
  ARight: TAtlasTrackerRight): Boolean;
begin
  case ARights.StateOf(AAsk.Project, ARight) of
    TAtlasTrackerRightState.Denied:
      Result := False;
    TAtlasTrackerRightState.OwnOnly:
      Result := (AAsk.Author = '') or (ARights.Me = '') or SameText(AAsk.Author, ARights.Me);
  else
    Result := True;
  end;
end;

class function TAtlasTrackerRightsPlan.Hint(const ARights: TAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
  ARight: TAtlasTrackerRight): string;
begin
  Result := '';
  if not Can(ARights, AAsk, ARight) then
  begin
    Result := TAtlasRightMessages.Missing(ARight, AAsk.Project, SameText(AAsk.Target.Provider,
      TAtlasTrackerTarget.cGitHub), ARights.StateOf(AAsk.Project, ARight) = TAtlasTrackerRightState.OwnOnly);
  end;
end;

class function TAtlasTrackerRightsPlan.Lock(const ARights: IAtlasTrackerRights; const AAsk: TAtlasTrackerRightAsk;
  ARight: TAtlasTrackerRight): string;
begin
  Result := '';
  if ARights <> nil then
  begin
    Result := ARights.Hint(AAsk, ARight);
  end;
end;

class function TAtlasTrackerRightsPlan.AssignRight(const ATarget: TAtlasTrackerTarget): TAtlasTrackerRight;
begin
  Result := TAtlasTrackerRight.UpdateIssue;
  if SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := TAtlasTrackerRight.LinkIssue;
  end;
end;

end.
