unit Rules.Internals.Builtin.ProjectBuildEvents.Tests;

// Regel release-build-events (#3950): Pre-Build-, Pre-Link- und Post-Build-Ereignisse der .dproj.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectBuildEventsTests = class
  public
    [Test]
    procedure AbsolutePathReported;
    [Test]
    procedure UncPathReported;
    [Test]
    procedure MacrosAndRelativePathsSilent;
    /// <summary>Der Projektordner selbst, ein aufgelöstes ".." und ein Projekt im Stamm des Laufwerks: dieselben
    /// Grenzen wie im Release-Wächter.</summary>
    [Test]
    procedure PathsInsideTheProjectFolderSilent;
    /// <summary>Auskommentierte Befehle lösen weder einen Pfad noch einen ungeprüften Befehl aus.</summary>
    [Test]
    procedure CommentLinesSilent;
    [Test]
    procedure BaseEventInheritedOnce;
    [Test]
    procedure EventOnlyInOneConfiguration;
    /// <summary>Hängt Release seinen Befehl an das geerbte Ereignis an ($(PostBuildEvent)), steht es in Debug
    /// trotzdem nicht.</summary>
    [Test]
    procedure SelfReferenceDoesNotFillOtherConfigurations;
    /// <summary>Eine .dproj ohne Plattformliste hat genau ihre Vorgabeplattform; auch dort zählt der Vergleich.
    /// </summary>
    [Test]
    procedure MissingPlatformListStillCompared;
    [Test]
    procedure SameEventInBothConfigurationsSilent;
    [Test]
    procedure UncheckedCommandReported;
    [Test]
    procedure CheckedCommandsSilent;
    [Test]
    procedure IgnoredExitCodeMakesLastLineUnchecked;
    [Test]
    procedure IgnoreOptionSuppressesEvent;
    [Test]
    procedure CasesOptionLimits;
    [Test]
    procedure WithoutProjectSilent;
    [Test]
    procedure RuleIsRegistered;
    /// <summary>$(MSBuildProjectDirectory)\..\tools ist aufgelöst absolut, hängt aber am Projektordner.</summary>
    [Test]
    procedure PathUpFromTheProjectFolderSilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectBuildEvents,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

const
  cSource = 'program Kasse;'#13#10'begin'#13#10'end.';
  cBreak = #13#10;

/// <summary>PropertyGroup mit Bedingung ACondition und Inhalt ABody.</summary>
function Group(const ACondition, ABody: string): string;
begin
  Result := '  <PropertyGroup Condition="' + ACondition + '">' + cBreak + ABody + '  </PropertyGroup>' + cBreak;
end;

/// <summary>Eigenschaft AName mit Wert AValue als Zeile einer PropertyGroup.</summary>
function Prop(const AName, AValue: string): string;
begin
  Result := '    <' + AName + '>' + AValue + '</' + AName + '>' + cBreak;
end;

