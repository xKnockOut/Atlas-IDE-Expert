unit Mcp.Providers.BuildFile.Tests;

// Text der Datei mit dem letzten Build der IDE (#556): get_last_build liest ihn wieder ein.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpBuildFileProviderTests = class
  public
    /// <summary>Projekt, Ergebnis und Meldungen stehen im Text.</summary>
    [Test]
    procedure TextNamesProjectAndMessages;
  end;

implementation

uses
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Contract.IdeBuild,
  Mcp.Contract.BuildFile,
  Mcp.Providers.BuildFile;

{ TMcpBuildFileProviderTests }

procedure TMcpBuildFileProviderTests.TextNamesProjectAndMessages;
var
  mFile: IMcpBuildFile;
  mBuild: TIdeBuild;
  mMessage: TCompilerMessage;
  mText: string;
begin
  mFile := TMcpBuildFileProvider.Create;
  mMessage := Default(TCompilerMessage);
  mMessage.Code := 'E2003';
  mMessage.Text := 'Undeklarierter Bezeichner';
  mBuild := Default(TIdeBuild);
  mBuild.Project := 'Lauf.dproj';
  mBuild.Messages := TArray<TCompilerMessage>.Create(mMessage);
  mText := mFile.TextOf(mBuild);
  Assert.Contains(mText, 'Lauf.dproj');
  Assert.Contains(mText, 'E2003');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpBuildFileProviderTests);

end.
