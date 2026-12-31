unit Atlas.IDE.Welcome.Core.AutoOpen.Tests;

// Wann sich die Willkommensseite nach dem Schließen des letzten Projekts von selbst öffnet.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeAutoOpenTests = class
  public
    [Test]
    procedure OpensWhenLastProjectClosed;
    [Test]
    procedure StaysClosedWhileProjectsRemain;
    [Test]
    procedure StaysClosedWhenSwitchedOff;
    [Test]
    procedure StaysClosedWhenIdeEnds;
  end;

implementation

uses
  Atlas.IDE.Welcome.Core.AutoOpen;

{ TAtlasWelcomeAutoOpenTests }

procedure TAtlasWelcomeAutoOpenTests.OpensWhenLastProjectClosed;
begin
  Assert.IsTrue(TAtlasWelcomeAutoOpen.AfterProjectClosed(True, True, 0, True, False));
end;

procedure TAtlasWelcomeAutoOpenTests.StaysClosedWhileProjectsRemain;
begin
  // Noch ein Projekt der Gruppe offen, oder die Zahl ist unbekannt.
  Assert.IsFalse(TAtlasWelcomeAutoOpen.AfterProjectClosed(True, True, 1, True, False));
  Assert.IsFalse(TAtlasWelcomeAutoOpen.AfterProjectClosed(True, True, -1, True, False));
  // Schon sichtbar: nicht noch einmal nach vorn holen.
  Assert.IsFalse(TAtlasWelcomeAutoOpen.AfterProjectClosed(True, True, 0, True, True));
end;

procedure TAtlasWelcomeAutoOpenTests.StaysClosedWhenSwitchedOff;
begin
  Assert.IsFalse(TAtlasWelcomeAutoOpen.AfterProjectClosed(False, True, 0, True, False), 'welcomePage.enabled aus');
  Assert.IsFalse(TAtlasWelcomeAutoOpen.AfterProjectClosed(True, False, 0, True, False),
    'welcomePage.openWhenNoProject aus');
end;

procedure TAtlasWelcomeAutoOpenTests.StaysClosedWhenIdeEnds;
begin
  // Beim Beenden schließt die IDE alle Projekte; dann kein Fenster mehr öffnen.
  Assert.IsFalse(TAtlasWelcomeAutoOpen.AfterProjectClosed(True, True, 0, False, False));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeAutoOpenTests);

end.
