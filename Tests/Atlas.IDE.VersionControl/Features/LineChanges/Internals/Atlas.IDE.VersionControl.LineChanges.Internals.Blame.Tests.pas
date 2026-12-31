/// <summary>Tests für die Zeilenhistorie der beobachteten Datei.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Internals.Blame.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LineChanges.Internals.Blame,
  Atlas.IDE.VersionControl.LineChanges.Internals.Turn,
  Atlas.Tests.LineWatchFake;

type
  /// <summary>Tests von TAtlasLineBlame mit nachgestellter Arbeitskopie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineBlameTests = class
  private
    /// <summary>Umgebung mit Arbeitskopie, Datei und Hintergrund.</summary>
    FFake: TFakeLineWatch;
    /// <summary>Prüfling.</summary>
    FBlame: IAtlasLoadingBlame;
    /// <summary>Abschnitt, zu dem geladen wird.</summary>
    FTurn: IAtlasEndingTurn;
    /// <summary>So oft kam ALoaded.</summary>
    FLoaded: Integer;
    /// <summary>Lädt blame der Datei der Umgebung.</summary>
    procedure Load;
  public
    /// <summary>Umgebung mit nachgestellter Arbeitskopie, dazu die Dienste der Historie.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt die Umgebung frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Want merkt vor, Load liest einmal und ordnet nach TakeHunks den Zeilen des Puffers zu.</summary>
    [Test]
    procedure LoadsAndAssigns;
    /// <summary>Misslingt blame, gibt es keine Einträge, ALoaded kommt trotzdem.</summary>
    [Test]
    procedure FailureLeavesNothing;
    /// <summary>Startet nichts im Hintergrund, läuft auch nichts; das nächste Want lädt wieder.</summary>
    [Test]
    procedure RefusedStaysDueless;
    /// <summary>Nach dem Ende des Abschnitts kommt nichts mehr an, auch wenn die Historie schon frei ist.</summary>
    [Test]
    procedure ExpiredTurnDropsTheAnswer;
    /// <summary>Nachrichten nachträglich gewollt: einmal neu laden; ohne geladenes blame nicht.</summary>
    [Test]
    procedure WantMessagesReloadsOnce;
    /// <summary>Reset vergisst Einträge, Nachrichten und das vorgemerkte Laden.</summary>
    [Test]
    procedure ResetForgets;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Diff,
  Atlas.VersionControl.Repository.Contract;

{ TAtlasLineBlameTests }

procedure TAtlasLineBlameTests.Setup;
begin
  FFake := TFakeLineWatch.Create;
  FBlame := TAtlasLineBlame.Create(FFake.Services, FFake.Hooks);
  FTurn := TAtlasLineTurn.Create;
  FLoaded := 0;
end;

procedure TAtlasLineBlameTests.TearDown;
begin
  FBlame := nil;
  FTurn := nil;
  FreeAndNil(FFake);
end;

procedure TAtlasLineBlameTests.Load;
begin
  FBlame.Load(FFake.Services.Vcs.ForFolder('', 0), FFake.FileName, FTurn,
    procedure
    begin
      Inc(FLoaded);
    end);
end;

procedure TAtlasLineBlameTests.LoadsAndAssigns;
var
  mEntry: Integer;
  mUnsaved: Boolean;
begin
  Assert.IsFalse(FBlame.Due, 'noch nichts gewollt');
  FBlame.Want;
  Assert.IsTrue(FBlame.Due);
  Load;
  FBlame.Want;
  Assert.IsFalse(FBlame.Due, 'läuft schon');
  Assert.IsFalse(FBlame.Ok);
  FFake.StepAll;
  Assert.IsTrue(FBlame.Due, 'während des Laufs wieder gewollt');
  Assert.AreEqual(1, FLoaded);
  Assert.IsTrue(FBlame.Ok);
  Assert.AreEqual('a|b|c', string.Join('|', FBlame.Disk));
  FBlame.TakeHunks(TTextDiff.Hunks(FBlame.Disk, TArray<string>.Create('a', 'neu', 'c', 'd')));
  Assert.IsTrue(FBlame.EntryAt(0, mEntry, mUnsaved));
  Assert.AreEqual(0, mEntry);
  Assert.IsFalse(mUnsaved);
  Assert.IsTrue(FBlame.EntryAt(1, mEntry, mUnsaved));
  Assert.AreEqual(-1, mEntry);
  Assert.IsTrue(mUnsaved);
  Assert.AreEqual('Mitte', FBlame.MessageOf(FBlame.Entry(1)), 'ohne Nachricht der Betreff');
end;

procedure TAtlasLineBlameTests.FailureLeavesNothing;
var
  mEntry: Integer;
  mUnsaved: Boolean;
begin
  FFake.BlameOutcome := TAtlasVcsOutcome.Failed;
  FFake.Blame := nil;
  FBlame.Want;
  Load;
  FFake.StepAll;
  Assert.AreEqual(1, FLoaded);
  Assert.IsFalse(FBlame.Ok);
  Assert.IsFalse(FBlame.HasEntry(0));
  Assert.IsFalse(FBlame.EntryAt(0, mEntry, mUnsaved));
  Assert.AreEqual(-1, mEntry);
end;

procedure TAtlasLineBlameTests.RefusedStaysDueless;
begin
  FFake.Refuse := True;
  FBlame.Want;
  Load;
  Assert.IsFalse(FBlame.Due);
  FBlame.Want;
  Assert.IsTrue(FBlame.Due, 'der Lauf gilt nicht als begonnen');
end;

procedure TAtlasLineBlameTests.ExpiredTurnDropsTheAnswer;
begin
  FBlame.Want;
  Load;
  FTurn.Expire;
  FBlame := nil;
  FFake.StepAll;
  Assert.AreEqual(0, FLoaded);
end;

procedure TAtlasLineBlameTests.WantMessagesReloadsOnce;
begin
  FFake.FullMessage := 'Anfang'#10#10'Closes #1';
  FBlame.WantMessages;
  Assert.IsFalse(FBlame.Due, 'blame fehlt noch');
  FFake.FullMessage := '';
  FBlame.Want;
  Load;
  FFake.StepAll;
  FBlame.WantMessages;
  Assert.IsFalse(FBlame.Due, 'niemand will sie');
  FFake.FullMessage := 'Anfang'#10#10'Closes #1';
  FBlame.WantMessages;
  Assert.IsTrue(FBlame.Due);
  Load;
  FFake.StepAll;
  Assert.AreEqual('Anfang'#10#10'Closes #1', FBlame.MessageOf(FBlame.Entry(0)));
  FBlame.WantMessages;
  Assert.IsFalse(FBlame.Due, 'schon mit Nachrichten geladen');
end;

procedure TAtlasLineBlameTests.ResetForgets;
begin
  FFake.FullMessage := 'ganz';
  FBlame.Want;
  Load;
  FFake.StepAll;
  FBlame.Want;
  FBlame.Reset;
  Assert.IsFalse(FBlame.Due);
  Assert.IsFalse(FBlame.Ok);
  Assert.IsFalse(FBlame.HasEntry(0));
  Assert.AreEqual(0, Integer(Length(FBlame.Disk)));
  Assert.AreEqual('Anfang', FBlame.MessageOf(FFake.Blame[0]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineBlameTests);

end.
