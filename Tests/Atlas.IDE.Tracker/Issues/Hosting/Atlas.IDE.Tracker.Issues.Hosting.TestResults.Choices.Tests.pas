/// <summary>Tests zu Raster, Trefferflächen und Klicks der Kachel „Testergebnisse“ ohne Fenster (#4382).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.TestResults.Choices.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.TestResultsView,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Choices,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.TestSupport;

type
  /// <summary>Raster, Knöpfe, Klick, Doppelklick, Hinweis und Kontextmenü mit zwei Projekten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTestResultsChoicesTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Quelle, die ihre Aufrufe merkt; gehört FSource.</summary>
    FFake: TFakeTestResults;
    /// <summary>Hält FFake.</summary>
    FSource: IAtlasTestResultsSource;
    /// <summary>Kachel mit beiden Projekten, ACi = Build-Server gezeigt.</summary>
    function ChoiceOf(ACi: Boolean): TAtlasTestResultsChoice;
    /// <summary>Führt AAction aus und nennt den letzten Aufruf der Quelle; '' ohne.</summary>
    function Ran(const AAction: TAtlasTestResultsAction): string;
  public
    /// <summary>Deutsche Texte und die Quelle.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Oberkanten: die Zeile des Build-Servers macht ein Projekt höher.</summary>
    [Test]
    procedure LayoutStacksSections;
    /// <summary>Jede Höhe trifft den richtigen Abschnitt, Ränder eingeschlossen.</summary>
    [Test]
    procedure HitFindsSection;
    /// <summary>Doppelte Auflösung, doppelte Maße.</summary>
    [Test]
    procedure LayoutScales;
    /// <summary>Leere Kachel: nichts zu treffen, Platz für zwei Zeilen Text.</summary>
    [Test]
    procedure EmptyTileHasNoHits;
    /// <summary>Knöpfe und Treffer gehören zusammen; Leerraum löst nichts aus.</summary>
    [Test]
    procedure HitsReact;
    /// <summary>Ohne Wahl gilt der erste lokale Fehlschlag, sonst der gewählte.</summary>
    [Test]
    procedure SelectedFailurePrefersLocal;
    /// <summary>„Im Browser“ nur mit Build-Server, „Vergleichen“ nur mit Werten, ohne Quelle nichts.</summary>
    [Test]
    procedure ButtonsFollowState;
    /// <summary>Klick: andere Zeile wählen, Fehlschlag wählen, Knöpfe an die Quelle.</summary>
    [Test]
    procedure ClickDecides;
    /// <summary>Klicks daneben, auf die gewählte Zeile oder außerhalb der Liste tun nichts.</summary>
    [Test]
    procedure ClickIgnoresTheRest;
    /// <summary>Doppelklick: Fehlschlag und langsamer Test öffnen den Test, die Zeile das Projekt.</summary>
    [Test]
    procedure DoubleClickOpens;
    /// <summary>Hinweis nur zu Zeilen, Fehlschlägen und langsamen Tests.</summary>
    [Test]
    procedure HintNamesHit;
    /// <summary>Kontextmenü: Zeile unter der Maus, Abfrage und Zugang nur mit Build-Server.</summary>
    [Test]
    procedure MenuFollowsRow;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Tracker.Issues.Contract.TestResults,
  Atlas.IDE.Tracker.Issues.Hosting.TestResults.Text;

/// <summary>Raster zu AView, jedes Maß mal AFactor.</summary>
function LayoutOf(const AView: TAtlasTestResultsView; AFactor: Integer): TAtlasTestResultsLayout;
begin
  Result := TAtlasTestResultsLayout.Create(AView,
    function(AValue: Integer): Integer
    begin
      Result := AValue * AFactor;
    end);
end;

/// <summary>Zwei Projekte ohne Build-Server, zwei Fehlschläge, drei weitere und zwei langsame Tests.</summary>
function FullView: TAtlasTestResultsView;
begin
  Result := SampleView(False);
  Result.More := 3;
  Result.Slowest := nil;
  SetLength(Result.Slowest, 2);
  Result.Slowest[1].Test := 'Atlas.Core.Index.Tests.TIndexTests.Builds';
  Result.Slowest[1].FileName := 'C:\Projekte\Atlas\Atlas.Core.Index.Tests.pas';
  Result.Slowest[1].Line := 90;
