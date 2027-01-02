/// <summary>Reiter „Verlauf“ im Fenster „Atlas-Issue“: Steuerung zwischen Ansicht und Tracker.</summary>
/// <remarks>
/// Reiter „Verlauf“ (#2451): Steuerung zwischen IAtlasIssueHistoryView und IAtlasTrackerHistory.
/// - Gefragt wird erst, wenn der Reiter sichtbar ist (bzw. beim Wechsel des Issues mit sichtbarem Reiter), im
///   Hintergrund und seitenweise. Der Verlauf bleibt im Speicher, solange das Issue gezeigt wird; „Aktualisieren“
///   fragt von vorn, bei verdecktem Reiter erst beim nächsten Zeigen.
/// - „Nur Felder“ rechnet die Zeilen neu, ohne zu fragen, und gilt für alle Issues bis zum Ende der Sitzung. Wäre
///   damit nichts zu sehen, sucht die Steuerung von selbst höchstens cMaxAutoPages ältere Seiten ab.
/// - „Ältere …“ hängt die nächste Seite an; was schon dasteht, kommt nicht doppelt. Scheitert eine Seite, bleiben die
///   Zeilen, und der Grund steht darunter.
/// - Eine Abfrage zur Zeit: Ein neuer Wunsch zählt, ältere Antworten verfallen (Generation).
/// - issues.preview.history aus oder ein Anbieter ohne Verlauf: Reiter fehlt, nichts wird abgefragt.
/// - Alles Fremde (Fenster, Zugang, Hintergrund, Uhr) kommt über TAtlasIssueHistoryHooks. Nur im Hauptthread; in den
///   Hintergrund gehen nur fertige Interfaces und Werte.
/// - Protokoll anonym: nur das Ergebnis.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueHistory;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.History,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Internals.CommitPulls;

{$SCOPEDENUMS ON}

