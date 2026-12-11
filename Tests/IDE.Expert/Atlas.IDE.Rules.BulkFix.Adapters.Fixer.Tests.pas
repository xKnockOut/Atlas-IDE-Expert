unit Atlas.IDE.Rules.BulkFix.Adapters.Fixer.Tests;

// Tests der Sammelkorrektur (#1352) über die Dienste der Shell: nur mit fix.bulk, ohne Datei der Regel nur die
// Meldung, sonst atlas.server.fixFindings mit den Dateien; startet der Befehl nicht, meldet sie „kein Server“.

interface

uses
  System.SysUtils,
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
    FAnswer: TProc<string>;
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
    /// <summary>#2631: Compilermeldungen: Suche und Korrektur über atlas.server.fixCompilerMessages.</summary>
    [Test]
    procedure ScanAsksTheServerAndReturnsTheSafeKeys;
    [Test]
    procedure ScanWithoutMessagesOrSettingAnswersNothing;
    [Test]
    procedure ScanWithoutServerAnswersNothing;
    [Test]
    procedure FixMessagesAsksForTheFixes;
    [Test]
    procedure FixMessagesOffWithoutSetting;
    [Test]
    procedure BaselineFixAsksForAllRulesAndIgnoresTheBaseline;
    [Test]
    procedure BaselineFixIsOffWithoutFixBulk;
    [Test]
    procedure BaselineFixWithoutServerIsNotStarted;
    [Test]
    procedure BaselineFixReportsNoFilesWhenTheAnswerIsUnusable;
  end;

implementation

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.CompilerFixes,
  Atlas.IDE.Rules.BulkFix.Preview;

function Finding(const AFileName, ARule: string): TAtlasFinding;
begin
  Result := Default(TAtlasFinding);
  Result.FileName := AFileName;
  Result.Problem.Code := ARule;
  Result.Problem.Source := 'atlas';
  Result.Category := TAtlasFindingCategory.CodeSmell;
end;

function CompilerFinding(const AFileName, ACode: string; ALine: Integer): TAtlasFinding;
begin
  Result := Default(TAtlasFinding);
  Result.FileName := AFileName;
  Result.Problem.Source := 'dcc';
  Result.Problem.Code := ACode;
  Result.Problem.Message := 'Meldung ' + ACode;
  Result.Problem.StartLine := ALine;
  Result.Category := TAtlasFindingCategory.Compiler;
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
  FAnswer := nil;
end;

procedure TAtlasBulkFixFixerTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
  FValues := Default(TAtlasPluginSettings);
  FCommand := '';
  FArguments := '';
  FMessages := nil;
  FAnswer := nil;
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
      FAnswer := ADone;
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

procedure TAtlasBulkFixFixerTests.ScanAsksTheServerAndReturnsTheSafeKeys;
var
  mFixer: TAtlasIdeRulesBulkFix;
  mFindings: TArray<TAtlasFinding>;
  mKeys: TArray<string>;
begin
  mFindings := TArray<TAtlasFinding>.Create(CompilerFinding('C:\P\A.pas', 'H2443', 11),
    Finding('C:\P\A.pas', 'no-with'));
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    Assert.IsTrue(mFixer.CanFixMessages);
    mKeys := nil;
    mFixer.ScanMessages(mFindings,
      procedure(AKeys: TArray<string>)
      begin
        mKeys := AKeys;
      end);
    Assert.AreEqual(TAtlasCompilerFixes.cCommand, FCommand);
    Assert.AreEqual(TAtlasCompilerFixes.ArgumentsJson(mFindings, True, 'de'), FArguments);
    Assert.IsTrue(Assigned(FAnswer));
    FAnswer('{"safe": [{"file": "C:\\P\\A.pas", "line": 12, "column": 5, "code": "H2443"}]}');
    Assert.AreEqual(1, Integer(Length(mKeys)));
    Assert.IsTrue(TAtlasCompilerFixes.IsSafe(mFindings[0], mKeys));
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.ScanWithoutMessagesOrSettingAnswersNothing;
var
  mFixer: TAtlasIdeRulesBulkFix;
  mCalled: Boolean;
  mKeys: TArray<string>;
begin
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    mCalled := False;
    mKeys := TArray<string>.Create('x');
    // Nur Regelbefunde: kein Compilerbefund, der Server wird nicht gefragt.
    mFixer.ScanMessages([Finding('C:\P\A.pas', 'no-with')],
      procedure(AKeys: TArray<string>)
      begin
        mCalled := True;
        mKeys := AKeys;
      end);
    Assert.IsTrue(mCalled);
    Assert.AreEqual(0, Integer(Length(mKeys)));
    Assert.AreEqual('', FCommand);
    // Einstellung aus: ebenfalls nicht fragen.
    FValues.FixCompilerBulk := False;
    Assert.IsFalse(mFixer.CanFixMessages);
    mCalled := False;
    mFixer.ScanMessages([CompilerFinding('C:\P\A.pas', 'H2443', 1)],
      procedure(AKeys: TArray<string>)
      begin
        mCalled := True;
      end);
    Assert.IsTrue(mCalled);
    Assert.AreEqual('', FCommand);
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.ScanWithoutServerAnswersNothing;
var
  mFixer: TAtlasIdeRulesBulkFix;
  mCalled: Boolean;
