/// <summary>Tests des Abschnitts „Versionen“ im Fenster „Atlas-Board“ ohne IDE.</summary>
/// <remarks>
/// Höhe, Auf- und Zuklappen, Rollen, feste Befehlszeile und wann die Quelle laden soll. Wo der Abschnitt im Fenster
/// steht, prüfen die Tests von Atlas.IDE.Tracker.Issues.Hosting.BoardFrame.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionsPanel.Tests;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Tests.TrackerVersions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Hosting.VersionsPanel;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionsPanelTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FFake: TFakeTrackerVersions;
    FSource: IAtlasTrackerVersionsSource;
    FPanel: TAtlasTrackerVersionsPanel;
    /// <summary>AValue logische Pixel in der Auflösung des Abschnitts.</summary>
    function Px(AValue: Integer): Integer;
    /// <summary>Zeigt AView in einem Fenster von ARoom logischen Pixeln Höhe.</summary>
    procedure Show(const AView: TAtlasTrackerVersionsView; ARoom: Integer);
    /// <summary>Klick auf den Kopf.</summary>
    procedure ClickHead;
  public
    /// <summary>Deutsch, Klappzustand wie nach dem Start, Abschnitt mit Fenster und Quelle.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Formular und Quelle frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Kopf 22, Zeilen je 26, Befehle 24.</summary>
    [Test]
    procedure HeightFollowsContent;
    /// <summary>Mehr als vier Versionen rollen; die Fläche darin ist so hoch wie alle.</summary>
    [Test]
    procedure FiveVersionsScroll;
    /// <summary>Neben dem Rollbalken reicht die Breite nur noch für zweizeilige Versionen: Alle bleiben
    /// erreichbar.</summary>
    [Test]
    procedure ScrollBarTakesWidth;
    /// <summary>Höchstens 40 % der Fensterhöhe, aber mindestens eine Zeile samt Befehlen.</summary>
    [Test]
    procedure RoomLimitsHeight;
    /// <summary>In einem niedrigen Fenster steht nur der Kopf mit der nächsten Version.</summary>
    [Test]
    procedure LowWindowStartsFolded;
    /// <summary>Klick auf den Kopf klappt; die Wahl gilt für die Sitzung, auch in einem neuen Fenster.</summary>
    [Test]
    procedure FoldLastsForSession;
    /// <summary>Kopf zugeklappt: Einzahl, unbekannte Zahlen, Meilensteine.</summary>
    [Test]
    procedure FoldedHeadTexts;
    /// <summary>Die Befehle liegen außerhalb der rollenden Fläche und gelten der gewählten Zeile.</summary>
    [Test]
    procedure CommandsStayBelow;
    /// <summary>Passen die Befehle nicht nebeneinander, wächst der Abschnitt mit.</summary>
    [Test]
    procedure StackedCommandsGrow;
    /// <summary>Eine mit der Tastatur gewählte Zeile rollt in Sicht; das Mausrad rollt.</summary>
    [Test]
    procedure SelectionScrollsIntoView;
    /// <summary>Der Fokus der Zeilen rollt die Fläche nicht zurück an den Anfang.</summary>
    [Test]
    procedure FocusKeepsPosition;
    /// <summary>Die Quelle erfährt einmal je Anzeige, dass der Abschnitt sichtbar ist, und nicht im laufenden
    /// Ereignis.</summary>
    [Test]
    procedure AsksOncePerShowing;
    /// <summary>Zugeklappt mit Stand wird nicht geladen, ohne Stand schon: Sonst käme der Abschnitt nie.</summary>
    [Test]
    procedure FoldedAsksOnlyWithoutContent;
    /// <summary>Inhalt nur mit Zeilen, auch bei altem Stand.</summary>
    [Test]
    procedure ContentPerStatus;
    /// <summary>Grund des Abschnitts in den gesetzten Farben.</summary>
    [Test]
    procedure ColorsReachAllParts;
    /// <summary>Ohne Fenster rechnet der Abschnitt, ohne eins anzulegen.</summary>
    [Test]
    procedure WorksWithoutWindow;
    /// <summary>Der freigegebene Abschnitt hält die Quelle nicht fest.</summary>
    [Test]
    procedure ReleasesSource;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
  /// <summary>Zugriff auf geschützte Ereignisse des Abschnitts.</summary>
  TPanelAccess = class(TAtlasTrackerVersionsPanel);
  /// <summary>Zugriff auf den Klick des Kopfs.</summary>
  TLabelAccess = class(TLabel);

const
  /// <summary>Hoch genug, dass 40 % nie die Grenze sind.</summary>
  cTall = 1200;

{ TAtlasTrackerVersionsPanelTests }

procedure TAtlasTrackerVersionsPanelTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  TAtlasTrackerVersionsPanel.Fold := TAtlasTrackerVersionsFold.Auto;
  FFake := TFakeTrackerVersions.Create;
  FSource := FFake;
  FHost := TForm.CreateNew(nil);
  FHost.Left := -20000;
  FHost.Width := FHost.ScaleValue(700);
  FHost.Height := FHost.ScaleValue(600);
  FPanel := TAtlasTrackerVersionsPanel.Create(FHost);
  FPanel.Parent := FHost;
  FPanel.Width := FPanel.ScaleValue(600);
  FPanel.HandleNeeded;
  FPanel.Source := FSource;
end;

procedure TAtlasTrackerVersionsPanelTests.TearDown;
begin
  // Der Abschnitt meldet sein Erscheinen über die Warteschlange des Hauptthreads; sie hält sonst die Quelle fest.
  CheckSynchronize;
  FreeAndNil(FHost);
  FPanel := nil;
  FSource := nil;
  FFake := nil;
  TAtlasTrackerVersionsPanel.Fold := TAtlasTrackerVersionsFold.Auto;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasTrackerVersionsPanelTests.Px(AValue: Integer): Integer;
begin
  Result := FPanel.ScaleValue(AValue);
end;

procedure TAtlasTrackerVersionsPanelTests.Show(const AView: TAtlasTrackerVersionsView; ARoom: Integer);
begin
  FFake.Shows := AView;
  FPanel.UpdateContent;
  FPanel.FitTo(Px(ARoom));
  FFake.TakeCalls;
end;

procedure TAtlasTrackerVersionsPanelTests.ClickHead;
begin
  TLabelAccess(FPanel.Head).Click;
end;

procedure TAtlasTrackerVersionsPanelTests.HeightFollowsContent;
var
  mShows: TAtlasTrackerVersionsView;
begin
  Show(TTestVersions.Many(2), cTall);
  Assert.AreEqual(Px(22) + 2 * Px(26) + Px(24), FPanel.Height);
  Assert.AreEqual('▾ Versionen', FPanel.Head.Caption);
  mShows := TTestVersions.Many(3);
  mShows.CountsText := 'Zahlen fehlen: nicht erreichbar';
  Show(mShows, cTall);
  Assert.AreEqual(Px(22) + 3 * Px(26) + Px(24) + Px(20), FPanel.Height, 'mit Statuszeile');
  Assert.AreEqual(Px(24) + Px(20), FPanel.Commands.Height);
end;

procedure TAtlasTrackerVersionsPanelTests.FiveVersionsScroll;
begin
  Show(TTestVersions.Many(4), cTall);
  Assert.AreEqual(Px(22) + 4 * Px(26) + Px(24), FPanel.Height);
  Show(TTestVersions.Many(8), cTall);
  Assert.AreEqual(Px(22) + 4 * Px(26) + Px(24), FPanel.Height);
  Assert.AreEqual(8 * Px(26), FPanel.Rows.Height);
  Assert.AreEqual(Integer(8), Integer(Length(FPanel.Rows.Shown.Rows)), 'alle acht sind da');
end;

procedure TAtlasTrackerVersionsPanelTests.ScrollBarTakesWidth;
begin
  FPanel.Width := Px(385);
  Show(TTestVersions.Many(8), cTall);
  Assert.IsTrue(FPanel.Rows.Width < Px(380));
  Assert.AreEqual(8 * Px(42), FPanel.Rows.Height);
  Show(TTestVersions.Many(2), cTall);
  Assert.AreEqual(2 * Px(26), FPanel.Rows.Height, 'ohne Rollbalken wieder einzeilig');
end;

procedure TAtlasTrackerVersionsPanelTests.RoomLimitsHeight;
begin
  Show(TTestVersions.Many(8), 300);
  Assert.AreEqual(Px(300) * 40 div 100, FPanel.Height);
  TAtlasTrackerVersionsPanel.Fold := TAtlasTrackerVersionsFold.Open;
  Show(TTestVersions.Many(8), 100);
  Assert.AreEqual(Px(22) + Px(26) + Px(24), FPanel.Height, 'eine Zeile bleibt');
end;

procedure TAtlasTrackerVersionsPanelTests.LowWindowStartsFolded;
begin
  Show(TTestVersions.Many(2), 259);
  Assert.IsTrue(FPanel.Folded);
  Assert.AreEqual(Px(22), FPanel.Height);
  Assert.AreEqual('▸ Versionen · v1: 1 offen', FPanel.Head.Caption);
  Show(TTestVersions.Many(2), 260);
  Assert.IsFalse(FPanel.Folded);
  Assert.AreEqual('▾ Versionen', FPanel.Head.Caption);
end;

