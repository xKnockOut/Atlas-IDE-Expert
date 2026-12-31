unit Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfo.Tests;

// Datei und Text der Include-Datei mit dem Quelltextstand (#2628) für den Befehl „BuildInfo.inc anlegen“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasSourceInfoFileTests = class
  public
    [Test]
    procedure DefaultFileAndTextOfTheState;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfo;

{ TAtlasSourceInfoFileTests }

procedure TAtlasSourceInfoFileTests.DefaultFileAndTextOfTheState;
var
  mFile: IAtlasSourceInfoFile;
  mValues: TAtlasSourceInfoValues;
begin
  mFile := TAtlasSourceInfoFile.Create;
  mValues := Default(TAtlasSourceInfoValues);
  mValues.Commit := 'abc1234';
  Assert.AreEqual('C:\Work\App\App.BuildInfo.inc', mFile.FileNameFor('C:\Work\App\App.dproj', ''));
  Assert.Contains(mFile.Text(mValues), 'cBuildCommit = ''abc1234'';');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSourceInfoFileTests);

end.
