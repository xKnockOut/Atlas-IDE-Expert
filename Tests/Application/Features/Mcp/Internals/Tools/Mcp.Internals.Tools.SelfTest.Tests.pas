unit Mcp.Internals.Tools.SelfTest.Tests;

// Tests für get_last_selftest am Server: findet den neuesten lesbaren Bericht eines Satzes in der Ablage.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpToolsSelfTestTests = class
  private
    FBench: TMcpToolBench;
    /// <summary>Eigener Satz je Test; in der Ablage können Berichte echter Läufe liegen.</summary>
    FSet: string;
    FFiles: TArray<string>;
    /// <summary>Legt AText als Bericht AName ab.</summary>
    procedure Store(const AName, AText: string);
    /// <summary>Bericht des Satzes FSet mit der Version AVersion, beendet am 30.12.2001 um AHour Uhr: älter
    /// als jeder echte Lauf, falls er nach einem Abbruch liegen bleibt.</summary>
    function Report(const AVersion: string; AHour: Word): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NewestReadableReportOfSet;
    [Test]
    procedure UnknownSetAndBadArgumentsAreErrors;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Text.SelfTest.ResultFile,
  Mcp.Internals.Tools.SelfTest;

procedure TMcpToolsSelfTestTests.Setup;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  AddGetLastSelfTest(FBench.NewContext);
  FSet := 'test-' + TGUID.NewGuid.ToString.Substring(1, 8);
end;

procedure TMcpToolsSelfTestTests.TearDown;
var
  mFile: string;
begin
  for mFile in FFiles do
  begin
    TFile.Delete(mFile);
  end;
  FFiles := nil;
  FSet := '';
  FreeAndNil(FBench);
end;

procedure TMcpToolsSelfTestTests.Store(const AName, AText: string);
var
  mFolder: string;
begin
  mFolder := TSelfTestFiles.Folder(TIndexCacheDirectory.DefaultRoot);
  ForceDirectories(mFolder);
  FFiles := FFiles + [TPath.Combine(mFolder, AName + '-' + FSet + TSelfTestFiles.cExtension)];
  TFile.WriteAllText(FFiles[High(FFiles)], AText, TEncoding.UTF8);
end;

function TMcpToolsSelfTestTests.Report(const AVersion: string; AHour: Word): string;
var
  mReport: TSelfTestFile;
begin
  mReport := Default(TSelfTestFile);
  mReport.SetId := FSet;
  mReport.AtlasVersion := AVersion;
  mReport.StartedAtUtc := EncodeDateTime(2001, 12, 30, AHour, 0, 0, 0);
  mReport.FinishedAtUtc := EncodeDateTime(2001, 12, 30, AHour, 1, 0, 0);
  Result := TSelfTestFiles.ToJson(mReport);
end;

procedure TMcpToolsSelfTestTests.NewestReadableReportOfSet;
var
  mText: string;
begin
  Store('20011230-080100', Report('2.5.8', 8));
  Store('20011230-100100', Report('2.5.10', 10));
  Store('20011230-110100', '{halb geschrieben');
  mText := FBench.Text('get_last_selftest', '{"set":"' + FSet + '"}');
  Assert.Contains(mText, FSet);
  Assert.Contains(mText, 'Atlas 2.5.10');
end;

procedure TMcpToolsSelfTestTests.UnknownSetAndBadArgumentsAreErrors;
begin
  Store('20011230-080100', Report('2.5.8', 8));
  Assert.Contains(FBench.Error('get_last_selftest', '{"set":"gibt-es-nicht"}'), 'gibt-es-nicht');
  Assert.Contains(FBench.Error('get_last_selftest', '{"max":0}'), '"max"');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsSelfTestTests);

end.
