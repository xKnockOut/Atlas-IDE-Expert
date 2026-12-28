unit Atlas.IDE.Base.Core.Session.InsightManager.Tests;

// Tests zu TAtlasInsightManagerChoice: Ohne angemeldete Vervollständigung stellt Base den Code-Insight-Manager
// der IDE für Pascal von Atlas auf Delphi um und merkt sich das; kommt eine Vervollständigung zurück, stellt es
// nur zurück, was es selbst umgestellt hat. Eine eigene Wahl des Benutzers bleibt unberührt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInsightManagerChoiceTests = class
  public
    [Test]
    procedure WithoutSourceSwitchesAtlasToDelphi;
    [Test]
    procedure WithSourceSwitchesBackWhatAtlasChanged;
    [Test]
    procedure WithSourceKeepsAtlasAsChosen;
    [Test]
    procedure WithoutSourceKeepsOtherManager;
    [Test]
    procedure WithSourceKeepsUserChoiceAndForgetsMarker;
    [Test]
    procedure WithoutSourceKeepsSwitchedState;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Session.InsightManager;

{ TInsightManagerChoiceTests }

procedure TInsightManagerChoiceTests.WithoutSourceSwitchesAtlasToDelphi;
var
  mNext: TAtlasInsightManagerState;
begin
  mNext := TAtlasInsightManagerChoice.Next(TAtlasInsightManagerChoice.State(
    TAtlasInsightManagerChoice.cAtlasManager, False), False);
  Assert.AreEqual(TAtlasInsightManagerChoice.cIdeManager, mNext.Manager, 'Manager');
  Assert.IsTrue(mNext.SwitchedByAtlas, 'Merker');
end;

procedure TInsightManagerChoiceTests.WithSourceSwitchesBackWhatAtlasChanged;
var
  mNext: TAtlasInsightManagerState;
begin
  mNext := TAtlasInsightManagerChoice.Next(TAtlasInsightManagerChoice.State(
    TAtlasInsightManagerChoice.cIdeManager, True), True);
  Assert.AreEqual(TAtlasInsightManagerChoice.cAtlasManager, mNext.Manager, 'Manager');
  Assert.IsFalse(mNext.SwitchedByAtlas, 'Merker');
end;

procedure TInsightManagerChoiceTests.WithSourceKeepsAtlasAsChosen;
var
  mNext: TAtlasInsightManagerState;
begin
  mNext := TAtlasInsightManagerChoice.Next(TAtlasInsightManagerChoice.State(
    TAtlasInsightManagerChoice.cAtlasManager, False), True);
  Assert.AreEqual(TAtlasInsightManagerChoice.cAtlasManager, mNext.Manager, 'Manager');
  Assert.IsFalse(mNext.SwitchedByAtlas, 'Merker');
end;

procedure TInsightManagerChoiceTests.WithoutSourceKeepsOtherManager;
var
  mNext: TAtlasInsightManagerState;
begin
  // Wer selbst Delphi (oder einen dritten Anbieter) gewählt hat, behält ihn; Atlas merkt sich nichts.
  mNext := TAtlasInsightManagerChoice.Next(TAtlasInsightManagerChoice.State('Other.Provider', False), False);
  Assert.AreEqual('Other.Provider', mNext.Manager, 'Manager');
  Assert.IsFalse(mNext.SwitchedByAtlas, 'Merker');
end;

procedure TInsightManagerChoiceTests.WithSourceKeepsUserChoiceAndForgetsMarker;
var
  mNext: TAtlasInsightManagerState;
begin
  // Atlas hatte umgestellt, der Benutzer hat danach selbst einen anderen gewählt: der bleibt.
  mNext := TAtlasInsightManagerChoice.Next(TAtlasInsightManagerChoice.State('Other.Provider', True), True);
  Assert.AreEqual('Other.Provider', mNext.Manager, 'Manager');
  Assert.IsFalse(mNext.SwitchedByAtlas, 'Merker');
end;

procedure TInsightManagerChoiceTests.WithoutSourceKeepsSwitchedState;
var
  mNext: TAtlasInsightManagerState;
begin
  mNext := TAtlasInsightManagerChoice.Next(TAtlasInsightManagerChoice.State(
    TAtlasInsightManagerChoice.cIdeManager, True), False);
  Assert.AreEqual(TAtlasInsightManagerChoice.cIdeManager, mNext.Manager, 'Manager');
  Assert.IsTrue(mNext.SwitchedByAtlas, 'Merker');
end;

initialization
  TDUnitX.RegisterTestFixture(TInsightManagerChoiceTests);

end.
