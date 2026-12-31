unit Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes.Tests;

// Bausteine des Fensters „Atlas-Issue“:
// - Ablagefläche (TAtlasIssueStack): eine feste Stelle hinter einem bestimmten Teil (#2434, Feldleiste unter dem Kopf),
//   auch wenn der Inhalt danach neu entsteht. Die übrigen Regeln der Fläche prüft
//   Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tests.
// - Abzeichen (TAtlasIssueBadgeBar): anklickbar für die Stimmen (#2457). Umbruch, Maus und Tasten prüft
//   Atlas.IDE.Tracker.Issues.Hosting.ChipBar.Tests.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueStackPlaceTests = class
  private
    FHost: TForm;
    FStack: TAtlasIssueStack;
    /// <summary>Teil mit Höhe AHeight, eingehängt hinter die bisherigen.</summary>
    function NewPart(AHeight: Integer): TPanel;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein zuletzt eingehängtes Teil rückt hinter den Anker; die anderen behalten ihre Reihenfolge.</summary>
    [Test]
    procedure PlacesBehindAnchor;
    /// <summary>Ohne Anker, oder wenn er nicht in der Fläche liegt, steht das Teil oben.</summary>
    [Test]
    procedure WithoutAnchorOnTop;
    /// <summary>Ein Teil aus einer anderen Fläche wird eingehängt.</summary>
    [Test]
    procedure TakesPartFromElsewhere;
    /// <summary>Verborgene Teile zählen mit: Später gezeigt, stehen sie an ihrer Stelle.</summary>
    [Test]
    procedure HiddenPartsKeepTheirPlace;
    /// <summary>Später eingehängte Teile kommen weiterhin unten an.</summary>
    [Test]
    procedure LaterPartsFollow;
  end;

  /// <summary>Tests von TAtlasIssueBadgeBar auf einem Fenster.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueBadgeBarTests = class
  private
    /// <summary>Fenster, auf dem die Leiste liegt.</summary>
    FHost: TForm;
    /// <summary>Die Leiste; gehört FHost.</summary>
    FBar: TAtlasIssueBadgeBar;
    /// <summary>Zahl der Klicks auf das Abzeichen der Stimmen.</summary>
    FVotes: Integer;
    /// <summary>Abzeichen „Offen“ und „Stimmen“ zeigen.</summary>
    procedure ShowBadges;
    /// <summary>Abzeichen AIndex anklickbar machen; ein Klick zählt FVotes hoch.</summary>
    procedure Count(AIndex: Integer; AActive: Boolean);
  public
    /// <summary>Leiste auf einem Fenster.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Fenster frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Aktion wie bisher: Texte und Tooltips, nichts anklickbar.</summary>
    [Test]
    procedure BadgesStayPlain;
    /// <summary>Nur das Abzeichen mit Aktion ist hervorgehoben und anklickbar.</summary>
    [Test]
    procedure ActionMakesClickable;
    /// <summary>Hervorgehoben ohne Klick: eigene Stimme, solange man nicht abstimmen kann.</summary>
    [Test]
    procedure ActiveWithoutClick;
    /// <summary>Neue Abzeichen beginnen ohne Aktionen.</summary>
    [Test]
    procedure SetBadgesDropsActions;
    /// <summary>Ein Abzeichen, das es nicht gibt, wird übergangen.</summary>
    [Test]
    procedure UnknownBadgeIsIgnored;
    /// <summary>Der Klick darf die Abzeichen ersetzen (sofort gezeigter neuer Stand).</summary>
    [Test]
    procedure ClickMayReplaceBadges;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.ChipBar.Tests;

const
  cHostWidth = 400;
  cPartHeight = 20;

{ TAtlasIssueStackPlaceTests }

procedure TAtlasIssueStackPlaceTests.Setup;
begin
  FHost := TForm.CreateNew(nil);
  FHost.Width := cHostWidth;
  FStack := TAtlasIssueStack.Create(FHost);
  FStack.Width := cHostWidth;
  FStack.Parent := FHost;
end;

procedure TAtlasIssueStackPlaceTests.TearDown;
begin
  FHost.Free;