begin
  FStarted := False;
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    mCalled := False;
    mFixer.ScanMessages([CompilerFinding('C:\P\A.pas', 'H2443', 1)],
      procedure(AKeys: TArray<string>)
      begin
        mCalled := Length(AKeys) = 0;
      end);
    Assert.IsTrue(mCalled, 'ADone sofort mit nil');
    Assert.AreEqual(0, Integer(Length(FMessages)), 'die Suche meldet nichts');
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.FixMessagesAsksForTheFixes;
var
  mFixer: TAtlasIdeRulesBulkFix;
  mFindings: TArray<TAtlasFinding>;
begin
  mFindings := TArray<TAtlasFinding>.Create(CompilerFinding('C:\P\A.pas', 'H2443', 11),
    CompilerFinding('C:\P\B.pas', 'H2443', 3));
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    mFixer.FixMessages('H2443', mFindings);
    Assert.AreEqual(TAtlasCompilerFixes.cCommand, FCommand);
    Assert.AreEqual(TAtlasCompilerFixes.ArgumentsJson(mFindings, False, 'de'), FArguments);
    Assert.AreEqual(0, Integer(Length(FMessages)));
    // Ohne Compilermeldung: nur die Meldung, kein Befehl.
    FCommand := '';
    mFixer.FixMessages('H2443', [Finding('C:\P\A.pas', 'no-with')]);
    Assert.AreEqual('', FCommand);
    Assert.AreEqual(1, Integer(Length(FMessages)));
    // Ohne Server: Meldung „kein Server“.
    FStarted := False;
    mFixer.FixMessages('H2443', mFindings);
    Assert.AreEqual(2, Integer(Length(FMessages)));
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.FixMessagesOffWithoutSetting;
var
  mFixer: TAtlasIdeRulesBulkFix;
begin
  FValues.FixCompilerBulk := False;
  mFixer := TAtlasIdeRulesBulkFix.Create(Services);
  try
    mFixer.FixMessages('H2443', [CompilerFinding('C:\P\A.pas', 'H2443', 1)]);
    Assert.AreEqual('', FCommand);
    Assert.AreEqual(0, Integer(Length(FMessages)));
  finally
    mFixer.Free;
  end;
end;

procedure TAtlasBulkFixFixerTests.BaselineFixAsksForAllRulesAndIgnoresTheBaseline;
var
  mRules, mFiles: TArray<string>;
begin
  mRules := TArray<string>.Create('no-with', 'unused-uses');
  mFiles := TArray<string>.Create('C:\P\A.pas', 'C:\P\B.pas');
  Assert.IsTrue(TAtlasIdeRulesBulkFix.FixBaseline(Services, mRules, mFiles, nil));
  Assert.AreEqual(TAtlasBulkFixPreview.cCommand, FCommand);
  Assert.AreEqual(TAtlasBulkFixPreview.ArgumentsJson(mRules, mFiles, True), FArguments);
end;

procedure TAtlasBulkFixFixerTests.BaselineFixIsOffWithoutFixBulk;
begin
  FValues.FixBulk := False;
  Assert.IsFalse(TAtlasIdeRulesBulkFix.FixBaseline(Services, TArray<string>.Create('no-with'),
    TArray<string>.Create('C:\P\A.pas'), nil));
  Assert.AreEqual('', FCommand);
end;

procedure TAtlasBulkFixFixerTests.BaselineFixWithoutServerIsNotStarted;
begin
  FStarted := False;
  Assert.IsFalse(TAtlasIdeRulesBulkFix.FixBaseline(Services, TArray<string>.Create('no-with'),
    TArray<string>.Create('C:\P\A.pas'), nil));
end;

procedure TAtlasBulkFixFixerTests.BaselineFixReportsNoFilesWhenTheAnswerIsUnusable;
var
  mCalls, mCount: Integer;
begin
  mCalls := 0;
  mCount := -1;
  Assert.IsTrue(TAtlasIdeRulesBulkFix.FixBaseline(Services, TArray<string>.Create('no-with'),
    TArray<string>.Create('C:\P\A.pas'),
    procedure(AApplied: TArray<string>)
    begin
      Inc(mCalls);
      mCount := Length(AApplied);
    end));
  FAnswer('');
  Assert.AreEqual(1, mCalls, 'Der Abschluss läuft genau einmal.');
  Assert.AreEqual(0, mCount, 'Nichts geändert.');
  Assert.AreEqual(1, Integer(Length(FMessages)), 'Kein Server oder keine Antwort wird gemeldet.');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBulkFixFixerTests);

end.
