/// <summary>Erinnerungen an persönliche Notizen, Ablauf ohne VCL und OTA: prüfen, fällige merken und einmal
/// melden.</summary>
/// <remarks>
/// Erinnerungen an persönliche Notizen (#2553), Ablauf ohne VCL und Open Tools API: prüft die Erinnerungen eines
/// Notizbuchs (beim ersten Öffnen einer Datei des Projekts, danach höchstens stündlich, aus der Liste sofort), merkt
/// fällige Notizen (Due) und meldet jede einmal in der Benachrichtigungszentrale (Quelle „Notizen“) mit „Zur Stelle“,
/// „Morgen erinnern“, „In einer Woche erinnern“ und „Erinnerung entfernen“.
/// Den Zustand eines Issues fragt die Shell beim Tracker (aus dessen Zwischenspeicher), ob ein Branch gemergt ist, im
/// Hintergrund bei der Versionsverwaltung; das Ergebnis gilt eine Stunde und löst eine neue Prüfung des Projekts aus.
/// Fehlt ein Modul, bleibt die Bedingung offen.
/// Nach Release erreicht nichts mehr das Modul (Regel 3): Aktionen und späte Antworten der Versionsverwaltung prüfen
/// die Generation; beim Abmelden nimmt Base die Aktionen ohnehin aus der Zentrale. Nur im Hauptthread verwenden.
/// </remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteReminderService;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore;

type
  /// <summary>Was die Meldungen und späten Antworten beim Notizdienst auslösen; Kennungen sind Projekt und Notiz.
  /// </summary>
  TAtlasNoteReminderHooks = record
    GoToNote: TProc<string, string>;
    Snooze: TProc<string, string, Integer>;
    Clear: TProc<string, string>;
    /// <summary>Neue Antwort der Versionsverwaltung: Projekt erneut prüfen.</summary>
    Changed: TProc<string>;
  end;

  /// <summary>Erinnerungen an Notizen (#2553), wie der Dienst der Notizen sie braucht.</summary>
  IAtlasNoteReminders = interface
    ['{F1AE18DD-6D76-488E-8E3B-77ED2ED342F9}']
    /// <summary>Startet die Erinnerungen mit den Diensten ABase und AHooks; ältere Rückrufe gelten danach nicht
    /// mehr.</summary>
    procedure Start(const ABase: TAtlasMarksBase; const AHooks: TAtlasNoteReminderHooks);
    /// <summary>Hält die Erinnerungen an und gibt Zwischenspeicher und Dienste frei.</summary>
    procedure Release;
    /// <summary>Erinnerungen von ABook prüfen: Due setzen und fällige, noch nicht gemeldete Notizen melden
    /// (Reminded). Ohne AForce höchstens einmal je cCheckEveryMinutes und Projekt. True, wenn etwas zu speichern ist
    /// (Reminded); False auch, wenn die Funktion aus ist.</summary>
    function Check(var ABook: TAtlasNoteBook; AForce: Boolean; ANowUtc: TDateTime): Boolean;
    /// <summary>Stand für den Notizdialog („Due: …“, „Waiting: …“); '' ohne Erinnerung.</summary>
    function StateText(const AProject: string; const ANote: TAtlasNote; ANowUtc: TDateTime): string;
  end;

  /// <summary>Erinnerungen an Notizen (#2553): prüfen, melden und Antworten der Versionsverwaltung merken.</summary>
  TAtlasIdeNoteReminders = class(TInterfacedObject, IAtlasNoteReminders)
  public const
    /// <summary>Höchstens so oft je Projekt prüfen bzw. so lange gilt eine Antwort der Versionsverwaltung.</summary>
    cCheckEveryMinutes = 60;
  private type
    TBranchState = record
      Check: TAtlasNoteCheckResult;
      AtUtc: TDateTime;
    end;
  private
    FBase: TAtlasMarksBase;
    FHooks: TAtlasNoteReminderHooks;
    FGeneration: Integer;
    FLastCheck: TDictionary<string, TDateTime>;
    FBranches: TDictionary<string, TBranchState>;
    FPending: TDictionary<string, Boolean>;
    /// <summary>Schlüssel eines Pfads: getrimmt, klein geschrieben, mit „\“ als Trenner.</summary>
    function Key(const AText: string): string;
    /// <summary>Stand der Bedingung „Branch ABranch gemergt“ für AProject aus dem Zwischenspeicher; fragt sonst im
    /// Hintergrund.</summary>
    function BranchCheck(const AProject, ABranch: string; ANowUtc: TDateTime): TAtlasNoteCheckResult;
    /// <summary>Meldet die fällige Notiz ANote in der Benachrichtigungszentrale mit Sprung, Aufschub und
    /// Entfernen.</summary>
    procedure Notify(const AProject: string; const ANote: TAtlasNote);
    /// <summary>Aktion einer Meldung: läuft nur, solange derselbe Start gilt.</summary>
    function GuardedAction(AGeneration: Integer; const ARun: TProc): TProc;
    /// <summary>Knopf „Zur Stelle“ der Meldung.</summary>
    function GoToAction(const AProject, AId: string): TProc;
    /// <summary>Knöpfe „Morgen“ und „In einer Woche“ der Meldung.</summary>
    function SnoozeAction(const AProject, AId: string; ADays: Integer): TProc;
    /// <summary>Knopf „Erinnerung entfernen“ der Meldung.</summary>
    function ClearAction(const AProject, AId: string): TProc;
  public
    /// <summary>Gibt die Zwischenspeicher frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Start(const ABase: TAtlasMarksBase; const AHooks: TAtlasNoteReminderHooks);
    /// <inheritdoc/>
    procedure Release;
    /// <summary>True zwischen Start und Release.</summary>
    function Running: Boolean;
    /// <summary>Stand der Erinnerung ARemind in AProject; fragt bei Bedarf die Versionsverwaltung an.</summary>
    function CheckOf(const AProject: string; const ARemind: TAtlasNoteRemind;
      ANowUtc: TDateTime): TAtlasNoteCheckResult;
    /// <inheritdoc/>
    function Check(var ABook: TAtlasNoteBook; AForce: Boolean; ANowUtc: TDateTime): Boolean;
    /// <inheritdoc/>
    function StateText(const AProject: string; const ANote: TAtlasNote; ANowUtc: TDateTime): string;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteRemind,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