type
  /// <summary>Womit der Hintergrund den Verlauf liest.</summary>
  TAtlasIssueHistorySource = record
    /// <summary>Anbieter; nil, wenn er keinen Verlauf kann.</summary>
    History: IAtlasTrackerHistory;
    /// <summary>Zugang mit Token; nil ohne Token.</summary>
    Transport: IAtlasCiTransport;
  end;

  /// <summary>Anbieter und Zugang zum Tracker ATarget; läuft im Hauptthread, ohne Netz und ohne Dialog.</summary>
  TAtlasIssueHistoryConnect = reference to function(const ATarget: TAtlasTrackerTarget): TAtlasIssueHistorySource;

  /// <summary>Was die Steuerung von außen braucht; alle gesetzt.</summary>
  TAtlasIssueHistoryHooks = record
    /// <summary>Inhalt des Fensters „Atlas-Issue“; nil, solange es keinen gibt.</summary>
    View: TFunc<IAtlasIssueView>;
    /// <summary>Anbieter und Zugang; je Abfrage neu, damit ein eben eingetragenes Token zählt.</summary>
    Connect: TAtlasIssueHistoryConnect;
    /// <summary>Hintergrund, danach Hauptthread.</summary>
    Run: TAtlasCommitPullRun;
    /// <summary>Jetzt in UTC.</summary>
    Now: TFunc<TDateTime>;
  end;

  /// <summary>Steuerung des Reiters „Verlauf“. Rückrufe des Fensters und des Hintergrunds halten sie am Leben: Der
  /// Besitzer merkt sich eine Interface-Referenz und ruft Stop, statt sie freizugeben.</summary>
  TAtlasIdeIssueHistory = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze einer Abfrage in Millisekunden.</summary>
    cTimeoutMs = 10000;
    /// <summary>So viele ältere Seiten sucht „Nur Felder“ höchstens von selbst ab.</summary>
    cMaxAutoPages = 3;
  private type
    /// <summary>Laufende Abfrage: keine, die neueste Seite, eine ältere.</summary>
    TRun = (None, Newest, Older);
    /// <summary>Antwort einer Abfrage.</summary>
    TAnswer = record
      /// <summary>Ergebnis.</summary>
      Outcome: TAtlasTrackerWriteResult;
      /// <summary>Seite bei Erfolg.</summary>
      Page: TAtlasIssueActivityPage;
    end;
  private
    /// <summary>Fremdes; leer nach Stop.</summary>
    FHooks: TAtlasIssueHistoryHooks;
    /// <summary>Tracker des gezeigten Issues.</summary>
    FTarget: TAtlasTrackerTarget;
    /// <summary>Kennung des gezeigten Issues.</summary>
    FKey: string;
    /// <summary>Es gibt ein gezeigtes Issue.</summary>
    FHasCurrent: Boolean;
    /// <summary>Alles bisher Gelesene als eine Seite; Cursor: Stelle für die nächste ältere.</summary>
    FPage: TAtlasIssueActivityPage;
    /// <summary>FPage gilt für das gezeigte Issue.</summary>
    FLoaded: Boolean;
    /// <summary>Die neueste Seite fehlt oder ist veraltet: beim nächsten Zeigen fragen.</summary>
    FNeeded: Boolean;
    /// <summary>Laufende Abfrage.</summary>
    FRun: TRun;
    /// <summary>Seiten, die seit dem letzten Wunsch des Benutzers von selbst geladen wurden.</summary>
    FAutoPages: Integer;
    /// <summary>Zählt die Abfragen; Antworten mit älterer Nummer verfallen.</summary>
    FGeneration: Integer;
    /// <summary>Grund, warum die letzte Abfrage gescheitert ist; '' ohne.</summary>
    FReason: string;
    /// <summary>Filter „Nur Felder“, gilt für alle Issues.</summary>
    FOnlyFields: Boolean;
    /// <summary>Abbrechen der laufenden Abfrage; nil ohne.</summary>
    FCancel: IAtlasCiCancel;
    /// <summary>Die laufende Abfrage soll abbrechen, ihre Antwort steht noch aus.</summary>
    FCancelled: Boolean;
    /// <summary>Angehalten: Es geschieht nichts mehr.</summary>
    FStopped: Boolean;
    /// <summary>Inhalt des Reiters; nil ohne.</summary>
    function View: IAtlasIssueHistoryView;
    /// <summary>Ist der Reiter gewählt?</summary>
    function Visible: Boolean;
    /// <summary>Gehört der Reiter ins Fenster? Ohne Issue entscheidet nur die Einstellung.</summary>
    function Offered: Boolean;
    /// <summary>Zeilen des Gelesenen nach dem Filter.</summary>
    function Rows: TArray<TAtlasIssueActivityRow>;
    /// <summary>Hinweis unter den Zeilen: Grund eines Fehlers, unvollständig oder vom Filter ausgeblendet.</summary>
    function NoteFor(AHasRows: Boolean): string;
    /// <summary>Stand im Reiter zeigen.</summary>
    procedure Show;
    /// <summary>Laufende Abfrage abbrechen und ihre Antwort verwerfen.</summary>
    procedure Abandon;
    /// <summary>Seite ARun lesen, wenn es Anbieter und Zugang gibt, sonst den Grund zeigen; mit
    /// issues.preview.history aus nie.</summary>
    procedure Load(ARun: TRun);
    /// <summary>Abfrage FRun über ASource in den Hintergrund geben.</summary>
    procedure Ask(const ASource: TAtlasIssueHistorySource);
    /// <summary>Antwort der Abfrage AGeneration, im Hauptthread.</summary>
    procedure Arrived(AGeneration: Integer; const AAnswer: TAnswer);
    /// <summary>Gelesene Seite APage übernehmen: die neueste ersetzt alles, eine ältere hängt an.</summary>
    procedure Take(ARun: TRun; const APage: TAtlasIssueActivityPage);
    /// <summary>Stand zeigen; blendet der Filter alles aus, erst ältere Seiten absuchen.</summary>
    procedure Proceed;
    /// <summary>Filter gewechselt: AOnlyFields = nur Felder.</summary>
    procedure ChooseFilter(AOnlyFields: Boolean);
    /// <summary>„Ältere …“ angeklickt.</summary>
    procedure LoadOlder;
  public
    /// <summary>Steuerung mit den Verbindungen AHooks.</summary>
    constructor Create(const AHooks: TAtlasIssueHistoryHooks);
    /// <summary>Neuen Inhalt AView des Fensters anbinden (Schalter, Ereignisse); nach dem Setzen der übrigen
    /// Ereignisse rufen.</summary>
    procedure Wire(AView: IAtlasIssueView);
    /// <summary>Issue AKey beim Tracker ATarget wird gezeigt: bei sichtbarem Reiter gleich fragen. Dasselbe Issue
    /// noch einmal fragt nur, wenn der Verlauf fehlt.</summary>
    procedure Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Reiter gewählt: fragen, wenn der Verlauf fehlt oder veraltet ist, sonst zeigen.</summary>
    procedure Shown;
    /// <summary>„Aktualisieren“ bzw. Issue geändert: neu fragen, bei verdecktem Reiter beim nächsten Zeigen.</summary>
    procedure Refresh;
    /// <summary>„Abbrechen“ bzw. Fenster geschlossen. Der Reiter folgt mit der Antwort, denn das Fenster kann gerade
    /// verschwinden.</summary>
    procedure Cancel;
    /// <summary>Das Fenster ist wieder zu sehen: Fehlt dem sichtbaren Reiter der Verlauf, weil das Verstecken die
    /// Abfrage abgebrochen hat, lädt er ohne Klick.</summary>
    procedure CatchUp;
    /// <summary>Anhalten: laufende Abfrage abbrechen, Verbindungen lösen; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>issues.preview.history an?</summary>
    class function Active: Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.DevelopmentPlan,
  Atlas.IDE.Tracker.Issues.Internals.HistoryText,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

