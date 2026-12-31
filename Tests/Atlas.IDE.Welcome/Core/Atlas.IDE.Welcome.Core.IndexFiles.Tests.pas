unit Atlas.IDE.Welcome.Core.IndexFiles.Tests;

// Unit aus dem Index-Cache zum Namen eines Favoriten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeIndexFilesTests = class
  public
    [Test]
    procedure FindUnitIgnoresCase;
  end;

implementation

uses
  Atlas.IDE.Welcome.Core.IndexFiles;

{ TAtlasWelcomeIndexFilesTests }

procedure TAtlasWelcomeIndexFilesTests.FindUnitIgnoresCase;
var
  mFiles: TArray<TAtlasIndexFile>;
begin
  SetLength(mFiles, 2);
  mFiles[0].UnitName := 'System.SysUtils';
  mFiles[0].FileName := 'C:\RAD\source\rtl\sys\System.SysUtils.pas';
  mFiles[1].UnitName := 'Data.DB';
  mFiles[1].FileName := 'C:\RAD\source\data\Data.DB.pas';
  Assert.AreEqual('C:\RAD\source\data\Data.DB.pas', TAtlasWelcomeIndexFiles.FindUnit(mFiles, ' data.db '));
  Assert.AreEqual('', TAtlasWelcomeIndexFiles.FindUnit(mFiles, 'Vcl.Forms'));
  Assert.AreEqual('', TAtlasWelcomeIndexFiles.FindUnit(mFiles, ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeIndexFilesTests);

end.
