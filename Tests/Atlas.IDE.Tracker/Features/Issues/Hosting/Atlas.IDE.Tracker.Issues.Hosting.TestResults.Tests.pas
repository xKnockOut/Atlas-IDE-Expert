unit Atlas.IDE.Tracker.Issues.Hosting.TestResults.Tests;

// Bereich „Testergebnisse“ der Willkommensseite (#763): Klicks wählen
// Zeile und Fehlschlag, Knöpfe und Doppelklick erreichen die Quelle über die
// Nachrichtenschleife; „Im Browser“ nur mit Build-Server, Kontextmenü mit
// „Zugang zum Build-Server hinterlegen …“ nur mit Schalter CiLogin. Texte und
// Entscheidungen ohne Fenster prüfen …TestResults.Text.Tests und ….Choices.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerTestResultsViewTests = class
  public
    [Test]
    procedure ClicksReachSource;
    [Test]
    procedure BrowseOnlyWithServer;
    /// <summary>„Vergleichen“ (#1779) nur, wenn die Quelle Werte zum gewählten Fehlschlag kennt.</summary>
    [Test]
    procedure CompareOnlyWithValues;
    /// <summary>Die Ampel trennt rot und grün.</summary>
    [Test]
    procedure LevelsDifferInColor;
    /// <summary>#4594: Nach einem neuen Lauf bleibt derselbe Test gewählt, nicht derselbe Platz.</summary>
    [Test]
    procedure SelectionFollowsTheTest;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.IDE.Tracker.Issues.Internals.TestResults,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Choices,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView;

{ TAtlasTrackerTestResultsViewTests }

procedure TAtlasTrackerTestResultsViewTests.ClicksReachSource;
var
  mHost: TForm;
  mFake: TFakeTestResults;
  mSource: IAtlasTestResultsSource;
  mFrame: TAtlasTrackerTestResultsView;
begin
  mFake := TFakeTestResults.Create;
  mSource := mFake;
  mFake.FView := SampleView(True);
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerTestResultsView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)), 'Shown beim Setzen der Quelle');
    Assert.AreEqual('shown', mFake.Calls[0]);
    mFake.Calls := nil;
    Assert.IsTrue(mFrame.Choice.ButtonVisible(TAtlasTestResultsButton.Browse), 'mit Build-Server');
    Assert.IsTrue(mFrame.Choice.ButtonEnabled(TAtlasTestResultsButton.Rerun));
    Assert.IsTrue(mFrame.Choice.ButtonEnabled(TAtlasTestResultsButton.Debug), 'ohne Wahl der erste lokale Fehlschlag');
    // Klick auf den zweiten Fehlschlag wählt ihn (ohne Quelle).
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Failure, 1));
    Assert.AreEqual(1, mFrame.Failure);
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Debug, -1));
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Rerun, -1));
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Browse, -1));
    mFrame.DoubleClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Failure, 2));
    // Gewählte Zeile noch einmal: nichts; andere Zeile: wählen; Doppelklick auf die Zeile öffnet das Projekt.
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Row, 0));
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Row, 1));
    mFrame.DoubleClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Row, 1));
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Row, 9));
    mFrame.Menus.MenuRow := 0;
    mFrame.Menus.QueryItem.Click;
    mFrame.Menus.CredentialsItem.Click;
    mFrame.Menus.OpenItem.Click;
    Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'alles über die Nachrichtenschleife');
    CheckSynchronize;
    Assert.AreEqual(9, Integer(Length(mFake.Calls)));
    Assert.AreEqual('debug Atlas.Tests Atlas.IDE.Editor.Hover.Tests.THoverTests.ShowsDocumentation', mFake.Calls[0]);
    Assert.AreEqual('rerun Atlas.Tests Atlas.Core.Index.Tests.TIndexTests.FindsDeclarations,' +
      'Atlas.IDE.Editor.Hover.Tests.THoverTests.ShowsDocumentation,Atlas.Server.Tests.TServerTests.Case1',
      mFake.Calls[1], 'lokal und vom Server, jeder Test einmal');
    Assert.AreEqual('browse Atlas.Tests 482', mFake.Calls[2]);
    Assert.AreEqual('open Atlas.Tests Atlas.Server.Tests.TServerTests.Case1', mFake.Calls[3],
      'Doppelklick auf einen Server-Fehlschlag öffnet den Test lokal');
    Assert.AreEqual('select Kasse.dproj', mFake.Calls[4]);
    Assert.AreEqual('project Kasse.Tests', mFake.Calls[5]);
    Assert.AreEqual('query Atlas.Tests', mFake.Calls[6]);
    Assert.AreEqual('login https://ci.firma.de', mFake.Calls[7]);
    Assert.AreEqual('project Atlas.Tests', mFake.Calls[8]);
    Assert.AreEqual<TAtlasTestResultsHitKind>(TAtlasTestResultsHitKind.None,
      mFrame.HitTest(20, -5).Kind, 'über der ersten Zeile');
    Assert.AreEqual<TAtlasTestResultsHitKind>(TAtlasTestResultsHitKind.Row, mFrame.HitTest(20, 10).Kind);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasTrackerTestResultsViewTests.BrowseOnlyWithServer;
