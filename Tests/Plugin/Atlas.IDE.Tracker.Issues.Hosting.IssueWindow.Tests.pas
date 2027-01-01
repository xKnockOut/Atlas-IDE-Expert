/// <summary>Tests des Fensters „Atlas-Issue“ (TAtlasIssueWindowView) ohne IDE: Besitz, Lösen und Ruhe ohne Fenster.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueWindow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Das Fenster gehört seinem Besitzer und hält nach dem Lösen nichts mehr fest.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueWindowViewTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: IAtlasIssueWindow;
    /// <summary>Empfänger, die noch jemand hält.</summary>
    FReceivers: Integer;
    /// <summary>Meldet das Fenster mit einem neuen Empfänger an.</summary>
    procedure Receive;
    /// <summary>Löst das Fenster.</summary>
    procedure Detach;
  public
    /// <summary>Neues Fensterobjekt, noch nicht angemeldet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Fensterobjekt loslassen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne angelegtes Fenster gibt es keinen Inhalt, auch nicht nach dem Anmelden.</summary>
    [Test]
    procedure WithoutWindowNothingIsShown;
    /// <summary>Release löst den Empfänger; danach lässt sich das Fenster neu anmelden.</summary>
    [Test]
    procedure ReleaseDropsReceiver;
    /// <summary>Der letzte Verweis löst den Empfänger auch ohne Release.</summary>
    [Test]
    procedure LastReferenceFreesEverything;
    /// <summary>Zwei Fensterobjekte teilen sich keinen Zustand.</summary>
    [Test]
    procedure WindowsAreIndependent;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.IssueWindow,
  Atlas.Tests.LifeToken;

procedure TAtlasIssueWindowViewTests.Setup;
begin
  FReceivers := 0;
  FWindow := TAtlasIssueWindowView.Create(nil);
end;

procedure TAtlasIssueWindowViewTests.TearDown;
begin
  FWindow := nil;
end;

procedure TAtlasIssueWindowViewTests.Receive;
var
  mToken: IInterface;
begin
  mToken := TLifeToken.New(@FReceivers);
  FWindow.Prepare(
    procedure(AView: IAtlasIssueView)
    begin
      Assert.IsNotNull(mToken);
    end);
end;

procedure TAtlasIssueWindowViewTests.Detach;
begin
  FWindow.Release;
end;

procedure TAtlasIssueWindowViewTests.WithoutWindowNothingIsShown;
begin
  Assert.IsTrue(FWindow.Existing = nil, 'nicht angemeldet');
  FWindow.Prepare(nil);
  Assert.IsTrue(FWindow.Existing = nil, 'angemeldet ohne Inhalt');
end;

procedure TAtlasIssueWindowViewTests.ReleaseDropsReceiver;
begin
  TLifeToken.CheckDetach(@FReceivers, Receive, Detach);
end;

procedure TAtlasIssueWindowViewTests.LastReferenceFreesEverything;
begin
  Receive;
  FWindow := nil;
  Assert.AreEqual(0, FReceivers);
end;

procedure TAtlasIssueWindowViewTests.WindowsAreIndependent;
var
  mOther: IAtlasIssueWindow;
begin
  Receive;
  mOther := TAtlasIssueWindowView.Create(nil);
  mOther.Release;
  Assert.AreEqual(1, FReceivers);
end;

end.
