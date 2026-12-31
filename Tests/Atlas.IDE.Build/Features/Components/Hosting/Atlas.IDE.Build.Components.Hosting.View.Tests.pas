unit Atlas.IDE.Build.Components.Hosting.View.Tests;

// Fenster „Atlas Components“ (#3618), Maße und Zeiten (Atlas.IDE.Build.Components.Hosting.View): Aufteilung der Höhe
// und Text für eine leere Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsViewTests = class
  public
    [Test]
    procedure DetailsGiveWayFirst;
    /// <summary>Eine leere Antwort nach langer Wartezeit ist eine Zeitüberschreitung, sonst ein Fehler (#3618).
    /// </summary>
    [Test]
    procedure LateEmptyAnswerIsTimeout;
  end;

implementation

uses
  Atlas.IDE.Build.Components.Hosting.View,
  Atlas.IDE.Build.Components.Hosting.Texts;

{ TAtlasComponentsViewTests }

procedure TAtlasComponentsViewTests.DetailsGiveWayFirst;
begin
  Assert.AreEqual(TAtlasComponentsView.cDetailsHeight, TAtlasComponentsView.DetailsHeight(600));
  Assert.AreEqual(TAtlasComponentsView.cDetailsHeight, TAtlasComponentsView.DetailsHeight(
    TAtlasComponentsView.cMinListHeight + TAtlasComponentsView.cDetailsHeight));
  // Etwas weniger Platz: Der Detailbereich schrumpft, die Liste behält ihre 100.
  Assert.AreEqual(62, TAtlasComponentsView.DetailsHeight(TAtlasComponentsView.cMinListHeight + 62));
  // Sehr wenig Platz: nie unter 60.
  Assert.AreEqual(TAtlasComponentsView.cMinDetailsHeight, TAtlasComponentsView.DetailsHeight(120));
end;

procedure TAtlasComponentsViewTests.LateEmptyAnswerIsTimeout;
begin
  Assert.IsTrue(TAtlasComponentsView.FailureText(200) = TAtlasComponentsTextId.Failed, 'schnell: Fehler');
  Assert.IsTrue(
    TAtlasComponentsView.FailureText(TAtlasComponentsView.cTimeoutAfterMs) = TAtlasComponentsTextId.Timeout,
    'nach dem Zeitlimit: Zeitüberschreitung');
  Assert.AreNotEqual(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Failed),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Timeout));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsViewTests);

end.
