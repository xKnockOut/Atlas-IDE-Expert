unit Atlas.Common.Projects.Paths.Tests;

// Tests für TProjectPaths.RelativePath: relative Pfade, wie sie in .dpr und .dproj stehen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectPathsRelativeTests = class
  public
    [Test]
    procedure BelowBase;
    [Test]
    procedure AboveBase;
    /// <summary>Der Ordner selbst gibt '', nicht „..\Name“.</summary>
    [Test]
    procedure BaseItself;
    [Test]
    procedure OtherDriveStaysAbsolute;
    /// <summary>Über Server und Freigabe führt kein „..“.</summary>
    [Test]
    procedure OtherShareStaysAbsolute;
    [Test]
    procedure PosixPaths;
  end;

implementation

uses
  Atlas.Common.Projects.Paths;

{ TProjectPathsRelativeTests }

procedure TProjectPathsRelativeTests.BelowBase;
begin
  Assert.AreEqual('Kunden.Tests.pas', TProjectPaths.RelativePath('C:\P\Tests\', 'C:\P\Tests\Kunden.Tests.pas'));
  Assert.AreEqual('Unit\Kunden.Tests.pas', TProjectPaths.RelativePath('C:\P\Tests',
    'C:\P\Tests\Unit\Kunden.Tests.pas'));
end;

procedure TProjectPathsRelativeTests.AboveBase;
begin
  Assert.AreEqual('..\Quelle\Kunden.pas', TProjectPaths.RelativePath('C:\P\Tests\', 'c:\p\Quelle\Kunden.pas'));
  Assert.AreEqual('..', TProjectPaths.RelativePath('C:\P\Tests', 'C:\P'));
  Assert.AreEqual('..\Lib', TProjectPaths.RelativePath('C:\Übung\Tests', 'c:\übung\Lib'), 'Umlaut');
end;

procedure TProjectPathsRelativeTests.BaseItself;
begin
  Assert.AreEqual('', TProjectPaths.RelativePath('C:\P\Tests\', 'C:\P\Tests'));
end;

procedure TProjectPathsRelativeTests.OtherDriveStaysAbsolute;
begin
  Assert.AreEqual('D:\Anders\K.pas', TProjectPaths.RelativePath('C:\P\Tests\', 'D:/Anders/K.pas'));
  Assert.AreEqual('D:\Anders\K.pas', TProjectPaths.RelativePath('\\srv\quellen\P', 'D:\Anders\K.pas'));
end;

procedure TProjectPathsRelativeTests.OtherShareStaysAbsolute;
begin
  Assert.AreEqual('\\srv\lib\K.pas', TProjectPaths.RelativePath('C:\P\Tests', '\\srv\lib\K.pas'));
  Assert.AreEqual('\\srv\lib\K.pas', TProjectPaths.RelativePath('\\srv\quellen\P', '\\srv\lib\K.pas'));
  Assert.AreEqual('..\K.pas', TProjectPaths.RelativePath('\\srv\quellen\P', '\\srv\quellen\K.pas'));
end;

procedure TProjectPathsRelativeTests.PosixPaths;
begin
  Assert.AreEqual('..\Lib\K.pas', TProjectPaths.RelativePath('/tmp/P/Tests', '/tmp/P/Lib/K.pas'));
end;

end.
