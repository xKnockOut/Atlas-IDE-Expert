/// <summary>Tests des Stands der Änderungsmarken (#507): Laden, Vergleichen, blame und verfallene Antworten.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Watch.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.LineWatchFake;

type
  /// <summary>Tests von TAtlasLineWatch mit nachgestellter Arbeitskopie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineWatchTests = class
  private
    /// <summary>Umgebung des Prüflings.</summary>
    FFake: TFakeLineWatch;
  public
    /// <summary>Datei mit einer geänderten und einer neuen Zeile.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Umgebung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Stand laden, dann vergleichen: Änderungen, Zeilen und ein Neuzeichnen.</summary>
    [Test]
    procedure ComparesTheBufferWithTheBase;
    /// <summary>Ohne Arbeitskopie bleibt alles still, auch der Puffer wird nicht gelesen.</summary>
    [Test]
    procedure WithoutWorkingCopyNothingHappens;
    /// <summary>Tippen: Der Vergleich gilt nicht mehr und läuft erst nach der Tipp-Pause neu.</summary>
    [Test]
    procedure TypingMakesTheComparisonStale;
    /// <summary>Outdated liest den oberen Editor selbst.</summary>
    [Test]
    procedure OutdatedLooksAtTheTopEditor;
    /// <summary>Nach Reset und nach der Freigabe verfallen Antworten, die noch unterwegs sind.</summary>
    [Test]
    procedure AnswersExpireWithResetAndRelease;
    /// <summary>Ein Commit ändert die Marke: Stand und blame neu.</summary>
    [Test]
    procedure NewMarkerReadsAgain;
    /// <summary>Verschwindet die Datei aus der Versionsverwaltung, wird neu gezeichnet und es gibt keine
    /// Änderungen.</summary>
    [Test]
    procedure LostStandRemovesTheMarks;
    /// <summary>Eine fehlende Basis kommt in Worten an.</summary>
    [Test]
    procedure MissingBaseIsReported;
    /// <summary>Zeilen des Puffers finden ihren Eintrag von blame; neue und geänderte sind nicht gespeichert.</summary>
    [Test]
    procedure BlameFollowsTheBuffer;
    /// <summary>Ganze Nachrichten, wenn sie gewollt sind, sonst der Betreff.</summary>
    [Test]
    procedure MessagesOnlyWhenWanted;
    /// <summary>Hinter einem Merge kommt der eigentliche Commit nach der Antwort.</summary>
    [Test]
    procedure CommitBehindAMergeFollows;
    /// <summary>„Block stagen“ meldet das Ergebnis und liest danach den Stand neu.</summary>
    [Test]
    procedure StageReportsAndReadsAgain;
    /// <summary>Startet nichts, sagt Stage es dem Aufrufer.</summary>
    [Test]
    procedure StageNotStarted;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

{ TAtlasLineWatchTests }

procedure TAtlasLineWatchTests.Setup;
begin
  FFake := TFakeLineWatch.Create;
end;

procedure TAtlasLineWatchTests.TearDown;
begin
  FreeAndNil(FFake);
end;

procedure TAtlasLineWatchTests.ComparesTheBufferWithTheBase;
var
  mWatch: IAtlasLineWatch;
begin
  mWatch := FFake.NewWatch;
  mWatch.Start(FFake.FileName, FFake.Text);
  Assert.IsFalse(FFake.Track(mWatch), 'der Text ist noch der vom Start');
  Assert.IsFalse(mWatch.HeadOk);
  Assert.IsTrue(mWatch.Outdated, 'der Stand lädt noch');
  FFake.StepAll;
  Assert.IsTrue(mWatch.HeadOk);
  Assert.IsFalse(mWatch.Fresh, 'noch nicht verglichen');
  FFake.Track(mWatch);
  FFake.StepAll;
  Assert.IsTrue(mWatch.Fresh);
  Assert.IsFalse(mWatch.Outdated);
  Assert.AreEqual(2, Integer(Length(mWatch.Changes)), 'geändert und hinzugefügt');
  Assert.AreEqual('a|neu|c|d', string.Join('|', mWatch.Lines));
  Assert.IsTrue(mWatch.Compared.InIndex(0), 'steht schon im Staging-Bereich');
  Assert.IsTrue(mWatch.Compared.Stageable(1));
  Assert.AreEqual(1, FFake.Repaints);
  Assert.IsTrue(mWatch.IsWorkingCopy);
  Assert.AreEqual('workingCopy', mWatch.Base);
  Assert.AreEqual(FFake.FileName, mWatch.FileName);
  Assert.IsTrue(mWatch.VcsKind = TAtlasVcsKind.Git);
end;

procedure TAtlasLineWatchTests.WithoutWorkingCopyNothingHappens;
var
  mWatch: IAtlasLineWatch;