end;

/// <summary>Treffer AKind mit AIndex.</summary>
function HitOf(AKind: TAtlasTestResultsHitKind; AIndex: Integer): TAtlasTestResultsHit;
begin
  Result := TAtlasTestResultsHit.Create(AKind, AIndex);
end;

/// <summary>Treffer auf der Höhe AY als „Art Index“.</summary>
function At(const AView: TAtlasTestResultsView; AY: Integer): string;
const
  cNames: array[TAtlasTestResultsHitKind] of string = ('None', 'Row', 'Failure', 'Rerun', 'Debug', 'Browse', 'More',
    'Slow', 'Compare');
var
  mHit: TAtlasTestResultsHit;
begin
  mHit := LayoutOf(AView, 1).Hit(AY);
  Result := cNames[mHit.Kind] + ' ' + IntToStr(mHit.Index);
end;

{ TAtlasTestResultsChoicesTests }

function TAtlasTestResultsChoicesTests.ChoiceOf(ACi: Boolean): TAtlasTestResultsChoice;
begin
  Result := Default(TAtlasTestResultsChoice);
  Result.View := SampleView(ACi);
  Result.Failure := -1;
  Result.Source := FSource;
end;

function TAtlasTestResultsChoicesTests.Ran(const AAction: TAtlasTestResultsAction): string;
begin
  FFake.Calls := nil;
  AAction.Run(FSource);
  Result := string.Join('|', FFake.Calls);
end;

procedure TAtlasTestResultsChoicesTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeTestResults.Create;
  FSource := FFake;
end;

procedure TAtlasTestResultsChoicesTests.TearDown;
begin
  FFake := nil;
  FSource := nil;
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasTestResultsChoicesTests.LayoutStacksSections;
var
  mLayout: TAtlasTestResultsLayout;
begin
  mLayout := LayoutOf(FullView, 1);
  Assert.AreEqual(4, mLayout.RowTop(0));
  Assert.AreEqual(30, mLayout.RowTop(1));
  Assert.AreEqual(62, mLayout.FailureTop(0), 'zwei Zeilen zu 26 und der Abstand 6');
  Assert.AreEqual(100, mLayout.FailureTop(1));
  Assert.AreEqual(178, mLayout.SlowTop(0), '„… weitere“ und die Überschrift');
  Assert.AreEqual(218, mLayout.ButtonsTop);
  Assert.AreEqual(252, mLayout.Height);
  mLayout := LayoutOf(SampleView(True), 1);
  Assert.AreEqual(46, mLayout.RowHeight(0), 'mit Zeile des Build-Servers');
  Assert.AreEqual(26, mLayout.RowHeight(1));
  Assert.AreEqual(mLayout.FailureTop(3), mLayout.ButtonsTop, 'ohne weitere und langsamste Tests');
end;

procedure TAtlasTestResultsChoicesTests.HitFindsSection;
var
  mView: TAtlasTestResultsView;
begin
  mView := FullView;
  Assert.AreEqual('None -1', At(mView, 3));
  Assert.AreEqual('Row 0', At(mView, 4));
  Assert.AreEqual('Row 0', At(mView, 29));
  Assert.AreEqual('Row 1', At(mView, 30));
  Assert.AreEqual('None -1', At(mView, 56), 'Abstand vor den Fehlschlägen');
  Assert.AreEqual('Failure 0', At(mView, 62));
  Assert.AreEqual('Failure 1', At(mView, 137));
  Assert.AreEqual('More -1', At(mView, 138));
  Assert.AreEqual('Slow 0', At(mView, 178));
  Assert.AreEqual('Slow 1', At(mView, 217));
  Assert.AreEqual('None -1', At(mView, 218), 'Knöpfe');
  mView.More := 0;
  Assert.AreEqual('None -1', At(mView, 138), 'Überschrift der langsamsten Tests');
end;

procedure TAtlasTestResultsChoicesTests.LayoutScales;
begin
  Assert.AreEqual(504, LayoutOf(FullView, 2).Height);
  Assert.AreEqual(1, LayoutOf(FullView, 2).Hit(200).Index);
