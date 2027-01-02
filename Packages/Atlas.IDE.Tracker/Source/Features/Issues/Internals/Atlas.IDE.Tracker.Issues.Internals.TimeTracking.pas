/// <summary>Zeit je Issue in der IDE erfassen, nur mit issues.timeTracking.</summary>
/// <remarks>
/// Zeit je Issue erfassen (#1267), nur mit issues.timeTracking (Vorgabe aus:
/// weder Anzeige noch Datei noch Dialog).
/// - Uhr (TAtlasTimeClock) für das aktuelle Issue aus „Meine Issues“
///   (SetIssue): Alle cTickMs zählt eine Eingabe in der IDE (GetLastInputInfo,
///   solange die IDE vorn ist) und ein laufender Debugger-Prozess als aktiv;
///   Leerlauf über issues.idleMinutes hält die Uhr an.
/// - Jede Minute, beim Wechsel und beim Beenden in die Datei
///   %LOCALAPPDATA%\Atlas\time.json (TAtlasTimeStore, Sperrdatei; mehrere
///   IDE-Instanzen zählen nicht doppelt). Scheitert das Schreiben, bleiben die
///   Spannen im Speicher und gehen beim nächsten Mal mit.
/// - Zeit für das Statusfeld (OnStatus): Kennung, „1:25“ bzw. „1:25 (Pause)“,
///   Hinweis und die Einträge des Menüs (Pause/Weiter, Zurücksetzen, Zeit
///   korrigieren, Jetzt buchen, Offene Zeitbuchungen); das Feld zeigt
///   Atlas.IDE.Tracker.Issues.Internals.IssueState zusammen mit dem Zustand (#2124).
/// - Buchen anbieten: beim Beenden (Ended) und beim Wechsel auf ein anderes
///   Issue (beim nächsten Takt); den Dialog zeigt Atlas.IDE.Tracker.Issues.Internals.TimeBooking.
/// - Takt, Zustand der IDE und Rückfragen über IAtlasTrackerViews (Host, Prompts).
/// - {time} für den Beenden-Dialog (#1266) über TimeText, die Zeit im Dialog
///   selbst (#2123) über Seconds und Booked.
/// Protokoll anonym: nie Kennung, Adresse oder Beschreibung.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TimeTracking;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Internals.TimeClock,
  Atlas.IDE.Tracker.Issues.Internals.TimeStore,
  Atlas.IDE.Tracker.Issues.Internals.TimeBooking,
  Atlas.IDE.Tracker.Issues.Internals.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type

  /// <summary>Erfasste Zeit des aktuellen Issues fürs Statusfeld (#2124); Key '' = keine Anzeige.</summary>
  TAtlasIdeTimeField = record
    Key: string;
    /// <summary>„1:25“ bzw. „1:25 (Pause)“.</summary>
    Clock: string;
    Hint: string;
    /// <summary>Einträge der Uhr fürs Menü am Feld (Pause, Zurücksetzen, Korrigieren, Buchen, Offene
    /// Zeitbuchungen); nil = keine.</summary>
    Menu: TFunc<TAtlasTrackerMenuEntries>;
    /// <summary>Feld ohne Inhalt: nichts anzeigen.</summary>
    class function None: TAtlasIdeTimeField; static;
  end;

  /// <summary>Zeit fürs Statusfeld geändert.</summary>
  TAtlasIdeTimeChanged = reference to procedure(const AField: TAtlasIdeTimeField);
  TAtlasIdeTrackerTime = class(TInterfacedObject)
  public const
    cTickMs = 5000;
  private
    FReport: TProc<string>;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FStatus: TAtlasIdeTimeChanged;
    FClock: TAtlasTimeClock;
    FStore: TAtlasTimeStore;
    FBooking: TAtlasIdeTimeBooking;
    FBookingRef: IInterface;
    FTicker: IInterface;
    FTicks: Integer;
    FLastInput: Cardinal;
    FOfferNext: TAtlasTimeIssue;
    // Kennung, deren Zeit der Beenden-Dialog gebucht hat (#2123): Ended bietet dann nichts mehr an.
    FBookedOnEnd: string;
    FStatusShown: Boolean;
    FStopped: Boolean;
    /// <summary>Takt: Aktivität erkennen und das Statusfeld nachführen.</summary>
    procedure Tick;
    /// <summary>Aktivität erkennen: Debugger-Lauf oder neue Eingabe bei IDE vorn.</summary>
    procedure Detect;
    /// <summary>Statusfeld mit der Zeit des aktuellen Issues nachführen.</summary>
    procedure UpdateStatus;
    /// <summary>Statusfeld ausblenden.</summary>
    procedure HideStatus;
    /// <summary>Einträge der Uhr (das Menü zeigt das Statusfeld).</summary>
    function MenuEntries: TAtlasTrackerMenuEntries;
    /// <summary>Eintrag des Menüs am Feld (Nummer TTimeMenu).</summary>
    procedure MenuRun(AEntry: Integer);
    /// <summary>„Zurücksetzen“ nach Rückfrage: Zeit des aktuellen Issues verwerfen.</summary>
    procedure ResetTime;
    /// <summary>„Korrigieren“: Zeit des aktuellen Issues von Hand setzen.</summary>
    procedure CorrectTime;
    /// <summary>time.json ließ sich nicht schreiben (erstes Mal nach einem Erfolg).</summary>
    procedure FileFailed;
  public
    /// <summary>ASync: Buchen im Hintergrund; AProvider: Anbieter zum Namen; ARights: Rechte im Tracker (darf nil
    /// sein); AReport: Zeile in die Meldungsansicht; APath: time.json. AEnvironment: Fenster, Dateizugriff und
    /// Shell.</summary>
    constructor Create(ASync: TAtlasIdeTrackerSync; const AProvider: TAtlasTrackerProviderHook;
      const ARights: IAtlasTrackerRights; const AReport: TProc<string>; const APath: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Takt anmelden.</summary>
    procedure Start;
    /// <summary>Letzte Zeit schreiben, Takt und Feld abmelden; danach wirkungslos (beim Entladen).</summary>
    procedure Stop;
    /// <summary>issues.timeTracking an?</summary>
    class function Active: Boolean; static;
    /// <summary>Das aktuelle Issue (TAtlasTimeIssue.None = keins). Ein Wechsel auf ein anderes Issue bietet das
    /// Buchen des bisherigen an.</summary>
    procedure SetIssue(const AIssue: TAtlasTimeIssue);
    /// <summary>AIssue wurde beendet: Zeit schreiben und mit AOffer das Buchen anbieten (Beschreibung aus den
    /// Commits von ABranch gegen ABase im Ordner AFolder); ohne AOffer (#2135, „nicht geplant“, „Duplikat“) nur die
    /// Uhr anhalten.</summary>
    procedure Ended(const AIssue: TAtlasTimeIssue; const AFolder, ABranch, ABase: string; AOffer: Boolean);
    /// <summary>Befehl „Offene Zeitbuchungen …“; der Reiter „Diese Woche“ zeigt die Buchungen bei ATarget.</summary>
    procedure ShowOpen(const ATarget: TAtlasTrackerTarget);
    /// <summary>Rechte im Tracker gelesen (#2437): offenen Buchungsdialog nachführen.</summary>
    procedure RightsChanged;
    /// <summary>Erfasste Zeit des aktuellen Issues AKey in Sekunden (#2123); 0 ohne Zeiterfassung oder wenn AKey
    /// nicht das aktuelle ist.</summary>
    function Seconds(const AKey: string): Int64;
    /// <summary>{time} für AKey (#1266): erfasste Zeit des aktuellen Issues, gerundet; '' ohne Zeiterfassung.
    /// </summary>
    function TimeText(const AKey: string): string;
    /// <summary>Der Beenden-Dialog hat ASeconds der Zeit von AKey gebucht (#2123): genau diese Zeit abziehen; das
    /// folgende Ended bietet nichts mehr an.</summary>
    procedure Booked(const AKey: string; ASeconds: Int64);
    /// <summary>Meldet geänderten Inhalt des Statusfelds.</summary>
    property OnStatus: TAtlasIdeTimeChanged read FStatus write FStatus;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TimePlan,
  Atlas.Plugin.Diagnostics.UserIdle,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.Text.Durations;

type
{$SCOPEDENUMS ON}
  /// <summary>Einträge des Menüs am Feld (Tag der Menüeinträge).</summary>
  TTimeMenu = (Pause, Reset, Correct, Book, Open);
{$SCOPEDENUMS OFF}

{ TAtlasIdeTrackerTime }

constructor TAtlasIdeTrackerTime.Create(ASync: TAtlasIdeTrackerSync; const AProvider: TAtlasTrackerProviderHook;
  const ARights: IAtlasTrackerRights; const AReport: TProc<string>; const APath: string;
  const AEnvironment: IAtlasTrackerEnvironment);
var
  mOwner: TAtlasIdeTrackerTime;
  mHooks: TAtlasTimeBookingHooks;
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FReport := AReport;
  FOfferNext := TAtlasTimeIssue.None;
  FClock := TAtlasTimeClock.Create(
    function: TDateTime
    begin
      Result := Now;
    end, TAtlasTrackerIssuesSettings.Current.IssuesIdleMinutes);
  // Eigene Variable: Die anonymen Methoden halten nur das Objekt; Stop löst sie.
  mOwner := Self;
  FStore := TAtlasTimeStore.Create(APath, FClock,
    procedure
    begin
      mOwner.FileFailed;
    end, AEnvironment.Files);
  mHooks.Provider := AProvider;
  mHooks.Rights := ARights;
  mHooks.Report := AReport;
  mHooks.Settled :=
    procedure
    begin
      mOwner.UpdateStatus;
    end;
  FBooking := TAtlasIdeTimeBooking.Create(ASync, mHooks, FStore, AEnvironment);
  FBookingRef := FBooking;
end;

destructor TAtlasIdeTrackerTime.Destroy;
begin
  Stop;
  FBooking := nil;
  FBookingRef := nil;
  FStore.Free;
  FClock.Free;
  inherited;
end;

procedure TAtlasIdeTrackerTime.FileFailed;
begin
  TAtlasGuard.Log('Zeiterfassung: time.json nicht geschrieben (gesperrt oder unlesbar)');
  if Assigned(FReport) then
  begin
    FReport(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeFileFailed, [FStore.Path]));
  end;
