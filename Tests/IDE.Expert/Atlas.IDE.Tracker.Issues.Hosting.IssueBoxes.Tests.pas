unit Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes.Tests;

// Ablagefläche des Fensters „Atlas-Issue“ (TAtlasIssueStack): eine feste Stelle hinter einem bestimmten Teil (#2434,
// Feldleiste unter dem Kopf), auch wenn der Inhalt danach neu entsteht. Die übrigen Regeln der Fläche prüft
// Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tests.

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

implementation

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

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueStackPlaceTests);

end.
