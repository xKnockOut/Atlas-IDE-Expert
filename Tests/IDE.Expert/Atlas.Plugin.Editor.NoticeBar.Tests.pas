/// <summary>Tests von Inhalt und Aufteilung der Hinweisleisten im Editor (#3855).</summary>
unit Atlas.Plugin.Editor.NoticeBar.Tests;

// Hinweisleiste ohne Steuerelement (#3855): Lage der Knöpfe und des Texts, Treffer, Tooltips und Vergleich zweier
// Inhalte.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasNoticeView und TAtlasNoticeLayout.</summary>
  [TestFixture]
  TAtlasNoticeBarTests = class
  public
    /// <summary>Knöpfe rechtsbündig in der Reihenfolge der Liste, der Text endet davor.</summary>
    [Test]
    procedure ButtonsSitRightInOrder;
    /// <summary>Zu schmal: Der Text verschwindet, die Knöpfe bleiben.</summary>
    [Test]
    procedure NarrowBarDropsTheText;
    /// <summary>Passt der Text nicht ganz, steht die kurze Fassung da; ohne eine bleibt er und wird gekürzt.</summary>
    [Test]
    procedure NarrowBarShowsTheShortText;
    /// <summary>Ohne Knöpfe reicht der Text bis zum Rand.</summary>
    [Test]
    procedure TextFillsTheBarWithoutButtons;
    /// <summary>Ein Klick trifft nur in einem Knopf.</summary>
    [Test]
    procedure HitsOnlyInsideAButton;
    /// <summary>Der Hinweis gehört zum Teil unter der Maus.</summary>
    [Test]
    procedure HintsNameThePart;
    /// <summary>Same vergleicht den ganzen Inhalt.</summary>
    [Test]
    procedure SameComparesTheWholeContent;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Editor.NoticeBar;

const
  cCharWidth = 10;

/// <summary>Leiste mit Text und zwei Knöpfen.</summary>
function View: TAtlasNoticeView;
begin
  Result := Default(TAtlasNoticeView);
  Result.Key := 'C:\Repo\docs\Regeln.md';
  Result.Text := 'Erzeugte Datei';
  Result.Buttons := [TAtlasNoticeButton.Create('Copy', 'Copy hint'), TAtlasNoticeButton.Create('Discard', '')];
end;

/// <summary>Aufteilung von AView bei der Breite AWidth.</summary>
function Layout(const AView: TAtlasNoticeView; AWidth: Integer): TAtlasNoticeLayout;
var
  mMetrics: TAtlasNoticeMetrics;
begin
  mMetrics.Width := AWidth;
  mMetrics.Height := 22;
  mMetrics.Pad := 8;
  mMetrics.Gap := 6;
  mMetrics.Inset := 3;
  Result := TAtlasNoticeLayout.Place(AView, mMetrics,
    function(AText: string): Integer
    begin
      Result := AText.Length * cCharWidth;
    end);
end;

/// <summary>ARect als Text; leer = nicht gezeigt.</summary>
function Shown(const ARect: TRect): string;
begin
  Result := Format('%d,%d-%d,%d', [ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]);
end;

{ TAtlasNoticeBarTests }

procedure TAtlasNoticeBarTests.ButtonsSitRightInOrder;
var
  mLayout: TAtlasNoticeLayout;
begin
  mLayout := Layout(View, 500);
  Assert.AreEqual(2, Integer(Length(mLayout.Buttons)));
  // „Discard“: 70 + 2 * 8 breit, endet 8 vor dem Rand; „Copy“: 40 + 2 * 8, 6 davor.
  Assert.AreEqual('406,3-492,19', Shown(mLayout.Buttons[1]));
  Assert.AreEqual('344,3-400,19', Shown(mLayout.Buttons[0]));
  Assert.AreEqual('8,0-338,22', Shown(mLayout.Text));
end;

procedure TAtlasNoticeBarTests.NarrowBarDropsTheText;
var
  mLayout: TAtlasNoticeLayout;
begin
  mLayout := Layout(View, 160);
  Assert.AreEqual('66,3-152,19', Shown(mLayout.Buttons[1]));
  Assert.IsTrue(mLayout.Text.IsEmpty);
end;

procedure TAtlasNoticeBarTests.NarrowBarShowsTheShortText;
var
  mView: TAtlasNoticeView;
begin
  mView := View;
  // „Erzeugte Datei“ ist 140 breit, neben den Knöpfen bleiben bei 310 genau 140.
  Assert.AreEqual('Erzeugte Datei', Layout(mView, 310).ShownText);
  Assert.AreEqual('Erzeugte Datei', Layout(mView, 309).ShownText, 'ohne kurze Fassung');
  mView.ShortText := 'Erzeugt';
  Assert.AreEqual('Erzeugte Datei', Layout(mView, 310).ShownText, 'passt noch');
  Assert.AreEqual('Erzeugt', Layout(mView, 309).ShownText);
end;

procedure TAtlasNoticeBarTests.TextFillsTheBarWithoutButtons;
var
  mView: TAtlasNoticeView;
begin
  mView := View;
  mView.Buttons := nil;
  Assert.AreEqual('8,0-192,22', Shown(Layout(mView, 200).Text));
end;

procedure TAtlasNoticeBarTests.HitsOnlyInsideAButton;
var
  mLayout: TAtlasNoticeLayout;
begin
  mLayout := Layout(View, 500);
  Assert.AreEqual(0, mLayout.PartAt(344, 3));
  Assert.AreEqual(1, mLayout.PartAt(450, 10));
  Assert.AreEqual(Integer(TAtlasNoticeLayout.cNoPart), mLayout.PartAt(403, 10));
  Assert.AreEqual(Integer(TAtlasNoticeLayout.cNoPart), mLayout.PartAt(450, 1));
  Assert.AreEqual(Integer(TAtlasNoticeLayout.cNoPart), mLayout.PartAt(20, 10));
end;

procedure TAtlasNoticeBarTests.HintsNameThePart;
begin
  Assert.AreEqual('Copy hint', TAtlasNoticeLayout.HintOf(View, 0));
  Assert.AreEqual('', TAtlasNoticeLayout.HintOf(View, 1));
  Assert.AreEqual('Erzeugte Datei', TAtlasNoticeLayout.HintOf(View, TAtlasNoticeLayout.cNoPart));
  Assert.AreEqual('Erzeugte Datei', TAtlasNoticeLayout.HintOf(View, 2));
end;

procedure TAtlasNoticeBarTests.SameComparesTheWholeContent;
var
  mOther: TAtlasNoticeView;
begin
  Assert.IsTrue(View.Same(View));
  mOther := View;
  mOther.Key := 'C:\Repo\docs\en\Rules.md';
  Assert.IsFalse(View.Same(mOther));
  mOther := View;
  mOther.Text := 'Anderer Text';
  Assert.IsFalse(View.Same(mOther));
  mOther := View;
  mOther.ShortText := 'Kurz';
  Assert.IsFalse(View.Same(mOther));
  mOther := View;
  mOther.Warning := True;
  Assert.IsFalse(View.Same(mOther));
  mOther := View;
  mOther.Buttons := [mOther.Buttons[0]];
  Assert.IsFalse(View.Same(mOther));
  mOther := View;
  mOther.Buttons := [mOther.Buttons[0], TAtlasNoticeButton.Create('Discard', 'neu')];
  Assert.IsFalse(View.Same(mOther));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoticeBarTests);

end.
