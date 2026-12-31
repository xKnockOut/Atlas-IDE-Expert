/// <summary>Tests des Schreibablaufs der Versionen: Rückfragen, genau ein Schreibaufruf je Zustimmung, Verschieben in
/// Blöcken, Abbruch, Anhalten und Meldungen.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.VersionRelease.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Internals.VersionRelease,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess;

type
  /// <summary>Tracker ohne Netz: zählt die Aufrufe und antwortet fest.</summary>
  TFakeVersions = class(TInterfacedObject, IAtlasTrackerVersions)
  public
    /// <summary>Offene Issues der Version.</summary>
    Open: TArray<TAtlasTrackerIssue>;
    /// <summary>Grund, wenn das Lesen fehlschlägt; None = gelesen.</summary>
    OpenError: TAtlasCiFetchError;
    /// <summary>Zuletzt verlangte Höchstzahl.</summary>
    Max: Integer;
    /// <summary>Antwort auf das Markieren.</summary>
    MarkResult: TAtlasTrackerWriteResult;
    /// <summary>Markierte Versionen als „Projekt Id“.</summary>
    Marked: TArray<string>;
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasTrackerVersionRequest; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function OpenQuery(const AField: TAtlasTrackerVersionField; const AVersion: TAtlasTrackerVersion): string;
    /// <inheritdoc/>
    function OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
      const AKeys: TArray<string>): TAtlasTrackerVersionMove;
    /// <inheritdoc/>
    function MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
  end;

  /// <summary>Rückfragen mit fester Antwort; merkt sich jeden Text.</summary>
  TFakeReleasePrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  public
    /// <summary>Antwort auf ConfirmRisk; Confirm antwortet immer „Nein“.</summary>
    Accept: Boolean;
    /// <summary>Fragen.</summary>
    Questions: TArray<string>;
    /// <summary>Hinweise.</summary>
    Notes: TArray<string>;
    /// <summary>Warnungen.</summary>
    Warnings: TArray<string>;
    /// <summary>Läuft, während die Frage offen ist; nil ohne.</summary>
    OnConfirm: TProc;
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
    /// <summary>Hinweise und Warnungen zusammen.</summary>
    function Messages: Integer;
  end;

  /// <summary>Dialog mit fester Antwort.</summary>
  TFakeMoveDialogs = class(TInterfacedObject, IAtlasTrackerVersionDialogs)
  public
    /// <summary>Zustimmen? Sonst Abbruch.</summary>
    Accept: Boolean;
    /// <summary>Platz des Ziels in der Antwort.</summary>
    Target: Integer;
    /// <summary>Angehakte Plätze; mit All alle.</summary>
    Checked: TArray<Integer>;
    /// <summary>Alle Zeilen angehakt.</summary>
    All: Boolean;
    /// <summary>Was der Dialog zuletzt zeigte.</summary>
    Ask: TAtlasTrackerVersionMoveAsk;
    /// <summary>So oft kam der Dialog.</summary>
    Count: Integer;
    /// <summary>Läuft, während der Dialog offen ist; nil ohne.</summary>
    OnAsk: TProc;
    /// <inheritdoc/>
    function AskMove(const AAsk: TAtlasTrackerVersionMoveAsk; out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
  end;

  /// <summary>Ausnahme aus dem Sammelbefehl.</summary>
  EFakeMoverError = class(Exception);

  /// <summary>Tests von TAtlasTrackerVersionRelease.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionReleaseTests = class
  private type
    /// <summary>Antwort des Sammelbefehls zum Issue AKey.</summary>
    TOutcomeOf = reference to function(const AKey: string): TAtlasTrackerVersionMoveItem;
  private
    FLanguage: TAtlasLanguage;
    FFake: TFakeVersions;
    FAccess: IAtlasTrackerVersions;
    FPrompts: TFakeReleasePrompts;
    FDialogs: TFakeMoveDialogs;
    FFlow: TAtlasTrackerVersionRelease;
    FFlowRef: IInterface;
    /// <summary>Rechte im Tracker; nil = kein Dienst.</summary>
    FRights: IAtlasTrackerRights;
    FMover: TAtlasTrackerVersionMover;
    FStep: TAtlasTrackerVersionStep;
    /// <summary>Haken in ihrer Reihenfolge: „removed 1“, „written“, „progress …“.</summary>
    FLog: TArray<string>;
    /// <summary>Sammelbefehle als „Projekt: Befehl (Anzahl)“.</summary>
    FMoves: TArray<string>;
    /// <summary>Alle geänderten Kennungen.</summary>
    FMovedKeys: TArray<string>;
    FOutcome: TOutcomeOf;
    /// <summary>Läuft am Ende jedes Sammelbefehls; nil ohne.</summary>
    FOnMoved: TProc;
    /// <summary>Aufträge nur merken statt sofort ausführen.</summary>
    FHold: Boolean;
    /// <summary>Kam ein Fortschritt außerhalb des Hauptthreads an?</summary>
    FForeign: Boolean;
    FWork: TProc;
    FDone: TProc;
    /// <summary>Bausteine: Sammelbefehl, der alles ändert.</summary>
    procedure UseMover;
    /// <summary>Haken des Ablaufs: Bausteine, Rechte und Aufträge der Prüfbank, Meldungen in FLog.</summary>
    function LoggingHooks: TAtlasTrackerVersionReleaseHooks;
    /// <summary>Rechte: Es fehlen ADenied; der Grund heißt „Recht@Projekt“.</summary>
    procedure Deny(const ADenied: TArray<TAtlasTrackerRight>);
    /// <summary>Auftrag ausführen bzw. merken.</summary>
    function RunJob(const AWork, ADone: TProc): Boolean;
    /// <summary>Gemerkten Auftrag im Hintergrundteil ausführen und zustellen.</summary>
    procedure Deliver;
    /// <summary>ACount offene Issues ATL-1 … und die Zahl an der Version.</summary>
    procedure UseOpen(ACount: Integer);
    /// <summary>Auf Meilensteine (GitHub) umstellen.</summary>
    procedure UseMilestones;
    /// <summary>Neue Version AId, AName.</summary>
    class function Version(const AId, AName: string): TAtlasTrackerVersion; static;
    /// <summary>Kein Schreiben: nichts markiert, nichts verschoben, kein Haken.</summary>
    procedure AssertNothingSent(const AWhy: string);
    /// <summary>Kein Auftrag, keine Meldung.</summary>
    procedure AssertSilent(const AWhy: string);
    /// <summary>Ergebnis AOutcome mit AReason für Kennungen, die AFilter annimmt; sonst geändert.</summary>
    procedure Answer(AOutcome: TAtlasTrackerVersionMoveOutcome; const AReason: string;
      const AFilter: TFunc<Integer, Boolean>);
  public
    /// <summary>Drei Versionen v1 bis v3 im Projekt ATL, v1 mit drei offenen Issues; alles wird bestätigt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Ansichten, Sprache und Ablauf zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Nein“ sendet nichts.</summary>
    [Test]
    procedure NoMarksNothing;
    /// <summary>Abbruch, leere Wahl und ein Ziel außerhalb der Liste senden nichts.</summary>
    [Test]
    procedure CancelledDialogMovesNothing;
    /// <summary>Ohne Fenster antworten die stillen Dialoge „Nein“ bzw. Abbruch.</summary>
    [Test]
    procedure SilentDialogsSendNothing;
    /// <summary>„Ja“ markiert genau einmal, nimmt die Version heraus, lädt neu und fragt dann nach dem Ziel.</summary>
    [Test]
    procedure YesMarksOnceThenAsks;
    /// <summary>Die Frage nennt Version, Projekt, offene Issues und den gemeinsamen Versionssatz.</summary>
    [Test]
    procedure QuestionNamesWhatHappens;
    /// <summary>Bei Meilensteinen fragt der Ablauf nach dem Schließen, ohne Versionssatz.</summary>
    [Test]
    procedure MilestoneQuestion;
    /// <summary>Ohne offene Issues oder ohne bekannte Zahl kommt kein Dialog.</summary>
    [Test]
    procedure NothingOpenNoDialog;
    [Test]
    procedure UnknownCountIsNotNone;
    /// <summary>Ohne Ziel oder Sammelbefehl bleibt es beim Hinweis auf die offenen Issues.</summary>
    [Test]
    procedure StillOpenIsOnlyMentioned;
    /// <summary>Abgelehntes Markieren: Meldung mit Status, der Stand bleibt, kein Dialog.</summary>
    [Test]
    procedure RejectedMarkKeepsTheVersion;
    /// <summary>Markieren ohne Antwort: die Version bleibt, aber der Stand wird neu gelesen.</summary>
    [Test]
    procedure UnansweredMarkReloads;
    /// <summary>Ohne Recht kein Aufruf, sondern der Grund; unbekannt und ohne Dienst ist erlaubt.</summary>
    [Test]
    procedure RightsLock;
    /// <summary>GitHub übergeht den Meilenstein ohne Triage still: Verschieben verlangt dort das Recht zum
    /// Verknüpfen.</summary>
    [Test]
    procedure MilestonesNeedTriage;
    /// <summary>Kommen die Rechte erst an, während die Rückfrage offen ist, geht trotz „Ja“ nichts hinaus.</summary>
    [Test]
    procedure RightLostDuringDialogs;
    /// <summary>Verschieben ist gesperrt ohne Baustein, ohne Recht und ohne Ziel; der Klick nennt den Grund.</summary>
    [Test]
    procedure MoveLocks;
    /// <summary>Der Dialog bekommt Zeilen, Ziele und bei YouTrack den Befehl je Ziel.</summary>
    [Test]
    procedure DialogShowsIssuesTargetsAndCommands;
    /// <summary>Bei Meilensteinen gibt es keine Befehlsvorschau.</summary>
    [Test]
    procedure MilestonesHaveNoCommand;
    /// <summary>Mehr als cMaxMove offene Issues: gelistet sind die ersten, der Rest ist genannt.</summary>
    [Test]
    procedure RestBeyondTheLimitIsNamed;
    /// <summary>Verschoben wird nur, was angehakt ist, zum gewählten Ziel.</summary>
    [Test]
    procedure MovesOnlyChecked;
    /// <summary>Ein einzelnes Issue meldet sich in der Einzahl.</summary>
    [Test]
    procedure OneIssueInSingular;
    /// <summary>120 Issues gehen in drei Blöcken; der Fortschritt zählt über alle.</summary>
    [Test]
    procedure MovesInBlocksWithProgress;
    /// <summary>Abbrechen hält nach dem laufenden Block an; die Meldung nennt Verschobene und Offene.</summary>
    [Test]
    procedure CancelStopsBetweenBlocks;
    /// <summary>Abgelehnte stehen mit Grund da; ab der elften nur noch die Zahl.</summary>
    [Test]
    procedure RejectedAreNamed;
    /// <summary>Ohne Antwort heißt nicht abgelehnt: eigene Zeile, und weitere Blöcke gehen nicht mehr hinaus.</summary>
    [Test]
    procedure NoAnswerIsNotRejected;
    /// <summary>Unklare Issues nennen je ihren eigenen Grund, der Hinweis steht einmal darunter.</summary>
    [Test]
    procedure UnclearIssuesKeepTheirReasons;
    /// <summary>Meilensteine, die der Befehl nicht nennen kann, sind kein Ziel: Meldung statt leerem Dialog.</summary>
    [Test]
    procedure NoUsableTargetNoDialog;
    /// <summary>Bricht der Baustein mit einer Ausnahme ab oder fehlt ein Eintrag, gilt das Issue als ohne Antwort.
    /// </summary>
    [Test]
    procedure MissingAnswersAreUnclear;
    /// <summary>Lesefehler: Meldung ohne Sekundenzahl, kein Dialog.</summary>
    [Test]
    procedure ReadErrorIsShown;
    /// <summary>Ohne offene Issues sagt es eine Meldung.</summary>
    [Test]
    procedure NoOpenIssuesAreMentioned;
    /// <summary>Ändert der Aufrufer sein Ziel während des Dialogs, bleibt es beim Ziel des Klicks.</summary>
    [Test]
    procedure TargetStaysAsClicked;
    /// <summary>Ein zweiter Auftrag während des ersten bewirkt nichts.</summary>
    [Test]
    procedure SecondCallWhileBusyIsIgnored;
    /// <summary>Nach Stop kommt aus einem laufenden Auftrag keine Meldung, kein Dialog und keine Anfrage mehr.
    /// </summary>
    [Test]
    procedure StopSilencesRunningJobs;
    /// <summary>Stop bei offener Frage oder offenem Dialog: Die Antwort zählt nicht mehr.</summary>
    [Test]
    procedure StopDuringDialogsSendsNothing;
    /// <summary>Gibt der Besitzer den Ablauf frei, während ein Auftrag läuft, kommt dessen Ergebnis nirgends mehr an.
    /// </summary>
    [Test]
    procedure FreedWhileRunning;
    /// <summary>Fortschritt aus einem anderen Thread erscheint im Hauptthread.</summary>
    [Test]
    procedure ProgressComesFromTheMainThread;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

{ TFakeVersions }

function TFakeVersions.Load(const ARequest: TAtlasTrackerVersionRequest;
  out ASnapshot: TAtlasTrackerVersionSnapshot; out AError: TAtlasCiFetchError): Boolean;
begin
  ASnapshot := Default(TAtlasTrackerVersionSnapshot);
  AError := TAtlasCiFetchError.NotConfigured;
  Result := False;
end;

function TFakeVersions.OpenQuery(const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): string;
begin
  Result := '';
end;

function TFakeVersions.OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Max := AMax;
  AIssues := Copy(Open, 0, AMax);
  AError := OpenError;
  Result := OpenError = TAtlasCiFetchError.None;
end;

function TFakeVersions.MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
  const AKeys: TArray<string>): TAtlasTrackerVersionMove;
