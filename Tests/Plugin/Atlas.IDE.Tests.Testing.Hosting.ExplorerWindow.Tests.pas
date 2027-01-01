/// <summary>Tests des Fensters „Atlas-Tests“ (TAtlasIdeTestsExplorerWindow) ohne IDE: Besitz, Lösen und Ruhe ohne Fenster.</summary>
unit Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  /// <summary>Das Fenster gehört seinem Besitzer und hält nach dem Lösen nichts mehr fest.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasIdeTestsExplorerWindowTests = class
  private
    /// <summary>Prüfling.</summary>
    FWindow: IAtlasTestsExplorerWindow;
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
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.IDE.Tests.Testing.Hosting.ExplorerWindow,
  Atlas.Tests.LifeToken;

procedure TAtlasIdeTestsExplorerWindowTests.Setup;
begin
  FReceivers := 0;
  FWindow := TAtlasIdeTestsExplorerWindow.Create;
end;

procedure TAtlasIdeTestsExplorerWindowTests.TearDown;
begin
  FWindow := nil;
end;

procedure TAtlasIdeTestsExplorerWindowTests.Receive;
var
  mToken: IInterface;
begin
  mToken := TLifeToken.New(@FReceivers);
  FWindow.SetOnView(
    procedure(AView: IAtlasTestsExplorerView)
    begin
      Assert.IsNotNull(mToken);
    end);
  FWindow.Prepare;
end;

procedure TAtlasIdeTestsExplorerWindowTests.Detach;
begin
  FWindow.Release;
end;

procedure TAtlasIdeTestsExplorerWindowTests.WithoutWindowNothingIsShown;
begin
  FWindow.Hide;
  FWindow.DockTo(TAtlasActivitySide.Right);
  FWindow.ApplyTheme;
  Assert.IsFalse(FWindow.Visible, 'nicht angemeldet');
  Assert.IsTrue(FWindow.View = nil, 'kein Inhalt');
  FWindow.Prepare;
  Assert.IsFalse(FWindow.Visible, 'angemeldet, aber nicht gezeigt');
  Assert.IsTrue(FWindow.View = nil, 'angemeldet ohne Inhalt');
end;

procedure TAtlasIdeTestsExplorerWindowTests.ReleaseDropsReceiver;
begin
  TLifeToken.CheckDetach(@FReceivers, Receive, Detach);
end;

procedure TAtlasIdeTestsExplorerWindowTests.LastReferenceFreesEverything;
begin
  Receive;
  FWindow := nil;
  Assert.AreEqual(0, FReceivers);
end;

procedure TAtlasIdeTestsExplorerWindowTests.WindowsAreIndependent;
var
  mOther: IAtlasTestsExplorerWindow;
begin
  Receive;
  mOther := TAtlasIdeTestsExplorerWindow.Create;
  mOther.Release;
  Assert.AreEqual(1, FReceivers);
end;

end.
