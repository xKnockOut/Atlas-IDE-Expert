unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.BuildEventsTexts.Tests;

// Zeilen des Abschnitts „Build-Ereignisse“ (#3950) in beiden Sprachen, ohne IDE.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.BuildPipeline')]
  TAtlasBuildEventsTextsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeadlineCountsFindings;
    [Test]
    procedure EmptyEventIsADash;
    [Test]
    procedure SingleCommandStaysOnTheLine;
    /// <summary>Mehrere Befehle stehen mit ihrer Zeile im Ereignis untereinander, Leerzeilen entfallen.</summary>
    [Test]
    procedure SeveralCommandsAreNumbered;
    [Test]
    procedure FindingsFollowTheEvent;
    [Test]
    procedure SourceNamesWhereTheCommandsComeFrom;
    /// <summary>Einträge der IDE ohne Befehl zählen nicht als Quelle: Gezeigt werden dann die Projektoptionen.
    /// </summary>
    [Test]
    procedure SourceFollowsTheShownCommands;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.BuildEvents,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.BuildEventsTexts;

function Input: TAtlasBuildEventsInput;
begin
  Result := Default(TAtlasBuildEventsInput);
  Result.Project := 'C:\P\Kasse.dproj';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
end;

function Row(const AName, ACommand: string): TAtlasBuildEventRow;
begin
  Result := Default(TAtlasBuildEventRow);
  Result.Event.Name := AName;
  Result.Event.Command := ACommand;
end;

function Finding(AIssue: TAtlasReleaseIssue; const AValue, ADetail: string; ALine: Integer): TAtlasReleaseFinding;
begin
  Result := Default(TAtlasReleaseFinding);
  Result.Issue := AIssue;
  Result.Value := AValue;
  Result.Detail := ADetail;
  Result.Line := ALine;
end;

/// <summary>Zeilen von ARow durch "|" getrennt.</summary>
function Lines(const ARow: TAtlasBuildEventRow): string;
begin
  Result := string.Join('|', TAtlasBuildEventsTexts.RowLines(ARow));
end;

/// <summary>Post-Build-Ereignis mit je einem Befund der drei Arten.</summary>
function RowWithFindings: TAtlasBuildEventRow;
begin
  Result := Row('PostBuildEvent', 'copy a C:\Tools\');
  Result.Findings := [Finding(TAtlasReleaseIssue.BuildEventPath, 'C:\Tools\', '', 0),
    Finding(TAtlasReleaseIssue.BuildEventUnchecked, 'copy', '', 1),
    Finding(TAtlasReleaseIssue.BuildEventConfiguration, 'Release', 'Debug', 0)];
end;

{ TAtlasBuildEventsTextsTests }

procedure TAtlasBuildEventsTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasBuildEventsTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasBuildEventsTextsTests.HeadlineCountsFindings;
begin
  Assert.AreEqual('Build-Ereignisse: Kasse.dproj (Release, Win64): keine Befunde',
    TAtlasBuildEventsTexts.Headline(Input, 0));
  Assert.AreEqual('Build-Ereignisse: Kasse.dproj (Release, Win64): 1 Befund',
    TAtlasBuildEventsTexts.Headline(Input, 1));
  Assert.AreEqual('Build-Ereignisse: Kasse.dproj (Release, Win64): 3 Befunde',
    TAtlasBuildEventsTexts.Headline(Input, 3));
end;

procedure TAtlasBuildEventsTextsTests.EmptyEventIsADash;
begin
  Assert.AreEqual('  Pre-Build: –', Lines(Row('PreBuildEvent', ' ')));
  Assert.AreEqual('  Pre-Link: –', Lines(Row('PreLinkEvent', '')));
end;

procedure TAtlasBuildEventsTextsTests.SingleCommandStaysOnTheLine;
var
  mRow: TAtlasBuildEventRow;
begin
  mRow := Row('PostBuildEvent', 'signtool sign Kasse.exe'#13#10);
  Assert.AreEqual('  Post-Build: signtool sign Kasse.exe', Lines(mRow));
  mRow.Event.IgnoresExitCode := True;
  Assert.AreEqual('  Post-Build (ein Fehler bricht den Build nicht ab): signtool sign Kasse.exe', Lines(mRow));
end;

procedure TAtlasBuildEventsTextsTests.SeveralCommandsAreNumbered;
begin
  Assert.AreEqual('  Post-Build:|    1: copy a b|    3: if errorlevel 1 exit 1',
    Lines(Row('PostBuildEvent', 'copy a b'#13#10#13#10'  if errorlevel 1 exit 1'#13#10)));
end;

procedure TAtlasBuildEventsTextsTests.FindingsFollowTheEvent;
begin
  Assert.AreEqual('  Post-Build: copy a C:\Tools\|    ! absoluter Pfad C:\Tools\ außerhalb des Projektordners|' +
    '    ! Fehler von copy in Zeile 1 wird nicht geprüft|    ! steht nur in Release, fehlt in Debug',
    Lines(RowWithFindings));
end;

procedure TAtlasBuildEventsTextsTests.SourceNamesWhereTheCommandsComeFrom;
var
  mInput: TAtlasBuildEventsInput;
begin
  mInput := Input;
  Assert.AreEqual('  Quelle: Projektoptionen (die IDE liefert die Build-Ereignisse hier nicht selbst)',
    TAtlasBuildEventsTexts.Source(mInput));
  SetLength(mInput.IdeEvents, 1);
  Assert.AreEqual('  Quelle: Build-Ereignisse der IDE', TAtlasBuildEventsTexts.Source(mInput));
end;

procedure TAtlasBuildEventsTextsTests.SourceFollowsTheShownCommands;
var
  mInput: TAtlasBuildEventsInput;
begin
  mInput := Input;
  mInput.Events := [Row('PreBuildEvent', 'echo a').Event, Row('PreLinkEvent', '').Event,
    Row('PostBuildEvent', 'echo b').Event];
  mInput.IdeEvents := [Row('PreBuildEvent', '').Event, Row('PreLinkEvent', '').Event,
    Row('PostBuildEvent', ' ').Event];
  Assert.AreEqual('  Quelle: Projektoptionen (die IDE liefert die Build-Ereignisse hier nicht selbst)',
    TAtlasBuildEventsTexts.Source(mInput));
  mInput.IdeEvents[2].Command := 'echo b';
  Assert.AreEqual('  Quelle: Build-Ereignisse der IDE, wo sie keinen Befehl liefert, die Projektoptionen',
    TAtlasBuildEventsTexts.Source(mInput));
  mInput.IdeEvents[0].Command := 'echo a';
  Assert.AreEqual('  Quelle: Build-Ereignisse der IDE', TAtlasBuildEventsTexts.Source(mInput));
  mInput.IdeEvents := nil;
  mInput.Events := nil;
end;

procedure TAtlasBuildEventsTextsTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Build events: Kasse.dproj (Release, Win64): no findings',
    TAtlasBuildEventsTexts.Headline(Input, 0));
  Assert.AreEqual('  Post-build: copy a C:\Tools\|    ! absolute path C:\Tools\ outside the project folder|' +
    '    ! errors of copy in line 1 are not checked|    ! set only in Release, missing in Debug',
    Lines(RowWithFindings));
end;

end.