/// <summary>AFirst und ASecond sind dieselbe Änderung (der Tracker liefert keine Kennung).</summary>
function SameActivity(const AFirst, ASecond: TAtlasIssueActivity): Boolean;
const
  cSeparator = #10;
begin
  Result := (AFirst.Time = ASecond.Time) and (AFirst.Kind = ASecond.Kind) and (AFirst.Field = ASecond.Field) and
    (AFirst.Author.Login = ASecond.Author.Login) and
    (string.Join(cSeparator, AFirst.Added) = string.Join(cSeparator, ASecond.Added)) and
    (string.Join(cSeparator, AFirst.Removed) = string.Join(cSeparator, ASecond.Removed));
end;

/// <summary>Steht AItem schon in AItems?</summary>
function Contains(const AItems: TArray<TAtlasIssueActivity>; const AItem: TAtlasIssueActivity): Boolean;
var
  mItem: TAtlasIssueActivity;
begin
  Result := False;
  for mItem in AItems do
  begin
    Result := Result or SameActivity(mItem, AItem);
  end;
end;

/// <summary>Grund zu AOutcome für das Issue AKey, mit der Meldung des Trackers.</summary>
function ReasonOf(const AOutcome: TAtlasTrackerWriteResult; const AKey: string): string;
begin
  if AOutcome.Error = TAtlasCiFetchError.Cancelled then
  begin
    Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.Cancelled);
  end
  else
  begin
    Result := TAtlasIssueMessages.FetchError(AOutcome.Error, AKey);
  end;
  if AOutcome.Message <> '' then
  begin
    Result := TAtlasWorkflowMessages.Fmt(TAtlasWorkflowMessageId.TrackerWriteReason, [Result, AOutcome.Message]);
  end;
end;

/// <summary>Ergebnis einer Abfrage fürs Protokoll, ohne Kennung und Inhalt.</summary>
procedure LogOutcome(const AOutcome: TAtlasTrackerWriteResult);
const
  cDone = 'Issue-Verlauf: gelesen'; // german-ok: Protokoll
  cNotDone = 'Issue-Verlauf: nicht gelesen (%s)'; // german-ok: Protokoll
