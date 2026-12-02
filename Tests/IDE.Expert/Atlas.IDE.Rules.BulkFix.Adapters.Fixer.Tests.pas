unit Atlas.IDE.Rules.BulkFix.Adapters.Fixer.Tests;

// Tests der Sammelkorrektur (#1352) über die Dienste der Shell: nur mit fix.bulk, ohne Datei der Regel nur die
// Meldung, sonst atlas.server.fixFindings mit den Dateien; startet der Befehl nicht, meldet sie „kein Server“.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Rules.BulkFix.Adapters.Fixer;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasBulkFixFixerTests = class
  private
    FPrevious: TAtlasSettingsSource;
    FValues: TAtlasPluginSettings;
    FStarted: Boolean;
    FCommand: string;
    FArguments: string;
    FMessages: TArray<string>;
    function Services: TAtlasBulkFixServices;
    procedure UseValues;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure OffWithoutFixBulk;
    [Test]
    procedure NoFilesOnlyTellsSo;
    [Test]
    procedure AsksServerForFilesOfRule;
    [Test]
    procedure NoServerTellsSo;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Rules.BulkFix.Preview;

function Finding(const AFileName, ARule: string): TAtlasFinding;
begin
  Result := Default(TAtlasFinding);
  Result.FileName := AFileName;
  Result.Problem.Code := ARule;
  Result.Problem.Source := 'atlas';
  Result.Category := TAtlasFindingCategory.CodeSmell;
end;

{ TAtlasBulkFixFixerTests }

procedure TAtlasBulkFixFixerTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  FValues := TAtlasPluginSettings.Defaults;
  FValues.FixBulk := True;
  UseValues;
  FStarted := True;
  FCommand := '';
  FArguments := '';
  FMessages := nil;
end;

procedure TAtlasBulkFixFixerTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
  FValues := Default(TAtlasPluginSettings);
  FCommand := '';
  FArguments := '';
  FMessages := nil;
end;

procedure TAtlasBulkFixFixerTests.UseValues;
var
  mSource: TAtlasSettingsSource;
begin
  mSource := Default(TAtlasSettingsSource);
  mSource.Current :=
    function: TAtlasPluginSettings
    begin
      Result := FValues;
    end;
  mSource.Stored := mSource.Current;
  TAtlasSettings.Use(mSource);
end;

function TAtlasBulkFixFixerTests.Services: TAtlasBulkFixServices;
begin
  Result := Default(TAtlasBulkFixServices);
  Result.Ask :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      FCommand := ACommand;
      FArguments := AArgumentsJson;
      Result := FStarted;
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
end;

procedure TAtlasBulkFixFixerTests.OffWithoutFixBulk;
var
  mFixer: TAtlasIdeRulesBulkFix;
begin
  FValues.FixBulk := False;
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    Assert.IsFalse(mFixer.CanFixAll);
    mFixer.FixAll('no-with', [Finding('C:\P\A.pas', 'no-with')]);
    Assert.AreEqual('', FCommand);
    Assert.AreEqual(0, Integer(Length(FMessages)));
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.NoFilesOnlyTellsSo;
var
  mFixer: TAtlasIdeRulesBulkFix;
begin
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    Assert.IsTrue(mFixer.CanFixAll);
    mFixer.FixAll('no-with', [Finding('C:\P\A.pas', 'magic-number')]);
    Assert.AreEqual('', FCommand);
    Assert.AreEqual(1, Integer(Length(FMessages)));
    Assert.IsTrue(FMessages[0].Contains('no-with'));
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.AsksServerForFilesOfRule;
var
  mFixer: TAtlasIdeRulesBulkFix;
begin
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    mFixer.FixAll('no-with', [Finding('C:\P\A.pas', 'no-with'), Finding('C:\P\B.pas', 'magic-number')]);
    Assert.AreEqual(TAtlasBulkFixPreview.cCommand, FCommand);
    Assert.AreEqual(TAtlasBulkFixPreview.ArgumentsJson('no-with', ['C:\P\A.pas']), FArguments);
    Assert.AreEqual(0, Integer(Length(FMessages)));
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.NoServerTellsSo;
var
  mFixer: TAtlasIdeRulesBulkFix;
begin
  FStarted := False;
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    mFixer.FixAll('no-with', [Finding('C:\P\A.pas', 'no-with')]);
    Assert.AreEqual(TAtlasBulkFixPreview.cCommand, FCommand);
    Assert.AreEqual(1, Integer(Length(FMessages)));
  finally
    mFixer.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkFixFixerTests);

end.