end;

procedure TAtlasIdeTrackerTime.Tick;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mOffer: TAtlasTimeIssue;
    begin
      if FStopped then
      begin
        Exit;
      end;
      if not Active then
      begin
        // Abgeschaltet: Was schon gezählt ist, kommt noch in die Datei; danach nichts mehr.
        if not FClock.Issue.IsEmpty then
        begin
          FClock.SetIssue(TAtlasTimeIssue.None);
          FStore.Flush;
        end;
        FOfferNext := TAtlasTimeIssue.None;
        HideStatus;
        Exit;
      end;
      FClock.SetIdleMinutes(TAtlasTrackerIssuesSettings.Current.IssuesIdleMinutes);
      Detect;
      FClock.Tick;
      Inc(FTicks);
      if TAtlasTimePlan.SavesOnTick(FTicks) then
      begin
        FStore.Flush;
      end;
      UpdateStatus;
      // Wechsel auf ein anderes Issue: das bisherige zum Buchen anbieten (nicht mitten im SetIssue des Aufrufers).
      if not FOfferNext.IsEmpty and not FBooking.Offering then
      begin
        mOffer := FOfferNext;
        FOfferNext := TAtlasTimeIssue.None;
        FBooking.Suggest(mOffer, '', '', '');
      end;
    end);
