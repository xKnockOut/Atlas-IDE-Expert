/// <summary>Tests des Fensters „Atlas-Board“ (TAtlasBoardWindowView) ohne IDE: Besitz, Lösen und Ruhe ohne Fenster.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardWindow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Board;

type
  /// <summary>Das Fenster gehört seinem Besitzer und hält nach dem Lösen nichts mehr fest.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardWindowViewTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: IAtlasBoardWindow;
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
    /// <summary>Vor dem Anmelden sind alle Befehle erlaubt und wirkungslos.</summary>
    [Test]
    procedure BeforePrepareNothingHappens;
    /// <summary>Anmelden allein legt weder Fenster noch Inhalt an.</summary>
    [Test]
    procedure PrepareShowsNothing;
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
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.BoardWindow,
  Atlas.Tests.LifeToken;

procedure TAtlasBoardWindowViewTests.Setup;
begin
  FReceivers := 0;
  FWindow := TAtlasBoardWindowView.Create;
end;

procedure TAtlasBoardWindowViewTests.TearDown;
begin
  FWindow := nil;
end;

procedure TAtlasBoardWindowViewTests.Receive;
var
  mToken: IInterface;
begin
  mToken := TLifeToken.New(@FReceivers);
  FWindow.SetOnView(
    procedure(const AView: IAtlasBoardView)
    begin
      Assert.IsNotNull(mToken);
    end);
  FWindow.Prepare;
end;

procedure TAtlasBoardWindowViewTests.Detach;
begin
  FWindow.Release;
end;

procedure TAtlasBoardWindowViewTests.BeforePrepareNothingHappens;
begin
  FWindow.Hide;
  FWindow.DockTo(TAtlasActivitySide.Right);
  FWindow.ApplyTheme;
  Assert.IsFalse(FWindow.Visible, 'nicht angemeldet');
  Assert.IsTrue(FWindow.View = nil, 'kein Inhalt');
end;

procedure TAtlasBoardWindowViewTests.PrepareShowsNothing;
begin
  FWindow.Prepare;
  Assert.IsFalse(FWindow.Visible, 'angemeldet, aber nicht gezeigt');
  Assert.IsTrue(FWindow.View = nil, 'angemeldet ohne Inhalt');
end;

procedure TAtlasBoardWindowViewTests.ReleaseDropsReceiver;
begin
  TLifeToken.CheckDetach(@FReceivers, Receive, Detach);
end;

procedure TAtlasBoardWindowViewTests.LastReferenceFreesEverything;
begin
  Receive;
  FWindow := nil;
  Assert.AreEqual(0, FReceivers);
end;

procedure TAtlasBoardWindowViewTests.WindowsAreIndependent;
var
  mOther: IAtlasBoardWindow;
begin
  Receive;
  mOther := TAtlasBoardWindowView.Create;
  mOther.Release;
  Assert.AreEqual(1, FReceivers);
end;

end.
