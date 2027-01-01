/// <summary>Tests von „Issue anlegen“ (TAtlasIdeNewIssue) ohne IDE, Tracker und Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.Welcome,
  Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues,
  Atlas.IDE.Tracker.Issues.Internals.IdeNewIssue;

type
  /// <summary>Dialog ohne Fenster: zählt, merkt sich den Titel und lässt den Test handeln, solange er offen ist.
  /// </summary>
  TFakeNewIssueDialogs = class(TInterfacedObject, IAtlasNewIssueDialogs)
  private
    /// <summary>So oft ging der Dialog auf.</summary>
    FCount: Integer;
    /// <summary>Titel der letzten Vorbelegung.</summary>
    FTitle: string;
    /// <summary>Läuft, solange der Dialog offen ist; nil ohne.</summary>
    FOnOpen: TProc<TAtlasNewIssueSetup, TAtlasNewIssueSendEvent>;
  public
    /// <inheritdoc/>
    function Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
      const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
  end;

  /// <summary>TAtlasIdeNewIssue gehört seiner Sitzung: kein gemeinsamer Zustand, nach Stop still.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeNewIssueTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Dialog.</summary>
    FDialogs: TFakeNewIssueDialogs;
    /// <summary>Hält den Dialog.</summary>
    FDialogsRef: IAtlasNewIssueDialogs;
    /// <summary>Projekte der Willkommensseite, leer.</summary>
    FWelcome: IAtlasTrackerWelcome;
    /// <summary>„Meine Issues“, nicht gestartet.</summary>
    FIssues: TAtlasIdeIssues;
    /// <summary>Hält FIssues.</summary>
    FIssuesRef: IInterface;
    /// <summary>Prüfling.</summary>
    FNewIssue: TAtlasIdeNewIssue;
    /// <summary>Hält den Prüfling.</summary>
    FNewIssueRef: IInterface;
    /// <summary>Issue aus einem Befund anlegen.</summary>
    procedure OpenFromFinding;
  public
    /// <summary>Vorgaben der Einstellungen, Dialog und Prüfling anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Anhalten, Felder leeren, Fenster und Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vor Start und nach Stop geht kein Dialog auf.</summary>
    [Test]
    procedure WorksOnlyWhileStarted;
    /// <summary>Ein Befund öffnet den Dialog mit einem Vorschlag.</summary>
    [Test]
    procedure FindingOpensTheDialog;
    /// <summary>Zwei Sitzungen stören einander nicht.</summary>
    [Test]
    procedure SessionsAreIndependent;
    /// <summary>Neu gelesene Rechte erreichen den offenen Dialog, nach Stop nicht mehr.</summary>
    [Test]
    procedure RightsReachTheOpenDialog;
    /// <summary>Endet die Sitzung bei offenem Dialog, sendet er nichts mehr und stürzt nicht ab.</summary>
    [Test]
    procedure DialogOutlivesTheSession;
    /// <summary>Ein abgebrochener Dialog zu einer Notiz meldet genau einmal „nicht angelegt“.</summary>
    [Test]
    procedure DraftReportsTheOutcome;
    /// <summary>Ein zweiter Dialog wartet auf das Ende des ersten.</summary>
    [Test]
    procedure DialogsOpenOneAfterTheOther;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TrackerWelcome,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TFakeNewIssueDialogs }

function TFakeNewIssueDialogs.Execute(const ASetup: TAtlasNewIssueSetup; const AOnLoad: TAtlasNewIssueLoadEvent;
  const AOnSend: TAtlasNewIssueSendEvent; out AResult: TAtlasNewIssueResult; out AStartNow: Boolean): Boolean;
begin
  Inc(FCount);
  FTitle := ASetup.Title;
  AResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.NotConfigured);
  AStartNow := False;
  Result := False;
  if Assigned(FOnOpen) then
  begin
    FOnOpen(ASetup, AOnSend);
  end;
end;

{ TAtlasIdeNewIssueTests }

procedure TAtlasIdeNewIssueTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FDialogs := TFakeNewIssueDialogs.Create;
  FDialogsRef := FDialogs;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.NewIssue := FDialogsRef;
  TTrackerTestEnvironment.Use(mWindows);
  FWelcome := TAtlasTrackerWelcomeFake.Create('');
  FIssues := TAtlasIdeIssues.Create(FWelcome, nil, TTrackerTestEnvironment.Current);
  FIssuesRef := FIssues;
  FNewIssue := TAtlasIdeNewIssue.Create(TTrackerTestEnvironment.Current, nil);
  FNewIssueRef := FNewIssue;
end;

procedure TAtlasIdeNewIssueTests.TearDown;
begin
  FNewIssue.Stop;
  FDialogs.FOnOpen := nil;
  FDialogs.FTitle := '';
  FNewIssue := nil;
  FNewIssueRef := nil;
  FIssues := nil;
  FIssuesRef := nil;
  FWelcome := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FDialogs := nil;
  FDialogsRef := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeNewIssueTests.OpenFromFinding;
var
  mFinding: TAtlasNewIssueFinding;