{ TAtlasIdeNoteReminders }

function TAtlasIdeNoteReminders.Key(const AText: string): string;
begin
  Result := LowerCase(Trim(AText)).Replace('/', '\');
end;

destructor TAtlasIdeNoteReminders.Destroy;
begin
  Release;
  inherited Destroy;
end;

procedure TAtlasIdeNoteReminders.Start(const ABase: TAtlasMarksBase; const AHooks: TAtlasNoteReminderHooks);
begin
  FBase := ABase;
  FHooks := AHooks;
  Inc(FGeneration);
  if FLastCheck = nil then
  begin
    FLastCheck := TDictionary<string, TDateTime>.Create;
  end;
  if FBranches = nil then
  begin
    FBranches := TDictionary<string, TBranchState>.Create;
  end;
  if FPending = nil then
  begin
    FPending := TDictionary<string, Boolean>.Create;
  end;
end;

procedure TAtlasIdeNoteReminders.Release;
begin
  // Späte Antworten und Aktionen alter Meldungen laufen danach ins Leere.
  Inc(FGeneration);
  FBase := Default(TAtlasMarksBase);
  FHooks := Default(TAtlasNoteReminderHooks);
  FreeAndNil(FLastCheck);
  FreeAndNil(FBranches);
  FreeAndNil(FPending);
end;

function TAtlasIdeNoteReminders.Running: Boolean;
begin
  Result := FLastCheck <> nil;
end;

function TAtlasIdeNoteReminders.BranchCheck(const AProject, ABranch: string;
  ANowUtc: TDateTime): TAtlasNoteCheckResult;
var
  mKey: string;
  mState: TBranchState;
  mGeneration: Integer;
  mProject: string;
  mNowUtc: TDateTime;
  mKeep: IInterface;
begin
  mKey := Key(AProject) + '|' + Trim(ABranch);
  if FBranches.TryGetValue(mKey, mState) and (MinutesBetween(ANowUtc, mState.AtUtc) < cCheckEveryMinutes) then
  begin
    Result := mState.Check;
    Exit;
  end;
  if FPending.ContainsKey(mKey) then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown, '');
    Exit;
  end;
  // Der Rückruf kann das Abmelden überleben; er hält den Dienst fest und bleibt dann ohne Wirkung.
  mKeep := Self;
  mGeneration := FGeneration;
  mProject := AProject;
  // Zeitpunkt der Prüfung (Uhr des Aufrufers), mit dem auch das Alter verglichen wird.
  mNowUtc := ANowUtc;
  if not Assigned(FBase.BranchCheck) or not FBase.BranchCheck(AProject, Trim(ABranch),
    procedure(ACheck: TAtlasNoteCheckResult)
    var
      mDone: TBranchState;
    begin
      // Nach Release bzw. einem neuen Start gehört die Antwort niemandem mehr.
      if (mKeep = nil) or (mGeneration <> FGeneration) or not Running then
      begin
        Exit;
      end;
      FPending.Remove(mKey);
      mDone.Check := ACheck;
      mDone.AtUtc := mNowUtc;
      FBranches.AddOrSetValue(mKey, mDone);
      if Assigned(FHooks.Changed) then
      begin
        FHooks.Changed(mProject);
      end;
    end) then
  begin
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Missing, TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindNoVcs));
    Exit;
  end;
  // Die Antwort kann schon synchron gekommen sein.
  if FBranches.TryGetValue(mKey, mState) and (MinutesBetween(ANowUtc, mState.AtUtc) < cCheckEveryMinutes) then
  begin
    Result := mState.Check;
    Exit;
  end;
  FPending.AddOrSetValue(mKey, True);
  Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Unknown, '');