begin
  if AOutcome.Succeeded then
  begin
    TAtlasGuard.Log(cDone);
  end
  else
  begin
    TAtlasGuard.Log(Format(cNotDone, [TAtlasCiBuild.ErrorKey(AOutcome.Error)]));
  end;
end;

{ TAtlasIdeIssueHistory }

constructor TAtlasIdeIssueHistory.Create(const AHooks: TAtlasIssueHistoryHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

class function TAtlasIdeIssueHistory.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesPreviewHistory;
end;

function TAtlasIdeIssueHistory.View: IAtlasIssueHistoryView;
var
  mView: IAtlasIssueView;
begin
  Result := nil;
  mView := FHooks.View();
  if mView <> nil then
  begin
    Result := mView.Parts.History;
  end;
end;

function TAtlasIdeIssueHistory.Visible: Boolean;
var
  mView: IAtlasIssueView;
begin
  mView := FHooks.View();
  Result := (mView <> nil) and (mView.ActiveTab = TAtlasIssueTab.History);
end;

function TAtlasIdeIssueHistory.Offered: Boolean;
begin
  Result := Active;
  if Result and FHasCurrent then
  begin
    Result := FHooks.Connect(FTarget).History <> nil;
  end;
end;

function TAtlasIdeIssueHistory.Rows: TArray<TAtlasIssueActivityRow>;
begin
  Result := TAtlasIssueHistoryText.Rows(FPage.Items, FOnlyFields);
end;

function TAtlasIdeIssueHistory.NoteFor(AHasRows: Boolean): string;
begin
  Result := FReason;
  if Result <> '' then
  begin
    Exit;
  end;
  if FPage.Truncated then
  begin
    Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.Truncated);
  end
  else if not AHasRows and (Length(FPage.Items) > 0) then
  begin
    Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId.NoFields);
  end;
end;

procedure TAtlasIdeIssueHistory.Show;
var
  mView: IAtlasIssueHistoryView;
  mShown: TAtlasIssueHistoryShown;
  mHasRows: Boolean;
begin
  mView := View;
  if mView = nil then
  begin
    Exit;
  end;
  mShown := Default(TAtlasIssueHistoryShown);
  mShown.Rows := Rows;
  mHasRows := Length(mShown.Rows) > 0;
  if FRun = TRun.Newest then
  begin
    mView.ShowLoading;
  end
  else if not FLoaded then
  begin
    mView.ShowNote(FReason);
  end
  else
  begin
    mShown.OnlyFields := FOnlyFields;
    mShown.HasOlder := FPage.Cursor <> '';
    mShown.Loading := FRun = TRun.Older;
    mShown.Now := FHooks.Now();
    if mHasRows or not mShown.Loading then
    begin
      // Ohne Zeile sucht Atlas noch in älteren Seiten; erst danach steht fest, dass es keine gibt.
      mShown.Note := NoteFor(mHasRows);
    end;
    mView.ShowHistory(mShown);
  end;
end;

procedure TAtlasIdeIssueHistory.Abandon;
begin
  TAtlasCiCancels.Cancel(FCancel);
  FCancel := nil;
  FRun := TRun.None;
  Inc(FGeneration);
end;

procedure TAtlasIdeIssueHistory.Load(ARun: TRun);
var
  mSource: TAtlasIssueHistorySource;
begin
  if not Active then
  begin
    // Während das Issue gezeigt wird, abgeschaltet: Der Stand bleibt, gefragt wird nicht mehr.
    Show;
    Exit;
  end;
  FReason := '';
  mSource := FHooks.Connect(FTarget);
  if (mSource.History = nil) or (mSource.Transport = nil) then
  begin
    FReason := TAtlasIssueMessages.FetchError(TAtlasIssueDevelopmentPlan.Unreachable(mSource.History <> nil,
      mSource.Transport <> nil), FKey);
    Show;
    Exit;
  end;
  FRun := ARun;
  FCancelled := False;
  Show;
  Ask(mSource);
