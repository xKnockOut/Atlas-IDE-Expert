unit Atlas.Vcl.Options.ChoiceBox.Tests;

// Auswahlliste der Optionsseiten: Die aufgeklappte Liste wird so breit wie der längste Eintrag, nie schmaler als das
// Feld und nie breiter als der Monitor (lange Einträge wie bei build.autoRebuild waren abgeschnitten).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasChoiceBoxTests = class
  public
    [Test]
    procedure ShortItemsKeepFieldWidth;
    [Test]
    procedure LongItemWidensList;
    [Test]
    procedure ListStaysWithinMaximum;
    [Test]
    procedure WideFieldIsNeverNarrowed;
  end;

implementation

uses
  Atlas.Vcl.Options.ChoiceBox;

const
  cExtra = 32;

{ TAtlasChoiceBoxTests }

procedure TAtlasChoiceBoxTests.ShortItemsKeepFieldWidth;
begin
  Assert.AreEqual(200, TAtlasHeldChoiceBox.DroppedWidth(200, 1000, cExtra, TArray<Integer>.Create(50, 120)));
end;

procedure TAtlasChoiceBoxTests.LongItemWidensList;
begin
  Assert.AreEqual(332, TAtlasHeldChoiceBox.DroppedWidth(200, 1000, cExtra, TArray<Integer>.Create(120, 300, 250)));
end;

procedure TAtlasChoiceBoxTests.ListStaysWithinMaximum;
begin
  Assert.AreEqual(800, TAtlasHeldChoiceBox.DroppedWidth(200, 800, cExtra, TArray<Integer>.Create(2000)));
end;

procedure TAtlasChoiceBoxTests.WideFieldIsNeverNarrowed;
begin
  Assert.AreEqual(900, TAtlasHeldChoiceBox.DroppedWidth(900, 800, cExtra, TArray<Integer>.Create(2000)));
end;

end.