end;

procedure TAtlasTestResultsChoicesTests.EmptyTileHasNoHits;
var
  mView: TAtlasTestResultsView;
  mChoice: TAtlasTestResultsChoice;
begin
  mView := Default(TAtlasTestResultsView);
  mView.Selected := -1;
  Assert.AreEqual(52, LayoutOf(mView, 1).Height);
  Assert.AreEqual('None -1', At(mView, 10));
  mChoice := ChoiceOf(True);
  mChoice.View := mView;
  Assert.AreEqual('', Ran(mChoice.Click(HitOf(TAtlasTestResultsHitKind.Rerun, -1))));
  Assert.IsFalse(mChoice.MenuShows(TAtlasTestResultsActionKind.OpenProject, -1));
end;

procedure TAtlasTestResultsChoicesTests.HitsReact;
var
  mButton, mFound: TAtlasTestResultsButton;
begin
  for mButton := Low(TAtlasTestResultsButton) to High(TAtlasTestResultsButton) do
  begin
    Assert.IsTrue(TAtlasTestResultsHit.OfButton(mButton).Button(mFound));
    Assert.AreEqual(Ord(mButton), Ord(mFound));
    Assert.IsTrue(TAtlasTestResultsHit.OfButton(mButton).Reacts);
  end;
  Assert.IsTrue(HitOf(TAtlasTestResultsHitKind.Row, 0).Reacts);
  Assert.IsTrue(HitOf(TAtlasTestResultsHitKind.Failure, 0).Reacts);
  Assert.IsFalse(HitOf(TAtlasTestResultsHitKind.None, -1).Reacts);
  Assert.IsFalse(HitOf(TAtlasTestResultsHitKind.More, -1).Reacts);
  Assert.IsFalse(HitOf(TAtlasTestResultsHitKind.Slow, 0).Reacts, 'nur Doppelklick');
end;

procedure TAtlasTestResultsChoicesTests.SelectedFailurePrefersLocal;
var
  mChoice: TAtlasTestResultsChoice;
  mItem: TAtlasTestFailureItem;
begin
  mChoice := ChoiceOf(True);
  mChoice.View.Failures := [mChoice.View.Failures[2], mChoice.View.Failures[1], mChoice.View.Failures[0]];
  Assert.IsTrue(mChoice.SelectedFailure(mItem));
  Assert.AreEqual('Atlas.IDE.Editor.Hover.Tests.THoverTests.ShowsDocumentation', mItem.Test, 'der erste lokale');
  mChoice.Failure := 0;
  Assert.IsTrue(mChoice.SelectedFailure(mItem));
  Assert.IsTrue(mItem.Server, 'gewählt');
  mChoice.Failure := -1;
  mChoice.View.Failures := [mChoice.View.Failures[0]];
  Assert.IsTrue(mChoice.SelectedFailure(mItem));
  Assert.IsTrue(mItem.Server, 'nur einer vom Server');
  mChoice.View.Failures := nil;
  Assert.IsFalse(mChoice.SelectedFailure(mItem));
end;

procedure TAtlasTestResultsChoicesTests.ButtonsFollowState;
var
  mChoice: TAtlasTestResultsChoice;
begin
  mChoice := ChoiceOf(False);
  Assert.IsFalse(mChoice.ButtonVisible(TAtlasTestResultsButton.Browse), 'ohne Build-Server');
  Assert.IsFalse(mChoice.ButtonVisible(TAtlasTestResultsButton.Compare), 'ohne Werte');
  Assert.IsTrue(mChoice.ButtonEnabled(TAtlasTestResultsButton.Debug));
  FFake.Comparable := mChoice.View.Failures[0].Test;
  Assert.IsTrue(mChoice.ButtonEnabled(TAtlasTestResultsButton.Compare));
  mChoice.Failure := 1;
  Assert.IsFalse(mChoice.ButtonVisible(TAtlasTestResultsButton.Compare), 'der gewählte hat keine Werte');
  mChoice.View.Rerun := nil;
  Assert.IsTrue(mChoice.ButtonVisible(TAtlasTestResultsButton.Rerun));
  Assert.IsFalse(mChoice.ButtonEnabled(TAtlasTestResultsButton.Rerun));
  mChoice := ChoiceOf(True);
  Assert.IsTrue(mChoice.ButtonEnabled(TAtlasTestResultsButton.Browse));
  mChoice.View.Rows[0].Ci := TAtlasProjectCi.Empty;
  Assert.IsTrue(mChoice.ButtonVisible(TAtlasTestResultsButton.Browse));
  Assert.IsFalse(mChoice.ButtonEnabled(TAtlasTestResultsButton.Browse), 'noch kein Build');
  mChoice.Source := nil;
  Assert.IsFalse(mChoice.ButtonEnabled(TAtlasTestResultsButton.Rerun));