end;

function TAtlasIdeNoteReminders.CheckOf(const AProject: string; const ARemind: TAtlasNoteRemind;
  ANowUtc: TDateTime): TAtlasNoteCheckResult;
begin
  case ARemind.Kind of
    TAtlasNoteRemindKind.Date:
      Result := TAtlasNoteReminds.DateCheck(ARemind, TTimeZone.Local.ToLocalTime(ANowUtc));
    TAtlasNoteRemindKind.Issue:
      if Assigned(FBase.IssueCheck) then
      begin
        Result := FBase.IssueCheck(AProject, ARemind.Value);
      end
      else
      begin
        Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Missing,
          TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindNoTracker));
      end;
    TAtlasNoteRemindKind.Merged:
      if Running then
      begin
        Result := BranchCheck(AProject, ARemind.Value, ANowUtc);
      end
      else
      begin
        Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Missing,
          TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindNoVcs));
      end;
  else
    Result := TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Waiting, '');
  end;
end;

function TAtlasIdeNoteReminders.GuardedAction(AGeneration: Integer; const ARun: TProc): TProc;
var
  mKeep: IInterface;
begin
  // Der Rückruf kann das Abmelden überleben; er hält den Dienst fest und bleibt dann ohne Wirkung.
  mKeep := Self;
  Result :=
    procedure
    begin
      if (mKeep <> nil) and (AGeneration = FGeneration) and Running then
      begin
        ARun();
      end;
    end;
end;

function TAtlasIdeNoteReminders.GoToAction(const AProject, AId: string): TProc;
begin
  Result :=
    procedure
    begin
      if Assigned(FHooks.GoToNote) then
      begin
        FHooks.GoToNote(AProject, AId);
      end;
    end;
end;

function TAtlasIdeNoteReminders.SnoozeAction(const AProject, AId: string; ADays: Integer): TProc;
begin
  Result :=
    procedure
    begin
      if Assigned(FHooks.Snooze) then
      begin
        FHooks.Snooze(AProject, AId, ADays);
      end;
    end;
end;