begin
  FFake.Unversioned := True;
  mWatch := FFake.NewWatch;
  mWatch.Start(FFake.FileName, FFake.Text);
  Assert.IsFalse(FFake.Track(mWatch));
  Assert.AreEqual(0, FFake.TextReads);
  Assert.AreEqual(0, Integer(Length(FFake.Work)));
  Assert.IsTrue(mWatch.VcsKind = TAtlasVcsKind.None);
end;

procedure TAtlasLineWatchTests.TypingMakesTheComparisonStale;
var
  mWatch: IAtlasLineWatch;
begin
  mWatch := FFake.Ready;
  FFake.Text := 'a';
  Assert.IsTrue(FFake.Track(mWatch), 'der Text ist anders');
  Assert.IsFalse(mWatch.Fresh);
  Assert.IsFalse(mWatch.Pending, 'zu diesem Text läuft nichts neu');
  Assert.AreEqual(0, Integer(Length(FFake.Work)), 'erst nach der Tipp-Pause');
end;

procedure TAtlasLineWatchTests.OutdatedLooksAtTheTopEditor;
var
  mWatch: IAtlasLineWatch;
begin
  mWatch := FFake.Ready;
  Assert.IsFalse(mWatch.Outdated);
  FFake.TopFile := 'Andere.pas';
  Assert.IsTrue(mWatch.Outdated, 'andere Datei vorn');
  FFake.TopFile := '';
  Assert.IsTrue(mWatch.Outdated, 'kein Editor');
  FFake.TopFile := FFake.FileName;
  FFake.Text := 'a';
  Assert.IsTrue(mWatch.Outdated, 'getippt seit dem letzten Takt');
  Assert.IsTrue(mWatch.Fresh, 'davon weiß Fresh noch nichts');
end;

procedure TAtlasLineWatchTests.AnswersExpireWithResetAndRelease;
var
  mWatch: IAtlasLineWatch;
  mTurn: IAtlasLineTurn;
begin
  mWatch := FFake.NewWatch;
  mWatch.Start(FFake.FileName, FFake.Text);
  FFake.Track(mWatch);
  mTurn := mWatch.Turn;
  Assert.IsTrue(mTurn.Valid);
  mWatch.Reset;
  Assert.IsFalse(mTurn.Valid, 'andere Datei');
  Assert.IsTrue(mWatch.Turn.Valid);
  FFake.StepAll;
  Assert.IsFalse(mWatch.HeadOk);
  Assert.IsFalse(mWatch.Blame.Ok);
  FFake.Settle(mWatch);
  Assert.IsTrue(mWatch.Fresh, 'danach geht es normal weiter');
  FFake.Marker := 'HEAD2';
  mWatch.Start(FFake.FileName, FFake.Text);
  FFake.Track(mWatch);
  Assert.AreNotEqual(0, Integer(Length(FFake.Work)));
  mTurn := mWatch.Turn;
  mWatch := nil;
  Assert.IsFalse(mTurn.Valid, 'freigegeben');
  FFake.StepAll;
  Assert.AreEqual(1, FFake.Repaints, 'nur der fertige Vergleich');
end;

procedure TAtlasLineWatchTests.NewMarkerReadsAgain;
var
  mWatch: IAtlasLineWatch;
begin
  mWatch := FFake.Ready;
  Assert.AreEqual(1, FFake.StandReads);
  // Start setzt die Uhr zurück, sonst prüft Track erst nach einer Sekunde.
  mWatch.Start(FFake.FileName, FFake.Text);
  FFake.Track(mWatch);
  FFake.StepAll;
  Assert.AreEqual(1, FFake.StandReads, 'gleiche Marke');
  FFake.Marker := 'HEAD2';
  mWatch.Start(FFake.FileName, FFake.Text);
  FFake.Track(mWatch);
  FFake.StepAll;
  Assert.AreEqual(2, FFake.StandReads);
  Assert.IsTrue(mWatch.Pending, 'blame ist neu: gleicher Text, neuer Vergleich');
end;

procedure TAtlasLineWatchTests.LostStandRemovesTheMarks;
var
  mWatch: IAtlasLineWatch;
begin
  mWatch := FFake.Ready;
  FFake.Stand.Outcome := TAtlasVcsOutcome.Failed;
  FFake.Marker := 'HEAD2';
  mWatch.Start(FFake.FileName, FFake.Text);
  FFake.Track(mWatch);
  FFake.StepAll;
  Assert.IsFalse(mWatch.HeadOk);
  Assert.AreEqual(0, Integer(Length(mWatch.Changes)));
  Assert.AreEqual(2, FFake.Repaints);
end;

procedure TAtlasLineWatchTests.MissingBaseIsReported;
var
  mWatch: IAtlasLineWatch;
begin
  FFake.Base := 'branch:develop';
  FFake.Stand.Fallback := True;
  mWatch := FFake.Ready;
  Assert.AreEqual(1, Integer(Length(FFake.Missing)));
  Assert.Contains(FFake.Missing[0], 'develop');
  Assert.IsTrue(mWatch.IsWorkingCopy, 'verglichen wird mit der Arbeitskopie');
