unit Atlas.IDE.BuildPipeline.Pipeline.Internals.DeliveryPageProject.Tests;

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
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Internals.DeliveryPageProject;

procedure TAtlasDeliveryPageProjectTests.IconIsTheFirstOwnIcon;
begin
  Assert.AreEqual('Kasse.ico', TAtlasDeliveryPageProject.IconFile(
    '<PropertyGroup><Icon_MainIcon>$(BDS)\bin\delphi_PROJECTICON.ico</Icon_MainIcon></PropertyGroup>' +
    '<PropertyGroup><Icon_MainIcon>  Kasse.ico </Icon_MainIcon></PropertyGroup>'));
end;

procedure TAtlasDeliveryPageProjectTests.IdeIconIsNoOwnIcon;
begin
  Assert.AreEqual('', TAtlasDeliveryPageProject.IconFile(
    '<Icon_MainIcon>$(BDS)\bin\delphi_PROJECTICON.ico</Icon_MainIcon>'));
end;

procedure TAtlasDeliveryPageProjectTests.NoIconElementGivesNothing;
begin
  Assert.AreEqual('', TAtlasDeliveryPageProject.IconFile('<Project></Project>'));
  Assert.AreEqual('', TAtlasDeliveryPageProject.IconFile('<Icon_MainIcon>Kasse.ico'));
end;

procedure TAtlasDeliveryPageProjectTests.ResourceScriptsAreListedOnce;
var
  mScripts: TArray<string>;
begin
  mScripts := TAtlasDeliveryPageProject.ResourceScripts(
    '<RcCompile Include="Res\App.rc"><Form>App.res</Form></RcCompile>' +
    '<RcCompile Include="Res\Other.rc"/><RcCompile Include="Res\App.rc"/>');
  Assert.AreEqual(2, Integer(Length(mScripts)));
  Assert.AreEqual('Res\App.rc', mScripts[0]);
  Assert.AreEqual('Res\Other.rc', mScripts[1]);
end;

procedure TAtlasDeliveryPageProjectTests.RcCompileWithoutIncludeIsSkipped;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasDeliveryPageProject.ResourceScripts(
    '<RcCompile Name="x"></RcCompile><Other Include="a.rc"/>'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDeliveryPageProjectTests);

end.
