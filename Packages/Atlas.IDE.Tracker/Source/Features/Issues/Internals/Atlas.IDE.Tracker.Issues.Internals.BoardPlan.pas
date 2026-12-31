/// <summary>Entscheidungen des Fensters „Atlas-Board“, ohne IDE prüfbar: Laden, Hinweise, Verschieben und Sperren.
/// </summary>
/// <remarks>
/// Entscheidungen des Fensters „Atlas-Board“ (#1272) ohne IDE prüfbar (#1967); die IDE
/// (Atlas.IDE.Tracker.Issues.Internals.IdeBoard) ruft nur noch Fenster, Dialog und Hintergrundarbeiter:
/// - Was nach dem Laden erscheint: frischer Stand (bei GitHub ohne Recht auf Projekte mit Hinweis), der letzte Stand
///   aus dem Zwischenspeicher, nur ein Hinweis oder nichts (abgebrochen), und welcher Grund genannt wird.
/// - Karten aus einem anderen Repository (GitHub „owner/repo#12“) öffnen nur im Browser; Beginnen, Prüfen und
///   Zuweisen gehen nur mit eigener Kennung.
/// - Ob gezogen werden darf (ohne Verbindung gesperrt, Workflow von YouTrack) und ob die Fehlermeldung die
///   erlaubten Übergänge nennt. Nach der Rückfrage findet Relocate Karte und Spalte über Kennung und Namen im
///   dann gezeigten Stand wieder.
/// - Sperren der Karten ohne Recht im Tracker (#2437): der Grund je Karte als Text für die Ansicht.
/// - Stand des Ladens (TAtlasBoardLoadRun): Jedes Laden beginnt mit einer neuen Generation und ohne
///   Ladezustand; nur die Antwort der jüngsten Generation zählt und beendet ihn.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BoardPlan;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Rights;