begin
  Result := Default(TAtlasTrackerVersionMove);
  Result.Keys := Copy(AKeys);
  Result.Command := AFrom.Name + ' -> ' + ATo.Name;
end;

function TFakeVersions.MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
begin
  Marked := Marked + TArray<string>.Create(ACall.Target.Project + ' ' + AVersion.Id);
  Result := MarkResult;
end;

{ TFakeReleasePrompts }

function TFakeReleasePrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TFakeReleasePrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Questions := Questions + TArray<string>.Create(AText);
  if Assigned(OnConfirm) then
  begin
    OnConfirm();
  end;
  Result := Accept;
end;

procedure TFakeReleasePrompts.Inform(const AText: string);
begin
  Notes := Notes + TArray<string>.Create(AText);
end;

procedure TFakeReleasePrompts.Warn(const AText: string);
begin
  Warnings := Warnings + TArray<string>.Create(AText);
end;

function TFakeReleasePrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TFakeReleasePrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean;
  var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TFakeReleasePrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TFakeReleasePrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

function TFakeReleasePrompts.Messages: Integer;
begin
  Result := Length(Notes) + Length(Warnings);
end;

{ TFakeMoveDialogs }

function TFakeMoveDialogs.AskMove(const AAsk: TAtlasTrackerVersionMoveAsk;
  out AAnswer: TAtlasTrackerVersionMoveAnswer): Boolean;
