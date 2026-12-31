unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageTexts.Tests;

// Tests der Texte der Seite „Auslieferung“ (#2661).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryPageTextsTests = class
  public
    [Test]
    procedure TextsNameThePointAndTheLight;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageTexts;

procedure TAtlasDeliveryPageTextsTests.TextsNameThePointAndTheLight;
var
  mRow: TAtlasDeliveryRow;
  mText: string;
begin
  mRow := Default(TAtlasDeliveryRow);
  mRow.Point := TAtlasDeliveryPoint.Icon;
  mRow.Light := TAtlasDeliveryLight.Yellow;
  mRow.Count := 2;
  mRow.Detail := '32, 48';
  mText := TAtlasDeliveryPageTexts.RowText(mRow);
  Assert.IsTrue(mText.EndsWith(' (2): 32, 48'), mText);
  Assert.IsTrue(mText.Contains(TAtlasDeliveryPageTexts.PointName(TAtlasDeliveryPoint.Icon)), mText);
  Assert.IsTrue(TAtlasDeliveryPageTexts.Headline('C:\p\Kasse.dproj', 'Release', 'Win64',
    TAtlasDeliveryLight.Red).Contains('Kasse.dproj'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryPageTextsTests);

end.