function TAtlasIdeNoteReminders.ClearAction(const AProject, AId: string): TProc;
begin
  Result :=
    procedure
    begin
      if Assigned(FHooks.Clear) then
      begin
        FHooks.Clear(AProject, AId);
      end;
    end;
end;

procedure TAtlasIdeNoteReminders.Notify(const AProject: string; const ANote: TAtlasNote);
var
  mActions: TArray<TAtlasNotificationAction>;
begin
  // Reihenfolge der Knöpfe: Zur Stelle, Morgen, In einer Woche, Erinnerung entfernen.
  mActions := nil;
  mActions := mActions + [TAtlasNotificationCenter.Action(TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindGoTo),
    GuardedAction(FGeneration, GoToAction(AProject, ANote.Id)))];
  mActions := mActions + [TAtlasNotificationCenter.Action(TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindTomorrow),
    GuardedAction(FGeneration, SnoozeAction(AProject, ANote.Id, TAtlasNoteReminds.cTomorrowDays)))];
  mActions := mActions + [TAtlasNotificationCenter.Action(TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindNextWeek),
    GuardedAction(FGeneration, SnoozeAction(AProject, ANote.Id, TAtlasNoteReminds.cNextWeekDays)))];
  mActions := mActions + [TAtlasNotificationCenter.Action(TAtlasMarksTexts.Text(TAtlasMarksTextId.RemindRemove),
    GuardedAction(FGeneration, ClearAction(AProject, ANote.Id)))];
  TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cNotes, TAtlasNotificationSeverity.Info,
    TAtlasMarksTexts.Fmt(TAtlasMarksTextId.RemindNotifyTitle, [ANote.Title]),
    Format('%s:%d · %s', [ExtractFileName(ANote.FileName), ANote.Line + 1,
    TAtlasNoteReminds.Describe(ANote.Remind)]), mActions);
end;

function TAtlasIdeNoteReminders.Check(var ABook: TAtlasNoteBook; AForce: Boolean; ANowUtc: TDateTime): Boolean;
var
  mIndex: Integer;
  mLast: TDateTime;
  mCheck: TAtlasNoteCheckResult;
  mKey: string;
begin
  Result := False;
  if not Running or (ABook.Project = '') or not TAtlasMarksSettings.Current.NoteReminders then
  begin
    Exit;
  end;
  mKey := Key(ABook.Project);
  if not AForce and FLastCheck.TryGetValue(mKey, mLast) and (MinutesBetween(ANowUtc, mLast) < cCheckEveryMinutes)
  then
  begin
    Exit;
  end;
  FLastCheck.AddOrSetValue(mKey, ANowUtc);
  for mIndex := 0 to High(ABook.Notes) do
  begin
    if ABook.Notes[mIndex].Remind.Kind = TAtlasNoteRemindKind.None then
    begin
      ABook.Notes[mIndex].Due := False;
      Continue;
    end;
    mCheck := CheckOf(ABook.Project, ABook.Notes[mIndex].Remind, ANowUtc);
    ABook.Notes[mIndex].Due := TAtlasNoteReminds.Due(ABook.Notes[mIndex].Remind, mCheck.Check, ANowUtc);
    if TAtlasNoteReminds.ShouldNotify(ABook.Notes[mIndex].Due, ABook.Notes[mIndex].Reminded) then
    begin
      Notify(ABook.Project, ABook.Notes[mIndex]);
      ABook.Notes[mIndex].Reminded := ANowUtc;
      Result := True;
    end;
  end;
end;

function TAtlasIdeNoteReminders.StateText(const AProject: string; const ANote: TAtlasNote;
  ANowUtc: TDateTime): string;
var
  mCheck: TAtlasNoteCheckResult;
begin
  Result := '';
  if ANote.Remind.Kind = TAtlasNoteRemindKind.None then
  begin
    Exit;
  end;
  mCheck := CheckOf(AProject, ANote.Remind, ANowUtc);
  Result := TAtlasNoteReminds.StateText(ANote.Remind, mCheck,
    TAtlasNoteReminds.Due(ANote.Remind, mCheck.Check, ANowUtc));
end;

end.