var
  mIndex: Integer;
begin
  Ask := AAsk;
  Inc(Count);
  if Assigned(OnAsk) then
  begin
    OnAsk();
  end;
  AAnswer := Default(TAtlasTrackerVersionMoveAnswer);
  AAnswer.Target := Target;
  AAnswer.Checked := Copy(Checked);
  if All then
  begin
    SetLength(AAnswer.Checked, Length(AAsk.Lines));
    for mIndex := 0 to High(AAnswer.Checked) do
    begin
      AAnswer.Checked[mIndex] := mIndex;
    end;
  end;
  Result := Accept;
end;

/// <summary>Nummer hinter dem letzten „-“ von AKey.</summary>
function NumberOf(const AKey: string): Integer;
begin
  Result := StrToIntDef(AKey.Substring(AKey.LastIndexOf('-') + 1), 0);
end;

{ TAtlasTrackerVersionReleaseTests }

class function TAtlasTrackerVersionReleaseTests.Version(const AId, AName: string): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := AId;
  Result.Name := AName;
  Result.Counts := TAtlasTrackerVersionCounts.Unknown;
end;

function TAtlasTrackerVersionReleaseTests.LoggingHooks: TAtlasTrackerVersionReleaseHooks;
begin
  Result := Default(TAtlasTrackerVersionReleaseHooks);
  Result.Mover :=
    function(ATarget: TAtlasTrackerTarget): TAtlasTrackerVersionMover
    begin
      Result := FMover;
    end;
  Result.Rights :=
    function: IAtlasTrackerRights
    begin
      Result := FRights;
    end;
  Result.Run :=
    function(AWork, ADone: TProc): Boolean
    begin
      Result := RunJob(AWork, ADone);
    end;
  Result.Progress :=
    procedure(AText: string)
    begin
      FForeign := FForeign or (TThread.Current.ThreadID <> MainThreadID);
      FLog := FLog + TArray<string>.Create('progress ' + AText);
    end;
  Result.Written :=
    procedure
    begin
      FLog := FLog + TArray<string>.Create('written');
    end;
  Result.Removed :=
    procedure(AId: string)
    begin
      FLog := FLog + TArray<string>.Create('removed ' + AId);
    end;
end;

procedure TAtlasTrackerVersionReleaseTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeVersions.Create;
  FAccess := FFake;
  FFake.MarkResult := TAtlasTrackerWriteResult.Ok;
  FPrompts := TFakeReleasePrompts.Create;
  FPrompts.Accept := True;
  FDialogs := TFakeMoveDialogs.Create;
  FDialogs.Accept := True;
  FDialogs.All := True;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Prompts := FPrompts;
  mWindows.Versions := FDialogs;
  TTrackerTestEnvironment.Use(mWindows);
  FHold := False;
  FForeign := False;
  UseMover;
  FFlow := TAtlasTrackerVersionRelease.Create(LoggingHooks, TTrackerTestEnvironment.Current);
  FFlowRef := FFlow;
  FStep := Default(TAtlasTrackerVersionStep);
  FStep.Access := FAccess;
  FStep.Call := TAtlasTrackerCall.Create(TAtlasTrackerTarget.Create('youtrack', 'https://yt.example', 'ATL', ''), nil,
    5000);
  FStep.Snapshot.Versions := TArray<TAtlasTrackerVersion>.Create(Version('1', 'v1'), Version('2', 'v2'),
    Version('3', 'v3'));
  UseOpen(3);
end;

procedure TAtlasTrackerVersionReleaseTests.TearDown;
begin
  if FFlow <> nil then
  begin
    FFlow.Stop;
  end;
  FFlow := nil;
  FFlowRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FPrompts := nil;
  FDialogs := nil;
  FFake := nil;
  FAccess := nil;
  FStep := Default(TAtlasTrackerVersionStep);
  FMover := nil;
  FRights := nil;
  FOutcome := nil;
  FOnMoved := nil;
  FWork := nil;
  FDone := nil;
  FLog := nil;
  FMoves := nil;
  FMovedKeys := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTrackerVersionReleaseTests.UseMover;
begin
  FMover :=
    function(const ACall: TAtlasTrackerCall; const AMove: TAtlasTrackerVersionMove;
      const ACancelled: TFunc<Boolean>; const AProgress: TAtlasTrackerVersionProgress):
      TArray<TAtlasTrackerVersionMoveItem>
    var
      mIndex: Integer;
    begin
      FMoves := FMoves + TArray<string>.Create(ACall.Target.Project + ': ' + AMove.Command + ' (' +
        IntToStr(Length(AMove.Keys)) + ')');
      FMovedKeys := FMovedKeys + AMove.Keys;
      Result := nil;
      SetLength(Result, Length(AMove.Keys));
      for mIndex := 0 to High(AMove.Keys) do
      begin
        Result[mIndex].Key := AMove.Keys[mIndex];
        Result[mIndex].Outcome := TAtlasTrackerVersionMoveOutcome.Changed;
        if Assigned(FOutcome) then
        begin
          Result[mIndex] := FOutcome(AMove.Keys[mIndex]);
        end;
      end;
      AProgress(1, Length(AMove.Keys));
      if Assigned(FOnMoved) then
      begin
        FOnMoved();
      end;
    end;