/// <summary>Kasse.dproj mit Debug (Cfg_1), Release (Cfg_2) und Release Win64 (Cfg_2_Win64) auf Win32 und Win64;
/// ABase, ADebug, ARelease und AReleaseWin64 sind zusätzliche Eigenschaften der Gruppen.</summary>
function Dproj(const ABase, ADebug, ARelease, AReleaseWin64: string): string;
begin
  Result := '<Project>' + cBreak +
    '  <PropertyGroup>' + cBreak + Prop('MainSource', 'Kasse.dpr') +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>' + cBreak +
    '  </PropertyGroup>' + cBreak +
    Group('''$(Config)''==''Base'' or ''$(Base)''!=''''', Prop('Base', 'true')) +
    Group('''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''', Prop('Cfg_1', 'true') + Prop('Base', 'true')) +
    Group('''$(Config)''==''Release'' or ''$(Cfg_2)''!=''''', Prop('Cfg_2', 'true') + Prop('Base', 'true')) +
    Group('(''$(Platform)''==''Win64'' and ''$(Cfg_2)''==''true'') or ''$(Cfg_2_Win64)''!=''''',
      Prop('Cfg_2_Win64', 'true') + Prop('Cfg_2', 'true') + Prop('Base', 'true')) +
    Group('''$(Base)''!=''''', Prop('SanitizedProjectName', 'Kasse') + ABase) +
    Group('''$(Cfg_1)''!=''''', Prop('DCC_Optimize', 'false') + ADebug) +
    Group('''$(Cfg_2)''!=''''', Prop('DCC_Optimize', 'true') + ARelease) +
    Group('''$(Cfg_2_Win64)''!=''''', Prop('DCC_RemoteDebug', 'false') + AReleaseWin64) +
    '  <ItemGroup>' + cBreak +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>' + cBreak +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key></BuildConfiguration>' + cBreak +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key></BuildConfiguration>' + cBreak +
    '  </ItemGroup>' + cBreak +
    '  <ProjectExtensions><BorlandProject><Platforms>' + cBreak +
    '    <Platform value="Win32">True</Platform>' + cBreak +
    '    <Platform value="Win64">True</Platform>' + cBreak +
    '  </Platforms></BorlandProject></ProjectExtensions>' + cBreak +
    '</Project>';
end;

/// <summary>Befunde der Regel für AFolder\Kasse.dpr mit der .dproj AProject ('' = keine) und der Konfiguration
/// AConfig.</summary>
function CheckIn(const AFolder, AProject, AConfig: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := AFolder + '\Kasse.dpr';
  mContext.RelativePath := 'Kasse.dpr';
  mContext.Text := cSource;
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    begin
      Result := SameText(AName, 'Kasse.dproj') and (AProject <> '');
      AData := TEncoding.UTF8.GetBytes(AProject);
    end;
  Result := TRuleAssert.ContextFindings(TReleaseBuildEventsRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

/// <summary>Befunde der Regel für C:\P\Kasse.dpr mit der .dproj AProject ('' = keine) und der Konfiguration AConfig.
/// </summary>
function Check(const AProject, AConfig: string): TArray<TRuleFinding>;
begin
  Result := CheckIn('C:\P', AProject, AConfig);
end;

/// <summary>AProject ohne den Abschnitt Platforms.</summary>
function WithoutPlatforms(const AProject: string): string;
var
  mStart, mEnd: Integer;
begin
  mStart := Pos('<ProjectExtensions>', AProject);
  mEnd := Pos('</ProjectExtensions>', AProject) + Length('</ProjectExtensions>');
  Result := Copy(AProject, 1, mStart - 1) + Copy(AProject, mEnd, MaxInt);
end;

/// <summary>Nur der Fall ACase der Regel als Konfiguration.</summary>
function OnlyCase(const ACase: string): string;
begin
  Result := '{"rules":{"release-build-events":{"cases":["' + ACase + '"]}}}';
end;

/// <summary>Ereignis AEvent mit Befehl ACommand in Debug und Release (gleich, also ohne Fall
/// single-configuration).</summary>
function InBoth(const AEvent, ACommand: string): string;
begin
  Result := Dproj('', Prop(AEvent, ACommand), Prop(AEvent, ACommand), '');
end;

{ TProjectBuildEventsTests }

procedure TProjectBuildEventsTests.AbsolutePathReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(Dproj('', '', '', Prop('PostBuildEvent', 'copy "$(OUTPUTPATH)" C:\Tools\Kasse\')),
    OnlyCase('absolute-path'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cReleaseBuildEventsRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('PostBuildEvent (Konfiguration Release, Plattform Win64): absoluter Pfad ''C:\Tools\Kasse\'' ' +
    'außerhalb des Projekts.', mFindings[0].Message);
  Assert.AreEqual(0, mFindings[0].Range.StartPos.Line);
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.UncPathReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(InBoth('PreLinkEvent', 'xcopy /y "\\server\share\Kasse dll" .\Bin'), OnlyCase('absolute-path'));
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PreLinkEvent (Konfiguration Debug): absoluter Pfad ''\\server\share\Kasse dll'' außerhalb ' +
    'des Projekts.', mFindings[0].Message);
  Assert.AreEqual('PreLinkEvent (Konfiguration Release): absoluter Pfad ''\\server\share\Kasse dll'' außerhalb ' +
    'des Projekts.', mFindings[1].Message);
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.MacrosAndRelativePathsSilent;
begin
  // Makros der IDE, relative Pfade, Pfade im Projektordner und Adressen sind nicht rechnergebunden.
  Assert.AreEqual(0, Integer(Length(Check(InBoth('PostBuildEvent',
    'copy "$(OUTPUTPATH)" "$(PROJECTDIR)\..\Deploy\"&#13;&#10;"$(BDS)\bin\brcc32.exe" Res\Kasse.rc&#13;&#10;' +
    'copy Kasse.ini $(MSBuildProjectDirectory)\Bin\&#13;&#10;curl https://example.org/a.txt -o ..\a.txt&#13;&#10;' +
    'copy C:\P\Res\a.txt Bin'), OnlyCase('absolute-path')))));
end;

procedure TProjectBuildEventsTests.PathsInsideTheProjectFolderSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(InBoth('PostBuildEvent', 'copy x "C:\P\"&#13;&#10;copy y C:\P\Sub\..\z&#13;&#10;copy z C:\p'),
    OnlyCase('absolute-path'));
  Assert.AreEqual('', TRuleAssert.LineMessages(mFindings));
  mFindings := CheckIn('C:', InBoth('PostBuildEvent', 'copy x C:\Sub\y'), OnlyCase('absolute-path'));
  Assert.AreEqual('', TRuleAssert.LineMessages(mFindings), 'Projekt im Stamm des Laufwerks');
  mFindings := CheckIn('C:', Dproj(Prop('PostBuildEvent', 'copy x D:\Sub\y'), '', '', ''), OnlyCase('absolute-path'));
  Assert.AreEqual(1, Integer(Length(mFindings)), 'anderes Laufwerk');
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.CommentLinesSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(Dproj(Prop('PostBuildEvent', 'rem frueher: copy Kasse.exe C:\Alt\&#13;&#10;' +
    'copy Kasse.exe ..\Deploy&#13;&#10;@rem fertig'), '', '', ''), '');
  Assert.AreEqual('', TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectBuildEventsTests.SelfReferenceDoesNotFillOtherConfigurations;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(Dproj('', '', Prop('PostBuildEvent', '$(PostBuildEvent)&#13;&#10;signtool sign Kasse.exe'),
    ''), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent steht nur in Release, nicht in Debug (Win32, Win64).', mFindings[0].Message);
  // Steht das Ereignis in der Basis, haben es beide.
  mFindings := Check(Dproj(Prop('PostBuildEvent', 'echo Basis'), '',
    Prop('PostBuildEvent', '$(PostBuildEvent)&#13;&#10;signtool sign Kasse.exe'), ''), '');
  Assert.AreEqual('', TRuleAssert.LineMessages(mFindings));
end;

procedure TProjectBuildEventsTests.MissingPlatformListStillCompared;
var
  mFindings: TArray<TRuleFinding>;
  mProject: string;
begin
  mProject := WithoutPlatforms(Dproj('', '', Prop('PostBuildEvent', 'signtool sign Kasse.exe'), ''));
  mFindings := Check(mProject, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent steht nur in Release, nicht in Debug.', mFindings[0].Message);
  // Mit Vorgabeplattform in der Datei nennt die Meldung sie.
  mFindings := Check(mProject.Replace('</MainSource>', '</MainSource>' + cBreak +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent steht nur in Release, nicht in Debug (Win32).', mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.BaseEventInheritedOnce;
var
  mFindings: TArray<TRuleFinding>;
begin
  // In der Basis gesetzt, von Debug und Release auf beiden Plattformen geerbt: ein Befund an der Basis.
  mFindings := Check(Dproj(Prop('PostBuildEvent', 'copy Kasse.exe D:\Ablage'), '', '', ''), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent (Projekt): absoluter Pfad ''D:\Ablage'' außerhalb des Projekts.',
    mFindings[0].Message);
  // Release Win64 überschreibt das Ereignis mit einem eigenen: Basis und Release Win64 getrennt.
  mFindings := Check(Dproj(Prop('PostBuildEvent', 'copy Kasse.exe D:\Ablage'), '', '',
    Prop('PostBuildEvent', 'copy Kasse.exe E:\Ablage64')), OnlyCase('absolute-path'));
  Assert.AreEqual(2, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(TRuleAssert.LineMessages(mFindings).Contains('PostBuildEvent (Konfiguration Release, Plattform ' +
    'Win64): absoluter Pfad ''E:\Ablage64'' außerhalb des Projekts.'), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.EventOnlyInOneConfiguration;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(Dproj('', Prop('PreBuildEvent', 'pwsh Tools\Update-Resources.ps1'), '', ''), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PreBuildEvent steht nur in Debug, nicht in Release (Win32, Win64).', mFindings[0].Message);
  // Nur auf einer Plattform von Release.
  mFindings := Check(Dproj('', '', '', Prop('PostBuildEvent', 'signtool sign Kasse.exe')), '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent steht nur in Release, nicht in Debug (Win64).', mFindings[0].Message);
  // Andere Vergleichsliste: Debug allein vergleicht mit nichts.
  Assert.AreEqual(0, Integer(Length(Check(Dproj('', Prop('PreBuildEvent', 'pwsh Tools\Update-Resources.ps1'), '',
    ''), '{"rules":{"release-build-events":{"configurations":["Debug"]}}}'))));
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.SameEventInBothConfigurationsSilent;
begin
  // Gegenbeispiel aus #3950: in Debug und Release gleich, mit Fehlerprüfung.
  Assert.AreEqual(0, Integer(Length(Check(InBoth('PostBuildEvent',
    'copy "$(OUTPUTPATH)" "$(PROJECTDIR)\..\Deploy\"&#13;&#10;if errorlevel 1 exit 1'), ''))));
  // Unterschiedliche Befehle zählen nicht als fehlend.
  Assert.AreEqual(0, Integer(Length(Check(Dproj('', Prop('PreBuildEvent', 'echo Debug'),
    Prop('PreBuildEvent', 'echo Release'), ''), OnlyCase('single-configuration')))));
end;

procedure TProjectBuildEventsTests.UncheckedCommandReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(InBoth('PostBuildEvent', 'copy Kasse.exe ..\Deploy&#13;&#10;@DEL /q Kasse.map&#13;&#10;' +
    'echo fertig'), OnlyCase('unchecked-command'));
  Assert.AreEqual(4, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent (Konfiguration Debug): Fehler von copy in Zeile 1 wird nicht geprüft.',
    mFindings[0].Message);
  Assert.AreEqual('PostBuildEvent (Konfiguration Debug): Fehler von del in Zeile 2 wird nicht geprüft.',
    mFindings[1].Message);
end;

procedure TProjectBuildEventsTests.CheckedCommandsSilent;
begin
  // Nächste Zeile wertet errorlevel aus, "||" in derselben Zeile, letzte Zeile (ihr Rückgabewert bricht den Bau ab),
  // Kommentare und Leerzeilen danach zählen nicht als Befehl.
  Assert.AreEqual(0, Integer(Length(Check(InBoth('PostBuildEvent',
    'copy a.txt ..\Deploy&#13;&#10;if errorlevel 1 exit /b 1&#13;&#10;' +
    'robocopy Res ..\Deploy\Res&#13;&#10;if %ERRORLEVEL% GEQ 8 exit 1&#13;&#10;' +
    'xcopy /y b.txt ..\Deploy || exit /b 1&#13;&#10;move c.txt ..\Deploy&#13;&#10;rem fertig&#13;&#10;'),
    OnlyCase('unchecked-command')))));
end;

procedure TProjectBuildEventsTests.IgnoredExitCodeMakesLastLineUnchecked;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(Dproj(Prop('PostBuildEvent', 'copy Kasse.exe ..\Deploy') +
    Prop('PostBuildEventIgnoreExitCode', 'true'), '', '', ''), OnlyCase('unchecked-command'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('PostBuildEvent (Projekt): Fehler von copy in Zeile 1 wird nicht geprüft.', mFindings[0].Message);
  mFindings := Check(Dproj(Prop('PreBuildEvent', 'del /q Alt.res') + Prop('PreBuildEventCancelOnError', 'false'),
    '', '', ''), OnlyCase('unchecked-command'));
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectBuildEventsTests.IgnoreOptionSuppressesEvent;
var
  mProject: string;
begin
  mProject := Dproj('', '', '', Prop('PostBuildEvent', 'copy "$(OUTPUTPATH)" C:\Tools\Kasse\'));
  Assert.AreEqual(2, Integer(Length(Check(mProject, ''))), 'absoluter Pfad und nur in Release');
  Assert.AreEqual(0, Integer(Length(Check(mProject,
    '{"rules":{"release-build-events":{"ignore":["Release|Win64|PostBuildEvent"]}}}'))));
  Assert.AreEqual(0, Integer(Length(Check(mProject, '{"rules":{"release-build-events":{"ignore":["PostBuild*"]}}}'))));
  Assert.AreEqual(2, Integer(Length(Check(mProject,
    '{"rules":{"release-build-events":{"ignore":["Debug|*|PostBuildEvent"]}}}'))));
end;

procedure TProjectBuildEventsTests.CasesOptionLimits;
var
  mProject: string;
begin
  mProject := Dproj('', '', Prop('PostBuildEvent', 'copy Kasse.exe C:\Tools&#13;&#10;echo fertig'), '');
  Assert.AreEqual(3, Integer(Length(Check(mProject, ''))));
  Assert.AreEqual(1, Integer(Length(Check(mProject, OnlyCase('absolute-path')))));
  Assert.AreEqual(1, Integer(Length(Check(mProject, OnlyCase('single-configuration')))));
  Assert.AreEqual(1, Integer(Length(Check(mProject, OnlyCase('unchecked-command')))));
end;

procedure TProjectBuildEventsTests.WithoutProjectSilent;
begin
  Assert.AreEqual(0, Integer(Length(Check('', ''))));
  Assert.AreEqual(0, Integer(Length(Check(Dproj('', '', '', ''), ''))));
end;

procedure TProjectBuildEventsTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cReleaseBuildEventsRuleId));
end;

procedure TProjectBuildEventsTests.PathUpFromTheProjectFolderSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check(InBoth('PostBuildEvent', '$(MSBuildProjectDirectory)\..\tools\build.cmd&#13;&#10;' +
    'C:\P\..\tools\build.cmd'), OnlyCase('absolute-path'));
  Assert.AreEqual('', TRuleAssert.LineMessages(mFindings));
  mFindings := Check(InBoth('PostBuildEvent', 'C:\tools\build.cmd'), OnlyCase('absolute-path'));
  Assert.AreEqual(2, Integer(Length(mFindings)), 'fester Ordner');
  mFindings := nil;
end;

end.
