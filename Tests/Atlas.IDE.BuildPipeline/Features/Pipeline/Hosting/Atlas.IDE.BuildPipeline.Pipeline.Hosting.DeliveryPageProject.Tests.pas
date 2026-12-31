unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageProject.Tests;

// Tests für Symbol und Ressourcenskripte aus der .dproj (#2661) ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasDeliveryPageProjectTests = class
  public
    [Test]
    procedure IconIsTheFirstOwnIcon;
    [Test]
    procedure IdeIconIsNoOwnIcon;
    [Test]
    procedure NoIconElementGivesNothing;
    [Test]
    procedure ResourceScriptsAreListedOnce;
    [Test]
    procedure RcCompileWithoutIncludeIsSkipped;
    [Test]
    procedure TextsNameThePointAndTheLight;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageProject,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryPageTexts;

procedure TAtlasDeliveryPageProjectTests.IconIsTheFirstOwnIcon;
begin
  Assert.AreEqual('Kasse.ico', TAtlasIdeDeliveryPageProject.IconFile(
    '<PropertyGroup><Icon_MainIcon>$(BDS)\bin\delphi_PROJECTICON.ico</Icon_MainIcon></PropertyGroup>' +
    '<PropertyGroup><Icon_MainIcon>  Kasse.ico </Icon_MainIcon></PropertyGroup>'));
end;

procedure TAtlasDeliveryPageProjectTests.IdeIconIsNoOwnIcon;
begin
  Assert.AreEqual('', TAtlasIdeDeliveryPageProject.IconFile(
    '<Icon_MainIcon>$(BDS)\bin\delphi_PROJECTICON.ico</Icon_MainIcon>'));
end;

procedure TAtlasDeliveryPageProjectTests.NoIconElementGivesNothing;
begin
  Assert.AreEqual('', TAtlasIdeDeliveryPageProject.IconFile('<Project></Project>'));
  Assert.AreEqual('', TAtlasIdeDeliveryPageProject.IconFile('<Icon_MainIcon>Kasse.ico'));
end;

procedure TAtlasDeliveryPageProjectTests.ResourceScriptsAreListedOnce;
var
  mScripts: TArray<string>;
begin
  mScripts := TAtlasIdeDeliveryPageProject.ResourceScripts(
    '<RcCompile Include="Res\App.rc"><Form>App.res</Form></RcCompile>' +
    '<RcCompile Include="Res\Other.rc"/><RcCompile Include="Res\App.rc"/>');
  Assert.AreEqual(2, Integer(Length(mScripts)));
  Assert.AreEqual('Res\App.rc', mScripts[0]);
  Assert.AreEqual('Res\Other.rc', mScripts[1]);
end;

procedure TAtlasDeliveryPageProjectTests.RcCompileWithoutIncludeIsSkipped;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasIdeDeliveryPageProject.ResourceScripts(
    '<RcCompile Name="x"></RcCompile><Other Include="a.rc"/>'))));
end;

procedure TAtlasDeliveryPageProjectTests.TextsNameThePointAndTheLight;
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

end.
