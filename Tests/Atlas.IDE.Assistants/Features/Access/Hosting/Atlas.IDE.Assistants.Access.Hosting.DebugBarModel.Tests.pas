unit Atlas.IDE.Assistants.Access.Hosting.DebugBarModel.Tests;

// Leiste „KI-Assistent debuggt“ ohne Steuerelement (#1874, #3990): Beschriftung und Sichtbarkeit der Knöpfe,
// Lage rechtsbündig, Treffer und Tooltip je Stelle.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasDebugBarModelTests = class
  public
    [Test]
    procedure CaptionsComeFromTheView;
    [Test]
    procedure TakeOverOnlyWithOwnSession;
    [Test]
    procedure ButtonsSitRightAligned;
    [Test]
    procedure MissingButtonLeavesNoGap;
    [Test]
    procedure HitsOnlyInsideAButton;
    [Test]
    procedure HintsNameThePart;
    [Test]
    procedure TextEndsBeforeTheButtons;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.Hosting.DebugBarModel;

function View(ACanTakeOver: Boolean): TAtlasAssistantDebugView;
begin
  Result := Default(TAtlasAssistantDebugView);
  Result.Text := 'Assistent A debuggt · 3 Aufträge · step';
  Result.PauseCaption := 'Pause';
  Result.PauseHint := 'Pause hint';
  Result.TakeOverCaption := 'Take over';
  Result.TakeOverHint := 'Take over hint';
  Result.CanTakeOver := ACanTakeOver;
end;

/// <summary>Maße wie bei 96 dpi: Rand 8, Abstand 6, Einzug 3.</summary>
function Metrics(AWidth, AHeight: Integer): TAtlasDebugBarMetrics;
begin
  Result := Default(TAtlasDebugBarMetrics);
  Result.Width := AWidth;
  Result.Height := AHeight;
  Result.Pad := 8;
  Result.Gap := 6;
  Result.Inset := 3;
end;

/// <summary>Misst zehn Pixel je Zeichen.</summary>
function TenPerChar: TFunc<string, Integer>;
begin
  Result :=
    function(AText: string): Integer
    begin
      Result := 10 * Length(AText);
    end;
end;

{ TAtlasDebugBarModelTests }

procedure TAtlasDebugBarModelTests.CaptionsComeFromTheView;
begin
  Assert.AreEqual('Pause', TAtlasDebugBarModel.Caption(View(True), TAtlasAssistantDebugButton.Pause));
  Assert.AreEqual('Take over', TAtlasDebugBarModel.Caption(View(True), TAtlasAssistantDebugButton.TakeOver));
end;

procedure TAtlasDebugBarModelTests.TakeOverOnlyWithOwnSession;
begin
  Assert.IsTrue(TAtlasDebugBarModel.Shown(View(False), TAtlasAssistantDebugButton.Pause), 'Pause immer');
  Assert.IsFalse(TAtlasDebugBarModel.Shown(View(False), TAtlasAssistantDebugButton.TakeOver));
  Assert.IsTrue(TAtlasDebugBarModel.Shown(View(True), TAtlasAssistantDebugButton.TakeOver));
end;

procedure TAtlasDebugBarModelTests.ButtonsSitRightAligned;
var
  mRects: TAtlasDebugBarRects;
begin
  mRects := TAtlasDebugBarModel.Place(View(True), Metrics(400, 24), TenPerChar());
  // „Take over“ ganz rechts: 9 Zeichen + 2 × Rand = 106, bis 400 − 8.
  Assert.AreEqual(392, mRects[TAtlasAssistantDebugButton.TakeOver].Right);
  Assert.AreEqual(286, mRects[TAtlasAssistantDebugButton.TakeOver].Left);
  Assert.AreEqual(3, mRects[TAtlasAssistantDebugButton.TakeOver].Top);
  Assert.AreEqual(21, mRects[TAtlasAssistantDebugButton.TakeOver].Bottom);
  // „Pause“ davor mit Abstand 6: 5 Zeichen + 16 = 66.
  Assert.AreEqual(280, mRects[TAtlasAssistantDebugButton.Pause].Right);
  Assert.AreEqual(214, mRects[TAtlasAssistantDebugButton.Pause].Left);
end;

procedure TAtlasDebugBarModelTests.MissingButtonLeavesNoGap;
var
  mRects: TAtlasDebugBarRects;
begin
  mRects := TAtlasDebugBarModel.Place(View(False), Metrics(400, 24), TenPerChar());
  Assert.IsTrue(mRects[TAtlasAssistantDebugButton.TakeOver].IsEmpty, 'ohne Übernehmen kein Knopf');
  Assert.AreEqual(392, mRects[TAtlasAssistantDebugButton.Pause].Right, 'Pause rückt nach rechts');
end;

procedure TAtlasDebugBarModelTests.HitsOnlyInsideAButton;
var
  mRects: TAtlasDebugBarRects;
begin
  mRects := TAtlasDebugBarModel.Place(View(True), Metrics(400, 24), TenPerChar());
  Assert.AreEqual(Ord(TAtlasAssistantDebugButton.TakeOver), TAtlasDebugBarModel.PartAt(mRects, 300, 10));
  Assert.AreEqual(Ord(TAtlasAssistantDebugButton.Pause), TAtlasDebugBarModel.PartAt(mRects, 214, 3));
  Assert.AreEqual(TAtlasDebugBarModel.cNoPart, TAtlasDebugBarModel.PartAt(mRects, 283, 10), 'Abstand dazwischen');
  Assert.AreEqual(TAtlasDebugBarModel.cNoPart, TAtlasDebugBarModel.PartAt(mRects, 20, 10), 'Text links');
  Assert.AreEqual(TAtlasDebugBarModel.cNoPart, TAtlasDebugBarModel.PartAt(mRects, 300, 1), 'über dem Knopf');
  mRects := TAtlasDebugBarModel.Place(View(False), Metrics(400, 24), TenPerChar());
  Assert.AreEqual(TAtlasDebugBarModel.cNoPart, TAtlasDebugBarModel.PartAt(mRects, 0, 0), 'leerer Knopf trifft nie');
end;

procedure TAtlasDebugBarModelTests.HintsNameThePart;
begin
  Assert.AreEqual('Pause hint', TAtlasDebugBarModel.Hint(View(True), Ord(TAtlasAssistantDebugButton.Pause)));
  Assert.AreEqual('Take over hint', TAtlasDebugBarModel.Hint(View(True), Ord(TAtlasAssistantDebugButton.TakeOver)));
  // Außerhalb der Knöpfe der ganze Text, der links abgeschnitten sein kann.
  Assert.AreEqual(View(True).Text, TAtlasDebugBarModel.Hint(View(True), TAtlasDebugBarModel.cNoPart));
end;

procedure TAtlasDebugBarModelTests.TextEndsBeforeTheButtons;
var
  mRects: TAtlasDebugBarRects;
  mText: TRect;
begin
  mRects := TAtlasDebugBarModel.Place(View(True), Metrics(400, 24), TenPerChar());
  mText := TAtlasDebugBarModel.TextRect(mRects, Metrics(400, 24));
  Assert.AreEqual(8, mText.Left);
  Assert.AreEqual(208, mText.Right, 'vor „Pause“ mit Abstand');
  Assert.AreEqual(24, mText.Bottom);
  // Zu schmal: kein Platz für den Text.
  mRects := TAtlasDebugBarModel.Place(View(True), Metrics(150, 24), TenPerChar());
  Assert.IsTrue(TAtlasDebugBarModel.TextRect(mRects, Metrics(150, 24)).IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugBarModelTests);

end.