end;

procedure TAtlasTrackerVersionReleaseTests.Deny(const ADenied: TArray<TAtlasTrackerRight>);
begin
  FRights := TDeniedRights.Create(ADenied);
end;

function TAtlasTrackerVersionReleaseTests.RunJob(const AWork, ADone: TProc): Boolean;
begin
  Result := True;
  FWork := AWork;
  FDone := ADone;
  if not FHold then
  begin
    Deliver;
  end;
end;

procedure TAtlasTrackerVersionReleaseTests.Deliver;
var
  mWork, mDone: TProc;
begin
  mWork := FWork;
  mDone := FDone;
  FWork := nil;
  FDone := nil;
  // Wie der Hintergrundarbeiter: Eine Ausnahme der Arbeit hält die Zustellung nicht auf.
  try
    mWork();
  except
    on E: EFakeMoverError do
      FLog := FLog + TArray<string>.Create('raised');
  end;
  mDone();
end;

procedure TAtlasTrackerVersionReleaseTests.UseOpen(ACount: Integer);
var
  mIndex: Integer;
begin
  FFake.Open := nil;
  SetLength(FFake.Open, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    FFake.Open[mIndex] := TAtlasTrackerIssue.Empty;
    FFake.Open[mIndex].Key := 'ATL-' + IntToStr(mIndex + 1);
    FFake.Open[mIndex].Title := 'Titel ' + IntToStr(mIndex + 1);
  end;
  FStep.Version := FStep.Snapshot.Versions[0];
  FStep.Version.Counts.Open := ACount;
  FStep.Version.Counts.Done := 7;
end;

procedure TAtlasTrackerVersionReleaseTests.UseMilestones;
begin
  FStep.Snapshot.Kind := TAtlasTrackerVersionKind.Milestone;
  FStep.Call.Target := TAtlasTrackerTarget.Create('github', '', 'firma/atlas', '');
end;

procedure TAtlasTrackerVersionReleaseTests.Answer(AOutcome: TAtlasTrackerVersionMoveOutcome; const AReason: string;
  const AFilter: TFunc<Integer, Boolean>);
begin
  FOutcome :=
    function(const AKey: string): TAtlasTrackerVersionMoveItem
    begin
      Result := Default(TAtlasTrackerVersionMoveItem);
      Result.Key := AKey;
      Result.Outcome := TAtlasTrackerVersionMoveOutcome.Changed;
      if AFilter(NumberOf(AKey)) then
      begin
        Result.Outcome := AOutcome;
        Result.Reason := AReason;
      end;
    end;
end;

procedure TAtlasTrackerVersionReleaseTests.AssertNothingSent(const AWhy: string);
begin
  Assert.AreEqual(0, Integer(Length(FFake.Marked)), AWhy + ': markiert');
  Assert.AreEqual(0, Integer(Length(FMoves)), AWhy + ': verschoben');
  Assert.AreEqual('', string.Join(',', FLog), AWhy + ': Haken');
  Assert.IsFalse(FFlow.Busy, AWhy + ': fertig');
end;

procedure TAtlasTrackerVersionReleaseTests.AssertSilent(const AWhy: string);
begin
  Assert.AreEqual(0, FPrompts.Messages, AWhy + ': Meldung');
  Assert.AreEqual(0, FDialogs.Count, AWhy + ': Dialog');
end;

procedure TAtlasTrackerVersionReleaseTests.NoMarksNothing;
begin
  FPrompts.Accept := False;
  FFlow.Release(FStep);
  Assert.AreEqual(1, Integer(Length(FPrompts.Questions)), 'gefragt');
  AssertNothingSent('Nein');
  AssertSilent('Nein');
end;

procedure TAtlasTrackerVersionReleaseTests.CancelledDialogMovesNothing;
begin
  FDialogs.Accept := False;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(1, FDialogs.Count, 'gefragt');
  AssertNothingSent('Abbruch');
  FDialogs.Accept := True;
  FDialogs.All := False;
  FFlow.MoveOpen(FStep);
  AssertNothingSent('nichts angehakt');
  FDialogs.All := True;
  FDialogs.Target := 2;
  FFlow.MoveOpen(FStep);
  AssertNothingSent('Ziel außerhalb');
  FDialogs.All := False;
  FDialogs.Target := 0;
  FDialogs.Checked := TArray<Integer>.Create(-1, 3);
  FFlow.MoveOpen(FStep);
  AssertNothingSent('Zeilen außerhalb');
  Assert.AreEqual(0, FPrompts.Messages);
end;

procedure TAtlasTrackerVersionReleaseTests.SilentDialogsSendNothing;
begin
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  // Die Fassungen für den Test sind mit den Ansichten freigegeben.
  FPrompts := nil;
  FDialogs := nil;
  FFlow.Release(FStep);
  AssertNothingSent('still markieren');
  FFlow.MoveOpen(FStep);
  AssertNothingSent('still verschieben');
end;

procedure TAtlasTrackerVersionReleaseTests.YesMarksOnceThenAsks;
begin
  FDialogs.OnAsk :=
    procedure
    begin
      FLog := FLog + TArray<string>.Create('ask');
    end;
  FDialogs.Accept := False;
  FFlow.Release(FStep);
  Assert.AreEqual('ATL 1', string.Join(',', FFake.Marked), 'genau ein Aufruf');
  Assert.AreEqual('removed 1,written,ask', string.Join(',', FLog));
  Assert.AreEqual(0, FPrompts.Messages, 'der Dialog sagt alles');
  Assert.AreEqual(0, Integer(Length(FMoves)), 'Abbruch im Dialog verschiebt nichts');
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTrackerVersionReleaseTests.QuestionNamesWhatHappens;
const
  cShared = 'Nutzen andere Projekte denselben Versionssatz, gilt sie auch dort als veröffentlicht.';
  cGap = sLineBreak + sLineBreak;
begin
  FPrompts.Accept := False;
  FFlow.Release(FStep);
  Assert.AreEqual('Version v1 von ATL als veröffentlicht markieren?' + cGap +
    '3 Issues sind noch offen. Danach fragt Atlas, wohin sie verschoben werden.' + cGap + cShared,
    FPrompts.Questions[0]);
  UseOpen(1);
  FFlow.Release(FStep);
  Assert.AreEqual('Version v1 von ATL als veröffentlicht markieren?' + cGap +
    '1 Issue ist noch offen. Danach fragt Atlas, wohin es verschoben wird.' + cGap + cShared, FPrompts.Questions[1]);
  UseOpen(0);
  FFlow.Release(FStep);
  Assert.AreEqual('Version v1 von ATL als veröffentlicht markieren?' + cGap + cShared, FPrompts.Questions[2]);
  // Ohne Sammelbefehl bleibt, was offen ist.
  FMover := nil;
  UseOpen(2);
  FFlow.Release(FStep);
  Assert.AreEqual('Version v1 von ATL als veröffentlicht markieren?' + cGap +
    '2 Issues sind noch offen und bleiben in dieser Version.' + cGap + cShared, FPrompts.Questions[3]);
end;

procedure TAtlasTrackerVersionReleaseTests.MilestoneQuestion;
const
  cGap = sLineBreak + sLineBreak;
begin
  UseMilestones;
  FPrompts.Accept := False;
  FFlow.Release(FStep);
  Assert.AreEqual('Meilenstein v1 von firma/atlas schließen?' + cGap +
    '3 Issues sind noch offen. Danach fragt Atlas, wohin sie verschoben werden.', FPrompts.Questions[0]);
  FMover := nil;
  FFlow.Release(FStep);
  Assert.AreEqual('Meilenstein v1 von firma/atlas schließen?' + cGap +
    '3 Issues sind noch offen und bleiben in diesem Meilenstein.', FPrompts.Questions[1]);
  UseOpen(1);
  FPrompts.Accept := True;
  FFlow.Release(FStep);
  Assert.AreEqual('Meilenstein v1 von firma/atlas schließen?' + cGap +
    '1 Issue ist noch offen und bleibt in diesem Meilenstein.', FPrompts.Questions[2]);
  Assert.AreEqual('Meilenstein v1 ist geschlossen. 1 Issue ist noch offen.', string.Join('|', FPrompts.Notes));
end;

procedure TAtlasTrackerVersionReleaseTests.NothingOpenNoDialog;
begin
  UseOpen(0);
  FFlow.Release(FStep);
  Assert.AreEqual('removed 1,written', string.Join(',', FLog));
  AssertSilent('nichts offen');
end;

procedure TAtlasTrackerVersionReleaseTests.UnknownCountIsNotNone;
const
  cUnknown = 'Wie viele Issues darin noch offen sind, ist nicht bekannt.';
begin
  FDialogs.Accept := False;
  FStep.Version.Counts := TAtlasTrackerVersionCounts.Unknown;
  FFlow.Release(FStep);
  Assert.IsTrue(FPrompts.Questions[0].Contains(cUnknown), FPrompts.Questions[0]);
  Assert.AreEqual(1, FDialogs.Count, 'die Liste zeigt, was offen ist');
  UseOpen(0);
  FStep.Version.Counts := TAtlasTrackerVersionCounts.Unknown;
  FFlow.Release(FStep);
  Assert.AreEqual(1, FDialogs.Count);
  Assert.AreEqual('v1 hat keine offenen Issues.', string.Join('|', FPrompts.Notes));
  // Ohne Sammelbefehl bleibt es beim Hinweis in der Frage.
  FMover := nil;
  FPrompts.Notes := nil;
  UseMilestones;
  FFlow.Release(FStep);
  Assert.IsTrue(FPrompts.Questions[2].Contains(cUnknown), FPrompts.Questions[2]);
  Assert.AreEqual('', string.Join('|', FPrompts.Notes));
end;

procedure TAtlasTrackerVersionReleaseTests.StillOpenIsOnlyMentioned;
begin
  FMover := nil;
  FFlow.Release(FStep);
  Assert.AreEqual('v1 ist veröffentlicht. 3 Issues sind noch offen.', string.Join('|', FPrompts.Notes));
  UseMover;
  FPrompts.Notes := nil;
  FStep.Snapshot.Versions := Copy(FStep.Snapshot.Versions, 0, 1);
  FFlow.Release(FStep);
  Assert.AreEqual('v1 ist veröffentlicht. 3 Issues sind noch offen.', string.Join('|', FPrompts.Notes), 'kein Ziel');
  Assert.AreEqual(0, FDialogs.Count);
  Assert.AreEqual(0, Integer(Length(FMoves)));
end;

procedure TAtlasTrackerVersionReleaseTests.RejectedMarkKeepsTheVersion;
begin
  FFake.MarkResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '');
  FFlow.Release(FStep);
  Assert.AreEqual('Keine Schreibrechte für v1 (403).', string.Join('|', FPrompts.Warnings));
  Assert.AreEqual('', string.Join(',', FLog), 'Stand bleibt');
  Assert.AreEqual(0, FDialogs.Count);
  Assert.AreEqual(1, Integer(Length(FFake.Marked)), 'nicht wiederholt');
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTrackerVersionReleaseTests.UnansweredMarkReloads;
begin
  FFake.MarkResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Timeout, 0, '');
  FFlow.Release(FStep);
  Assert.AreEqual('Der Tracker antwortet nicht (Zeitlimit).', string.Join('|', FPrompts.Warnings));
  Assert.AreEqual('written', string.Join(',', FLog), 'neu lesen, nichts herausnehmen');
  Assert.AreEqual(1, Integer(Length(FFake.Marked)), 'nicht wiederholt');
  Assert.AreEqual(0, FDialogs.Count);
