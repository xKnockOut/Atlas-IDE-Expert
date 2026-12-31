unit Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents.Tests;

// Prüfung buildEvents des Release-Wächters (#3950) mit gefälschten Projektoptionen, ohne IDE: absolute Pfade außerhalb
// des Projekts, Dateibefehle ohne Fehlerprüfung, Ereignisse nur in Release oder nur in Debug, Gegenbeispiele und
// build.releaseChecks.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasReleaseBuildEventsTests = class
  public
    [Test]
    procedure AbsolutePathOutsideTheProject;
    /// <summary>Ein aufgelöstes ".." bleibt im Projektordner; auskommentierte Befehle zählen nicht: wie in der
    /// Prüfregel des Servers.</summary>
    [Test]
    procedure InsideAfterResolvingAndCommentsStaySilent;
    /// <summary>Makros, relative Pfade und Pfade im Projektordner bleiben still.</summary>
    [Test]
    procedure PortablePathsStaySilent;
    [Test]
    procedure UncheckedCommandNamesLine;
    /// <summary>Der letzte Befehl zählt nur, wenn sein Rückgabewert den Bau nicht abbricht.</summary>
    [Test]
    procedure LastCommandCountsOnlyWithIgnoredExitCode;
    [Test]
    procedure EventOnlyInReleaseOrOnlyInDebug;
    /// <summary>Gleiches Ereignis in beiden, keine Konfiguration Debug oder Build in Debug: kein Vergleich.</summary>
    [Test]
    procedure ConfigurationComparisonNeedsDebug;
    [Test]
    procedure GuardRunsCheckUntilSwitchedOff;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseBuildEvents,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard;

const
  cLf = #13#10;
  cPostBuild = 'PostBuildEvent';
  cPreBuild = 'PreBuildEvent';

function Options(const AEvents: TArray<TAtlasReleaseBuildEvent>): TAtlasReleaseOptions;
begin
  Result := Default(TAtlasReleaseOptions);
  Result.Project := 'C:\P\Kasse.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.HasDebugConfiguration := True;
  Result.BuildEvents := AEvents;
end;

/// <summary>Befunde als "Art:Ereignis:Wert:Zusatz:Zeile;" für knappe Vergleiche.</summary>
function Text(const AFindings: TAtlasReleaseFindings): string;
const
  cIssues: array[TAtlasReleaseIssue] of string = ('', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '', '', 'path', 'unchecked', 'configuration');
var
  mItem: TAtlasReleaseFinding;
begin
  Result := '';
  for mItem in AFindings do
  begin
    Result := Result + cIssues[mItem.Issue] + ':' + mItem.Event + ':' + mItem.Value + ':' + mItem.Detail + ':' +
      IntToStr(mItem.Line) + ';';
  end;
end;

{ TAtlasReleaseBuildEventsTests }

procedure TAtlasReleaseBuildEventsTests.AbsolutePathOutsideTheProject;
var
  mFindings: TAtlasReleaseFindings;
begin
  mFindings := TAtlasReleaseBuildEvents.Findings(Options([TAtlasReleaseBuildEvent.New(cPostBuild,
    'copy "$(OUTPUTPATH)" C:\Tools\Kasse\' + cLf + 'if errorlevel 1 exit 1', 'copy "$(OUTPUTPATH)" C:\Tools\Kasse\' +
    cLf + 'if errorlevel 1 exit 1')]));
  Assert.AreEqual('path:PostBuildEvent:C:\Tools\Kasse\::0;', Text(mFindings));
  Assert.AreEqual(cReleaseBuildEventsRule, mFindings[0].Rule);
end;

procedure TAtlasReleaseBuildEventsTests.PortablePathsStaySilent;
const
  cCommand = 'copy "$(OUTPUTPATH)" "$(PROJECTDIR)\..\Deploy\"' + cLf + 'if errorlevel 1 exit 1' + cLf +
    'copy a.dll ..\out\ || exit 1' + cLf + 'copy b.dll C:\P\Deploy\ || exit 1';
begin
  Assert.AreEqual('', Text(TAtlasReleaseBuildEvents.Findings(Options([
    TAtlasReleaseBuildEvent.New(cPostBuild, cCommand, cCommand)]))));
end;

procedure TAtlasReleaseBuildEventsTests.InsideAfterResolvingAndCommentsStaySilent;
const
  cCommand = 'rem copy a.dll C:\Alt\' + cLf + 'copy a.dll C:\P\Sub\..\Deploy\' + cLf + '@rem fertig';