var
  mHost: TForm;
  mFake: TFakeTestResults;
  mSource: IAtlasTestResultsSource;
  mFrame: TAtlasTrackerTestResultsView;
begin
  mFake := TFakeTestResults.Create;
  mSource := mFake;
  mFake.FView := SampleView(False);
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerTestResultsView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    Assert.IsFalse(mFrame.Choice.ButtonVisible(TAtlasTestResultsButton.Browse), 'ohne Build-Server kein „Im Browser“');
    Assert.IsTrue(mFrame.Choice.ButtonVisible(TAtlasTestResultsButton.Rerun));
    mFake.Calls := nil;
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Browse, -1));
    CheckSynchronize;
    Assert.AreEqual(0, Integer(Length(mFake.Calls)));
    // Ohne Fehlschläge: nichts erneut auszuführen.
    mFake.FView := TAtlasTestResults.View([GreenProject], '', 5, False);
    mFrame.UpdateContent;
    Assert.IsFalse(mFrame.Choice.ButtonEnabled(TAtlasTestResultsButton.Rerun));
    Assert.IsFalse(mFrame.Choice.ButtonEnabled(TAtlasTestResultsButton.Debug));
    mFake.FView := Default(TAtlasTestResultsView);
    mFake.FView.Selected := -1;
    mFrame.UpdateContent;
    Assert.AreEqual<TAtlasTestResultsHitKind>(TAtlasTestResultsHitKind.None,
      mFrame.HitTest(20, 10).Kind, 'leerer Bereich');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasTrackerTestResultsViewTests.CompareOnlyWithValues;
var
  mHost: TForm;
  mFake: TFakeTestResults;
  mSource: IAtlasTestResultsSource;
  mFrame: TAtlasTrackerTestResultsView;
  mItem: TAtlasTestFailureItem;
begin
  mFake := TFakeTestResults.Create;
  mSource := mFake;
  mFake.FView := SampleView(False);
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerTestResultsView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Source := mSource;
    // Das Setzen der Quelle meldet gewollt „shown“ (siehe ClicksReachSource); hier zählen nur die Klicks.
    mFake.Calls := nil;
    Assert.IsFalse(mFrame.Choice.ButtonVisible(TAtlasTestResultsButton.Compare), 'ohne Werte kein „Vergleichen“');
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Compare, -1));
    CheckSynchronize;
    Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'unsichtbarer Knopf tut nichts');
    Assert.IsTrue(mFrame.Choice.SelectedFailure(mItem));
    mFake.Comparable := mItem.Test;
    Assert.IsTrue(mFrame.Choice.ButtonVisible(TAtlasTestResultsButton.Compare));
    Assert.IsTrue(mFrame.Choice.ButtonEnabled(TAtlasTestResultsButton.Compare));
    mFrame.ClickAt(TAtlasTestResultsHit.Create(TAtlasTestResultsHitKind.Compare, -1));
    Assert.AreEqual(0, Integer(Length(mFake.Calls)), 'über die Nachrichtenschleife');
    CheckSynchronize;
    Assert.AreEqual(1, Integer(Length(mFake.Calls)));
    Assert.AreEqual('compare ' + mItem.Test, mFake.Calls[0]);
  finally
    mHost.Free;
    mFake.Comparable := '';
    mFake.Calls := nil;
  end;
end;

procedure TAtlasTrackerTestResultsViewTests.LevelsDifferInColor;
begin
  Assert.AreNotEqual<TColor>(TAtlasTrackerTestResultsPainter.LevelColor(TAtlasTestLevel.Failed),
    TAtlasTrackerTestResultsPainter.LevelColor(TAtlasTestLevel.Passed), 'rot ist nicht grün');
end;

procedure TAtlasTrackerTestResultsViewTests.SelectionFollowsTheTest;
var
  mHost: TForm;
  mFake: TFakeTestResults;
  mSource: IAtlasTestResultsSource;
  mFrame: TAtlasTrackerTestResultsView;
  mItem, mFirst: TAtlasTestFailureItem;
begin
  mFake := TFakeTestResults.Create;
  mSource := mFake;
  mFake.FView := SampleView(True);
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasTrackerTestResultsView.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Width := 600;
    mFrame.Source := mSource;
    mFrame.Failure := 1;
    Assert.IsTrue(mFrame.Choice.SelectedFailure(mItem));
    mFirst := mFake.FView.Failures[0];
    mFake.FView.Failures := Copy(mFake.FView.Failures);
    mFake.FView.Failures[0].Test := 'Neu.Tests.TNeu.Zuerst';
    mFake.FView.Failures[1] := mFirst;
    mFake.FView.Failures[2] := mItem;
    mFrame.UpdateContent;
    Assert.AreEqual(2, mFrame.Failure);
    mFake.FView.Failures := Copy(mFake.FView.Failures);
    mFake.FView.Failures[2].Test := 'Neu.Tests.TNeu.Danach';
    mFrame.UpdateContent;
    Assert.AreEqual(-1, mFrame.Failure, 'der gewählte Test ist wieder grün');
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerTestResultsViewTests);

end.
