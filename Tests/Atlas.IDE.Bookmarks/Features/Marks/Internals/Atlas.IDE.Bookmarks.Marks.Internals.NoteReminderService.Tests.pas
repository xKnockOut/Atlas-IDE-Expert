unit Atlas.IDE.Bookmarks.Marks.Internals.NoteReminderService.Tests;

// Prüfung der Erinnerungen an Notizen (#2553): fällige Notizen genau einmal in der Benachrichtigungszentrale,
// fehlende Module lassen die Bedingung offen, Antwort der Versionsverwaltung löst eine neue Prüfung aus, nach dem
// Abmelden erreicht nichts mehr das Modul (Regel 3).

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteReminderService;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasNoteReminderServiceTests = class
  private
    /// <summary>Geprüfter Dienst.</summary>
    FReminders: TAtlasIdeNoteReminders;
    /// <summary>Hält FReminders am Leben.</summary>
    FKeep: IInterface;
    FIssue: TAtlasNoteCheck;
    FBranchDone: TProc<TAtlasNoteCheckResult>;
    FChanged: string;
    FCleared: string;
    function Base(AWithModules: Boolean): TAtlasMarksBase;
    function Hooks: TAtlasNoteReminderHooks;
    function Book: TAtlasNoteBook;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DueNotesAreNotifiedOnce;
    [Test]
    procedure MissingModulesKeepConditionOpen;
    [Test]
    procedure BranchAnswerTriggersNewCheck;
    [Test]
    procedure ChecksAtMostHourlyWithoutForce;
    [Test]
    procedure NothingReachesModuleAfterRelease;
    /// <summary>Der Dienst ist freigegeben, bevor die Versionsverwaltung antwortet: keine neue Prüfung.</summary>
    [Test]
    procedure AnswerAfterDroppedServiceIsIgnored;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources;

const
  cProject = 'C:\Projekte\Demo.dproj';
  cFile = 'C:\Projekte\Kunde.pas';

function Lines: TArray<string>;
begin
  Result := TArray<string>.Create('unit Kunde;', 'interface', 'implementation', 'end.');
end;

function NowUtc: TDateTime;
begin
  Result := EncodeDateTime(2026, 12, 3, 12, 0, 0, 0);
end;

function Remind(AKind: TAtlasNoteRemindKind; const AValue: string): TAtlasNoteRemind;
begin
  Result := Default(TAtlasNoteRemind);
  Result.Kind := AKind;
  Result.Value := AValue;
end;

function NotesOf: Integer;
begin
  Result := Length(TAtlasNotificationCenter.Default.Items(TAtlasNotificationSources.cNotes));
end;

{ TAtlasNoteReminderServiceTests }

procedure TAtlasNoteReminderServiceTests.Setup;
begin
  FReminders := TAtlasIdeNoteReminders.Create;
  FKeep := FReminders;
  FIssue := TAtlasNoteCheck.Waiting;
  FBranchDone := nil;
  FChanged := '';
  FCleared := '';
  TAtlasNotificationCenter.DefaultCenter.Enabled := True;
end;

procedure TAtlasNoteReminderServiceTests.TearDown;
begin
  if FReminders <> nil then
  begin
    FReminders.Release;
  end;
  FReminders := nil;
  FKeep := nil;
  TAtlasNotificationCenter.ReleaseDefault;
  FBranchDone := nil;
  FChanged := '';
  FCleared := '';
end;

function TAtlasNoteReminderServiceTests.Base(AWithModules: Boolean): TAtlasMarksBase;
begin
  Result := Default(TAtlasMarksBase);
  if not AWithModules then
  begin
    Exit;
  end;
  Result.IssueCheck :=
    function(const AProject, AKey: string): TAtlasNoteCheckResult
    begin
      Result := TAtlasNoteCheckResult.Make(FIssue, '');
    end;
  Result.BranchCheck :=
    function(const AProject, ABranch: string; const ADone: TProc<TAtlasNoteCheckResult>): Boolean
    begin
      FBranchDone := ADone;
      Result := True;
    end;
end;

function TAtlasNoteReminderServiceTests.Hooks: TAtlasNoteReminderHooks;
begin
  Result := Default(TAtlasNoteReminderHooks);
  Result.Changed :=
    procedure(AProject: string)
    begin
      FChanged := AProject;
    end;
  Result.Clear :=
    procedure(AProject, AId: string)
    begin
      FCleared := AId;
    end;
end;

function TAtlasNoteReminderServiceTests.Book: TAtlasNoteBook;
begin
  Result := TAtlasNoteBook.Create(cProject);
  Result.SetRemind(Result.Add(cFile, Lines, 0, 'Datum', NowUtc), Remind(TAtlasNoteRemindKind.Date, '2026-12-01'));
  Result.SetRemind(Result.Add(cFile, Lines, 1, 'Issue', NowUtc), Remind(TAtlasNoteRemindKind.Issue, '#12'));
  Result.SetRemind(Result.Add(cFile, Lines, 2, 'Branch', NowUtc), Remind(TAtlasNoteRemindKind.Merged, 'feature/x'));
  Result.Add(cFile, Lines, 3, 'ohne', NowUtc);
end;

procedure TAtlasNoteReminderServiceTests.DueNotesAreNotifiedOnce;
var
  mBook: TAtlasNoteBook;
