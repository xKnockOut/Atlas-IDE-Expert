/// <summary>Tests des Fensters „Atlas-Ablauf“ (TAtlasFlowWindowView) ohne IDE: Besitz, Lösen und Ruhe ohne Fenster.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.FlowWindow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Flow;

type
  /// <summary>Das Fenster gehört seinem Besitzer und hält nach dem Lösen nichts mehr fest.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFlowWindowViewTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: IAtlasFlowWindow;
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
  Atlas.IDE.Tracker.Issues.Hosting.FlowWindow,
  Atlas.Tests.LifeToken;

procedure TAtlasFlowWindowViewTests.Setup;
begin
  FReceivers := 0;
  FWindow := TAtlasFlowWindowView.Create;
end;

procedure TAtlasFlowWindowViewTests.TearDown;
begin
  FWindow := nil;
end;

procedure TAtlasFlowWindowViewTests.Receive;
var
  mToken: IInterface;
begin
  mToken := TLifeToken.New(@FReceivers);
  FWindow.SetOnView(
    procedure(const AView: IAtlasFlowView)
    begin
      Assert.IsNotNull(mToken);
    end);
  FWindow.Prepare;
end;

procedure TAtlasFlowWindowViewTests.Detach;
begin
  FWindow.Release;
end;

procedure TAtlasFlowWindowViewTests.WithoutWindowNothingIsShown;
begin
  FWindow.Hide;
  FWindow.ApplyTheme;
  Assert.IsFalse(FWindow.Visible, 'nicht angemeldet');
  Assert.IsTrue(FWindow.View = nil, 'kein Inhalt');
  FWindow.Prepare;
  Assert.IsFalse(FWindow.Visible, 'angemeldet, aber nicht gezeigt');
  Assert.IsTrue(FWindow.View = nil, 'angemeldet ohne Inhalt');
end;

procedure TAtlasFlowWindowViewTests.ReleaseDropsReceiver;
begin
  TLifeToken.CheckDetach(@FReceivers, Receive, Detach);
end;

procedure TAtlasFlowWindowViewTests.LastReferenceFreesEverything;
begin
  Receive;
  FWindow := nil;
  Assert.AreEqual(0, FReceivers);
end;

procedure TAtlasFlowWindowViewTests.WindowsAreIndependent;
var
  mOther: IAtlasFlowWindow;
begin
  Receive;
  mOther := TAtlasFlowWindowView.Create;
  mOther.Release;
  Assert.AreEqual(1, FReceivers);
end;

end.
