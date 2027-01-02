unit Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventsPage.Tests;

// Abschnitt „Build-Ereignisse“ der Build-Pipeline (#3950) ohne IDE: Vergleichskonfiguration, Sicht der IDE vor den
// Projektoptionen und Befunde je Ereignis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildEventsPageTests = class
  public
    /// <summary>Verglichen wird mit Debug, in Debug selbst mit der Release-Konfiguration; sonst nicht.</summary>
    [Test]
    procedure ComparesReleaseWithDebugAndBack;
    [Test]
    procedure RowsKeepOrderAndCarryFindings;
    /// <summary>In Debug aktiv: Ein Ereignis nur in Release erscheint als leere Zeile mit Befund.</summary>
    [Test]
    procedure MissingEventNamesTheOtherConfiguration;
    [Test]
    procedure WithoutOtherConfigurationNothingIsCompared;
    /// <summary>Gezeigt wird der Befehl der IDE, geprüft der Rohwert (Makros aufgelöst wären sonst Pfade).</summary>
    [Test]
    procedure IdeCommandIsShownRawValueIsChecked;
    /// <summary>Liefert nur eine Seite einen Befehl, gilt er für Anzeige und Prüfung.</summary>
    [Test]
    procedure EitherSideFillsTheGap;
    /// <summary>In atlas.json ausgenommene Ereignisse stehen ohne Befund da, wie im Release-Wächter (#4320).</summary>
    [Test]
    procedure IgnoredEventHasNoFindings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.BuildEvents,
  Atlas.IDE.BuildPipeline.Pipeline.Providers.BuildEventsPage;

const
  cPreBuild = 'PreBuildEvent';
  cPostBuild = 'PostBuildEvent';
  cUnsafeCopy = 'copy "$(OUTPUTPATH)" C:\Tools\Kasse\ || exit 1';

/// <summary>Der geprüfte Provider hinter seinem Vertrag.</summary>
function Page: IAtlasBuildEventsPage;
begin
  Result := TAtlasBuildEventsPage.Create;
end;

function Input(const AEvents: TArray<TAtlasReleaseBuildEvent>): TAtlasBuildEventsInput;
begin
  Result := Default(TAtlasBuildEventsInput);
  Result.Project := 'C:\P\Kasse.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.OtherConfiguration := 'Debug';
  Result.Events := AEvents;
end;

/// <summary>Zeilen als "Ereignis=Befehl[Wert>Zusatz]…;" für knappe Vergleiche.</summary>
function Text(const ARows: TArray<TAtlasBuildEventRow>): string;
var
  mRow: TAtlasBuildEventRow;
  mFinding: TAtlasReleaseFinding;
begin
  Result := '';
  for mRow in ARows do
  begin
    Result := Result + mRow.Event.Name + '=' + mRow.Event.Command;
    for mFinding in mRow.Findings do
    begin
      Result := Result + '[' + mFinding.Value + '>' + mFinding.Detail + ']';
    end;
    Result := Result + ';';
  end;
end;

{ TAtlasBuildEventsPageTests }

procedure TAtlasBuildEventsPageTests.ComparesReleaseWithDebugAndBack;
var
  mAll: TArray<string>;
begin
  mAll := TArray<string>.Create('Base', 'debug', 'Release');
  Assert.AreEqual('debug', Page.OtherConfiguration('Release', 'Release', mAll));
  Assert.AreEqual('debug', Page.OtherConfiguration('Store', 'Release', mAll));
  Assert.AreEqual('Release', Page.OtherConfiguration('Debug', 'Release', mAll));
  Assert.AreEqual('', Page.OtherConfiguration('Debug', '', mAll), 'keine Release-Konfiguration');
  Assert.AreEqual('', Page.OtherConfiguration('Debug', 'debug', mAll), 'Debug zählt als Release');
  Assert.AreEqual('', Page.OtherConfiguration('Release', 'Release',
    TArray<string>.Create('Base', 'Release')), 'kein Debug im Projekt');
end;