procedure TAtlasTrackerVersionsPanelTests.FoldLastsForSession;
var
  mOther: TAtlasTrackerVersionsPanel;
begin
  Show(TTestVersions.Many(2), cTall);
  ClickHead;
  Assert.IsTrue(FPanel.Folded);
  Assert.AreEqual(Px(22), FPanel.Height);
  mOther := TAtlasTrackerVersionsPanel.Create(FHost);
  mOther.Parent := FHost;
  mOther.FitTo(mOther.ScaleValue(cTall));
  Assert.IsTrue(mOther.Folded, 'auch im nächsten Fenster');
  ClickHead;
  Assert.IsFalse(FPanel.Folded);
  Assert.AreEqual(Px(22) + 2 * Px(26) + Px(24), FPanel.Height);
  // Die Wahl geht der Vorgabe für niedrige Fenster vor.
  FPanel.FitTo(Px(200));
  Assert.IsFalse(FPanel.Folded);
  Assert.AreEqual(Integer(crHandPoint), Integer(FPanel.Head.Cursor));
  Assert.AreEqual('Klick: Abschnitt auf- oder zuklappen', FPanel.Head.Hint);
end;

procedure TAtlasTrackerVersionsPanelTests.FoldedHeadTexts;
var
  mShows: TAtlasTrackerVersionsView;
begin
  mShows := TTestVersions.Ready(TArray<TAtlasTrackerVersionRow>.Create(TTestVersions.Row('v2.2.0', 12, 40, 2)));
  Show(mShows, 200);
  Assert.AreEqual('▸ Versionen · v2.2.0: 12 offen', FPanel.Head.Caption);
  mShows.Kind := TAtlasTrackerVersionKind.Milestone;
  mShows.Rows[0].Name := 'R&D';
  mShows.Rows[0].Counts := TAtlasTrackerVersionCounts.Unknown;
  Show(mShows, 200);
  Assert.AreEqual('▸ Meilensteine · R&D: –', FPanel.Head.Caption);
  Assert.IsFalse(FPanel.Head.ShowAccelChar, 'Namen dürfen „&“ enthalten');
end;

procedure TAtlasTrackerVersionsPanelTests.CommandsStayBelow;
begin
  Show(TTestVersions.Many(8), cTall);
  Assert.AreSame(FPanel, FPanel.Commands.Parent);
  Assert.AreSame(FPanel.Scroll, FPanel.Rows.Parent, 'nur die Zeilen rollen');
  Assert.AreEqual(FPanel.Height, FPanel.Commands.Top + FPanel.Commands.Height, 'ganz unten');
  FPanel.Rows.Selected := 2;
  Assert.AreEqual(2, FPanel.Commands.Selected);
  FPanel.Commands.ClickAt(FPanel.Commands.HitTest(Px(12), Px(10), FPanel.Commands.Width));
  Assert.AreEqual('release id-v3', FFake.TakeCalls);
end;

procedure TAtlasTrackerVersionsPanelTests.StackedCommandsGrow;
var
  mShows: TAtlasTrackerVersionsView;
begin
  mShows := TTestVersions.Many(2);
  mShows.Rows[1].ReleaseText := StringOfChar('W', 300);
  Show(mShows, cTall);
  Assert.AreEqual(Px(22) + 2 * Px(26) + Px(24), FPanel.Height);
  FPanel.Rows.Selected := 1;
  Assert.AreEqual(Px(22) + 2 * Px(26) + 2 * Px(24), FPanel.Height, 'die gewählte Version hat lange Befehle');
end;

procedure TAtlasTrackerVersionsPanelTests.SelectionScrollsIntoView;
begin
  Show(TTestVersions.Many(8), cTall);
  FPanel.Rows.Selected := 6;
  Assert.AreEqual(7 * Px(26) - 4 * Px(26), FPanel.Scroll.VertScrollBar.Position);
  FPanel.Rows.Selected := 5;
  Assert.AreEqual(3 * Px(26), FPanel.Scroll.VertScrollBar.Position, 'schon in Sicht');
  FPanel.Rows.Selected := 0;
  Assert.AreEqual(0, FPanel.Scroll.VertScrollBar.Position);
  Assert.IsTrue(TPanelAccess(FPanel).DoMouseWheel([], -120, Point(0, 0)));
  Assert.IsTrue(FPanel.Scroll.VertScrollBar.Position > 0);
end;

procedure TAtlasTrackerVersionsPanelTests.FocusKeepsPosition;
begin
  Show(TTestVersions.Many(8), cTall);
  FPanel.Scroll.VertScrollBar.Position := 2 * Px(26);
  FHost.Show;
  FHost.ActiveControl := nil;
  FPanel.Rows.SetFocus;
  Assert.IsTrue(FPanel.Rows.Focused);
  Assert.AreEqual(2 * Px(26), FPanel.Scroll.VertScrollBar.Position);