begin
  FReminders.Start(Base(True), Hooks);
  FIssue := TAtlasNoteCheck.Met;
  mBook := Book;
  Assert.IsTrue(FReminders.Check(mBook, True, NowUtc), 'Reminded gesetzt: speichern');
  Assert.IsTrue(mBook.Notes[0].Due, 'Datum vorbei');
  Assert.IsTrue(mBook.Notes[1].Due, 'Issue geschlossen');
  Assert.IsFalse(mBook.Notes[2].Due, 'Branch: Antwort steht aus');
  Assert.IsFalse(mBook.Notes[3].Due);
  Assert.AreEqual(2, NotesOf);
  Assert.IsTrue(mBook.Notes[0].Reminded > 0);
  // Zweite Prüfung: fällig bleibt, keine neue Meldung.
  Assert.IsFalse(FReminders.Check(mBook, True, IncMinute(NowUtc, 5)));
  Assert.IsTrue(mBook.Notes[0].Due);
  Assert.AreEqual(2, NotesOf);
end;

procedure TAtlasNoteReminderServiceTests.MissingModulesKeepConditionOpen;
var
  mBook: TAtlasNoteBook;
begin
  FReminders.Start(Base(False), Hooks);
  mBook := Book;
  FReminders.Check(mBook, True, NowUtc);
  Assert.IsTrue(mBook.Notes[0].Due, 'Datum braucht kein Modul');
  Assert.IsFalse(mBook.Notes[1].Due);
  Assert.IsFalse(mBook.Notes[2].Due);
  Assert.AreEqual(Ord(TAtlasNoteCheck.Missing),
    Ord(FReminders.CheckOf(cProject, mBook.Notes[1].Remind, NowUtc).Check));
  Assert.AreEqual(Ord(TAtlasNoteCheck.Missing),
    Ord(FReminders.CheckOf(cProject, mBook.Notes[2].Remind, NowUtc).Check));
  Assert.AreNotEqual('', FReminders.StateText(cProject, mBook.Notes[1], NowUtc));
  Assert.AreEqual('', FReminders.StateText(cProject, mBook.Notes[3], NowUtc));
end;

procedure TAtlasNoteReminderServiceTests.BranchAnswerTriggersNewCheck;
var
  mBook: TAtlasNoteBook;
begin
  FReminders.Start(Base(True), Hooks);
  mBook := Book;
  FReminders.Check(mBook, True, NowUtc);
  Assert.IsTrue(Assigned(FBranchDone), 'Versionsverwaltung gefragt');
  FBranchDone(TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, ''));
  Assert.AreEqual(cProject, FChanged, 'Projekt neu prüfen');
  FReminders.Check(mBook, True, NowUtc);
  Assert.IsTrue(mBook.Notes[2].Due, 'Branch gemergt');
end;

procedure TAtlasNoteReminderServiceTests.ChecksAtMostHourlyWithoutForce;
var
  mBook: TAtlasNoteBook;
begin
  FReminders.Start(Base(True), Hooks);
  mBook := Book;
  Assert.IsTrue(FReminders.Check(mBook, False, NowUtc), 'erste Prüfung');
  FIssue := TAtlasNoteCheck.Met;
  FReminders.Check(mBook, False, IncMinute(NowUtc, 30));
  Assert.IsFalse(mBook.Notes[1].Due, 'innerhalb der Stunde nicht erneut');
  FReminders.Check(mBook, False, IncMinute(NowUtc, 61));
  Assert.IsTrue(mBook.Notes[1].Due);
end;

procedure TAtlasNoteReminderServiceTests.NothingReachesModuleAfterRelease;
var
  mBook: TAtlasNoteBook;
  mItems: TArray<IAtlasNotification>;
begin
  FReminders.Start(Base(True), Hooks);
  mBook := Book;
  FReminders.Check(mBook, True, NowUtc);
  mItems := TAtlasNotificationCenter.Default.Items(TAtlasNotificationSources.cNotes);
  Assert.AreEqual(1, Integer(Length(mItems)), 'nur das Datum');
  Assert.AreEqual(4, Integer(Length(mItems[0].Actions)));
  TAtlasNotificationCenter.Default.RunAction(mItems[0].Id, 3);
  Assert.AreEqual(mBook.Notes[0].Id, FCleared, '„Erinnerung entfernen“ vor dem Abmelden');
  FCleared := '';
  FReminders.Release;
  TAtlasNotificationCenter.Default.RunAction(mItems[0].Id, 3);
  Assert.AreEqual('', FCleared, 'Aktion nach dem Abmelden wirkungslos');
  FBranchDone(TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, ''));
  Assert.AreEqual('', FChanged, 'späte Antwort wirkungslos');
  mItems := nil;
end;

procedure TAtlasNoteReminderServiceTests.AnswerAfterDroppedServiceIsIgnored;
var
  mBook: TAtlasNoteBook;
begin
  FReminders.Start(Base(True), Hooks);
  mBook := Book;
  FReminders.Check(mBook, True, NowUtc);
  Assert.IsTrue(Assigned(FBranchDone), 'Anfrage läuft');
  FReminders.Release;
  FReminders := nil;
  FKeep := nil;
  FBranchDone(TAtlasNoteCheckResult.Make(TAtlasNoteCheck.Met, ''));
  Assert.AreEqual('', FChanged);
end;

end.
