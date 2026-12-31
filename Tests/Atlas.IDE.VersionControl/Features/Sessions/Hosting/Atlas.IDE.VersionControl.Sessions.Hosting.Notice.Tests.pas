unit Atlas.IDE.VersionControl.Sessions.Hosting.Notice.Tests;

// Hinweis „Sitzung je Branch“ (#513): drei Antworten, Verhalten der Benachrichtigungszentrale, Angebot zu einem
// anderen Branch verschwindet.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Sessions.Contract,
  Atlas.IDE.VersionControl.Sessions.Hosting.Notice;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionNoticeTests = class
  private
    FNotice: TAtlasBranchSessionNotice;
    FAnswers: string;
    FActive: Boolean;
    /// <summary>Angebot für ABranch mit zwei Dateien zeigen.</summary>
    procedure Offer(const ABranch: string);
    /// <summary>Steht ein Hinweis auf dem Bildschirm?</summary>
    function Shown: Boolean;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OfferShowsThreeAnswers;
    [Test]
    procedure AnswersReachTheirAction;
    [Test]
    procedure CollectedOfferStaysInTheCenter;
    [Test]
    procedure OfferForAnotherBranchCloses;
    [Test]
    procedure DismissTakesTheOfferAway;
    /// <summary>Steht ein anderes Programm vorn, wartet der Hinweis: Er blendet sich sonst ungesehen aus.</summary>
    [Test]
    procedure OfferWaitsForTheIde;
    /// <summary>Auch ein wartender Hinweis verschwindet mit dem Branch.</summary>
    [Test]
    procedure WaitingOfferCanBeDropped;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.VersionControl.Sessions.Hosting.Texts;

const
  cBranch = 'feature/kasse';

{ TAtlasBranchSessionNoticeTests }

procedure TAtlasBranchSessionNoticeTests.SetUp;
var
  mServices: TAtlasBranchSessionNoticeServices;
begin
  FAnswers := '';
  FActive := True;
  mServices.Active :=
    function: Boolean
    begin
      Result := FActive;
    end;
  mServices.Colors :=
    function: TAtlasColors
    begin
      Result := TAtlasColors.Light;
    end;
  mServices.Restore :=
    procedure
    begin
      FAnswers := FAnswers + 'R';
    end;
  mServices.Always :=
    procedure
    begin
      FAnswers := FAnswers + 'I';
    end;
  FNotice := TAtlasBranchSessionNotice.Create(mServices);
end;

procedure TAtlasBranchSessionNoticeTests.TearDown;
begin
  FreeAndNil(FNotice);
  FAnswers := '';
  TAtlasNotificationCenter.ReleaseDefault;
end;

procedure TAtlasBranchSessionNoticeTests.Offer(const ABranch: string);
var
  mNews: TAtlasBranchSessionNews;
begin
  mNews := Default(TAtlasBranchSessionNews);
  mNews.Kind := TAtlasBranchSessionNewsKind.Offer;
  mNews.Branch := ABranch;
  mNews.Files := 2;
  FNotice.Offer(mNews);
end;

function TAtlasBranchSessionNoticeTests.Shown: Boolean;
begin
  Result := (FNotice.Toast <> nil) and FNotice.Toast.IsShown;
end;

procedure TAtlasBranchSessionNoticeTests.OfferShowsThreeAnswers;
begin
  Offer(cBranch);
  Assert.IsTrue(Shown, 'Hinweis zu sehen');
  Assert.AreEqual(TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.Title), FNotice.Toast.Title);
  Assert.Contains(FNotice.Toast.Text, cBranch);
  Assert.AreEqual(3, Integer(Length(FNotice.Toast.Actions)));
  Assert.AreEqual(TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.ActionRestore), FNotice.Toast.Actions[0]);
  Assert.AreEqual(TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.ActionLater), FNotice.Toast.Actions[1]);
  Assert.AreEqual(TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.ActionAlways), FNotice.Toast.Actions[2]);
end;

procedure TAtlasBranchSessionNoticeTests.AnswersReachTheirAction;
begin
  Offer(cBranch);
  FNotice.Toast.ClickAction(1);
  Assert.AreEqual('', FAnswers, 'Nicht jetzt tut nichts');
  Assert.IsFalse(Shown);
  Offer(cBranch);
  FNotice.Toast.ClickAction(0);
  Offer(cBranch);
  FNotice.Toast.ClickAction(2);
  Assert.AreEqual('RI', FAnswers);
end;

procedure TAtlasBranchSessionNoticeTests.CollectedOfferStaysInTheCenter;
var
  mCenter: TAtlasNotificationCenter;
  mEnabled: Boolean;
begin
  mCenter := TAtlasNotificationCenter.DefaultCenter;
  mEnabled := mCenter.Enabled;
  mCenter.Enabled := True;
  mCenter.SetMode(TAtlasNotificationSources.cBranchSession, TAtlasNotificationMode.Collect);
  try
    Offer(cBranch);
    Assert.IsFalse(Shown, 'nur sammeln');
    Assert.AreEqual(1, Integer(Length(mCenter.Items(TAtlasNotificationSources.cBranchSession))));
  finally
    mCenter.SetMode(TAtlasNotificationSources.cBranchSession, TAtlasNotificationMode.Show);
    mCenter.Clear;
    mCenter.Enabled := mEnabled;
  end;
end;

procedure TAtlasBranchSessionNoticeTests.OfferForAnotherBranchCloses;
begin
  FNotice.BranchIs(cBranch);
  Offer(cBranch);
  FNotice.BranchIs(cBranch);
  Assert.IsTrue(Shown, 'gleicher Branch');
  FNotice.BranchIs('main');
  Assert.IsFalse(Shown, 'anderer Branch');
end;

procedure TAtlasBranchSessionNoticeTests.DismissTakesTheOfferAway;
begin
  // Ohne Hinweis passiert nichts; wer selbst wiederherstellt, braucht das Angebot nicht mehr.
  FNotice.Dismiss;
  Assert.IsFalse(Shown, 'noch keiner gezeigt');
  Offer(cBranch);
  FNotice.Dismiss;
  Assert.IsFalse(Shown);
  Assert.AreEqual('', FAnswers, 'keine Antwort');
end;

procedure TAtlasBranchSessionNoticeTests.OfferWaitsForTheIde;
begin
  FActive := False;
  Offer(cBranch);
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'die IDE liegt hinten');
  FActive := True;
  FNotice.ShowWaiting;
  Assert.IsTrue(Shown);
  FNotice.Toast.ClickAction(1);
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown, 'nur einmal');
end;

procedure TAtlasBranchSessionNoticeTests.WaitingOfferCanBeDropped;
begin
  FActive := False;
  Offer(cBranch);
  FNotice.BranchIs('main');
  FActive := True;
  FNotice.ShowWaiting;
  Assert.IsFalse(Shown);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionNoticeTests);

end.
