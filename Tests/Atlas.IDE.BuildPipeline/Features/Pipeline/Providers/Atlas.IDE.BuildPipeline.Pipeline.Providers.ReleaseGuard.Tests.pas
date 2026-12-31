unit Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseGuard.Tests;

// Entscheidungen des Release-Wächters (#533) für die Shell: Die Texte der Einstellungen kommen bei den Prüfungen an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseGuardDecisionsTests = class
  public
    /// <summary>„Release“ gilt immer, weitere Konfigurationen aus build.releaseConfigs.</summary>
    [Test]
    procedure ReleaseConfigurationsComeFromTheText;
    /// <summary>build.releaseChecks und build.releaseDebugUnits bestimmen, was geprüft wird.</summary>
    [Test]
    procedure ChecksAndDebugUnitsComeFromTheText;
    [Test]
    procedure OutputFolderIsResolved;
  end;

implementation

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseGuard;

function Guard: IAtlasReleaseGuard;
begin
  Result := TAtlasReleaseGuardDecisions.Create;
end;

/// <summary>Enthält AFindings einen Verstoß der Art AIssue?</summary>
function HasIssue(const AFindings: TAtlasReleaseFindings; AIssue: TAtlasReleaseIssue): Boolean;
var
  mFinding: TAtlasReleaseFinding;
begin
  Result := False;
  for mFinding in AFindings do
  begin
    Result := Result or (mFinding.Issue = AIssue);
  end;
end;

/// <summary>Eingeschalteter Wächter mit den Texten der Einstellungen.</summary>
function Config(const AConfigurations, AChecks, ADebugUnits: string): TAtlasReleaseConfig;
begin
  Result := Default(TAtlasReleaseConfig);
  Result.Enabled := True;
  Result.Configurations := AConfigurations;
  Result.Checks := AChecks;
  Result.DebugUnits := ADebugUnits;
end;

{ TAtlasReleaseGuardDecisionsTests }

procedure TAtlasReleaseGuardDecisionsTests.ReleaseConfigurationsComeFromTheText;
begin
  Assert.IsTrue(Guard.IsRelease(Config('', '', ''), 'Release'));
  Assert.IsFalse(Guard.IsRelease(Config('', '', ''), 'Ship'));
  Assert.IsTrue(Guard.IsRelease(Config('Ship; Staging', '', ''), 'staging'));
end;

procedure TAtlasReleaseGuardDecisionsTests.ChecksAndDebugUnitsComeFromTheText;
var
  mOptions: TAtlasReleaseOptions;
  mFindings: TAtlasReleaseFindings;
begin
  mOptions := Default(TAtlasReleaseOptions);
  mOptions.Project := 'C:\P\Kasse.dproj';
  mOptions.Configuration := 'Release';
  mOptions.SourceFile := 'C:\P\Kasse.dpr';
  mOptions.Source := 'program Kasse; uses My.Probe; begin end.';
  mFindings := Guard.Evaluate(Config('', 'debugUnits', '*.Probe'), mOptions);
  Assert.IsTrue(Length(mFindings) > 0);
  Assert.IsTrue(HasIssue(mFindings, TAtlasReleaseIssue.DebugUnit), 'Maske aus build.releaseDebugUnits');
  mFindings := Guard.Evaluate(Config('', '-debugUnits', '*.Probe'), mOptions);
  Assert.IsFalse(HasIssue(mFindings, TAtlasReleaseIssue.DebugUnit), 'Prüfung abgeschaltet');
end;

procedure TAtlasReleaseGuardDecisionsTests.OutputFolderIsResolved;
begin
  Assert.AreEqual('Win64\Release', Guard.ResolveFolder('.\$(Platform)\$(Config)', 'Release', 'Win64'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasReleaseGuardDecisionsTests);

end.