type
{$SCOPEDENUMS ON}
  /// <summary>Was das Fenster nach dem Laden zeigt: frischen Stand (FreshDenied: ohne Recht auf Projekte, mit
  /// Hinweis), den letzten Stand mit Grund, nur den Grund als Hinweis oder nichts (abgebrochen).</summary>
  TAtlasBoardLoadView = (Fresh, FreshDenied, Cached, Notice, Silent);
  /// <summary>Grund, den das Fenster bei einem Ladefehler nennt.</summary>
  TAtlasBoardReason = (Token, NoBoard, Timeout, NoTracker, Invalid, Network);
  /// <summary>Prüfung vor dem Ziehen: erlaubt; ohne Verbindung oder Schreibweg gesperrt; ohne Recht im Tracker
  /// (#2437) gesperrt; ohne Meldung abgelehnt; vom Workflow abgelehnt ohne bzw. mit erlaubten Übergängen.</summary>
  TAtlasBoardMoveCheck = (Allowed, Locked, NoRight, Refused, NoTransition, NotAllowed);
  /// <summary>Klick auf eine Karte: nichts, Vorschau oder Seite im Browser.</summary>
  TAtlasBoardCardOpen = (None, Preview, Browse);
{$SCOPEDENUMS OFF}

  /// <summary>Laden im Fenster „Atlas-Board“: Generation des jüngsten Ladens und ob eine Abfrage läuft. Nur im
  /// Hauptthread.</summary>
  TAtlasBoardLoadRun = record
  private
    FGeneration: Integer;
    FLoading: Boolean;
  public
    /// <summary>Neues Laden: Ältere Antworten zählen nicht mehr, und es lädt erst nach Started (ohne Tracker
    /// gar nicht). Ergebnis: die neue Generation.</summary>
    function Next: Integer;
    /// <summary>Die Abfrage der jüngsten Generation läuft.</summary>
    procedure Started;
    /// <summary>Antwort des Ladens AGeneration: True, wenn sie zählt; dann endet der Ladezustand.</summary>
    function Answered(AGeneration: Integer): Boolean;
    /// <summary>Generation des jüngsten Ladens.</summary>
    property Generation: Integer read FGeneration;
    /// <summary>Läuft das Laden der jüngsten Generation?</summary>
    property Loading: Boolean read FLoading;
  end;

  /// <summary>Woraus sich die Sperren der Karten ergeben (#2437).</summary>
  TAtlasBoardLockSource = record
    /// <summary>Rechte im Tracker; nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
    /// <summary>Verbindung des gezeigten Boards.</summary>
    Target: TAtlasTrackerTarget;
    /// <summary>Grund, warum „Beginnen“ für ein Issue gesperrt ist; '' = frei, nil = immer frei.</summary>
    StartLock: TFunc<TAtlasTrackerIssue, string>;
    /// <summary>Grund, warum „Prüfen …“ für ein Issue gesperrt ist; '' = frei, nil = immer frei.</summary>
    ReviewLock: TFunc<TAtlasTrackerIssue, string>;
  end;

  TAtlasBoardPlan = class
  public
    /// <summary>Kennung aus einem anderen Repository (GitHub „owner/repo#12“).</summary>
    class function Foreign(const AKey: string): Boolean; static;
    /// <summary>Beginnen, Prüfen und Zuweisen: nur mit eigener Kennung.</summary>
    class function Actionable(const AKey: string): Boolean; static;
    /// <summary>Klick auf die Karte AKey; AHasPreview: Vorschau angebunden.</summary>
    class function CardOpen(const AKey: string; AHasPreview: Boolean): TAtlasBoardCardOpen; static;
    /// <summary>Seite im Browser: die Seite des Anbieters (AProviderPage, nur bei eigener Kennung), sonst die aus
    /// der Antwort.</summary>
    class function BrowsePage(const AKey, ACardPage, AProviderPage: string): string; static;
    /// <summary>Anzeige nach dem Laden; AHasCache: letzter Stand im Zwischenspeicher (nur ohne Erfolg gefragt).
    /// </summary>
    class function LoadView(ASucceeded, AProjectsDenied, AHasCache: Boolean;
      AError: TAtlasCiFetchError): TAtlasBoardLoadView; static;
    /// <summary>Grund zu AError.</summary>
    class function ReasonOf(AError: TAtlasCiFetchError): TAtlasBoardReason; static;
    /// <summary>Anderer Tracker (Projektwechsel): Auswahl von Board und Sprint und der Stand gelten nicht mehr.
    /// </summary>
    class function TargetChanged(const AOld, ANew: TAtlasTrackerTarget): Boolean; static;
    /// <summary>Darf ACard nach AColumn gezogen werden? ARight: Recht im Tracker an dieser Karte.</summary>
    class function MoveCheck(AOnline, ACanWrite, ARight: Boolean; const ASnapshot: TAtlasBoardSnapshot;
      ACard, AColumn: Integer): TAtlasBoardMoveCheck; static;
    /// <summary>Sperre der Karte ACard nach ASource; frei sind Karten aus GitHub Projects v2 (eigene Rechte) und aus
    /// anderen Repositories.</summary>
    class function CardLock(const ASource: TAtlasBoardLockSource; const ACard: TAtlasBoardCard): TAtlasBoardCardLock;
      static;
    /// <summary>Grund, warum sich zu ACard kein Kommentar schreiben lässt; '' = frei, auch in anderen Repositories.
    /// </summary>
    class function CommentLock(const ASource: TAtlasBoardLockSource; const ACard: TAtlasBoardCard): string; static;
    /// <summary>Sperren der Karten ACards in ihrer Reihenfolge.</summary>
    class function CardLocks(const ASource: TAtlasBoardLockSource;
      const ACards: TArray<TAtlasBoardCard>): TArray<TAtlasBoardCardLock>; static;
    /// <summary>Nennt die Meldung zum gescheiterten Verschieben die erlaubten Übergänge (abgelehnt unter einer
    /// Zustandsmaschine)?</summary>
    class function ShowsTransitions(const ACard: TAtlasBoardCard; const AResult: TAtlasTrackerWriteResult): Boolean;
      static;
    /// <summary>Neu laden bei Aktualisieren: nur gestartet, an, sichtbar und ohne laufendes Laden oder Verschieben.
    /// </summary>
    class function Refreshes(AStarted, AActive, AVisible, ALoading, AMoving: Boolean): Boolean; static;
    /// <summary>Karte AKey und Spalte AColumnName (ohne Groß-/Kleinschreibung) in ASnapshot; False, wenn eine
    /// fehlt (inzwischen neu geladen).</summary>
    class function Relocate(const ASnapshot: TAtlasBoardSnapshot; const AKey, AColumnName: string;
      out ACard, AColumn: Integer): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Internals.Board,
  Atlas.IDE.Tracker.Issues.Internals.Rights;

class function TAtlasBoardPlan.Foreign(const AKey: string): Boolean;
begin
  Result := Pos('/', AKey) > 0;
end;

class function TAtlasBoardPlan.Actionable(const AKey: string): Boolean;
begin
  Result := (AKey <> '') and not Foreign(AKey);
end;