end;

procedure TAtlasTestResultsChoicesTests.ClickDecides;
var
  mChoice: TAtlasTestResultsChoice;
  mAction: TAtlasTestResultsAction;
begin
  mChoice := ChoiceOf(True);
  mChoice.Failure := 1;
  mAction := mChoice.Click(HitOf(TAtlasTestResultsHitKind.Row, 1));
  Assert.AreEqual(-1, mAction.Failure, 'die Fehlschläge wechseln mit dem Projekt');
  Assert.AreEqual('select Kasse.dproj', Ran(mAction));
  mAction := mChoice.Click(HitOf(TAtlasTestResultsHitKind.Failure, 2));
  Assert.AreEqual(2, mAction.Failure);
  Assert.AreEqual('', Ran(mAction), 'nur gewählt');
  mAction := mChoice.Click(HitOf(TAtlasTestResultsHitKind.Debug, -1));
  Assert.AreEqual(1, mAction.Failure, 'die Wahl bleibt');
  Assert.AreEqual('debug Atlas.Tests Atlas.IDE.Editor.Hover.Tests.THoverTests.ShowsDocumentation', Ran(mAction));
  Assert.IsTrue(Ran(mChoice.Click(HitOf(TAtlasTestResultsHitKind.Rerun, -1))).StartsWith('rerun Atlas.Tests Atlas.'));
  Assert.AreEqual('browse Atlas.Tests 482', Ran(mChoice.Click(HitOf(TAtlasTestResultsHitKind.Browse, -1))));
  FFake.Comparable := mChoice.View.Failures[1].Test;
  Assert.AreEqual('compare ' + FFake.Comparable, Ran(mChoice.Click(HitOf(TAtlasTestResultsHitKind.Compare, -1))));
end;

procedure TAtlasTestResultsChoicesTests.ClickIgnoresTheRest;
var
  mChoice: TAtlasTestResultsChoice;
  mHit: TAtlasTestResultsHit;
begin
  mChoice := ChoiceOf(False);
  mChoice.Failure := 1;
  for mHit in TArray<TAtlasTestResultsHit>.Create(HitOf(TAtlasTestResultsHitKind.None, -1),
    HitOf(TAtlasTestResultsHitKind.More, -1), HitOf(TAtlasTestResultsHitKind.Slow, 0), HitOf(TAtlasTestResultsHitKind.Row, 0),
    HitOf(TAtlasTestResultsHitKind.Row, 9), HitOf(TAtlasTestResultsHitKind.Failure, 9),
    HitOf(TAtlasTestResultsHitKind.Browse, -1), HitOf(TAtlasTestResultsHitKind.Compare, -1)) do
  begin
    Assert.AreEqual(Ord(TAtlasTestResultsActionKind.None), Ord(mChoice.Click(mHit).Kind), IntToStr(Ord(mHit.Kind)));
    Assert.AreEqual(1, mChoice.Click(mHit).Failure, 'die Wahl bleibt');
  end;
  mChoice.Source := nil;
  Assert.AreEqual(Ord(TAtlasTestResultsActionKind.None),
    Ord(mChoice.Click(HitOf(TAtlasTestResultsHitKind.Row, 1)).Kind), 'ohne Quelle');
end;

procedure TAtlasTestResultsChoicesTests.DoubleClickOpens;
var
  mChoice: TAtlasTestResultsChoice;
  mAction: TAtlasTestResultsAction;