end;

procedure TAtlasIdeTrackerTime.Detect;
var
  mInput: Cardinal;
  mAge: Cardinal;
  mKnown: Boolean;
  mStep: TAtlasTimeInput;
begin
  if FClock.Issue.IsEmpty then
  begin
    Exit;
  end;
  // Debugger-Lauf zählt als aktiv, auch wenn das Programm vorn ist.
  if FEnvironment.Views.Host.DebuggerRunning then
  begin
    FClock.Activity;
  end;
  // Nur Eingaben in der IDE: Sie muss vorn sein.
  mKnown := TAtlasUserIdle.LastInput(mInput);
  mStep := TAtlasTimePlan.InputOf(mKnown, mInput, FLastInput, FEnvironment.Views.Host.AppActive);
  if mStep = TAtlasTimeInput.Same then
  begin
    Exit;
  end;
  FLastInput := mInput;
  if mStep = TAtlasTimeInput.Ide then
  begin
    mAge := TAtlasUserIdle.Since(mInput);
    FClock.Activity(TAtlasTimePlan.InputAt(Now, mAge));
  end;
end;

procedure TAtlasIdeTrackerTime.UpdateStatus;
var
  mTotal: Int64;
  mField: TAtlasIdeTimeField;
  mOwner: TAtlasIdeTrackerTime;
begin
  if FStopped or not Active or FClock.Issue.IsEmpty or not Assigned(FStatus) then
  begin
    HideStatus;
    Exit;
  end;
  mTotal := FStore.CurrentTotal;
  mField := TAtlasIdeTimeField.None;
  mField.Key := FClock.Issue.Key;
  mField.Clock := TTextDurations.ClockText(mTotal);
  if FClock.Paused then
  begin
    mField.Clock := TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeStatusPaused, [mField.Clock]);
  end;
  mField.Hint := TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeStatusHint, [FClock.Issue.Key,
    TTextDurations.DurationText(TTextDurations.Minutes(mTotal, 1))]);
  mOwner := Self;
  mField.Menu :=
    function: TAtlasTrackerMenuEntries
    begin
      Result := nil;
      if not mOwner.FStopped then
      begin
        Result := mOwner.MenuEntries;
      end;
    end;
  FStatus(mField);
  FStatusShown := True;
