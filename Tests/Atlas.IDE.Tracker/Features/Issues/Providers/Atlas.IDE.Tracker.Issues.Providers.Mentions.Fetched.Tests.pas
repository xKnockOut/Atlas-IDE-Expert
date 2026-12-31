/// <summary>Tests zum Stand der angezeigten Issue-Nennungen (#2139): Datum, alter Zwischenspeicher, Einstellungen.
/// </summary>
unit Atlas.IDE.Tracker.Issues.Providers.Mentions.Fetched.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Providers.Mentions,
  Atlas.Tests.TrackerPages,
  Atlas.IDE.Tracker.Issues.Contract.MentionHooks;

type
  /// <summary>Der Dienst mit einer Unit, einem Issue und verstellbarer Uhr.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeMentionsFetchedTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSource: TAtlasSettingsSource;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Ordner des Zwischenspeichers.</summary>
    FFolder: string;
    /// <summary>Seiten des Trackers und derselbe als Transport.</summary>
    FPages: TTrackerPages;
    FTransport: IAtlasCiTransport;
    /// <summary>Geprüfter Dienst und derselbe über seinen Vertrag.</summary>
    FService: TAtlasIdeIssueMentions;
    FMentions: IAtlasIssueMentions;
    /// <summary>Uhr (UTC).</summary>
    FNow: TDateTime;
    /// <summary>Antwort des Servers; '' = keiner läuft.</summary>
    FAnswer: string;
    /// <summary>Beginnt einen neuen Dienst über denselben Ordner.</summary>
    procedure StartService;
    /// <summary>Hooks über die Felder.</summary>
    function Hooks: TAtlasMentionHooks;
    /// <summary>Immer derselbe Tracker.</summary>
    function Target(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Antwortet mit FAnswer.</summary>
    function Ask(const ACommand, AArguments: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
    /// <summary>ACount Takte.</summary>
    procedure Ticks(ACount: Integer);
    /// <summary>Uhrzeit des Zeitpunkts AUtc, wie der Titel der Liste sie zeigt.</summary>
    function Shown(AUtc: TDateTime): string;
  public
    /// <summary>Tracker mit einem Issue, leerer Zwischenspeicher, 22.12.2026 08:00 UTC.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Hält den Dienst an und räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Neu geholt, aber der Server ordnet nicht zu: Der Titel nennt den Stand der gezeigten Issues.
    /// </summary>
    [Test]
    procedure TitleKeepsDateOfShownIssues;
    /// <summary>Der Zwischenspeicher vom Vortag steht da, bevor der Tracker antwortet.</summary>
    [Test]
    procedure OldCacheIsShownBeforeFetch;
    /// <summary>Je Revision werden die Einstellungen nur einmal kopiert.</summary>
    [Test]
    procedure EnabledReadsSettingsOnce;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.TempFolder,
  Atlas.Tests.FixedSettings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Erste Seite der offenen Issues von beispiel/Shop.</summary>
  cPage = 'https://api.github.com/repos/beispiel/Shop/issues?state=open&per_page=100&page=1';
  /// <summary>Ein Issue, das eine Unit nennt.</summary>
  cIssues = '[{"number":7,"title":"Buchen","body":"Shop.Kasse.pas"}]';
  /// <summary>Antwort des fertigen Servers.</summary>
  cAnswer = '{"complete":true,"units":[{"name":"Shop.Kasse","file":"C:/P/Shop.Kasse.pas"}],"symbols":[]}';
  /// <summary>Datei der genannten Unit.</summary>
  cFile = 'C:/P/Shop.Kasse.pas';

/// <summary>Quelle mit den Vorgaben, die in ACount zählt, wie oft Current gefragt wird.</summary>
function CountingSource(ACount: PInteger): TAtlasSettingsSource;
begin
  Result := TTestSettings.Fixed(TAtlasPluginSettings.Defaults);
  Result.Current :=
    function: TAtlasPluginSettings
    begin
      Inc(ACount^);
      Result := TAtlasPluginSettings.Defaults;
      PutSetting(Result, 'IssuesMentions', True);
    end;
end;

{ TAtlasIdeMentionsFetchedTests }

procedure TAtlasIdeMentionsFetchedTests.Setup;
var
  mSettings: TAtlasPluginSettings;
begin
  FSource := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMentionsFetched-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  FPages := TTrackerPages.Create;
  FTransport := FPages;
  FPages.Answer(cPage, cIssues);
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(8, 0, 0, 0);
  FAnswer := cAnswer;
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesMentions', True);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  StartService;
end;

procedure TAtlasIdeMentionsFetchedTests.TearDown;
begin
  FService.Stop;
  FService := nil;
  FMentions := nil;
  FTransport := nil;
  FPages := nil;
  FAnswer := '';
  TAtlasSettings.Use(FSource);
  FSource := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
  TTrackerTestEnvironment.Install(nil, nil);
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TAtlasIdeMentionsFetchedTests.StartService;
begin
  if FService <> nil then
  begin
    FService.Stop;
  end;
  FService := TAtlasIdeIssueMentions.Create(Hooks, FFolder, TTrackerTestEnvironment.Current);
  FMentions := FService;
  FService.Start;
end;

function TAtlasIdeMentionsFetchedTests.Hooks: TAtlasMentionHooks;
begin
  Result := Default(TAtlasMentionHooks);
  Result.Target := Target;
  Result.Ask := Ask;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      AWork();
      ADone();
      Result := True;
    end;
  Result.Hidden :=
    function(AProject, AUnitName: string): Boolean
    begin
      Result := False;
    end;
  Result.Provider :=
    function(AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end;
  Result.Project :=
    function: string
    begin
      Result := 'C:/P/Shop.dproj';
    end;
  Result.FilesOf :=
    function(AProject: string): TAtlasMentionFileAt
    begin
      Result := nil;
    end;
  Result.NowUtc :=
    function: TDateTime
    begin
      Result := FNow;
    end;
end;

function TAtlasIdeMentionsFetchedTests.Target(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'beispiel/Shop', '');
  Result := True;
end;

function TAtlasIdeMentionsFetchedTests.Ask(const ACommand, AArguments: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := FAnswer <> '';
  if Result then
  begin
    ADone(FAnswer);
  end;
end;

procedure TAtlasIdeMentionsFetchedTests.Ticks(ACount: Integer);
var
  mIndex: Integer;
begin
  for mIndex := 1 to ACount do
  begin
    FService.Tick;
  end;
end;

function TAtlasIdeMentionsFetchedTests.Shown(AUtc: TDateTime): string;
begin
  Result := FormatDateTime('dd.mm.yyyy hh:nn', TTimeZone.Local.ToLocalTime(AUtc), TFormatSettings.Invariant);
end;

procedure TAtlasIdeMentionsFetchedTests.TitleKeepsDateOfShownIssues;
var
  mFirst: TDateTime;
begin
  mFirst := FNow;
  Ticks(3);
  Assert.AreEqual('Offene Issues zu Shop.Kasse: 1 (Stand ' + Shown(mFirst) + ')', FMentions.ListOf(cFile).Title);
  FNow := IncHour(mFirst, 2);
  FAnswer := '';
  Ticks(2);
  Assert.AreEqual(cPage + ' | ' + cPage, FPages.Calls, 'neu geholt');
  Assert.AreEqual('Offene Issues zu Shop.Kasse: 1 (Stand ' + Shown(mFirst) + ')', FMentions.ListOf(cFile).Title);
  FAnswer := cAnswer;
  FNow := IncHour(mFirst, 2) + EncodeTime(0, 1, 0, 0);
  Ticks(1);
  Assert.AreEqual('Offene Issues zu Shop.Kasse: 1 (Stand ' + Shown(IncHour(mFirst, 2)) + ')',
    FMentions.ListOf(cFile).Title);
end;

procedure TAtlasIdeMentionsFetchedTests.OldCacheIsShownBeforeFetch;
var
  mBar: TAtlasMentionBar;
begin
  Ticks(3);
  FNow := IncDay(FNow, 1);
  StartService;
  Ticks(2);
  Assert.IsTrue(FMentions.BarOf(cFile, mBar));
  Assert.AreEqual(cPage, FPages.Calls, 'noch keine zweite Abfrage');
  Ticks(1);
  Assert.AreEqual(cPage + ' | ' + cPage, FPages.Calls, 'danach geholt');
end;

procedure TAtlasIdeMentionsFetchedTests.EnabledReadsSettingsOnce;
var
  mCount, mIndex: Integer;
begin
  mCount := 0;
  TAtlasSettings.Use(CountingSource(@mCount));
  for mIndex := 1 to 5 do
  begin
    Assert.IsTrue(TAtlasIdeIssueMentions.Enabled);
  end;
  Assert.AreEqual(1, mCount);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeMentionsFetchedTests);

end.