end;

procedure TAtlasTrackerVersionReleaseTests.RightsLock;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := FStep.Call.Target;
  Assert.AreEqual('', FFlow.ReleaseLocked(mTarget), 'ohne Dienst');
  FRights := TFixedRights.Create(Default(TAtlasTrackerRights));
  Assert.AreEqual('', FFlow.ReleaseLocked(mTarget), 'unbekannt');
  Assert.AreEqual('', FFlow.MoveLocked(mTarget, FStep.Snapshot), 'unbekannt');
  Deny([TAtlasTrackerRight.UpdateIssue]);
  Assert.AreEqual('', FFlow.ReleaseLocked(mTarget), 'Markieren ändert nur das Projekt');
  Deny([TAtlasTrackerRight.UpdateProject]);
  Assert.AreEqual('', FFlow.MoveLocked(mTarget, FStep.Snapshot), 'Verschieben ändert nur Issues');
  Assert.AreEqual('UpdateProject@ATL', FFlow.ReleaseLocked(mTarget));
  FFlow.Release(FStep);
  AssertNothingSent('ohne Recht');
  Assert.AreEqual(0, Integer(Length(FPrompts.Questions)), 'keine Frage');
  Assert.AreEqual('UpdateProject@ATL', string.Join('|', FPrompts.Notes));
end;