end;

procedure TAtlasIdeTrackerTime.HideStatus;
begin
  if FStatusShown and Assigned(FStatus) then
  begin
    FStatus(TAtlasIdeTimeField.None);
  end;
  FStatusShown := False;
end;

/// <summary>Klick auf den Eintrag AEntry der Uhr AOwner (eigene Routine: hält nur Objekt und Nummer).</summary>
function MenuClickOf(AOwner: TAtlasIdeTrackerTime; AEntry: Integer): TProc;
begin
  Result :=
    procedure
    begin
      AOwner.MenuRun(AEntry);
    end;
end;

function TAtlasIdeTrackerTime.MenuEntries: TAtlasTrackerMenuEntries;
var
  mEntries: TAtlasTrackerMenuEntries;

  procedure Add(AText: TAtlasTimeMessageId; AEntry: TTimeMenu);
  begin
    SetLength(mEntries, Length(mEntries) + 1);
    mEntries[High(mEntries)] := TAtlasTrackerMenuEntry.Make(TAtlasTimeMessages.Text(AText),
      MenuClickOf(Self, Ord(AEntry)));
  end;

begin
  mEntries := nil;
  if FClock.Paused then
  begin
    Add(TAtlasTimeMessageId.TimeMenuResume, TTimeMenu.Pause);
  end
  else
  begin
    Add(TAtlasTimeMessageId.TimeMenuPause, TTimeMenu.Pause);
  end;
  Add(TAtlasTimeMessageId.TimeMenuReset, TTimeMenu.Reset);
  Add(TAtlasTimeMessageId.TimeMenuCorrect, TTimeMenu.Correct);
  Add(TAtlasTimeMessageId.TimeMenuBook, TTimeMenu.Book);
  Add(TAtlasTimeMessageId.TimeMenuOpen, TTimeMenu.Open);
  Result := mEntries;
end;

procedure TAtlasIdeTrackerTime.MenuRun(AEntry: Integer);
begin
  if FStopped then
  begin
    Exit;
  end;
  case TTimeMenu(AEntry) of
    TTimeMenu.Pause:
      begin
        if FClock.Paused then
        begin
          FClock.Resume;
        end
        else
        begin
          FClock.Pause;
        end;
        UpdateStatus;
      end;
    TTimeMenu.Reset:
      ResetTime;
    TTimeMenu.Correct:
      CorrectTime;
    TTimeMenu.Book:
      if not FClock.Issue.IsEmpty then
      begin
        FBooking.Offer(FClock.Issue, '', '', '');
      end;
    TTimeMenu.Open:
      ShowOpen(TAtlasTimePlan.TargetOf(FClock.Issue));
  end;
end;

procedure TAtlasIdeTrackerTime.ResetTime;
var
  mIssue: TAtlasTimeIssue;
  mTotal: Int64;
begin
  if FStopped or FClock.Issue.IsEmpty then
  begin
    Exit;
  end;
  mIssue := FClock.Issue;
  FStore.Flush;
  mTotal := FStore.CurrentTotal;
  if not FEnvironment.Views.Prompts.Confirm(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeResetConfirm,
    [mIssue.Key, TTextDurations.DurationText(TTextDurations.Minutes(mTotal, 1))])) then
  begin
    Exit;
  end;
  // Genau die gezeigte Zeit abziehen; was währenddessen dazukam, schreibt Subtract vorher und bleibt.
  FStore.Subtract(mIssue, mTotal);
  UpdateStatus;
end;

procedure TAtlasIdeTrackerTime.CorrectTime;
var
  mIssue: TAtlasTimeIssue;
  mText: string;
  mMinutes: Integer;
begin
  if FStopped or FClock.Issue.IsEmpty then
  begin
    Exit;
  end;
  mIssue := FClock.Issue;
  FStore.Flush;
  mText := TTextDurations.ClockText(FStore.CurrentTotal);
  if not FEnvironment.Views.Prompts.AskText(TAtlasTimeMessages.Text(TAtlasTimeMessageId.TimeCorrectCaption),
    TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeCorrectPrompt, [mIssue.Key]), mText) then
  begin
    Exit;
  end;
  // 0 ist erlaubt (wie Zurücksetzen ohne Rückfrage); sonst muss die Dauer lesbar sein.
  if not TAtlasTimePlan.CorrectedMinutes(mText, mMinutes) then
  begin
    FEnvironment.Views.Prompts.Warn(TAtlasTimeMessages.Fmt(TAtlasTimeMessageId.TimeCorrectInvalid, [mText]));
    Exit;
  end;
  FClock.Discard;
  FStore.SetTotal(mIssue, Int64(mMinutes) * 60, Now);
  UpdateStatus;