end;

function TAtlasIssueStackPlaceTests.NewPart(AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(FHost);
  Result.Height := AHeight;
  Result.Parent := FStack;
end;

procedure TAtlasIssueStackPlaceTests.PlacesBehindAnchor;
var
  mHead, mText, mComment, mBar: TPanel;
begin
  mHead := NewPart(cPartHeight);
  mText := NewPart(cPartHeight);
  mComment := NewPart(cPartHeight);
  mBar := NewPart(2 * cPartHeight);
  FStack.PlaceBehind(mBar, mHead);
  FStack.Arrange;
  Assert.AreEqual(0, mHead.Top);
  Assert.AreEqual(cPartHeight, mBar.Top, 'direkt unter dem Kopf');
  Assert.AreEqual(3 * cPartHeight, mText.Top);
  Assert.AreEqual(4 * cPartHeight, mComment.Top, 'Reihenfolge der anderen bleibt');
  FStack.PlaceBehind(mBar, mText);
  FStack.Arrange;
  Assert.AreEqual(cPartHeight, mText.Top, 'rückt wieder auf');
  Assert.AreEqual(2 * cPartHeight, mBar.Top, 'neuer Anker');
end;

procedure TAtlasIssueStackPlaceTests.WithoutAnchorOnTop;
var
  mHead, mBar: TPanel;
begin
  mHead := NewPart(cPartHeight);
  mBar := NewPart(cPartHeight);
  FStack.PlaceBehind(mBar, nil);
  FStack.Arrange;
  Assert.AreEqual(0, mBar.Top, 'ohne Anker oben');
  Assert.AreEqual(cPartHeight, mHead.Top);
  FStack.PlaceBehind(mHead, FHost);
  FStack.Arrange;
  Assert.AreEqual(0, mHead.Top, 'fremder Anker zählt nicht');
end;

procedure TAtlasIssueStackPlaceTests.TakesPartFromElsewhere;
var
  mHead, mText, mBar: TPanel;
begin
  mHead := NewPart(cPartHeight);
  mText := NewPart(cPartHeight);
  mBar := TPanel.Create(FHost);
  mBar.Height := cPartHeight;
  mBar.Parent := FHost;
  FStack.PlaceBehind(mBar, mHead);
  FStack.Arrange;
  Assert.AreSame(FStack, mBar.Parent);
  Assert.AreEqual(cPartHeight, mBar.Top);
  Assert.AreEqual(2 * cPartHeight, mText.Top);
end;

procedure TAtlasIssueStackPlaceTests.HiddenPartsKeepTheirPlace;
var
  mHead, mNote, mText, mBar: TPanel;
begin
  mHead := NewPart(cPartHeight);
  mNote := NewPart(cPartHeight);
  mNote.Visible := False;
  mText := NewPart(cPartHeight);
  mBar := NewPart(cPartHeight);
  FStack.PlaceBehind(mBar, mHead);
  FStack.Arrange;
  Assert.AreEqual(2 * cPartHeight, mText.Top, 'verborgenes Teil nimmt keinen Platz');
  mNote.Visible := True;
  FStack.Arrange;
  Assert.AreEqual(2 * cPartHeight, mNote.Top, 'zwischen Leiste und Text');
  Assert.AreEqual(3 * cPartHeight, mText.Top);
end;

procedure TAtlasIssueStackPlaceTests.LaterPartsFollow;
var
  mHead, mBar, mLate: TPanel;
begin
  mHead := NewPart(cPartHeight);
  mBar := NewPart(cPartHeight);
  FStack.PlaceBehind(mBar, mHead);
  mLate := NewPart(cPartHeight);
  FStack.Arrange;
  Assert.AreEqual(cPartHeight, mBar.Top);
  Assert.AreEqual(2 * cPartHeight, mLate.Top);
end;

{ TAtlasIssueBadgeBarTests }

procedure TAtlasIssueBadgeBarTests.Setup;
begin
  FVotes := 0;
  FHost := TForm.CreateNew(nil);
  FBar := TAtlasIssueBadgeBar.Create(FHost);
  FBar.Width := cHostWidth;
  FBar.Parent := FHost;
  FBar.HandleNeeded;
end;

procedure TAtlasIssueBadgeBarTests.TearDown;
begin
  FreeAndNil(FHost);
  FBar := nil;
end;

procedure TAtlasIssueBadgeBarTests.ShowBadges;
begin
  FBar.SetBadges(TArray<string>.Create('Offen', '▲ 7 Stimmen'), TArray<string>.Create('Zustand', 'Abstimmen'),
    TAtlasColors.Light);
end;

procedure TAtlasIssueBadgeBarTests.Count(AIndex: Integer; AActive: Boolean);
begin
  FBar.SetAction(AIndex, AActive,
    procedure
    begin
      Inc(FVotes);
    end);
end;

procedure TAtlasIssueBadgeBarTests.BadgesStayPlain;
begin
  ShowBadges;
  Assert.AreEqual('Offen|▲ 7 Stimmen', string.Join('|', FBar.Texts));
  Assert.AreEqual('Zustand|Abstimmen', string.Join('|', FBar.Hints));
  Assert.AreEqual('Abstimmen', FBar.Chips[1].Hint);
  Assert.IsFalse(FBar.Chips[1].Clickable);
  Assert.IsFalse(FBar.Chips[1].Active);
  Assert.IsFalse(FBar.TabStop, 'Tab überspringt die Leiste');
  FBar.SetBadges(TArray<string>.Create('Offen', 'Hoch'), TArray<string>.Create('Zustand'), TAtlasColors.Light);
  Assert.AreEqual('', FBar.Chips[1].Hint, 'weniger Tooltips als Abzeichen');
end;

procedure TAtlasIssueBadgeBarTests.ActionMakesClickable;
begin
  ShowBadges;
  Count(1, True);
  Assert.IsTrue(FBar.Chips[1].Clickable and FBar.Chips[1].Active);
  Assert.IsFalse(FBar.Chips[0].Clickable or FBar.Chips[0].Active);
  Assert.IsTrue(FBar.TabStop);
  TAtlasChipBarUser.Click(FBar, 1);
  TAtlasChipBarUser.Click(FBar, 0);
  Assert.AreEqual(1, FVotes);
  TAtlasChipBarUser.Press(FBar, VK_SPACE);
  Assert.AreEqual(2, FVotes, 'Tasten gelten dem anklickbaren');
end;

procedure TAtlasIssueBadgeBarTests.ActiveWithoutClick;
begin
  ShowBadges;
  Count(1, False);
  FBar.SetAction(1, True, nil);
  Assert.IsTrue(FBar.Chips[1].Active);
  Assert.IsFalse(FBar.Chips[1].Clickable);
  TAtlasChipBarUser.Click(FBar, 1);
  Assert.AreEqual(0, FVotes);
end;

procedure TAtlasIssueBadgeBarTests.SetBadgesDropsActions;
begin
  ShowBadges;
  Count(1, True);
  ShowBadges;
  Assert.IsFalse(FBar.Chips[1].Clickable or FBar.Chips[1].Active);
  TAtlasChipBarUser.Click(FBar, 1);
  Assert.AreEqual(0, FVotes);
end;

procedure TAtlasIssueBadgeBarTests.UnknownBadgeIsIgnored;
begin
  ShowBadges;
  Count(2, True);
  Count(-1, True);
  Assert.IsFalse(FBar.TabStop);
  Assert.AreEqual(2, Integer(Length(FBar.Chips)));
end;

procedure TAtlasIssueBadgeBarTests.ClickMayReplaceBadges;
begin
  ShowBadges;
  FBar.SetAction(1, False,
    procedure
    begin
      FBar.SetBadges(TArray<string>.Create('Offen'), nil, TAtlasColors.Light);
      Inc(FVotes);
    end);
  TAtlasChipBarUser.Click(FBar, 1);
  Assert.AreEqual(1, FVotes);
  Assert.AreEqual('Offen', string.Join('|', FBar.Texts));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueStackPlaceTests);
  TDUnitX.RegisterTestFixture(TAtlasIssueBadgeBarTests);

end.