procedure TAtlasTrackerVersionReleaseTests.MilestonesNeedTriage;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := FStep.Call.Target;
  mTarget.Provider := TAtlasTrackerTarget.cGitHub;
  Deny([TAtlasTrackerRight.UpdateIssue]);
  Assert.AreEqual('', FFlow.MoveLocked(mTarget, FStep.Snapshot), 'das Recht zum Bearbeiten entscheidet hier nicht');
  Deny([TAtlasTrackerRight.LinkIssue]);
  Assert.IsTrue(FFlow.MoveLocked(mTarget, FStep.Snapshot).StartsWith('LinkIssue'), 'ohne Triage');
end;

procedure TAtlasTrackerVersionReleaseTests.RightLostDuringDialogs;
begin
  FPrompts.OnConfirm :=
    procedure
    begin
      Deny([TAtlasTrackerRight.UpdateProject]);
    end;
  FFlow.Release(FStep);
  AssertNothingSent('bei der Frage');
  Assert.AreEqual('UpdateProject@ATL', string.Join('|', FPrompts.Notes));
  FRights := nil;
  FPrompts.Notes := nil;
  FDialogs.OnAsk :=
    procedure
    begin
      Deny([TAtlasTrackerRight.UpdateIssue]);
    end;
  FFlow.MoveOpen(FStep);
  AssertNothingSent('im Dialog');
  Assert.AreEqual('UpdateIssue@ATL', string.Join('|', FPrompts.Notes));
end;

procedure TAtlasTrackerVersionReleaseTests.MoveLocks;
var
  mSnapshot: TAtlasTrackerVersionSnapshot;
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := FStep.Call.Target;
  mSnapshot := FStep.Snapshot;
  Assert.AreEqual('', FFlow.MoveLocked(mTarget, mSnapshot));
  mSnapshot.Versions := Copy(mSnapshot.Versions, 0, 1);
  Assert.AreEqual('Es gibt keine andere unveröffentlichte Version. Legen Sie sie zuerst im Tracker an.',
    FFlow.MoveLocked(mTarget, mSnapshot));
  mSnapshot.Kind := TAtlasTrackerVersionKind.Milestone;
  Assert.AreEqual('Es gibt keinen anderen offenen Meilenstein. Legen Sie ihn zuerst auf GitHub an.',
    FFlow.MoveLocked(mTarget, mSnapshot));
  Deny([TAtlasTrackerRight.UpdateIssue]);
  Assert.AreEqual('UpdateIssue@ATL', FFlow.MoveLocked(mTarget, FStep.Snapshot));
  FMover := nil;
  Assert.AreEqual('Issues verschieben ist nicht verfügbar.', FFlow.MoveLocked(mTarget, FStep.Snapshot));
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('Issues verschieben ist nicht verfügbar.', string.Join('|', FPrompts.Notes));
  Assert.AreEqual(0, FFake.Max, 'nichts gelesen');
  AssertNothingSent('gesperrt');
end;

procedure TAtlasTrackerVersionReleaseTests.DialogShowsIssuesTargetsAndCommands;
begin
  FDialogs.Accept := False;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('v1', FDialogs.Ask.Source);
  Assert.AreEqual('ATL-1  Titel 1|ATL-2  Titel 2|ATL-3  Titel 3', string.Join('|', FDialogs.Ask.Lines));
  Assert.AreEqual(2, Integer(Length(FDialogs.Ask.Targets)));
  Assert.AreEqual('v2', FDialogs.Ask.Targets[0].Name, 'nächste spätere zuerst');
  Assert.AreEqual('v1 -> v2|v1 -> v3', string.Join('|', FDialogs.Ask.Commands));
  Assert.AreEqual(0, FDialogs.Ask.More);
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Version, FDialogs.Ask.Kind);
end;

procedure TAtlasTrackerVersionReleaseTests.MilestonesHaveNoCommand;
begin
  UseMilestones;
  FDialogs.Accept := False;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(0, Integer(Length(FDialogs.Ask.Commands)));
  Assert.AreEqual<TAtlasTrackerVersionKind>(TAtlasTrackerVersionKind.Milestone, FDialogs.Ask.Kind);
end;

procedure TAtlasTrackerVersionReleaseTests.RestBeyondTheLimitIsNamed;
const
  cMax = TAtlasTrackerVersionRelease.cMaxMove;
begin
  FDialogs.Accept := False;
  UseOpen(cMax);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(cMax, Integer(Length(FDialogs.Ask.Lines)));
  Assert.AreEqual(0, FDialogs.Ask.More, 'genau die Grenze');
  UseOpen(cMax + 140);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(cMax, Integer(Length(FDialogs.Ask.Lines)));
  Assert.AreEqual(140, FDialogs.Ask.More);
  FStep.Version.Counts := TAtlasTrackerVersionCounts.Unknown;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(TAtlasTrackerVersionCounts.cUnknown, FDialogs.Ask.More, 'ohne Zählung unbekannt');
  // GitHub zählt Pull Requests mit; die Zahl der Issues ist damit nicht bekannt.
  UseOpen(cMax + 140);
  UseMilestones;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(TAtlasTrackerVersionCounts.cUnknown, FDialogs.Ask.More, 'Meilenstein');
end;

procedure TAtlasTrackerVersionReleaseTests.MovesOnlyChecked;
begin
  FDialogs.All := False;
  FDialogs.Checked := TArray<Integer>.Create(0, 2);
  FDialogs.Target := 1;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('ATL: v1 -> v3 (2)', string.Join('|', FMoves));
  Assert.AreEqual('ATL-1,ATL-3', string.Join(',', FMovedKeys));
  Assert.AreEqual('2 Issues nach v3 verschoben.', string.Join('|', FPrompts.Notes));
  Assert.AreEqual(0, Integer(Length(FPrompts.Warnings)));
  Assert.AreEqual('written', FLog[High(FLog)]);
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTrackerVersionReleaseTests.OneIssueInSingular;
begin
  FDialogs.All := False;
  FDialogs.Checked := TArray<Integer>.Create(1);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('1 Issue nach v2 verschoben.', string.Join('|', FPrompts.Notes));
end;

procedure TAtlasTrackerVersionReleaseTests.MovesInBlocksWithProgress;
begin
  UseOpen(120);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('ATL: v1 -> v2 (50)|ATL: v1 -> v2 (50)|ATL: v1 -> v2 (20)', string.Join('|', FMoves));
  Assert.AreEqual(120, Integer(Length(FMovedKeys)));
  Assert.AreEqual('progress Verschiebe 0 von 120 …|progress Verschiebe 1 von 120 …|progress Verschiebe 50 von 120 …|' +
    'progress Verschiebe 51 von 120 …|progress Verschiebe 100 von 120 …|progress Verschiebe 101 von 120 …|' +
    'progress Verschiebe 120 von 120 …|progress |written', string.Join('|', FLog));
  Assert.AreEqual('120 Issues nach v2 verschoben.', string.Join('|', FPrompts.Notes));
