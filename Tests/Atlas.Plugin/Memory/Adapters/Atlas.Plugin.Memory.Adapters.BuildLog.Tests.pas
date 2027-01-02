/// <summary>Zeilen mit dem Adressraum im Protokoll zu Beginn und am Ende eines Gruppenlaufs.</summary>
unit Atlas.Plugin.Memory.Adapters.BuildLog.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Protokoll im Temp-Ordner; gemessen wird der Testprozess.</summary>
  [TestFixture]
  TAtlasAddressSpaceLogTests = class
  private
    /// <summary>Ordner des Protokolls.</summary>
    FFolder: string;
    /// <summary>Ordner davor.</summary>
    FOldFolder: string;
  public
    /// <summary>Protokoll in den Temp-Ordner umlenken.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Protokollordner zurücksetzen und den Temp-Ordner löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Je eine Zeile davor und danach, mit gemessenen Werten.</summary>
    [Test]
    procedure WritesBeforeAndAfterTheGroup;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.Plugin.Build.Contract.Participants,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Memory.Adapters.BuildLog;

{ TAtlasAddressSpaceLogTests }

procedure TAtlasAddressSpaceLogTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasAddressSpaceLog' + TGUID.NewGuid.ToString);
  FOldFolder := TAtlasGuard.RotatingLog.Folder;
  TAtlasGuard.RotatingLog.Folder := FFolder;
end;

procedure TAtlasAddressSpaceLogTests.TearDown;
begin
  TAtlasGuard.RotatingLog.Folder := FOldFolder;
  FOldFolder := '';
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasAddressSpaceLogTests.WritesBeforeAndAfterTheGroup;
var
  mLog: IAtlasCompileParticipant;
  mFile, mText: string;
begin
  mFile := TPath.Combine(FFolder, 'atlas.log');
  mLog := TAtlasAddressSpaceLog.Create;
  mLog.GroupStarted(TAtlasCompileKind.Make);
  mText := TFile.ReadAllText(mFile, TEncoding.UTF8);
  Assert.Contains(mText, 'Address space before build: used ');
  Assert.DoesNotContain(mText, 'Address space after build');
  Assert.DoesNotContain(mText, 'of 0 MB');
  mLog.GroupFinished(True, 1200);
  Assert.Contains(TFile.ReadAllText(mFile, TEncoding.UTF8), 'Address space after build: used ');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAddressSpaceLogTests);

end.