end;

procedure TAtlasIdeIssueHistory.Ask(const ASource: TAtlasIssueHistorySource);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueHistory;
  mHistory: IAtlasTrackerHistory;
  mCall: TAtlasTrackerCall;
  mKey, mCursor: string;
  mGeneration: Integer;
  mAnswer: TAnswer;
begin
  mKeep := Self;
  mOwner := Self;
  mHistory := ASource.History;
  mCall := TAtlasTrackerCall.Create(FTarget, ASource.Transport, cTimeoutMs);
  mKey := FKey;
  mCursor := '';
  if FRun = TRun.Older then
  begin
    mCursor := FPage.Cursor;
  end;
  Inc(FGeneration);
  mGeneration := FGeneration;
  // Bricht die Abfrage mit einer Ausnahme ab, fängt sie der Hintergrund: Dann gilt sie wie ohne Netz.
  mAnswer := Default(TAnswer);
  mAnswer.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  if not Supports(ASource.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  if not FHooks.Run(
    procedure
    begin
      mAnswer.Outcome := mHistory.ReadHistory(mCall, mKey, mCursor, mAnswer.Page);
    end,
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Arrived(mGeneration, mAnswer);
      end;
    end) then
  begin
    // Nichts gestartet: Der nächste Klick auf den Reiter versucht es wieder.
    Abandon;
    Show;
  end;
end;

procedure TAtlasIdeIssueHistory.Arrived(AGeneration: Integer; const AAnswer: TAnswer);
var
  mRun: TRun;
begin
  if FStopped or (AGeneration <> FGeneration) then
  begin
    Exit;
  end;
  mRun := FRun;
  FRun := TRun.None;
  FCancel := nil;
  LogOutcome(AAnswer.Outcome);
  if AAnswer.Outcome.Succeeded then
  begin
    Take(mRun, AAnswer.Page);
  end
  else if (mRun = TRun.Newest) or (AAnswer.Outcome.Error <> TAtlasCiFetchError.Cancelled) then
  begin
    // Eine abgebrochene ältere Seite braucht keinen Hinweis: Zeilen und „Ältere …“ stehen wieder da.
    FReason := ReasonOf(AAnswer.Outcome, FKey);
  end;
  if AAnswer.Outcome.Succeeded then
  begin
    Proceed;
  end
  else
  begin
    Show;
  end;
end;

procedure TAtlasIdeIssueHistory.Take(ARun: TRun; const APage: TAtlasIssueActivityPage);
var
  mItems: TArray<TAtlasIssueActivity>;
  mItem: TAtlasIssueActivity;
  mCount: Integer;
begin
  if ARun = TRun.Newest then
  begin
    FPage := APage;
    FLoaded := True;
    FNeeded := False;
    Exit;
  end;
  // Kamen inzwischen neue Einträge dazu, beginnt die Seite mit solchen, die schon dastehen.
  mItems := Copy(FPage.Items);
  mCount := Length(mItems);
  SetLength(mItems, mCount + Length(APage.Items));
  for mItem in APage.Items do
  begin
    if not Contains(FPage.Items, mItem) then
    begin
      mItems[mCount] := mItem;
      Inc(mCount);
    end;
  end;
  SetLength(mItems, mCount);
  FPage.Items := mItems;
  FPage.Cursor := APage.Cursor;
  FPage.Truncated := FPage.Truncated or APage.Truncated;
end;

procedure TAtlasIdeIssueHistory.Proceed;
begin
  if (FRun = TRun.None) and FOnlyFields and (FPage.Cursor <> '') and (FAutoPages < cMaxAutoPages) and
    (Length(Rows) = 0) then
  begin
    Inc(FAutoPages);
    Load(TRun.Older);
  end
  else
  begin
    Show;
  end;
end;

procedure TAtlasIdeIssueHistory.ChooseFilter(AOnlyFields: Boolean);
begin
  if FStopped then
  begin
    Exit;
  end;
  FOnlyFields := AOnlyFields;
  FAutoPages := 0;
  Proceed;
end;

procedure TAtlasIdeIssueHistory.LoadOlder;
begin
  if not FStopped and (FRun = TRun.None) and (FPage.Cursor <> '') then
  begin
    FAutoPages := 0;
    Load(TRun.Older);
  end;
end;

/// <summary>Wünsche des Reiters; jeder erreicht AOwner nur, solange AKeep ihn hält.</summary>
function HistoryEvents(AOwner: TAtlasIdeIssueHistory; const AKeep: IInterface): TAtlasIssueHistoryEvents;
begin
  Result := Default(TAtlasIssueHistoryEvents);
  Result.Filter :=
    procedure(AOnlyFields: Boolean)
    begin
      if AKeep <> nil then
      begin
        AOwner.ChooseFilter(AOnlyFields);
      end;
    end;
  Result.Older :=
    procedure
    begin
      if AKeep <> nil then
      begin
        AOwner.LoadOlder;
      end;
    end;
end;

procedure TAtlasIdeIssueHistory.Wire(AView: IAtlasIssueView);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueHistory;
  mEvents: TAtlasIssueViewEvents;
  mHistory: IAtlasIssueHistoryView;
begin
  if FStopped then
  begin
    Exit;
  end;
  mKeep := Self;
  mOwner := Self;
  AView.SetFlag(TAtlasIssueFlag.History, Offered);
  mEvents := AView.Events;
  mEvents.HistoryShown :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Shown;
      end;
    end;
  AView.Events := mEvents;
  mHistory := AView.Parts.History;
  if mHistory <> nil then
  begin
    mHistory.Events := HistoryEvents(Self, mKeep);
  end;
end;

procedure TAtlasIdeIssueHistory.Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mView: IAtlasIssueView;
begin
  if FStopped then
  begin
    Exit;
  end;
  if not TAtlasIssueDevelopmentPlan.SameIssue(FHasCurrent, FTarget, FKey, ATarget, AKey) then
  begin
    Abandon;
    FTarget := ATarget;
    FKey := AKey;
    FHasCurrent := True;
    FPage := Default(TAtlasIssueActivityPage);
    FLoaded := False;
    FNeeded := True;
    FReason := '';
    mView := FHooks.View();
    if mView <> nil then
    begin
      // Schalter erst beim nächsten Issue: Der Reiter verschwindet nicht unter der Maus.
      mView.SetFlag(TAtlasIssueFlag.History, Offered);
    end;
  end;
  if Visible then
  begin
    Shown;
  end;
end;

procedure TAtlasIdeIssueHistory.Shown;
begin
  if FStopped or not FHasCurrent then
  begin
    Exit;
  end;
  if FNeeded and (FRun = TRun.None) then
  begin
    FAutoPages := 0;
    Load(TRun.Newest);
  end
  else
  begin
    Show;
  end;
end;

procedure TAtlasIdeIssueHistory.Refresh;
begin
  if FStopped or not FHasCurrent then
  begin
    Exit;
  end;
  Abandon;
  FNeeded := True;
  if Visible then
  begin
    Shown;
  end;
end;

procedure TAtlasIdeIssueHistory.Cancel;
begin
  // Auch von selbst kommt danach keine Seite mehr.
  FAutoPages := cMaxAutoPages;
  FCancelled := True;
  TAtlasCiCancels.Cancel(FCancel);
end;

procedure TAtlasIdeIssueHistory.CatchUp;
begin
  if FStopped or not FNeeded or not Visible then
  begin
    Exit;
  end;
  if FCancelled then
  begin
    // Die Antwort der abgebrochenen Abfrage kann noch kommen; sie stünde sonst als „abgebrochen“ da.
    Abandon;
  end;
  Shown;
end;

procedure TAtlasIdeIssueHistory.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  Abandon;
  FHooks := Default(TAtlasIssueHistoryHooks);
end;

end.
