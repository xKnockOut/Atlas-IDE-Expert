/// <summary>Tests der Hinweisleiste im Editorfenster (#3855): Lage der Knöpfe im echten Fenster, Klicks mit dem
/// Schlüssel des Inhalts, feste Höhe.</summary>
unit Atlas.Vcl.Controls.NoticeBar.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Vcl.Controls.NoticeBar;

type
  /// <summary>Hinweisleiste auf einem Formular ohne Anzeige.</summary>
  [TestFixture]
  TAtlasNoticeBarControlTests = class
  private
    FForm: TForm;
    FBar: TAtlasNoticeBar;
    FClicks: string;
  public
    /// <summary>Legt Formular und Leiste an.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Gibt sie frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Knöpfe stehen in der Reihenfolge des Inhalts in der Leiste; die Höhe bleibt eine Zeile.</summary>
    [Test]
    procedure ButtonsStandInOrder;
    /// <summary>Ein Klick meldet Schlüssel und Index; der Text ist kein Knopf.</summary>
    [Test]
    procedure ClicksNameKeyAndButton;
    /// <summary>Ohne Knöpfe gibt es keine Fläche und keinen Klick.</summary>
    [Test]
    procedure WithoutButtonsNothingClicks;
    /// <summary>Der Tooltip über dem Text ist der ganze Text, auch gleich nach einem Wechsel des Inhalts.</summary>
    [Test]
    procedure TextHintShowsTheWholeText;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Editor.NoticeBar;

/// <summary>Inhalt mit zwei Knöpfen.</summary>
function TwoButtons: TAtlasNoticeView;
begin
  Result := Default(TAtlasNoticeView);
  Result.Key := 'C:\P\Konfiguration.md';
  Result.Text := 'Diese Datei wird erzeugt';
  Result.Buttons := [TAtlasNoticeButton.Create('Kopieren', 'Kopiert'), TAtlasNoticeButton.Create('Quelle', 'Öffnet')];
end;

{ TAtlasNoticeBarControlTests }

procedure TAtlasNoticeBarControlTests.SetUp;
begin
  FClicks := '';
  FForm := TForm.CreateNew(nil);
  FForm.SetBounds(0, 0, 800, 160);
  FBar := TAtlasNoticeBar.Create(FForm);
  FBar.Align := alTop;
  FBar.Parent := FForm;
  FBar.OnButton :=
    procedure(const AKey: string; AButton: Integer)
    begin
      FClicks := FClicks + Format('%s:%d;', [ExtractFileName(AKey), AButton]);
    end;
  FBar.HandleNeeded;
end;

procedure TAtlasNoticeBarControlTests.TearDown;
begin
  FBar.OnButton := nil;
  FreeAndNil(FForm);
  FClicks := '';
end;

procedure TAtlasNoticeBarControlTests.ButtonsStandInOrder;
var
  mHeight: Integer;
begin
  mHeight := FBar.Height;
  FBar.SetView(TwoButtons);
  Assert.AreEqual(mHeight, FBar.Height, 'eine Zeile');
  Assert.IsFalse(FBar.ButtonRect(0).IsEmpty, 'erster Knopf');
  Assert.IsTrue(FBar.ButtonRect(0).Right <= FBar.ButtonRect(1).Left, 'Reihenfolge');
  Assert.IsTrue(FBar.ButtonRect(1).Right <= FBar.ClientWidth, 'in der Leiste');
  Assert.IsTrue(FBar.ButtonRect(2).IsEmpty, 'kein dritter Knopf');
end;

procedure TAtlasNoticeBarControlTests.ClicksNameKeyAndButton;
begin
  FBar.SetView(TwoButtons);
  FBar.ClickAt(FBar.ButtonRect(1).CenterPoint.X, FBar.ButtonRect(1).CenterPoint.Y);
  FBar.ClickAt(FBar.ButtonRect(0).CenterPoint.X, FBar.ButtonRect(0).CenterPoint.Y);
  FBar.ClickAt(1, 1);
  Assert.AreEqual('Konfiguration.md:1;Konfiguration.md:0;', FClicks);
end;

procedure TAtlasNoticeBarControlTests.WithoutButtonsNothingClicks;
var
  mView: TAtlasNoticeView;
begin
  mView := TwoButtons;
  mView.Buttons := nil;
  FBar.SetView(mView);
  Assert.IsTrue(FBar.ButtonRect(0).IsEmpty);
  FBar.ClickAt(FBar.ClientWidth - 20, FBar.ClientHeight div 2);
  Assert.AreEqual('', FClicks);
end;

procedure TAtlasNoticeBarControlTests.TextHintShowsTheWholeText;
var
  mView: TAtlasNoticeView;
begin
  FBar.SetView(TwoButtons);
  Assert.AreEqual('Diese Datei wird erzeugt', FBar.Hint, 'ohne Umweg über einen Knopf');
  mView := TwoButtons;
  mView.Text := 'Diese Datei wird erzeugt aus Konfiguration.json';
  FBar.SetView(mView);
  Assert.AreEqual(mView.Text, FBar.Hint, 'neuer Inhalt unter der ruhenden Maus');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNoticeBarControlTests);

end.