end;

procedure TAtlasTrackerVersionReleaseTests.CancelStopsBetweenBlocks;
begin
  UseOpen(120);
  FOnMoved :=
    procedure
    begin
      FFlow.Cancel;
    end;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(1, Integer(Length(FMoves)), 'nur der laufende Block');
  Assert.AreEqual('50 von 120 Issues nach v2 verschoben.' + sLineBreak +
    'Nicht begonnen (70): ATL-51, ATL-52, ATL-53, ATL-54, ATL-55, ATL-56, ATL-57, ATL-58, ATL-59, ATL-60 … und 60 ' +
    'weitere', string.Join('|', FPrompts.Warnings));
  Assert.AreEqual('written', FLog[High(FLog)], 'Verschobenes bleibt verschoben');
  // Ein Abbruch gilt nur für seinen Lauf.
  FOnMoved := nil;
  FMoves := nil;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(3, Integer(Length(FMoves)));
end;

procedure TAtlasTrackerVersionReleaseTests.RejectedAreNamed;
var
  mLines: TArray<string>;
begin
  UseOpen(15);
  Answer(TAtlasTrackerVersionMoveOutcome.Rejected, 'gesperrt',
    function(ANumber: Integer): Boolean
    begin
      Result := ANumber > 3;
    end);
  FFlow.MoveOpen(FStep);
  mLines := FPrompts.Warnings[0].Split([sLineBreak]);
  Assert.AreEqual(12, Integer(Length(mLines)), 'Kopf, zehn Gründe, Rest');
  Assert.AreEqual('3 von 15 Issues nach v2 verschoben.', mLines[0]);
  Assert.AreEqual('ATL-4: gesperrt', mLines[1]);
  Assert.AreEqual('ATL-13: gesperrt', mLines[10]);
  Assert.AreEqual('… und 2 weitere', mLines[11]);
  Assert.AreEqual(0, Integer(Length(FPrompts.Notes)));
  Assert.AreEqual('written', FLog[High(FLog)]);
  // Alles abgelehnt: nichts geschrieben, also nichts neu zu laden.
  FLog := nil;
  FPrompts.Warnings := nil;
  UseOpen(1);
  Answer(TAtlasTrackerVersionMoveOutcome.Rejected, '',
    function(ANumber: Integer): Boolean
    begin
      Result := True;
    end);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('0 von 1 Issues nach v2 verschoben.' + sLineBreak + 'ATL-1', FPrompts.Warnings[0], 'ohne Grund');
  Assert.AreEqual('progress ', FLog[High(FLog)]);
end;

procedure TAtlasTrackerVersionReleaseTests.NoAnswerIsNotRejected;
begin
  UseOpen(120);
  Answer(TAtlasTrackerVersionMoveOutcome.Unclear, 'Zeitlimit.',
    function(ANumber: Integer): Boolean
    begin
      Result := ANumber = 7;
    end);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(1, Integer(Length(FMoves)), 'nach der abgebrochenen Verbindung nichts mehr');
  Assert.AreEqual('49 von 120 Issues nach v2 verschoben.' + sLineBreak +
    'ATL-7: Zeitlimit. Bitte im Tracker nachsehen, ob das Issue verschoben ist.' + sLineBreak +
    'Nicht begonnen (70): ATL-51, ATL-52, ATL-53, ATL-54, ATL-55, ATL-56, ATL-57, ATL-58, ATL-59, ATL-60 … und 60 ' +
    'weitere', string.Join('|', FPrompts.Warnings));
  Assert.AreEqual('written', FLog[High(FLog)]);
end;

procedure TAtlasTrackerVersionReleaseTests.UnclearIssuesKeepTheirReasons;
begin
  UseOpen(3);
  FOutcome :=
    function(const AKey: string): TAtlasTrackerVersionMoveItem
    begin
      Result := Default(TAtlasTrackerVersionMoveItem);
      Result.Key := AKey;
      Result.Outcome := TAtlasTrackerVersionMoveOutcome.Unclear;
      Result.Reason := 'Grund ' + AKey + '.';
    end;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('0 von 3 Issues nach v2 verschoben.' + sLineBreak + 'ATL-1: Grund ATL-1.' + sLineBreak +
    'ATL-2: Grund ATL-2.' + sLineBreak + 'ATL-3: Grund ATL-3.' + sLineBreak +
    'Bitte im Tracker nachsehen, ob diese 3 Issues verschoben sind.', string.Join('|', FPrompts.Warnings));
end;

procedure TAtlasTrackerVersionReleaseTests.NoUsableTargetNoDialog;
var
  mIndex: Integer;
begin
  UseMilestones;
  for mIndex := 1 to High(FStep.Snapshot.Versions) do
  begin
    FStep.Snapshot.Versions[mIndex].Name := 'v2 "final"';
  end;
  FDialogs.Ask := Default(TAtlasTrackerVersionMoveAsk);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('', FDialogs.Ask.Source, 'kein Dialog');
  Assert.AreEqual('Es gibt keinen anderen offenen Meilenstein. Legen Sie ihn zuerst auf GitHub an.',
    string.Join('|', FPrompts.Notes));
  AssertNothingSent('kein Ziel');
end;

procedure TAtlasTrackerVersionReleaseTests.MissingAnswersAreUnclear;
begin
  FMover :=
    function(const ACall: TAtlasTrackerCall; const AMove: TAtlasTrackerVersionMove;
      const ACancelled: TFunc<Boolean>; const AProgress: TAtlasTrackerVersionProgress):
      TArray<TAtlasTrackerVersionMoveItem>
    begin
      SetLength(Result, 1);
      Result[0] := Default(TAtlasTrackerVersionMoveItem);
      Result[0].Key := 'ATL-2';
      Result[0].Outcome := TAtlasTrackerVersionMoveOutcome.Changed;
    end;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('1 von 3 Issues nach v2 verschoben.' + sLineBreak +
    'ATL-1: Keine Antwort.' + sLineBreak + 'ATL-3: Keine Antwort.' + sLineBreak +
    'Bitte im Tracker nachsehen, ob diese 2 Issues verschoben sind.',
    string.Join('|', FPrompts.Warnings));
  UseMover;
  FPrompts.Warnings := nil;
  FLog := nil;
  FOnMoved :=
    procedure
    begin
      raise EFakeMoverError.Create('Baustein');
    end;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('0 von 3 Issues nach v2 verschoben.' + sLineBreak +
    'ATL-1: Keine Antwort.' + sLineBreak + 'ATL-2: Keine Antwort.' + sLineBreak + 'ATL-3: Keine Antwort.' +
    sLineBreak + 'Bitte im Tracker nachsehen, ob diese 3 Issues verschoben sind.',
    string.Join('|', FPrompts.Warnings));
  Assert.AreEqual('written', FLog[High(FLog)], 'neu lesen');
  Assert.IsFalse(FFlow.Busy);