begin
  Assert.AreEqual('', Text(TAtlasReleaseBuildEvents.Findings(Options([
    TAtlasReleaseBuildEvent.New(cPostBuild, cCommand, cCommand)]))));
end;

procedure TAtlasReleaseBuildEventsTests.UncheckedCommandNamesLine;
const
  cCommand = 'echo los' + cLf + 'xcopy a.dll out\' + cLf + 'echo fertig';
begin
  Assert.AreEqual('unchecked:PreBuildEvent:xcopy::2;', Text(TAtlasReleaseBuildEvents.Findings(Options([
    TAtlasReleaseBuildEvent.New(cPreBuild, cCommand, cCommand)]))));
end;

procedure TAtlasReleaseBuildEventsTests.LastCommandCountsOnlyWithIgnoredExitCode;
var
  mEvent: TAtlasReleaseBuildEvent;
begin
  mEvent := TAtlasReleaseBuildEvent.New(cPostBuild, 'echo los' + cLf + 'del alt.dll', 'echo los' + cLf + 'del alt.dll');
  Assert.AreEqual('', Text(TAtlasReleaseBuildEvents.Findings(Options([mEvent]))));
  mEvent.IgnoresExitCode := True;
  Assert.AreEqual('unchecked:PostBuildEvent:del::2;', Text(TAtlasReleaseBuildEvents.Findings(Options([mEvent]))));
end;

procedure TAtlasReleaseBuildEventsTests.EventOnlyInReleaseOrOnlyInDebug;
begin
  Assert.AreEqual('configuration:PreBuildEvent:Debug:Release:0;', Text(TAtlasReleaseBuildEvents.Findings(Options([
    TAtlasReleaseBuildEvent.New(cPreBuild, '', 'pwsh Tools\Update-Resources.ps1')]))));
  Assert.AreEqual('configuration:PostBuildEvent:Release:Debug:0;', Text(TAtlasReleaseBuildEvents.Findings(Options([
    TAtlasReleaseBuildEvent.New(cPostBuild, 'signtool sign Kasse.exe', ' ')]))));
end;

procedure TAtlasReleaseBuildEventsTests.ConfigurationComparisonNeedsDebug;
var
  mOptions: TAtlasReleaseOptions;
begin
  mOptions := Options([TAtlasReleaseBuildEvent.New(cPostBuild, 'signtool sign Kasse.exe', 'signtool  sign Kasse.exe')]);
  Assert.AreEqual('', Text(TAtlasReleaseBuildEvents.Findings(mOptions)), 'unterschiedliche Befehle zählen nicht');
  mOptions := Options([TAtlasReleaseBuildEvent.New(cPostBuild, 'signtool sign Kasse.exe', '')]);
  mOptions.HasDebugConfiguration := False;
  Assert.AreEqual('', Text(TAtlasReleaseBuildEvents.Findings(mOptions)), 'ohne Konfiguration Debug');
  mOptions.HasDebugConfiguration := True;
  mOptions.Configuration := 'debug';
  Assert.AreEqual('', Text(TAtlasReleaseBuildEvents.Findings(mOptions)), 'Debug als Release-Konfiguration');
end;

procedure TAtlasReleaseBuildEventsTests.GuardRunsCheckUntilSwitchedOff;
var
  mOptions: TAtlasReleaseOptions;
  mAll, mWithout: TAtlasReleaseFindings;
begin
  Assert.IsTrue(TAtlasReleaseChecks.Defaults.Items[TAtlasReleaseCheck.BuildEvents].Enabled, 'Vorgabe an');
  Assert.AreEqual('release-build-events', TAtlasReleaseGuard.cRuleIds[TAtlasReleaseCheck.BuildEvents]);
  mOptions := Options([TAtlasReleaseBuildEvent.New(cPostBuild, 'copy x C:\Tools\ || exit 1',
    'copy x C:\Tools\ || exit 1')]);
  mAll := TAtlasReleaseGuard.Evaluate(TAtlasReleaseSettings.Create(True, 'warn', 'Release',
    TAtlasReleaseChecks.Defaults.ToText), mOptions);
  mWithout := TAtlasReleaseGuard.Evaluate(TAtlasReleaseSettings.Create(True, 'warn', 'Release', '-buildEvents'),
    mOptions);
  Assert.AreEqual(Integer(Length(mWithout)) + 1, Integer(Length(mAll)));
  Assert.AreEqual<TAtlasReleaseIssue>(TAtlasReleaseIssue.BuildEventPath, mAll[High(mAll)].Issue);
  Assert.AreEqual('BuildEvents', TAtlasReleaseGuard.cOptionNames[TAtlasReleaseIssue.BuildEventPath]);
end;

end.