class function TAtlasBoardPlan.CardOpen(const AKey: string; AHasPreview: Boolean): TAtlasBoardCardOpen;
begin
  Result := TAtlasBoardCardOpen.None;
  if AKey = '' then
  begin
    Exit;
  end;
  Result := TAtlasBoardCardOpen.Browse;
  if AHasPreview and not Foreign(AKey) then
  begin
    Result := TAtlasBoardCardOpen.Preview;
  end;
end;

class function TAtlasBoardPlan.BrowsePage(const AKey, ACardPage, AProviderPage: string): string;
begin
  Result := ACardPage;
  if not Foreign(AKey) and (AProviderPage <> '') then
  begin
    Result := AProviderPage;
  end;
end;

class function TAtlasBoardPlan.LoadView(ASucceeded, AProjectsDenied, AHasCache: Boolean;
  AError: TAtlasCiFetchError): TAtlasBoardLoadView;
begin
  if ASucceeded then
  begin
    Result := TAtlasBoardLoadView.Fresh;
    if AProjectsDenied then
    begin
      Result := TAtlasBoardLoadView.FreshDenied;
    end;
  end
  else if AHasCache and (AError <> TAtlasCiFetchError.NotFound) then
  begin
    Result := TAtlasBoardLoadView.Cached;
  end
  else if AError <> TAtlasCiFetchError.Cancelled then
  begin
    Result := TAtlasBoardLoadView.Notice;
  end
  else
  begin
    Result := TAtlasBoardLoadView.Silent;
  end;
end;

class function TAtlasBoardPlan.ReasonOf(AError: TAtlasCiFetchError): TAtlasBoardReason;
begin
  case AError of
    TAtlasCiFetchError.Unauthorized:
      Result := TAtlasBoardReason.Token;
    TAtlasCiFetchError.NotFound:
      Result := TAtlasBoardReason.NoBoard;
    TAtlasCiFetchError.Timeout:
      Result := TAtlasBoardReason.Timeout;
    TAtlasCiFetchError.NotConfigured, TAtlasCiFetchError.UnknownProvider:
      Result := TAtlasBoardReason.NoTracker;
    TAtlasCiFetchError.Invalid, TAtlasCiFetchError.Server:
      Result := TAtlasBoardReason.Invalid;
  else
    Result := TAtlasBoardReason.Network;
  end;
end;

class function TAtlasBoardPlan.TargetChanged(const AOld, ANew: TAtlasTrackerTarget): Boolean;
begin
  Result := not SameText(ANew.Key, AOld.Key);
end;

class function TAtlasBoardPlan.MoveCheck(AOnline, ACanWrite, ARight: Boolean; const ASnapshot: TAtlasBoardSnapshot;
  ACard, AColumn: Integer): TAtlasBoardMoveCheck;
begin
  if not AOnline or not ACanWrite then
  begin
    Result := TAtlasBoardMoveCheck.Locked;
  end
  else if not ARight then
  begin
    Result := TAtlasBoardMoveCheck.NoRight;
  end
  else if TAtlasBoardTransitions.Allowed(ASnapshot, ACard, AColumn) then
  begin
    Result := TAtlasBoardMoveCheck.Allowed;
  end
  else if not TAtlasTrackerBoard.CanMove(ASnapshot, ACard, AColumn) then
  begin
    Result := TAtlasBoardMoveCheck.Refused;
  end
  else if TAtlasBoardTransitions.Names(ASnapshot.Cards[ACard]) = '' then
  begin
    Result := TAtlasBoardMoveCheck.NoTransition;
  end
  else
  begin
    Result := TAtlasBoardMoveCheck.NotAllowed;
  end;
end;

/// <summary>Grund, warum dem Benutzer am Issue von ACard das Recht ARight fehlt; '' = frei.</summary>
function RightLock(const ASource: TAtlasBoardLockSource; const ACard: TAtlasBoardCard;
  ARight: TAtlasTrackerRight): string;
begin
  Result := '';
  // Ein anderes Repository als das des Ziels ist unbekannt.
  if TAtlasBoardPlan.Actionable(ACard.Key) then
  begin
    Result := TAtlasTrackerRightsPlan.Lock(ASource.Rights, TAtlasTrackerRightAsk.ForIssue(ASource.Target, ACard.Key,
      ACard.Author), ARight);
  end;
end;

/// <summary>Grund, warum ACard nicht zu ziehen ist: ohne „Issue bearbeiten“. Bei GitHub öffnet und schließt das Ziehen
/// nur, das darf jeder am eigenen Issue. Projects v2 hat eigene Rechte: Das Ziehen ändert dort das Projekt, nicht das
/// Issue.</summary>
function MoveLock(const ASource: TAtlasBoardLockSource; const ACard: TAtlasBoardCard): string;
begin
  Result := '';
  if ACard.ItemId = '' then
  begin
    Result := RightLock(ASource, ACard, TAtlasTrackerRight.UpdateIssue);
  end;
