unit Adapters.Lsp.Sbom.Tests;

// Tests des Host-Adapters von atlas.server.sbom (#3617, Adapters.Lsp.Sbom): Befunde an den Bibliotheken nach den
// Einstellungen des Projekts, Trockenlauf und Schreiben neben der exe, der Grund bei einem Projekt, das der Server nicht
// geladen hat.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Tests.SbomDiskProject,
  Core.Sbom,
  Lsp.Contract.Sbom;

type
  [TestFixture]
  TLspSbomAdapterTests = class
  private
    FProject: TSbomDiskProject;
    /// <summary>Host von Run; Setup setzt ihn ohne Netzzugriff.</summary>
    FHost: TCoreSbomHost;
    function Run(const ASettings: TServerSettings; AWrite: Boolean; out AResult: TLspSbomResult;
      out AError: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Einträge in sbom.components fehlen der Bibliothek Version und Lizenz; nichts wird geschrieben.
    /// </summary>
    [Test]
    procedure DryRunReportsWhatIsMissing;
    /// <summary>Mit Schreiben liegt die Stückliste neben der exe.</summary>
    [Test]
    procedure WriteCreatesTheFile;
    /// <summary>Eine verbotene Lizenz ist ein Befund mit Kennung und Muster; vollständige Angaben geben sonst keinen.
    /// </summary>
    [Test]
    procedure DeniedLicenseIsAProblem;
    [Test]
    procedure CompleteAllowedLibraryGivesNoProblem;
    /// <summary>Mit sbom.vulnerabilities osv kommen vor dem Build die Treffer dazu, mit dem kurzen Zeitlimit des
    /// Wächters.</summary>
    [Test]
    procedure KnownVulnerabilityIsAProblemBeforeTheBuild;
    /// <summary>Beim Schreiben nach dem Build und mit der Vorgabe off geht nichts hinaus.</summary>
    [Test]
    procedure WritingAndOffAskNothing;
    /// <summary>Kennt der Server das Projekt nicht, steht sein Name im Grund.</summary>
    [Test]
    procedure UnloadedProjectGivesTheReason;
    /// <summary>Das Fenster „Atlas Components“ (atlas.server.sbomComponents) zeigt keine Schwachstellen und fragt
    /// OSV.dev deshalb nicht.</summary>
    [Test]
    procedure ComponentsWindowAsksNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Sbom.Contract,
  Adapters.Lsp.Sbom,
  Adapters.Sbom.Files,
  Atlas.Tests.FakeOsv,
  Core.Sbom.Vulnerabilities,
  Lsp.Internals.SbomComponents,
  Atlas.Common.Sbom.Settings;

function DiskFiles: ISbomFiles;
begin
  Result := TSbomDiskFiles.New(nil);
end;

/// <summary>Die Befunde zu AName; die übrigen Bibliotheken des Testaufbaus interessieren hier nicht.</summary>
function ProblemsOf(const AResult: TLspSbomResult; const AName: string): TArray<TSbomProblem>;
var
  mProblem: TSbomProblem;
begin
  Result := nil;
  for mProblem in AResult.Problems do
  begin
    if mProblem.Component = AName then
    begin
      Result := Result + [mProblem];
    end;
  end;
end;

/// <summary>AHost als Funktion, wie der Adapter ihn verlangt.</summary>
function HostFunc(const AHost: TCoreSbomHost): TFunc<TCoreSbomHost>;
var
  mHost: TCoreSbomHost;
begin
  mHost := AHost;
  Result :=
    function: TCoreSbomHost
    begin
      Result := mHost;
    end;
end;

procedure TLspSbomAdapterTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
  FHost := Default(TCoreSbomHost);
  FHost.Files := DiskFiles;
end;

procedure TLspSbomAdapterTests.TearDown;
begin
  FHost := Default(TCoreSbomHost);
  FreeAndNil(FProject);
end;

function TLspSbomAdapterTests.Run(const ASettings: TServerSettings; AWrite: Boolean; out AResult: TLspSbomResult;
  out AError: string): Boolean;
var
  mSettings: TServerSettings;
  mRunner: TLspSbomRunner;
  mRequest: TLspSbomRequest;
begin
  mSettings := ASettings;
  mRunner := TLspSbomAdapter.Runner(
    function(const AProject: string; out AOut: TServerSettings): Boolean
    begin
      AOut := mSettings;
      Result := True;
    end, HostFunc(FHost));
  mRequest := Default(TLspSbomRequest);
  mRequest.Project := FProject.ProjectFile;
  mRequest.Write := AWrite;
  mRequest.CheckVulnerabilities := not AWrite;
  Result := mRunner(mRequest, AResult, AError);
end;

procedure TLspSbomAdapterTests.DryRunReportsWhatIsMissing;
var
  mResult: TLspSbomResult;
  mError: string;
  mProblems: TArray<TSbomProblem>;
begin
  Assert.IsTrue(Run(TServerSettings.Default, False, mResult, mError), mError);
  Assert.IsFalse(mResult.Written);
  Assert.IsTrue(mResult.FileName.EndsWith('Kasse.cdx.json'), mResult.FileName);
  Assert.IsFalse(TFile.Exists(mResult.FileName), 'Trockenlauf schreibt nichts');
  Assert.IsTrue(Length(mResult.Document.Components) > 1, 'die Stückliste ist gebildet');
  mProblems := ProblemsOf(mResult, 'Spring');
  Assert.AreEqual(2, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.VersionMissing), Ord(mProblems[0].Kind));
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseMissing), Ord(mProblems[1].Kind));
end;

