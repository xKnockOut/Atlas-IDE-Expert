unit Atlas.IDE.SelfTest.Scenarios.Providers.Service.Tests;

// IAtlasScenarioService (#3638): Sätze lesen und je Modul aufteilen, Pfad eines Szenarios, Lauf mit Beobachter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasScenarioServiceTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsSetsAndSplitsPerModule;
    [Test]
    procedure MissingFolderHasNoSets;
    [Test]
    procedure FilePathIsRelativeToTheScenarioFile;
    [Test]
    procedure RunReportsStartFinishAndResults;
    [Test]
    procedure DetachedObserverHearsNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.TestHost;

const
  cStepMs = 100;
  cMaxTicks = 200;

/// <summary>Ein Szenario ohne Schritte und Erwartungen: Es besteht, sobald Atlas bereit ist.</summary>
function Passing(const AId: string): TAtlasScenario;
begin
  Result := Default(TAtlasScenario);
  Result.Id := AId;
  Result.Title := AId;
  Result.Area := 'Area';
  Result.FileName := 'x.pas';
  Result.TimeoutMs := 1000;
end;

/// <summary>Ruft Advance und stellt die Uhr weiter, bis der Lauf zu Ende ist.</summary>
procedure Pump(const ARun: IAtlasScenarioRun; AHost: TAtlasScenarioTestHost);
var
  mTick: Integer;
begin
  mTick := 0;
  while ARun.Advance and (mTick < cMaxTicks) do
  begin
    Inc(AHost.Clock, cStepMs);
    Inc(mTick);
  end;
end;

{ TAtlasScenarioServiceTests }

procedure TAtlasScenarioServiceTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Service-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasScenarioServiceTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasScenarioServiceTests.ReadsSetsAndSplitsPerModule;
var
  mService: IAtlasScenarioService;
  mSets: TArray<TAtlasScenarioSet>;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'unload.json'),
    '{"set":"unload","title":"Unload","scenarios":[{"id":"u","title":"{module}","area":"A","file":"Main.pas",' +
    '"forEachModule":{},"expect":[{"probe":"hover.text","contains":"X"}]}]}', TEncoding.UTF8);
  mService := TestScenarioService;
  mSets := mService.ReadSets(FFolder, TArray<string>.Create('atlas.notes', 'atlas.help'));
  Assert.AreEqual(1, Integer(Length(mSets)));
  Assert.AreEqual('unload', mSets[0].Id);
  Assert.AreEqual(2, Integer(Length(mSets[0].Scenarios)));
  Assert.AreEqual('u.atlas.notes', mSets[0].Scenarios[0].Id);
  Assert.AreEqual('u.atlas.help', mSets[0].Scenarios[1].Id);
end;

procedure TAtlasScenarioServiceTests.MissingFolderHasNoSets;
var
  mService: IAtlasScenarioService;
begin
  mService := TestScenarioService;
  Assert.AreEqual(0, Integer(Length(mService.ReadSets(TPath.Combine(FFolder, 'missing'), nil))));
end;

procedure TAtlasScenarioServiceTests.FilePathIsRelativeToTheScenarioFile;
var
  mService: IAtlasScenarioService;
  mScenario: TAtlasScenario;
begin
  mService := TestScenarioService;
  mScenario := Passing('a');
  mScenario.SourceFile := TPath.Combine(FFolder, 'smoke.json');
  Assert.AreEqual(TPath.Combine(FFolder, 'x.pas'), mService.FilePath(mScenario));
  mScenario.FileName := '';
  Assert.AreEqual('', mService.FilePath(mScenario));
end;

procedure TAtlasScenarioServiceTests.RunReportsStartFinishAndResults;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRun: IAtlasScenarioRun;
  mLog: string;
  mResults: TArray<TAtlasScenarioResult>;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mLog := '';
  mRun := TestScenarioService.NewRun(mHost, TArray<TAtlasScenario>.Create(Passing('a'), Passing('b')));
  mRun.Observe(
    procedure(AIndex: Integer)
    begin
      mLog := mLog + 's' + IntToStr(AIndex);
    end,
    procedure(AIndex: Integer)
    begin
      mLog := mLog + 'f' + IntToStr(AIndex);
    end,
    procedure
    begin
      mLog := mLog + '.';
    end);
  Assert.AreEqual(-1, mRun.Index);
  mRun.Start;
  Pump(mRun, mFake);
  mResults := mRun.Results;
  Assert.AreEqual('s0f0s1f1.', mLog);
  Assert.IsFalse(mRun.Waiting);
  Assert.AreEqual('', mRun.WaitReason);
  Assert.AreEqual(2, Integer(Length(mResults)));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mResults[0].Outcome));
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mResults[1].Outcome));
end;

procedure TAtlasScenarioServiceTests.DetachedObserverHearsNothing;
var
  mFake: TAtlasScenarioTestHost;
  mHost: IAtlasScenarioHost;
  mRun: IAtlasScenarioRun;
  mCalls: Integer;
begin
  mFake := TAtlasScenarioTestHost.Create;
  mHost := mFake;
  mCalls := 0;
  mRun := TestScenarioService.NewRun(mHost, TArray<TAtlasScenario>.Create(Passing('a')));
  mRun.Observe(nil, nil,
    procedure
    begin
      Inc(mCalls);
    end);
  mRun.Observe(nil, nil, nil);
  mRun.Start;
  mRun.Stop;
  Assert.AreEqual(0, mCalls);
  Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mRun.Results[0].Outcome), 'Stop bricht das Szenario ab');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasScenarioServiceTests);

end.