end;

procedure TAtlasTrackerVersionReleaseTests.ReadErrorIsShown;
begin
  FFake.OpenError := TAtlasCiFetchError.Timeout;
  FFlow.MoveOpen(FStep);
  FFake.OpenError := TAtlasCiFetchError.NotFound;
  FFlow.MoveOpen(FStep);
  FFake.OpenError := TAtlasCiFetchError.Network;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('Der Tracker antwortet nicht (Zeitlimit).|Kein Zugang zum Tracker oder Token abgelehnt.|' +
    'Tracker nicht erreichbar.', string.Join('|', FPrompts.Warnings));
  Assert.AreEqual(0, FDialogs.Count);
  AssertNothingSent('Lesefehler');
end;

procedure TAtlasTrackerVersionReleaseTests.NoOpenIssuesAreMentioned;
begin
  UseOpen(0);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('v1 hat keine offenen Issues.', string.Join('|', FPrompts.Notes));
  Assert.AreEqual(0, FDialogs.Count);
  AssertNothingSent('nichts offen');
end;

procedure TAtlasTrackerVersionReleaseTests.TargetStaysAsClicked;
begin
  FDialogs.OnAsk :=
    procedure
    begin
      FStep.Call.Target.Project := 'NEU';
      FStep.Version := FStep.Snapshot.Versions[2];
      FStep.Snapshot.Versions := nil;
    end;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual('ATL: v1 -> v2 (3)', string.Join('|', FMoves));
  FStep.Snapshot.Versions := TArray<TAtlasTrackerVersion>.Create(Version('1', 'v1'), Version('2', 'v2'));
  FStep.Call.Target.Project := 'ATL';
  UseOpen(0);
  FPrompts.OnConfirm :=
    procedure
    begin
      FStep.Call.Target.Project := 'NEU';
      FStep.Version := FStep.Snapshot.Versions[1];
    end;
  FFlow.Release(FStep);
  Assert.AreEqual('ATL 1', string.Join('|', FFake.Marked));
end;

procedure TAtlasTrackerVersionReleaseTests.SecondCallWhileBusyIsIgnored;
begin
  FHold := True;
  FFlow.Release(FStep);
  Assert.IsTrue(FFlow.Busy, 'Auftrag läuft');
  FFlow.Release(FStep);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(1, Integer(Length(FPrompts.Questions)), 'keine zweite Frage');
  FHold := False;
  FDialogs.OnAsk :=
    procedure
    begin
      FFlow.Release(FStep);
      FFlow.MoveOpen(FStep);
    end;
  Deliver;
  Assert.AreEqual(1, Integer(Length(FFake.Marked)));
  Assert.AreEqual(1, FDialogs.Count);
  Assert.AreEqual(1, Integer(Length(FMoves)));
  Assert.IsFalse(FFlow.Busy, 'fertig');
end;

procedure TAtlasTrackerVersionReleaseTests.StopSilencesRunningJobs;
begin
  // Liste unterwegs.
  FHold := True;
  FFlow.MoveOpen(FStep);
  FFlow.Stop;
  Deliver;
  AssertNothingSent('Liste nach Stop');
  AssertSilent('Liste nach Stop');
  FFlow.Release(FStep);
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(0, Integer(Length(FPrompts.Questions)), 'nach Stop keine Frage');
  // Block unterwegs: kein weiterer, keine Meldung.
  FFlow := nil;
  FFlowRef := nil;
  TearDown;
  Setup;
  UseOpen(120);
  FOnMoved :=
    procedure
    begin
      FFlow.Stop;
    end;
  FFlow.MoveOpen(FStep);
  Assert.AreEqual(1, Integer(Length(FMoves)), 'kein Block nach Stop');
  Assert.AreEqual(0, FPrompts.Messages, 'keine Meldung nach Stop');
  Assert.AreEqual('progress Verschiebe 0 von 120 …|progress Verschiebe 1 von 120 …', string.Join('|', FLog));
end;

procedure TAtlasTrackerVersionReleaseTests.StopDuringDialogsSendsNothing;
begin
  FPrompts.OnConfirm :=
    procedure
    begin
      FFlow.Stop;
    end;
  FFlow.Release(FStep);
  AssertNothingSent('Stop bei der Frage');
  AssertSilent('Stop bei der Frage');
  TearDown;
  Setup;
  FDialogs.OnAsk :=
    procedure
    begin
      FFlow.Stop;
    end;
  FFlow.MoveOpen(FStep);
  AssertNothingSent('Stop im Dialog');
  Assert.AreEqual(0, FPrompts.Messages);
end;

procedure TAtlasTrackerVersionReleaseTests.FreedWhileRunning;
begin
  FHold := True;
  FFlow.MoveOpen(FStep);
  FFlow := nil;
  FFlowRef := nil;
  Deliver;
  AssertSilent('Liste');
  TearDown;
  Setup;
  FHold := True;
  FFlow.Release(FStep);
  FFlow := nil;
  FFlowRef := nil;
  Deliver;
  AssertSilent('Markieren');
  Assert.AreEqual('', string.Join(',', FLog));
end;

procedure TAtlasTrackerVersionReleaseTests.ProgressComesFromTheMainThread;
var
  mThread: TThread;
  mOther: Boolean;
begin
  FHold := True;
  FFlow.MoveOpen(FStep);
  Deliver;
  // Jetzt wartet der Sammelbefehl; seine Arbeit läuft wie im Hintergrundarbeiter in einem anderen Thread.
  mOther := False;
  FOnMoved :=
    procedure
    begin
      mOther := TThread.Current.ThreadID <> MainThreadID;
    end;
  mThread := TThread.CreateAnonymousThread(FWork);
  mThread.FreeOnTerminate := False;
  try
    mThread.Start;
    mThread.WaitFor;
    CheckSynchronize;
  finally
    mThread.Free;
  end;
  Assert.IsTrue(mOther, 'Arbeit in einem anderen Thread');
  Assert.IsFalse(FForeign, 'Fortschritt im Hauptthread');
  Assert.AreEqual('progress Verschiebe 0 von 3 …|progress Verschiebe 1 von 3 …|progress Verschiebe 3 von 3 …',
    string.Join('|', FLog));
  FDone();
  Assert.AreEqual('3 Issues nach v2 verschoben.', string.Join('|', FPrompts.Notes));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionReleaseTests);

end.