procedure TLspSbomAdapterTests.WriteCreatesTheFile;
var
  mResult: TLspSbomResult;
  mError: string;
begin
  Assert.IsTrue(Run(TServerSettings.Default, True, mResult, mError), mError);
  Assert.IsTrue(mResult.Written);
  Assert.IsTrue(TFile.Exists(mResult.FileName), mResult.FileName);
end;

procedure TLspSbomAdapterTests.DeniedLicenseIsAProblem;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mResult: TLspSbomResult;
  mError: string;
  mProblems: TArray<TSbomProblem>;
begin
  mSettings := FProject.SpringSettings('2.0.1', 'GPL-3.0-only');
  mSbom := TSbomSettings.From(mSettings);
  mSbom.LicenseDeny := ['GPL-*'];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(Run(mSettings, False, mResult, mError), mError);
  mProblems := ProblemsOf(mResult, 'Spring');
  Assert.AreEqual(1, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.LicenseDenied), Ord(mProblems[0].Kind));
  Assert.AreEqual('GPL-3.0-only', mProblems[0].LicenseId);
  Assert.AreEqual('GPL-*', mProblems[0].Pattern);
end;

procedure TLspSbomAdapterTests.CompleteAllowedLibraryGivesNoProblem;
var
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
  mResult: TLspSbomResult;
  mError: string;
begin
  mSettings := FProject.SpringSettings('2.0.1', 'Apache-2.0');
  mSbom := TSbomSettings.From(mSettings);
  mSbom.LicenseDeny := ['GPL-*'];
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(Run(mSettings, False, mResult, mError), mError);
  Assert.AreEqual(0, Integer(Length(ProblemsOf(mResult, 'Spring'))));
end;

procedure TLspSbomAdapterTests.KnownVulnerabilityIsAProblemBeforeTheBuild;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mResult: TLspSbomResult;
  mError: string;
  mProblems: TArray<TSbomProblem>;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  mHttp.Say('spring', TFakeOsv.cSpringHit);
  FHost := TFakeOsv.Host(mHold);
  Assert.IsTrue(Run(TFakeOsv.SpringSettings(FProject), False, mResult, mError), mError);
  mProblems := ProblemsOf(mResult, 'Spring');
  Assert.AreEqual(1, Integer(Length(mProblems)));
  Assert.AreEqual(Ord(TSbomProblemKind.Vulnerability), Ord(mProblems[0].Kind));
  Assert.Contains(mProblems[0].Detail, 'GHSA-spring');
  Assert.AreEqual(1, Integer(mHttp.Timeouts.Count));
  Assert.IsTrue(mHttp.Timeouts[0] <= TCoreSbomVulnerabilities.cGuardTimeoutSeconds * MSecsPerSec);
end;

procedure TLspSbomAdapterTests.WritingAndOffAskNothing;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mResult: TLspSbomResult;
  mError: string;
  mSettings: TServerSettings;
  mSbom: TSbomSettings;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  FHost := TFakeOsv.Host(mHold);
  mSettings := TFakeOsv.SpringSettings(FProject);
  Assert.IsTrue(Run(mSettings, True, mResult, mError), mError);
  mSbom := TSbomSettings.From(mSettings);
  mSbom.Vulnerabilities := TSbomVulnerabilitySource.Off;
  mSbom.StoreIn(mSettings);
  Assert.IsTrue(Run(mSettings, False, mResult, mError), mError);
  Assert.AreEqual(0, Integer(mHttp.Urls.Count));
  Assert.AreEqual(0, Integer(Length(ProblemsOf(mResult, 'Spring'))));
end;

procedure TLspSbomAdapterTests.UnloadedProjectGivesTheReason;
var
  mRunner: TLspSbomRunner;
  mRequest: TLspSbomRequest;
  mResult: TLspSbomResult;
  mError: string;
begin
  mRunner := TLspSbomAdapter.Runner(
    function(const AProject: string; out AOut: TServerSettings): Boolean
    begin
      AOut := TServerSettings.Default;
      Result := False;
    end, HostFunc(FHost));
  mRequest := Default(TLspSbomRequest);
  mRequest.Project := 'C:\P\Fremd.dproj';
  Assert.IsFalse(mRunner(mRequest, mResult, mError));
  Assert.Contains(mError, 'Fremd.dproj');
end;

/// <summary>Kein Programm neben der Projektdatei.</summary>
function NoProgram(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

procedure TLspSbomAdapterTests.ComponentsWindowAsksNothing;
var
  mHttp: TRecordingHttp;
  mHold: ISbomHttp;
  mSettings: TServerSettings;
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mHttp := TRecordingHttp.Create;
  mHold := mHttp;
  FHost := TFakeOsv.Host(mHold);
  mSettings := TFakeOsv.SpringSettings(FProject);
  mOptions := TJSONObject.Create;
  mOptions.AddPair('project', FProject.ProjectFile);
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(mOptions);
    TLspSbomComponents.Run(mArguments, TLspSbomAdapter.Runner(
      function(const AProject: string; out AOut: TServerSettings): Boolean
      begin
        AOut := mSettings;
        Result := True;
      end, HostFunc(FHost)), NoProgram).Free;
  finally
    mArguments.Free;
  end;
  Assert.AreEqual(0, Integer(mHttp.Urls.Count));
end;

end.