end;

procedure TAtlasLineWatchTests.BlameFollowsTheBuffer;
var
  mWatch: IAtlasLineWatch;
  mEntry: Integer;
  mUnsaved: Boolean;
begin
  mWatch := FFake.NewWatch;
  Assert.IsFalse(mWatch.Blame.EntryAt(0, mEntry, mUnsaved), 'noch nichts geladen');
  FFake.Settle(mWatch);
  Assert.IsTrue(mWatch.Blame.Ok);
  Assert.IsTrue(mWatch.Blame.EntryAt(0, mEntry, mUnsaved));
  Assert.AreEqual(0, mEntry);
  Assert.IsFalse(mUnsaved);
  Assert.IsTrue(mWatch.Blame.EntryAt(1, mEntry, mUnsaved));
  Assert.IsTrue(mUnsaved, 'im Puffer geändert');
  Assert.AreEqual(-1, mEntry);
  Assert.IsTrue(mWatch.Blame.EntryAt(2, mEntry, mUnsaved));
  Assert.AreEqual(2, mEntry);
  Assert.IsTrue(mWatch.Blame.HasEntry(2));
  Assert.IsFalse(mWatch.Blame.HasEntry(3));
  Assert.IsFalse(mWatch.Blame.HasEntry(-1));
end;

procedure TAtlasLineWatchTests.MessagesOnlyWhenWanted;
var
  mWatch: IAtlasLineWatch;
begin
  mWatch := FFake.Ready;
  Assert.AreEqual('Anfang', mWatch.Blame.MessageOf(mWatch.Blame.Entry(0)));
  // Der Tracker schaltet die Issues ein: blame lädt samt Nachrichten neu.
  FFake.FullMessage := 'Anfang'#10#10'Closes #1';
  mWatch.Start(FFake.FileName, FFake.Text);
  FFake.Track(mWatch);
  FFake.StepAll;
  Assert.AreEqual('Anfang'#10#10'Closes #1', mWatch.Blame.MessageOf(mWatch.Blame.Entry(0)));
  Assert.AreEqual('Mitte', mWatch.Blame.MessageOf(mWatch.Blame.Entry(1)), 'ohne Nachricht der Betreff');
end;

procedure TAtlasLineWatchTests.CommitBehindAMergeFollows;
var
  mWatch: IAtlasLineWatch;
  mCommit: TAtlasLineCommit;
  mChanged: Integer;
  mOnChanged: TProc;
begin
  FFake.Origin.Revision := 'dead1';
  FFake.Origin.Author := 'Udo';
  FFake.Origin.Message := 'Ursprung'#10'mehr';
  FFake.Origin.Merge := 'beef2';
  mWatch := FFake.Ready;
  mChanged := 0;
  mOnChanged :=
    procedure
    begin
      Inc(mChanged);
    end;
  mCommit := mWatch.CommitOf(0, 0, mOnChanged);
  Assert.AreEqual('abc1', mCommit.Entry.Revision, 'erst blame');
  Assert.AreEqual('', mCommit.Merge);
  FFake.StepAll;
  Assert.AreEqual(1, mChanged);
  mCommit := mWatch.CommitOf(0, 0, mOnChanged);
  Assert.AreEqual('dead1', mCommit.Entry.Revision);
  Assert.AreEqual('Ursprung', mCommit.Entry.Summary);
  Assert.AreEqual('Ursprung'#10'mehr', mCommit.Message);
  Assert.AreEqual('beef2', mCommit.Merge);
end;

procedure TAtlasLineWatchTests.StageReportsAndReadsAgain;
var
  mWatch: IAtlasLineWatch;
  mOutcome: TAtlasStageOutcome;
begin
  mWatch := FFake.Ready;
  FFake.StageOutcome := TAtlasStageOutcome.Unencodable;
  mOutcome := TAtlasStageOutcome.Failed;
  Assert.IsTrue(mWatch.Stage(1,
    procedure(AOutcome: TAtlasStageOutcome)
    begin
      mOutcome := AOutcome;
    end));
  FFake.StepAll;
  Assert.IsTrue(mOutcome = TAtlasStageOutcome.Unencodable);
  FFake.Track(mWatch);
  FFake.StepAll;
  Assert.AreEqual(2, FFake.StandReads);
end;

procedure TAtlasLineWatchTests.StageNotStarted;
var
  mWatch: IAtlasLineWatch;
  mReported: Boolean;
begin
  mWatch := FFake.Ready;
  FFake.Refuse := True;
  mReported := False;
  Assert.IsFalse(mWatch.Stage(1,
    procedure(AOutcome: TAtlasStageOutcome)
    begin
      mReported := True;
    end));
  Assert.IsFalse(mReported);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineWatchTests);

end.