end;

{ TAtlasIdeTimeField }

class function TAtlasIdeTimeField.None: TAtlasIdeTimeField;
begin
  Result := Default(TAtlasIdeTimeField);
end;

procedure TAtlasIdeTrackerTime.Start;
var
  mOwner: TAtlasIdeTrackerTime;
begin
  if FStopped or (FTicker <> nil) then
  begin
    Exit;
  end;
  // Eigene Variable: Der Takt hält nur das Objekt; Stop gibt ihn frei.
  mOwner := Self;
  FTicker := FEnvironment.Views.Host.StartTicker(cTickMs,
    procedure
    begin
      mOwner.Tick;
    end);
end;

procedure TAtlasIdeTrackerTime.Stop;
begin
  if FStopped then
  begin
    Exit;
  end;
  FStopped := True;
  FTicker := nil;
  // Zeit bis zur letzten Eingabe sichern; ohne Zeiterfassung gibt es nichts.
  if Active then
  begin
    FClock.SetIssue(TAtlasTimeIssue.None);
    FStore.Flush;
  end;
  HideStatus;
  FBooking.Stop;
  FStore.Detach;
  FReport := nil;
  FStatus := nil;
end;

class function TAtlasIdeTrackerTime.Active: Boolean;
begin
  Result := TAtlasIdeTimeBooking.Active;
end;

procedure TAtlasIdeTrackerTime.SetIssue(const AIssue: TAtlasTimeIssue);
var
  mOld: TAtlasTimeIssue;
begin
  if FStopped or not Active or FClock.Issue.Same(AIssue) then
  begin
    Exit;
  end;
  mOld := FClock.Issue;
  // Die offene Spanne gehört dem bisherigen Issue; danach die Summe des neuen.
  FClock.SetIssue(AIssue);
  FStore.Flush;
  FStore.Select(AIssue);
  if TAtlasTimePlan.OffersOnSwitch(mOld, AIssue) then
  begin
    FOfferNext := mOld;
  end;
  UpdateStatus;
end;

procedure TAtlasIdeTrackerTime.Ended(const AIssue: TAtlasTimeIssue; const AFolder, ABranch, ABase: string;
  AOffer: Boolean);
begin
  if FStopped or not Active or AIssue.IsEmpty then
  begin
    Exit;
  end;
  if FClock.Issue.Same(AIssue) then
  begin
    FClock.SetIssue(TAtlasTimeIssue.None);
  end;
  FStore.Flush;
  UpdateStatus;
  // Schon im Beenden-Dialog gebucht: Was seitdem dazukam, bleibt für „Offene Zeitbuchungen …“.
  case TAtlasTimePlan.EndStep(AIssue.Key, FBookedOnEnd, AOffer) of
    TAtlasTimeEndStep.BookedOnEnd:
      FBookedOnEnd := '';
    TAtlasTimeEndStep.Offer:
      FBooking.Suggest(AIssue, AFolder, ABranch, ABase);
  end;
end;

procedure TAtlasIdeTrackerTime.ShowOpen(const ATarget: TAtlasTrackerTarget);
begin
  if not FStopped then
  begin
    FBooking.ShowOpen(ATarget);
  end;
end;

procedure TAtlasIdeTrackerTime.RightsChanged;
begin
  FBooking.RightsChanged;
end;

function TAtlasIdeTrackerTime.Seconds(const AKey: string): Int64;
begin
  Result := 0;
  if FStopped or not Active or not TAtlasTimePlan.IsCurrent(FClock.Issue, AKey) then
  begin
    Exit;
  end;
  Result := FStore.CurrentTotal;
end;

function TAtlasIdeTrackerTime.TimeText(const AKey: string): string;
begin
  Result := TTextDurations.DurationText(TTextDurations.Minutes(Seconds(AKey),
    TAtlasTrackerIssuesSettings.Current.IssuesTimeRounding));
end;

procedure TAtlasIdeTrackerTime.Booked(const AKey: string; ASeconds: Int64);
begin
  if FStopped or not TAtlasTimePlan.IsCurrent(FClock.Issue, AKey) then
  begin
    Exit;
  end;
  // Erst die offene Spanne schreiben, dann genau die gezeigte Zeit abziehen.
  FStore.Flush;
  FStore.Subtract(FClock.Issue, ASeconds);
  UpdateStatus;
  FBookedOnEnd := AKey;
end;

end.