procedure TAtlasBuildEventsPageTests.RowsKeepOrderAndCarryFindings;
var
  mRows: TArray<TAtlasBuildEventRow>;
begin
  mRows := Page.Rows(Input([TAtlasReleaseBuildEvent.New(cPreBuild, '', ''),
    TAtlasReleaseBuildEvent.New(cPostBuild, cUnsafeCopy, '')]));
  Assert.AreEqual('PreBuildEvent=;PostBuildEvent=' + cUnsafeCopy + '[C:\Tools\Kasse\>][Release>Debug];', Text(mRows));
  Assert.AreEqual(2, Page.FindingCount(mRows));
  Assert.AreEqual(0, Page.FindingCount(nil));
end;

procedure TAtlasBuildEventsPageTests.MissingEventNamesTheOtherConfiguration;
var
  mInput: TAtlasBuildEventsInput;
begin
  mInput := Input([TAtlasReleaseBuildEvent.New(cPostBuild, '', 'signtool sign Kasse.exe')]);
  mInput.Configuration := 'Debug';
  mInput.OtherConfiguration := 'Release';
  Assert.AreEqual('PostBuildEvent=[Release>Debug];', Text(Page.Rows(mInput)));
end;

procedure TAtlasBuildEventsPageTests.WithoutOtherConfigurationNothingIsCompared;
var
  mInput: TAtlasBuildEventsInput;
begin
  mInput := Input([TAtlasReleaseBuildEvent.New(cPostBuild, 'signtool sign Kasse.exe', '')]);
  mInput.OtherConfiguration := '';
  Assert.AreEqual('PostBuildEvent=signtool sign Kasse.exe;', Text(Page.Rows(mInput)));
end;

procedure TAtlasBuildEventsPageTests.IdeCommandIsShownRawValueIsChecked;
const
  cRaw = 'copy "$(OUTPUTPATH)" ..\Deploy\ || exit 1';
  cResolved = 'copy "D:\Aus\Kasse.exe" ..\Deploy\ || exit 1';
var
  mInput: TAtlasBuildEventsInput;
  mRows: TArray<TAtlasBuildEventRow>;
begin
  mInput := Input([TAtlasReleaseBuildEvent.New(cPostBuild, cRaw, cRaw)]);
  mInput.IdeEvents := [TAtlasReleaseBuildEvent.New(cPostBuild, cResolved, cResolved)];
  mInput.IdeEvents[0].IgnoresExitCode := True;
  mRows := Page.Rows(mInput);
  Assert.AreEqual('PostBuildEvent=' + cResolved + ';', Text(mRows));
  Assert.IsTrue(mRows[0].Event.IgnoresExitCode, 'Bei Fehler abbrechen wie in der IDE');
end;

procedure TAtlasBuildEventsPageTests.IgnoredEventHasNoFindings;
var
  mInput: TAtlasBuildEventsInput;
begin
  mInput := Input([TAtlasReleaseBuildEvent.New(cPostBuild, cUnsafeCopy, '')]);
  mInput.Rule.Ignore := TArray<string>.Create('Release|Win64|PostBuildEvent');
  Assert.AreEqual('PostBuildEvent=' + cUnsafeCopy + ';', Text(Page.Rows(mInput)));
end;

procedure TAtlasBuildEventsPageTests.EitherSideFillsTheGap;
var
  mInput: TAtlasBuildEventsInput;
begin
  mInput := Input([TAtlasReleaseBuildEvent.New(cPreBuild, 'pwsh a.ps1', 'pwsh a.ps1'),
    TAtlasReleaseBuildEvent.New(cPostBuild, '', '')]);
  mInput.IdeEvents := [TAtlasReleaseBuildEvent.New(cPreBuild, '', ''),
    TAtlasReleaseBuildEvent.New(cPostBuild, cUnsafeCopy, cUnsafeCopy)];
  Assert.AreEqual('PreBuildEvent=pwsh a.ps1;PostBuildEvent=' + cUnsafeCopy + '[C:\Tools\Kasse\>];',
    Text(Page.Rows(mInput)));
end;

end.