begin
  mFinding := Default(TAtlasNewIssueFinding);
  mFinding.Message := 'Variable wird nie gelesen';
  FNewIssue.FromFindings([mFinding]);
end;

procedure TAtlasIdeNewIssueTests.WorksOnlyWhileStarted;
begin
  Assert.IsFalse(FNewIssue.Enabled, 'vor Start');
  OpenFromFinding;
  FNewIssue.Start(FIssues);
  Assert.IsTrue(FNewIssue.Enabled, 'gestartet');
  FNewIssue.Stop;
  Assert.IsFalse(FNewIssue.Enabled, 'nach Stop');
  OpenFromFinding;
  Assert.AreEqual(0, FDialogs.FCount);
end;

procedure TAtlasIdeNewIssueTests.FindingOpensTheDialog;
begin
  FNewIssue.Start(FIssues);
  OpenFromFinding;
  Assert.AreEqual(1, FDialogs.FCount);
  Assert.Contains(FDialogs.FTitle, 'nie gelesen');
end;

procedure TAtlasIdeNewIssueTests.SessionsAreIndependent;
var
  mOther: TAtlasIdeNewIssue;
  mOtherRef: IInterface;
begin
  mOther := TAtlasIdeNewIssue.Create(TTrackerTestEnvironment.Current, nil);
  mOtherRef := mOther;
  FNewIssue.Start(FIssues);
  Assert.IsFalse(mOther.Enabled, 'die zweite läuft noch nicht');
  mOther.Start(FIssues);
  mOther.Stop;
  Assert.IsTrue(FNewIssue.Enabled, 'die erste läuft weiter');
  OpenFromFinding;
  Assert.AreEqual(1, FDialogs.FCount);
end;

procedure TAtlasIdeNewIssueTests.RightsReachTheOpenDialog;
var
  mChecks: Integer;
begin
  mChecks := 0;
  FNewIssue.Start(FIssues);
  FNewIssue.RightsRead;
  FDialogs.FOnOpen :=
    procedure(ASetup: TAtlasNewIssueSetup; ASend: TAtlasNewIssueSendEvent)
    begin
      ASetup.Watch(
        procedure
        begin
          Inc(mChecks);
        end);
      FNewIssue.RightsRead;
      FNewIssue.Stop;
      FNewIssue.RightsRead;
    end;
  OpenFromFinding;
  Assert.AreEqual(1, mChecks);
end;

procedure TAtlasIdeNewIssueTests.DialogOutlivesTheSession;
var
  mLock: string;
  mAnswers: Integer;
  mOutcome: TAtlasNewIssueOutcome;
begin
  mLock := '?';
  mAnswers := 0;
  mOutcome := TAtlasNewIssueOutcome.Created;
  FNewIssue.Start(FIssues);
  FDialogs.FOnOpen :=
    procedure(ASetup: TAtlasNewIssueSetup; ASend: TAtlasNewIssueSendEvent)
    begin
      FNewIssue.Stop;
      mLock := ASetup.LockOf(Default(TAtlasTrackerTarget));
      ASend(Default(TAtlasTrackerTarget), Default(TAtlasNewIssueDraft),
        procedure(const AResult: TAtlasNewIssueResult)
        begin
          Inc(mAnswers);
          mOutcome := AResult.Outcome;
        end);
    end;
  OpenFromFinding;
  Assert.AreEqual('', mLock, 'keine Sperre');
  Assert.AreEqual(1, mAnswers, 'eine Antwort');
  Assert.IsTrue(mOutcome = TAtlasNewIssueOutcome.NotConfigured, 'nicht eingerichtet');
end;

procedure TAtlasIdeNewIssueTests.DraftReportsTheOutcome;
var
  mAnswers: string;
  mPlace: TAtlasNewIssuePlace;
begin
  mAnswers := '';
  mPlace := TAtlasNewIssuePlace.None;
  FNewIssue.Start(FIssues);
  FNewIssue.FromDraft('', '', mPlace,
    procedure(const ABranch, ACommit: string; out ATitle, ADescription: string)
    begin
      ATitle := 'Aus der Notiz';
      ADescription := '';
    end,
    procedure(ACreated: Boolean)
    begin
      mAnswers := mAnswers + BoolToStr(ACreated, True) + ';';
    end);
  Assert.AreEqual('Aus der Notiz', FDialogs.FTitle);
  Assert.AreEqual('False;', mAnswers);
end;

procedure TAtlasIdeNewIssueTests.DialogsOpenOneAfterTheOther;
var
  mOpen: string;
begin
  mOpen := '';
  FNewIssue.Start(FIssues);
  FDialogs.FOnOpen :=
    procedure(ASetup: TAtlasNewIssueSetup; ASend: TAtlasNewIssueSendEvent)
    begin
      mOpen := mOpen + 'auf;';
      if FDialogs.FCount = 1 then
      begin
        OpenFromFinding;
      end;
      mOpen := mOpen + 'zu;';
    end;
  OpenFromFinding;
  Assert.AreEqual('auf;zu;auf;zu;', mOpen);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeNewIssueTests);

end.