begin
  mChoice := ChoiceOf(False);
  mChoice.View := FullView;
  mAction := mChoice.DoubleClick(HitOf(TAtlasTestResultsHitKind.Failure, 1));
  Assert.AreEqual(1, mAction.Failure);
  Assert.AreEqual('open Atlas.Tests Atlas.IDE.Editor.Hover.Tests.THoverTests.ShowsDocumentation', Ran(mAction));
  mAction := mChoice.DoubleClick(HitOf(TAtlasTestResultsHitKind.Slow, 1));
  Assert.AreEqual(-1, mAction.Failure);
  Assert.AreEqual(90, mAction.Item.Line);
  Assert.AreEqual('open Atlas.Tests Atlas.Core.Index.Tests.TIndexTests.Builds', Ran(mAction));
  Assert.AreEqual('project Kasse.Tests', Ran(mChoice.DoubleClick(HitOf(TAtlasTestResultsHitKind.Row, 1))));
  Assert.AreEqual('', Ran(mChoice.DoubleClick(HitOf(TAtlasTestResultsHitKind.Row, 2))));
  Assert.AreEqual('', Ran(mChoice.DoubleClick(HitOf(TAtlasTestResultsHitKind.Rerun, -1))), 'ein Klick genügt');
end;

procedure TAtlasTestResultsChoicesTests.HintNamesHit;
var
  mChoice: TAtlasTestResultsChoice;
begin
  mChoice := ChoiceOf(False);
  mChoice.View := FullView;
  Assert.IsTrue(mChoice.Hint(HitOf(TAtlasTestResultsHitKind.Row, 0)).Contains(cTestProject));
  Assert.IsTrue(mChoice.Hint(HitOf(TAtlasTestResultsHitKind.Failure, 1)).Contains('Zugriffsverletzung'));
  Assert.AreEqual('Atlas.Core.Index.Tests.TIndexTests.Builds', mChoice.Hint(HitOf(TAtlasTestResultsHitKind.Slow, 1)));
  Assert.AreEqual('', mChoice.Hint(HitOf(TAtlasTestResultsHitKind.Slow, 2)));
  Assert.AreEqual('', mChoice.Hint(HitOf(TAtlasTestResultsHitKind.More, -1)));
end;

procedure TAtlasTestResultsChoicesTests.MenuFollowsRow;
var
  mChoice: TAtlasTestResultsChoice;
begin
  mChoice := ChoiceOf(True);
  Assert.AreEqual(1, mChoice.MenuRow(HitOf(TAtlasTestResultsHitKind.Row, 1)));
  Assert.AreEqual(0, mChoice.MenuRow(HitOf(TAtlasTestResultsHitKind.Failure, 1)), 'die gewählte Zeile');
  Assert.IsTrue(mChoice.MenuShows(TAtlasTestResultsActionKind.Query, 0));
  Assert.IsFalse(mChoice.MenuShows(TAtlasTestResultsActionKind.Query, 1), 'ohne Build-Server');
  Assert.IsTrue(mChoice.MenuShows(TAtlasTestResultsActionKind.OpenProject, 1));
  Assert.IsFalse(mChoice.MenuShows(TAtlasTestResultsActionKind.Credentials, 0), 'Befehl ausgeschaltet');
  FFake.Login := True;
  Assert.IsTrue(mChoice.MenuShows(TAtlasTestResultsActionKind.Credentials, 0));
  Assert.IsFalse(mChoice.MenuShows(TAtlasTestResultsActionKind.Credentials, 1));
  Assert.AreEqual('query Atlas.Tests', Ran(mChoice.MenuAction(TAtlasTestResultsActionKind.Query, 0)));
  Assert.AreEqual('login https://ci.firma.de', Ran(mChoice.MenuAction(TAtlasTestResultsActionKind.Credentials, 0)));
  Assert.AreEqual('project Kasse.Tests', Ran(mChoice.MenuAction(TAtlasTestResultsActionKind.OpenProject, 1)));
  Assert.AreEqual('', Ran(mChoice.MenuAction(TAtlasTestResultsActionKind.OpenProject, 5)), 'Zeile inzwischen weg');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTestResultsChoicesTests);

end.