end;

procedure TAtlasTrackerVersionsPanelTests.AsksOncePerShowing;
begin
  Show(TTestVersions.Many(2), cTall);
  Assert.AreEqual('', FFake.TakeCalls, 'noch nicht sichtbar');
  FPanel.Announce(True);
  FPanel.Announce(True);
  Assert.AreEqual('shown', FFake.TakeCalls);
  FPanel.UpdateContent;
  FPanel.Announce(True);
  Assert.AreEqual('', FFake.TakeCalls);
  FPanel.Announce(False);
  FPanel.Announce(True);
  Assert.AreEqual('shown', FFake.TakeCalls, 'wieder gezeigt');
  FPanel.Source := nil;
  FPanel.Announce(True);
  FPanel.Source := FSource;
  FPanel.Announce(True);
  Assert.AreEqual('shown', FFake.TakeCalls, 'andere Quelle');
end;

procedure TAtlasTrackerVersionsPanelTests.FoldedAsksOnlyWithoutContent;
var
  mShows: TAtlasTrackerVersionsView;
begin
  Show(TTestVersions.Many(2), 200);
  FPanel.Announce(True);
  Assert.AreEqual('', FFake.TakeCalls);
  ClickHead;
  Assert.AreEqual('shown', FFake.TakeCalls, 'aufgeklappt');
  FPanel.Announce(False);
  ClickHead;
  mShows := Default(TAtlasTrackerVersionsView);
  mShows.Status := TAtlasTrackerVersionsStatus.Loading;
  Show(mShows, 200);
  FPanel.Announce(True);
  Assert.AreEqual('shown', FFake.TakeCalls);
end;

procedure TAtlasTrackerVersionsPanelTests.ContentPerStatus;
var
  mShows: TAtlasTrackerVersionsView;
  mStatus: TAtlasTrackerVersionsStatus;
begin
  for mStatus := Low(TAtlasTrackerVersionsStatus) to Pred(TAtlasTrackerVersionsStatus.Ready) do
  begin
    mShows := Default(TAtlasTrackerVersionsView);
    mShows.Status := mStatus;
    Show(mShows, cTall);
    Assert.IsFalse(FPanel.HasContent);
  end;
  mShows := TTestVersions.Many(1);
  mShows.Stale := True;
  mShows.ErrorText := 'nicht erreichbar';
  Show(mShows, cTall);
  Assert.IsTrue(FPanel.HasContent, 'alter Stand ist besser als keiner');
  FPanel.Source := nil;
  Assert.IsFalse(FPanel.HasContent);
end;

procedure TAtlasTrackerVersionsPanelTests.ColorsReachAllParts;
var
  mColors: TAtlasColors;
begin
  for mColors in TArray<TAtlasColors>.Create(TAtlasColors.Light, TAtlasColors.Dark) do
  begin
    FPanel.SetColors(mColors);
    Assert.AreEqual(Integer(TColor(mColors.Surface)), Integer(TPanelAccess(FPanel).Color));
    Assert.AreEqual(Integer(TColor(mColors.Surface)), Integer(FPanel.Scroll.Color));
    Assert.AreEqual(Integer(TColor(mColors.Text)), Integer(FPanel.Head.Font.Color));
    Assert.IsFalse(TPanelAccess(FPanel).ParentBackground);
  end;
end;

procedure TAtlasTrackerVersionsPanelTests.WorksWithoutWindow;
var
  mPanel: TAtlasTrackerVersionsPanel;
begin
  FFake.Shows := TTestVersions.Many(8);
  mPanel := TAtlasTrackerVersionsPanel.Create(nil);
  try
    mPanel.Width := mPanel.ScaleValue(600);
    mPanel.SetColors(TAtlasColors.Dark);
    mPanel.Source := FSource;
    mPanel.FitTo(mPanel.ScaleValue(cTall));
    mPanel.Rows.Selected := 7;
    Assert.AreEqual(mPanel.ScaleValue(22) + 4 * mPanel.ScaleValue(26) + mPanel.ScaleValue(24), mPanel.Height);
    Assert.AreEqual(8 * mPanel.ScaleValue(26), mPanel.Rows.Height);
    Assert.IsFalse(mPanel.HandleAllocated);
  finally
    mPanel.Free;
  end;
end;

procedure TAtlasTrackerVersionsPanelTests.ReleasesSource;
begin
  Show(TTestVersions.Many(2), cTall);
  FPanel.Announce(True);
  FreeAndNil(FHost);
  FFake.TakeCalls;
  Assert.AreEqual(1, Integer(FFake.RefCount), 'nur der Test hält die Quelle');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionsPanelTests);

end.