end;

/// <summary>Sperren von ACard außer dem Ziehen; AChange: Grund, warum sie nicht zuzuweisen ist. „Beginnen“ und
/// „Prüfen …“ brauchen dasselbe Recht, wenn sie das Issue ändern: Ohne AChange sind sie frei, ohne zu fragen.</summary>
function ActionLocks(const ASource: TAtlasBoardLockSource; const ACard: TAtlasBoardCard;
  const AChange: string): TAtlasBoardCardLock;
begin
  Result := Default(TAtlasBoardCardLock);
  Result.Change := AChange;
  if (AChange <> '') and Assigned(ASource.StartLock) then
  begin
    Result.Start := ASource.StartLock(ACard.Issue);
  end;
  if (AChange <> '') and Assigned(ASource.ReviewLock) then
  begin
    Result.Review := ASource.ReviewLock(ACard.Issue);
  end;
end;

class function TAtlasBoardPlan.CardLock(const ASource: TAtlasBoardLockSource;
  const ACard: TAtlasBoardCard): TAtlasBoardCardLock;
begin
  Result := CardLocks(ASource, TArray<TAtlasBoardCard>.Create(ACard))[0];
end;

class function TAtlasBoardPlan.CommentLock(const ASource: TAtlasBoardLockSource;
  const ACard: TAtlasBoardCard): string;
begin
  Result := RightLock(ASource, ACard, TAtlasTrackerRight.Comment);
end;

class function TAtlasBoardPlan.CardLocks(const ASource: TAtlasBoardLockSource;
  const ACards: TArray<TAtlasBoardCard>): TArray<TAtlasBoardCardLock>;
var
  mIndex: Integer;
  mChange: string;
  mLock: TAtlasBoardCardLock;
  mKnown: TDictionary<string, TAtlasBoardCardLock>;
begin
  Result := nil;
  SetLength(Result, Length(ACards));
  // Die Fragen nach „Beginnen“ und „Prüfen …“ lesen .atlas: bei gleichem Grund (Recht und Projekt) nur einmal.
  mKnown := TDictionary<string, TAtlasBoardCardLock>.Create;
  try
    for mIndex := 0 to High(ACards) do
    begin
      mChange := RightLock(ASource, ACards[mIndex], TAtlasTrackerRightsPlan.AssignRight(ASource.Target));
      if not mKnown.TryGetValue(mChange, mLock) then
      begin
        mLock := ActionLocks(ASource, ACards[mIndex], mChange);
        mKnown.Add(mChange, mLock);
      end;
      mLock.Move := MoveLock(ASource, ACards[mIndex]);
      Result[mIndex] := mLock;
    end;
  finally
    mKnown.Free;
  end;
end;

class function TAtlasBoardPlan.ShowsTransitions(const ACard: TAtlasBoardCard;
  const AResult: TAtlasTrackerWriteResult): Boolean;
begin
  Result := (AResult.Error = TAtlasCiFetchError.Invalid) and ACard.Workflow.StateMachine and
    (TAtlasBoardTransitions.Names(ACard) <> '');
end;

class function TAtlasBoardPlan.Refreshes(AStarted, AActive, AVisible, ALoading, AMoving: Boolean): Boolean;
begin
  Result := AStarted and AActive and AVisible and not ALoading and not AMoving;
end;

class function TAtlasBoardPlan.Relocate(const ASnapshot: TAtlasBoardSnapshot; const AKey, AColumnName: string;
  out ACard, AColumn: Integer): Boolean;
var
  mIndex: Integer;
begin
  ACard := ASnapshot.CardIndex(AKey);
  AColumn := -1;
  for mIndex := 0 to High(ASnapshot.Columns) do
  begin
    if SameText(ASnapshot.Columns[mIndex].Name, AColumnName) then
    begin
      AColumn := mIndex;
      Break;
    end;
  end;
  Result := (ACard >= 0) and (AColumn >= 0);
end;

{ TAtlasBoardLoadRun }

function TAtlasBoardLoadRun.Next: Integer;
begin
  Inc(FGeneration);
  FLoading := False;
  Result := FGeneration;
end;

procedure TAtlasBoardLoadRun.Started;
begin
  FLoading := True;
end;

function TAtlasBoardLoadRun.Answered(AGeneration: Integer): Boolean;
begin
  Result := AGeneration = FGeneration;
  if Result then
  begin
    FLoading := False;
  end;
end;

end.
