unit Atlas.Text.AppData.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextAppDataTests = class
  public
    [Test]
    procedure ChooseKeepsSetVariableUnchanged;
    [Test]
    procedure ChooseFallsBackWhenVariableIsEmpty;
    [Test]
    procedure ChooseSkipsRelativeFallbacks;
    [Test]
    procedure ChooseEndsInTempFolderWithoutAbsoluteFallback;
    [Test]
    procedure LocalIsAbsolute;
    [Test]
    procedure RoamingIsAbsolute;
    [Test]
    procedure LocalAndRoamingDiffer;
    /// <summary>Unter Windows bleibt der Pfad wie bisher: genau der Wert der Variablen, wenn sie gesetzt ist.</summary>
    [Test]
    procedure SetVariablesAreUsedAsTheyAre;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData;

procedure TTextAppDataTests.ChooseKeepsSetVariableUnchanged;
begin
  Assert.AreEqual('C:\Users\Anna\AppData\Local', TAppData.Choose('C:\Users\Anna\AppData\Local',
    [TPath.GetTempPath]));
end;

procedure TTextAppDataTests.ChooseFallsBackWhenVariableIsEmpty;
var
  mFallback: string;
begin
  mFallback := TPath.Combine(TPath.GetTempPath, 'AppDataFallback');
  Assert.AreEqual(mFallback, TAppData.Choose('', [mFallback]));
end;

procedure TTextAppDataTests.ChooseSkipsRelativeFallbacks;
var
  mFallback: string;
begin
  mFallback := TPath.Combine(TPath.GetTempPath, 'AppDataFallback');
  Assert.AreEqual(mFallback, TAppData.Choose('', ['', 'Atlas', TPath.Combine('.local', 'share'), mFallback]));
end;

procedure TTextAppDataTests.ChooseEndsInTempFolderWithoutAbsoluteFallback;
var
  mFolder: string;
begin
  mFolder := TAppData.Choose('', ['', 'Atlas']);
  Assert.IsTrue(TPath.IsPathRooted(mFolder), mFolder);
  Assert.AreEqual(ExcludeTrailingPathDelimiter(TPath.GetTempPath), mFolder);
end;

procedure TTextAppDataTests.LocalIsAbsolute;
begin
  Assert.IsTrue(TPath.IsPathRooted(TAppData.Local), TAppData.Local);
end;

procedure TTextAppDataTests.RoamingIsAbsolute;
begin
  Assert.IsTrue(TPath.IsPathRooted(TAppData.Roaming), TAppData.Roaming);
end;

procedure TTextAppDataTests.LocalAndRoamingDiffer;
begin
  Assert.AreNotEqual(TAppData.Local, TAppData.Roaming);
end;

procedure TTextAppDataTests.SetVariablesAreUsedAsTheyAre;
var
  mLocal: string;
  mRoaming: string;
begin
  mLocal := GetEnvironmentVariable('LOCALAPPDATA');
  mRoaming := GetEnvironmentVariable('APPDATA');
  if mLocal <> '' then
  begin
    Assert.AreEqual(mLocal, TAppData.Local);
  end;
  if mRoaming <> '' then
  begin
    Assert.AreEqual(mRoaming, TAppData.Roaming);
  end;
  Assert.IsTrue((TAppData.Local <> '') and (TAppData.Roaming <> ''));
end;

end.
