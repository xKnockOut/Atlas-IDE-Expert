/// <summary>Ablauf des Fensters „Atlas-Commits aufteilen“ (#2589) mit echtem Frame und nachgestelltem Server und
/// Verteiler.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Session.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Session;

type
  /// <summary>Verteiler, der den Plan merkt und vorgegebene Ergebnisse liefert.</summary>
  TFakeCommitSplit = class(TInterfacedObject, IAtlasVcsCommitSplit)
  public
    /// <summary>Ergebnis jedes Aufrufs.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Ergebnis von Apply.</summary>
    Applied: TAtlasVcsSplitResult;
    /// <summary>Grund gegen „Rückgängig“ für UndoState und Undo.</summary>
    UndoProblem: TAtlasVcsSplitProblem;
    /// <summary>Dateien, die laut Undo seit dem Aufteilen anders sind.</summary>
    UndoChanged: TArray<string>;
    /// <summary>Zuletzt übergebener Plan.</summary>
    Plan: TAtlasVcsSplitPlan;
    function Apply(const APlan: TAtlasVcsSplitPlan; out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
    function UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
    function Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
  end;

  /// <summary>TAtlasCommitSplitSession.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitSessionTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FFrame: TAtlasCommitSplitFrame;
    FSplit: TFakeCommitSplit;
    FSplitRef: IAtlasVcsCommitSplit;
    FSession: IAtlasCommitSplitSession;
    FProject: string;
    /// <summary>Argumente der letzten Anfrage und ihre Zahl.</summary>
    FAsked: string;
    FAskCount: Integer;
    /// <summary>Rückruf der offenen Anfrage.</summary>
    FReply: TProc<string>;
    /// <summary>Hört den Stand des Servers zur offenen Anfrage.</summary>
    FProgress: TAtlasCommitSplitProgress;
    /// <summary>Der Server läuft.</summary>
    FServer: Boolean;
    /// <summary>Arbeit im Hintergrund lässt sich starten.</summary>
    FWorker: Boolean;
    /// <summary>Ungespeicherte Dateien im Editor.</summary>
    FUnsaved: TArray<string>;
    /// <summary>Meldungen nach außen: „changed|“, „open C:\k\A.pas:3|“.</summary>
    FCalls: string;
    /// <summary>Dienste, die sofort und im selben Thread antworten.</summary>
    function Services: TAtlasCommitSplitServices;
    /// <summary>Beantwortet die offene Anfrage mit AJson.</summary>
    procedure Reply(const AJson: string);
    /// <summary>Lädt und beantwortet den Vorschlag unter Git.</summary>
    procedure LoadGit;
    /// <summary>Schließt das Zielmenü gleich nach dem Aufklappen: TPopupMenu.Popup kehrt sonst erst zurück, wenn
    /// jemand klickt, und der Test hängt.</summary>
    procedure CloseMenu(Sender: TObject);
    /// <summary>Wählt den Knoten ANode.</summary>
    procedure Select(ANode: Integer);
  public
    /// <summary>Frame mit Fenster und Ablauf mit nachgestellten Diensten; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Beendet den Ablauf und gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Beim Laden steht der Hinweis da, danach der Vorschlag.</summary>
    [Test]
    procedure LoadsProposal;
    /// <summary>Rechnet der Server länger, steht im Fenster, wie weit er ist.</summary>
    [Test]
    procedure ProgressIsShownWhileLoading;
    /// <summary>„Abbrechen“ beendet das Laden; „Rückgängig“ bleibt möglich, und die Antwort zählt nicht mehr.</summary>
    [Test]
    procedure StopEndsLoading;
    /// <summary>Hat sich die Aufteilung inzwischen geändert, soll der Server mit der alten aufhören; die Anzeige
    /// bleibt.</summary>
    [Test]
    procedure OutdatedRecalculationIsStopped;
    /// <summary>Ohne Projekt, ohne Server und ohne brauchbare Antwort steht der Grund im Fenster.</summary>
    [Test]
    procedure MissingProposalNamesReason;
    /// <summary>Verschieben zeigt sofort das Ergebnis und fragt nach; bis zur Antwort ist „Commits anlegen“ gesperrt.
    /// </summary>
    [Test]
    procedure MoveAsksAgain;
    /// <summary>Während einer Anfrage wird höchstens eine weitere nachgeholt, die alte Antwort zählt nicht.</summary>
    [Test]
    procedure OutdatedAnswerIsDropped;
    /// <summary>Scheitert das Nachrechnen, bleibt die Aufteilung mit einer Warnung stehen.</summary>
    [Test]
    procedure FailedRecalculationKeepsSplit;
    /// <summary>Tippen ändert Titel und Nachricht, ohne den Server zu fragen.</summary>
    [Test]
    procedure TypingNeedsNoServer;
    /// <summary>„Neue Gruppe“ steht am Ende und bietet ihren Titel an.</summary>
    [Test]
    procedure NewGroupOffersTitle;
    /// <summary>Unter SVN fragt das Laden ein zweites Mal, weil Dateien zusammengefasst wurden.</summary>
    [Test]
    procedure JoinedFilesAskOnce;
    /// <summary>Anlegen gibt den Plan weiter und zeigt die Commits; „Rückgängig“ bringt die Aufteilung
    /// zurück.</summary>
    [Test]
    procedure AppliesAndUndoes;
    /// <summary>Scheitert das Anlegen, bleibt die Aufteilung, und die Meldung nennt den Grund.</summary>
    [Test]
    procedure FailedApplyKeepsSplit;
    /// <summary>Kam unter SVN keine Datei in eine Liste, bleibt die Aufteilung mit einer Warnung stehen.</summary>
    [Test]
    procedure NothingCreatedKeepsSplit;
    /// <summary>Lässt sich kein Hintergrund starten, sind die Knöpfe wieder frei.</summary>
    [Test]
    procedure NoWorkerUnlocks;
    /// <summary>„Rückgängig“ geht auch für ein Aufteilen aus einer früheren Sitzung.</summary>
    [Test]
    procedure UndoesEarlierSplit;
    /// <summary>Gibt es einen neueren Commit, bleibt „Rückgängig“ gesperrt; bei Ausgewähltem nicht.</summary>
    [Test]
    procedure UndoProblemIsShown;
    /// <summary>Sind Dateien der Arbeitskopie ungespeichert, warnt das Fenster.</summary>
    [Test]
    procedure WarnsAboutUnsavedFiles;
    /// <summary>Wird eine Datei erst nach dem Vorschlag im Editor geändert, warnt der erste Klick auf „Commits
    /// anlegen“, der zweite legt an.</summary>
    [Test]
    procedure UnsavedFileStopsFirstApply;
    /// <summary>Ein unterbrochenes Aufteilen steht in der Meldung und lässt sich zurücknehmen; Dateien, die seitdem
    /// anders sind, nennt die Meldung danach.</summary>
    [Test]
    procedure InterruptedSplitCanBeUndone;
    /// <summary>Ließ sich der alte Stand nicht wiederherstellen, bleibt „Rückgängig“ möglich.</summary>
    [Test]
    procedure NotRestoredKeepsUndo;
    /// <summary>Beim erneuten Zeigen bleibt die Aufteilung desselben Projekts und wird geprüft, bei einem anderen
    /// nicht.</summary>
    [Test]
    procedure RefreshKeepsSplit;
    /// <summary>Haben sich die Dateien geändert, ersetzt der neue Vorschlag eine unberührte Aufteilung.</summary>
    [Test]
    procedure RefreshReplacesUntouchedSplit;
    /// <summary>Eine von Hand geänderte Aufteilung bleibt dann mit einer Warnung, bis der Benutzer neu vorschlägt.
    /// </summary>
    [Test]
    procedure RefreshKeepsEditedSplit;
    /// <summary>Kommt die Prüfung während einer anderen Anfrage, holt die nächste sie nach.</summary>
    [Test]
    procedure CheckWaitsForRunningAnswer;
    /// <summary>Server neu gestartet und Dateien geändert: Das Nachrechnen ersetzt die Handarbeit nicht und fragt nicht
    /// noch einmal (#4352).</summary>
    [Test]
    procedure RecalculationKeepsEditedSplit;
    /// <summary>Die Antwort eines früheren Ladens verfällt.</summary>
    [Test]
    procedure AnswerOfEarlierLoadExpires;
    /// <summary>Doppelklick öffnet die Datei am Block.</summary>
    [Test]
    procedure OpensBlock;
    /// <summary>Nach Close erreicht eine späte Antwort das Fenster nicht mehr.</summary>
    [Test]
    procedure LateAnswerAfterClose;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Providers.Plan,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame.Tests,
  Atlas.IDE.VersionControl.CommitSplit.Providers.Plan.Tests;

const
  /// <summary>Knoten des Vorschlags unter Git: Index, sein Block, „Eins“, seine Blöcke, „Zwei“.</summary>
  cOne = 2;
  cOneBlock = 3;
  /// <summary>Kennung in einer zweiten Antwort, ohne Dateien und Blöcke.</summary>
  cRecalculated = '{"vcs":true,"kind":"git","root":"/k","stamp":"s1","groups":[' +
    '{"kind":"staged","title":"Index","message":"Index","blocks":[0]},' +
    '{"kind":"change","title":"Eins","message":"Eins\n\n- neu","blocks":[3]},' +
    '{"kind":"change","title":"Zwei","message":"Zwei","blocks":[1,2]},' +
    '{"kind":"files","title":"Bild","message":"Bild","blocks":[4]}]}';

/// <summary>GitSplitAnswer als neuer Vorschlag, weil sich die Dateien geändert haben.</summary>
function StaleAnswer: string;
begin
  Result := GitSplitAnswer.Replace('"stamp":"s1"', '"stamp":"s2"').Replace('"vcs":true', '"vcs":true,"stale":true');
end;

{ TFakeCommitSplit }

function TFakeCommitSplit.Apply(const APlan: TAtlasVcsSplitPlan;
  out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
begin
  Plan := APlan;
  AResult := Applied;
  Result := Outcome;
end;

function TFakeCommitSplit.UndoState(out AProblem: TAtlasVcsSplitProblem): TAtlasVcsOutcome;
begin
  AProblem := UndoProblem;
  Result := Outcome;
end;

function TFakeCommitSplit.Undo(out AResult: TAtlasVcsSplitResult): TAtlasVcsOutcome;
begin
  AResult := Default(TAtlasVcsSplitResult);
  AResult.Problem := UndoProblem;
  if UndoProblem = TAtlasVcsSplitProblem.Interrupted then
  begin
    AResult.Problem := TAtlasVcsSplitProblem.None;
  end;
  AResult.ChangedFiles := UndoChanged;
  Result := Outcome;
end;

{ TAtlasCommitSplitSessionTests }

function TAtlasCommitSplitSessionTests.Services: TAtlasCommitSplitServices;
begin
  Result := Default(TAtlasCommitSplitServices);
  Result.Plan := TAtlasCommitSplitPlan.Create;
  Result.Frame :=
    function: TAtlasCommitSplitFrame
    begin
      Result := FFrame;
    end;
  Result.Ask :=
    function(const AArguments: string; const AProgress: TAtlasCommitSplitProgress;
      const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      if FServer then
      begin
        FAsked := AArguments;
        Inc(FAskCount);
        FReply := ADone;
        FProgress := AProgress;
      end;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FWorker;
      if FWorker then
      begin
        AWork();
        ADone();
      end;
    end;
  Result.Open :=
    function(AFolder: string): IAtlasVcsCommitSplit
    begin
      Result := FSplitRef;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := FProject;
    end;
  Result.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := FUnsaved;
    end;
  Result.OpenFile :=
    procedure(AFile: string; ALine: Integer)
    begin
      FCalls := FCalls + Format('open %s:%d|', [AFile, ALine]);
    end;
  Result.Changed :=
    procedure(AProject: string)
    begin
      FCalls := FCalls + 'changed|';
    end;
end;

procedure TAtlasCommitSplitSessionTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FProject := 'C:\k\Kasse.dproj';
  FServer := True;
  FWorker := True;
  FAskCount := 0;
  FSplit := TFakeCommitSplit.Create;
  FSplitRef := FSplit;
  FSplit.UndoProblem := TAtlasVcsSplitProblem.Nothing;
  FSplit.Applied.Commits := TArray<string>.Create('a41f09c2222', '7be210d3333', '1111111aaaa', '2222222bbbb');
  FForm := TForm.CreateNew(nil);
  FForm.ClientWidth := 700;
  FForm.ClientHeight := 600;
  FFrame := TAtlasCommitSplitFrame.Create(FForm);
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FFrame.TargetMenu.OnPopup := CloseMenu;
  FForm.Show;
  FSession := TAtlasCommitSplitSession.Create(Services);
  FSession.Wire(FFrame);
end;

procedure TAtlasCommitSplitSessionTests.TearDown;
begin
  FSession.Close;
  FSession := nil;
  FReply := nil;
  FProgress := nil;
  FSplitRef := nil;
  FSplit := nil;
  FreeAndNil(FForm);
  FFrame := nil;
  FUnsaved := nil;
  FAsked := '';
  FCalls := '';
  FProject := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasCommitSplitSessionTests.Reply(const AJson: string);
var
  mReply: TProc<string>;
begin
  Assert.IsTrue(Assigned(FReply), 'keine Anfrage offen');
  mReply := FReply;
  FReply := nil;
  mReply(AJson);
end;

procedure TAtlasCommitSplitSessionTests.LoadGit;
begin
  FSession.Load;
  Reply(GitSplitAnswer);
end;

procedure TAtlasCommitSplitSessionTests.CloseMenu(Sender: TObject);
begin
  // Gepostet: Erst die Nachrichtenschleife des offenen Menüs holt die Nachricht ab und beendet es.
  PostMessage(PopupList.Window, WM_CANCELMODE, 0, 0);
end;

procedure TAtlasCommitSplitSessionTests.Select(ANode: Integer);
begin
  SelectNode(FFrame.Tree, ANode);
end;

procedure TAtlasCommitSplitSessionTests.LoadsProposal;
begin
  FSession.EnsureData;
  Assert.AreEqual('Änderungen werden gelesen und gruppiert …', FFrame.EmptyNote.Caption);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Reply(GitSplitAnswer);
  Assert.AreEqual('4 Commits anlegen', FFrame.ApplyButton.Caption);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
  Assert.StartsWith('Kasse (Git) · ', FFrame.StatusLabel.Caption);
  FSession.EnsureData;
  Assert.AreEqual(1, FAskCount, 'geladen wird nur einmal von selbst');
end;

procedure TAtlasCommitSplitSessionTests.ProgressIsShownWhileLoading;
begin
  FSession.Load;
  Assert.IsTrue(FProgress('reading', 5, 9));
  Assert.AreEqual('Änderungen werden gelesen … 5 von 9 Dateien', FFrame.EmptyNote.Caption);
  Assert.AreEqual('Abbrechen', FFrame.ProposeButton.Caption);
  Assert.IsTrue(FProgress('messages', 0, 9));
  Assert.AreEqual('Nachrichten werden gebildet … 0 von 9 Dateien', FFrame.EmptyNote.Caption);
  Reply(GitSplitAnswer);
  Assert.AreEqual('4 Commits anlegen', FFrame.ApplyButton.Caption);
  Assert.AreEqual('Neu vorschlagen', FFrame.ProposeButton.Caption);
end;

procedure TAtlasCommitSplitSessionTests.StopEndsLoading;
begin
  FSplit.UndoProblem := TAtlasVcsSplitProblem.None;
  FSession.Load;
  FFrame.ProposeButton.Click;
  Assert.AreEqual('Abgebrochen. „Neu vorschlagen“ beginnt von vorn.', FFrame.EmptyNote.Caption);
  Assert.AreEqual('Neu vorschlagen', FFrame.ProposeButton.Caption);
  Assert.IsTrue(FFrame.UndoButton.Enabled);
  Assert.IsFalse(FProgress('reading', 5, 9), 'der Server soll aufhören');
  Reply(GitSplitAnswer);
  Assert.AreEqual('Abgebrochen. „Neu vorschlagen“ beginnt von vorn.', FFrame.EmptyNote.Caption);
  FFrame.ProposeButton.Click;
  Assert.AreEqual(2, FAskCount, 'neuer Vorschlag');
end;

procedure TAtlasCommitSplitSessionTests.OutdatedRecalculationIsStopped;
begin
  LoadGit;
  Select(cOne);
  FFrame.TreeMenu.Items[6].Click;
  Assert.IsTrue(FProgress('messages', 1, 4), 'die Antwort zählt noch');
  Assert.IsTrue(FFrame.Tree.Visible);
  Assert.AreEqual('Neu vorschlagen', FFrame.ProposeButton.Caption);
  FFrame.TreeMenu.Items[6].Click;
  Assert.IsFalse(FProgress('messages', 2, 4));
  Reply('');
  Assert.AreEqual(3, FAskCount, 'neu gefragt');
end;

procedure TAtlasCommitSplitSessionTests.MissingProposalNamesReason;
begin
  FServer := False;
  FSession.Load;
  Assert.AreEqual('Kein Vorschlag, weil der Atlas-Server nicht läuft.', FFrame.EmptyNote.Caption);
  FServer := True;
  FSession.Load;
  Reply('');
  Assert.StartsWith('Der Server hat keine Aufteilung geliefert.', FFrame.EmptyNote.Caption);
  FProject := '';
  FSession.Load;
  Assert.AreEqual('Das aktive Projekt liegt in keiner Arbeitskopie von Git oder SVN.', FFrame.EmptyNote.Caption);
  Assert.AreEqual(1, FAskCount);
end;

procedure TAtlasCommitSplitSessionTests.MoveAsksAgain;
begin
  LoadGit;
  Select(cOneBlock);
  FFrame.TreeMenu.Items[3].Click;
  FFrame.TargetMenu.Items[1].Click;
  Assert.AreEqual(2, FAskCount);
  Assert.Contains(FAsked, '"stamp":"s1"');
  Assert.DoesNotContain(FAsked, '"check"', 'Umsortieren liest die Dateien nicht neu');
  Assert.AreEqual(2, Integer(Length(FFrame.View.Data.Groups[2].Blocks)));
  Assert.IsFalse(FFrame.ApplyButton.Enabled, 'der Server rechnet noch');
  Assert.IsTrue(FFrame.MoveButton.Enabled);
  Reply(cRecalculated);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.AreEqual('Eins'#10#10'- neu', FFrame.View.Data.Groups[1].Message);
end;

procedure TAtlasCommitSplitSessionTests.OutdatedAnswerIsDropped;
begin
  LoadGit;
  Select(cOne);
  FFrame.TreeMenu.Items[6].Click;
  Assert.AreEqual(2, FAskCount);
  FFrame.TreeMenu.Items[6].Click;
  FFrame.Memo.Text := 'Anders';
  Assert.AreEqual(2, FAskCount, 'höchstens eine Anfrage');
  Reply(cRecalculated);
  Assert.AreEqual(3, FAskCount);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Assert.Contains(FAsked, '"title":"Anders"');
end;

procedure TAtlasCommitSplitSessionTests.FailedRecalculationKeepsSplit;
begin
  LoadGit;
  Select(cOne);
  FFrame.TreeMenu.Items[6].Click;
  Reply('');
  Assert.AreEqual('Nachrichten und Abhängigkeiten ließen sich nicht neu rechnen.', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.AreEqual('Zwei', FFrame.View.Data.Groups[1].Title);
  FFrame.TreeMenu.Items[6].Click;
  Assert.IsFalse(FFrame.NoteLabel.Visible, 'die Warnung galt dem Stand davor');
  Reply(cRecalculated);
  FServer := False;
  FFrame.TreeMenu.Items[5].Click;
  Assert.AreEqual('Nachrichten und Abhängigkeiten ließen sich nicht neu rechnen.', FFrame.NoteLabel.Caption);
end;

procedure TAtlasCommitSplitSessionTests.TypingNeedsNoServer;
begin
  LoadGit;
  Select(cOne);
  FFrame.Memo.Text := 'Anders' + sLineBreak + sLineBreak + '- A';
  Assert.AreEqual(1, FAskCount);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.StartsWith('2  Anders', FFrame.Tree.Items[cOne].Text);
  FFrame.ApplyButton.Click;
  Assert.AreEqual('Anders'#10#10'- A', FSplit.Plan.Messages[1]);
end;

procedure TAtlasCommitSplitSessionTests.NewGroupOffersTitle;
begin
  LoadGit;
  Select(cOneBlock);
  FFrame.GroupButton.Click;
  Assert.AreEqual('Neue Gruppe', FFrame.View.Data.Groups[4].Title);
  Assert.IsTrue(FFrame.Memo.Focused);
  Assert.AreEqual(Length('Neue Gruppe'), Integer(FFrame.Memo.SelLength));
  Assert.AreEqual('Nachricht zu Commit 5', FFrame.MemoCaption.Caption);
end;

procedure TAtlasCommitSplitSessionTests.JoinedFilesAskOnce;
begin
  FSession.Load;
  Reply(SvnSplitAnswer);
  Assert.AreEqual(2, FAskCount);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Reply('');
  Assert.AreEqual(2, FAskCount, 'nicht endlos');
  Assert.AreEqual('2 Änderungslisten anlegen', FFrame.ApplyButton.Caption);
end;

procedure TAtlasCommitSplitSessionTests.AppliesAndUndoes;
begin
  LoadGit;
  FFrame.ApplyButton.Click;
  Assert.AreEqual(4, Integer(Length(FSplit.Plan.Messages)));
  Assert.IsTrue(FSplit.Plan.StagedFirst);
  Assert.StartsWith('✓ 1  Index · a41f09c', FFrame.Tree.Items[0].Text);
  Assert.StartsWith('4 Commits angelegt.', FFrame.NoteLabel.Caption);
  Assert.IsFalse(FFrame.ApplyButton.Enabled);
  Assert.AreEqual('changed|', FCalls);
  FSplit.UndoProblem := TAtlasVcsSplitProblem.None;
  FFrame.UndoButton.Click;
  Assert.AreEqual('Das Aufteilen ist zurückgenommen.', FFrame.NoteLabel.Caption);
  Assert.StartsWith('1  Index', FFrame.Tree.Items[0].Text);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
  Assert.AreEqual(2, FAskCount, 'die Stände werden geprüft');
  Assert.Contains(FAsked, '"check":true');
  Assert.AreEqual('changed|changed|', FCalls);
end;

procedure TAtlasCommitSplitSessionTests.FailedApplyKeepsSplit;
begin
  LoadGit;
  FSplit.Applied := Default(TAtlasVcsSplitResult);
  FSplit.Applied.Problem := TAtlasVcsSplitProblem.Busy;
  FFrame.ApplyButton.Click;
  Assert.StartsWith('In der Arbeitskopie läuft ein Merge', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
  FSplit.Outcome := TAtlasVcsOutcome.TimedOut;
  FFrame.ApplyButton.Click;
  Assert.EndsWith('hat nicht rechtzeitig geantwortet.', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
end;

procedure TAtlasCommitSplitSessionTests.NothingCreatedKeepsSplit;
begin
  FSession.Load;
  Reply(SvnSplitAnswer);
  Reply('');
  FSplit.Applied := Default(TAtlasVcsSplitResult);
  FSplit.Applied.Commits := TArray<string>.Create('', '');
  FSplit.Applied.Skipped := TArray<string>.Create('/k/A.pas', '/k/B.pas');
  FFrame.ApplyButton.Click;
  Assert.StartsWith('Außen vor: 2 Dateien', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
  FSplit.Applied.Commits := TArray<string>.Create('', 'Atlas 2: Drei');
  FFrame.ApplyButton.Click;
  Assert.StartsWith('1 Änderungsliste angelegt.', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.UndoButton.Enabled);
end;

procedure TAtlasCommitSplitSessionTests.NoWorkerUnlocks;
begin
  LoadGit;
  FWorker := False;
  FFrame.ApplyButton.Click;
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.IsTrue(FFrame.NoteLabel.Visible);
end;

procedure TAtlasCommitSplitSessionTests.UndoesEarlierSplit;
begin
  FSplit.UndoProblem := TAtlasVcsSplitProblem.None;
  LoadGit;
  Assert.IsTrue(FFrame.UndoButton.Enabled);
  FFrame.UndoButton.Click;
  Assert.AreEqual(2, FAskCount, 'neuer Vorschlag');
  FSplit.UndoProblem := TAtlasVcsSplitProblem.Nothing;
  Reply(GitSplitAnswer);
  Assert.AreEqual('Das Aufteilen ist zurückgenommen.', FFrame.NoteLabel.Caption);
end;

procedure TAtlasCommitSplitSessionTests.UndoProblemIsShown;
begin
  LoadGit;
  FFrame.ApplyButton.Click;
  FSplit.UndoProblem := TAtlasVcsSplitProblem.IndexChanged;
  FFrame.UndoButton.Click;
  Assert.StartsWith('Rückgängig geht nicht: ', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.UndoButton.Enabled);
  FSplit.UndoProblem := TAtlasVcsSplitProblem.NotLatest;
  FFrame.UndoButton.Click;
  Assert.StartsWith('Rückgängig geht nicht mehr: ', FFrame.NoteLabel.Caption);
  Assert.IsFalse(FFrame.UndoButton.Enabled);
end;

procedure TAtlasCommitSplitSessionTests.WarnsAboutUnsavedFiles;
begin
  FUnsaved := TArray<string>.Create('/anders/X.pas');
  LoadGit;
  Assert.IsFalse(FFrame.NoteLabel.Visible);
  FUnsaved := TArray<string>.Create('/anders/X.pas', IncludeTrailingPathDelimiter('/k') + 'A.pas');
  LoadGit;
  Assert.StartsWith('Im Editor sind Dateien ungespeichert', FFrame.NoteLabel.Caption);
end;

procedure TAtlasCommitSplitSessionTests.UnsavedFileStopsFirstApply;
begin
  LoadGit;
  FUnsaved := TArray<string>.Create(IncludeTrailingPathDelimiter('/k') + 'A.pas');
  FFrame.ApplyButton.Click;
  Assert.StartsWith('Im Editor sind Dateien ungespeichert', FFrame.NoteLabel.Caption);
  Assert.AreEqual(0, Integer(Length(FSplit.Plan.Messages)));
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  FFrame.ApplyButton.Click;
  Assert.AreEqual(4, Integer(Length(FSplit.Plan.Messages)));
end;

procedure TAtlasCommitSplitSessionTests.InterruptedSplitCanBeUndone;
begin
  FSplit.UndoProblem := TAtlasVcsSplitProblem.Interrupted;
  FSplit.UndoChanged := TArray<string>.Create('C:\k\A.pas');
  LoadGit;
  Assert.StartsWith('Das letzte Aufteilen wurde unterbrochen.', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.UndoButton.Enabled);
  FFrame.UndoButton.Click;
  FSplit.UndoProblem := TAtlasVcsSplitProblem.Nothing;
  Reply(GitSplitAnswer);
  Assert.AreEqual('Das Aufteilen ist zurückgenommen. Seitdem geändert: A.pas.', FFrame.NoteLabel.Caption);
end;

procedure TAtlasCommitSplitSessionTests.NotRestoredKeepsUndo;
begin
  LoadGit;
  FSplit.Applied := Default(TAtlasVcsSplitResult);
  FSplit.Applied.Problem := TAtlasVcsSplitProblem.NotRestored;
  FFrame.ApplyButton.Click;
  Assert.IsTrue(FFrame.UndoButton.Enabled);
  FSplit.UndoProblem := TAtlasVcsSplitProblem.NotRestored;
  FFrame.UndoButton.Click;
  Assert.StartsWith('Das Zurücknehmen brach ab', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.UndoButton.Enabled);
end;

procedure TAtlasCommitSplitSessionTests.RefreshKeepsSplit;
begin
  LoadGit;
  FSession.Refresh;
  Assert.Contains(FAsked, '"groups"');
  Assert.Contains(FAsked, '"check":true');
  Assert.AreEqual('4 Commits anlegen', FFrame.ApplyButton.Caption);
  FProject := 'C:\k\Lager.dproj';
  FSession.Refresh;
  Assert.DoesNotContain(FAsked, '"groups"');
  Assert.AreEqual('Änderungen werden gelesen und gruppiert …', FFrame.EmptyNote.Caption);
end;

procedure TAtlasCommitSplitSessionTests.RefreshReplacesUntouchedSplit;
begin
  LoadGit;
  FSession.Refresh;
  Reply(StaleAnswer);
  Assert.AreEqual('s2', FFrame.View.Data.Stamp);
  Assert.AreEqual('Die Dateien haben sich geändert; der Vorschlag ist neu.', FFrame.NoteLabel.Caption);
end;

procedure TAtlasCommitSplitSessionTests.RefreshKeepsEditedSplit;
begin
  LoadGit;
  Select(cOne);
  FFrame.Memo.Text := 'Anders';
  FSession.Refresh;
  Reply(StaleAnswer);
  Assert.AreEqual('s1', FFrame.View.Data.Stamp);
  Assert.AreEqual('Anders', FFrame.View.Data.Groups[1].Title);
  Assert.StartsWith('Die Dateien haben sich geändert. Diese Aufteilung bleibt stehen', FFrame.NoteLabel.Caption);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  FFrame.ProposeButton.Click;
  Reply(StaleAnswer);
  Assert.AreEqual('s2', FFrame.View.Data.Stamp);
  FSession.Refresh;
  Reply(GitSplitAnswer.Replace('"vcs":true', '"vcs":true,"stale":true'));
  Assert.AreEqual('s1', FFrame.View.Data.Stamp, 'der neue Vorschlag ist unberührt');
end;

procedure TAtlasCommitSplitSessionTests.CheckWaitsForRunningAnswer;
begin
  LoadGit;
  Select(cOne);
  FFrame.TreeMenu.Items[6].Click;
  FSession.Refresh;
  Assert.DoesNotContain(FAsked, '"check"');
  Reply(cRecalculated);
  Assert.AreEqual(3, FAskCount);
  Assert.Contains(FAsked, '"check":true');
  Reply(StaleAnswer);
  Assert.AreEqual('s1', FFrame.View.Data.Stamp);
  Assert.AreEqual(4, FAskCount, 'Nachrichten und Abhängigkeiten fehlen noch');
  Assert.DoesNotContain(FAsked, '"check"');
  Reply(cRecalculated);
  Assert.IsTrue(FFrame.ApplyButton.Enabled);
  Assert.StartsWith('Die Dateien haben sich geändert.', FFrame.NoteLabel.Caption);
end;

procedure TAtlasCommitSplitSessionTests.RecalculationKeepsEditedSplit;
begin
  LoadGit;
  Select(cOne);
  FFrame.TreeMenu.Items[6].Click;
  Assert.AreEqual(2, FAskCount);
  Assert.DoesNotContain(FAsked, '"check"');
  Reply(StaleAnswer);
  Assert.AreEqual('s1', FFrame.View.Data.Stamp);
  Assert.AreEqual(2, FAskCount, 'keine weitere Anfrage');
  Assert.StartsWith('Die Dateien haben sich geändert. Diese Aufteilung bleibt stehen', FFrame.NoteLabel.Caption);
  FFrame.ProposeButton.Click;
  Reply(StaleAnswer);
  Assert.AreEqual('s2', FFrame.View.Data.Stamp, 'neuer Vorschlag auf Wunsch');
end;

procedure TAtlasCommitSplitSessionTests.AnswerOfEarlierLoadExpires;
var
  mEarlier: TProc<string>;
begin
  FSession.Load;
  mEarlier := FReply;
  FProject := 'C:\k\Lager.dproj';
  FSession.Load;
  mEarlier(GitSplitAnswer);
  Assert.AreEqual('Änderungen werden gelesen und gruppiert …', FFrame.EmptyNote.Caption);
  Assert.AreEqual(0, Integer(Length(FFrame.View.Data.Groups)));
end;

procedure TAtlasCommitSplitSessionTests.OpensBlock;
begin
  LoadGit;
  Select(cOneBlock);
  FFrame.Tree.OnDblClick(FFrame.Tree);
  Assert.AreEqual('open /k/A.pas:3|', FCalls);
end;

procedure TAtlasCommitSplitSessionTests.LateAnswerAfterClose;
begin
  FSession.Load;
  FSession.Close;
  Reply(GitSplitAnswer);
  Assert.AreEqual('Commits anlegen', FFrame.ApplyButton.Caption);
end;

end.
