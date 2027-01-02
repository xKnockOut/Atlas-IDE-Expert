unit Core.CommandLine.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCommandLineOptionsTests = class
  public
    [Test]
    procedure DefaultsWithoutArguments;
    [Test]
    procedure ReadsValuesSeparatedBySpace;
    [Test]
    procedure ReadsValuesWithEqualsSign;
    [Test]
    procedure IgnoresEditorArgumentsSilently;
    [Test]
    procedure WarnsAboutUnknownArgument;
    /// <summary>#1458: Der Hinweis entsteht erst bei der Ausgabe in der dann gültigen Sprache.</summary>
    [Test]
    procedure WarningTextFollowsLanguage;
    [Test]
    procedure AcceptsSingleAndTypographicDashes;
    [Test]
    procedure ReadsClientProcessId;
    [Test]
    procedure WarnsAboutInvalidClientProcessId;
    [Test]
    procedure WarnsAboutInvalidLogLevel;
    /// <summary>#2952: --threads 0 bis 64, getrennt oder mit "="; ohne Angabe gilt die Einstellung checkThreads.
    /// </summary>
    [Test]
    procedure ReadsThreads;
    /// <summary>#2952: Keine Zahl, negativ oder über 64: Hinweis, die Einstellung gilt weiter.</summary>
    [Test]
    procedure WarnsAboutInvalidThreads;
    [Test]
    procedure WarnsAboutMissingValue;
    [Test]
    procedure ReadsLinterArguments;
    [Test]
    procedure ReadsMcpArguments;
    [Test]
    procedure ReadsRestricted;
    [Test]
    procedure ReadsProfile;
    /// <summary>#1458: --locale de|en, sonst Warnung und keine Angabe.</summary>
    [Test]
    procedure ReadsLocale;
    /// <summary>#1356: --timings mit und ohne Datei, unabhängig vom Regelprofil --profile.</summary>
    [Test]
    procedure ReadsTimings;
    /// <summary>#3922: --check-duplicates mit Modus structure oder identical, sonst Warnung.</summary>
    [Test]
    procedure ReadsDuplicatesMode;
    /// <summary>#4055: --check-file-format prüft, =fix korrigiert; ein anderer Modus warnt und prüft nur. Das
    /// folgende Argument bleibt das Ziel.</summary>
    [Test]
    procedure ReadsFileFormatMode;
    /// <summary>#3957: --no-findings-cache und --verify-findings-cache mit Stichprobe (Vorgabe 20), sonst Warnung.
    /// </summary>
    [Test]
    procedure ReadsFindingsCacheSwitches;
    [Test]
    procedure WarnsAboutInvalidLinterValues;
    [Test]
    procedure ReadsChangedArguments;
    [Test]
    procedure ReadsAffectedTestsArguments;
    [Test]
    procedure ReadsFailOnAndSourceRoot;
    /// <summary>Alle Text- und Schalterparameter der Tabelle, auch mit Großbuchstaben.</summary>
    [Test]
    procedure ReadsTableOptions;
    /// <summary>#1355: --replay nennt anfrage.json eines Absturzfalls.</summary>
    [Test]
    procedure ReadsSuppressionPatterns;
    /// <summary>#3933: markdown gibt es nur mit --rule-gaps, dort ohne Warnung in jeder Reihenfolge.</summary>
    [Test]
    procedure MarkdownBelongsToRuleGaps;
    [Test]
    procedure ReadsReplayFile;
    /// <summary>#1352: Sammelkorrektur.</summary>
    [Test]
    procedure ReadsFixArguments;
    /// <summary>#1358: --format-check, --format-write und --format diff.</summary>
    [Test]
    procedure ReadsFormatterArguments;
    /// <summary>#1901: Befehl des Laufs für die Statusdatei.</summary>
    [Test]
    procedure NamesRunCommand;
    /// <summary>#1901: Ziel des Laufs für die Statusdatei, auch bei Befehlen mit eigenem Ziel.</summary>
    [Test]
    procedure NamesRunTarget;
    /// <summary>#1900: AtlasMonitor bietet jeden Schalter an oder lässt ihn bewusst aus; keiner ist veraltet.
    /// </summary>
    [Test]
    procedure MonitorKnowsEverySwitch;
    /// <summary>#1900: Jeder Aufruf aus AtlasMonitor liest sich ohne Warnung und wählt den richtigen Befehl.</summary>
    [Test]
    procedure MonitorCallsParse;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Monitor.Hosting.Commands,
  Core.CommandLine;

{ TCommandLineOptionsTests }

procedure TCommandLineOptionsTests.DefaultsWithoutArguments;
var
  mNoArguments: TArray<string>;
  mOptions: TCommandLineOptions;
begin
  mNoArguments := nil;
  mOptions := TCommandLineOptions.Parse(mNoArguments);
  Assert.AreEqual('', mOptions.LogFile);
  Assert.AreEqual('', mOptions.TraceFile);
  Assert.AreEqual<TLogLevel>(TLogLevel.Info, mOptions.LogLevel);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
end;

procedure TCommandLineOptionsTests.ReadsValuesSeparatedBySpace;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--log', 'C:\Logs\server.log', '--log-level', 'debug',
    '--trace', 'C:\Logs\trace.txt']);
  Assert.AreEqual('C:\Logs\server.log', mOptions.LogFile);
  Assert.AreEqual('C:\Logs\trace.txt', mOptions.TraceFile);
  Assert.AreEqual<TLogLevel>(TLogLevel.Debug, mOptions.LogLevel);
  Assert.IsFalse(mOptions.LogNames, 'anonym ist Vorgabe');
  mOptions := TCommandLineOptions.Parse(['--log-names']);
  Assert.IsTrue(mOptions.LogNames);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
end;

procedure TCommandLineOptionsTests.ReadsValuesWithEqualsSign;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--log=server.log', '--log-level=WARNING']);
  Assert.AreEqual('server.log', mOptions.LogFile);
  Assert.AreEqual<TLogLevel>(TLogLevel.Warning, mOptions.LogLevel);
end;

procedure TCommandLineOptionsTests.IgnoresEditorArgumentsSilently;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--stdio', '--clientProcessId=4711']);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
end;

procedure TCommandLineOptionsTests.WarnsAboutUnknownArgument;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--gibtsnicht']);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
  Assert.Contains(mOptions.Warnings[0].Text, '--gibtsnicht');
end;

procedure TCommandLineOptionsTests.WarningTextFollowsLanguage;
var
  mOptions: TCommandLineOptions;
  mSaved: TTextLanguage;
begin
  mSaved := TAtlasLocale.Language;
  try
    mOptions := TCommandLineOptions.Parse(['--gibtsnicht', '--log-level', 'laut']);
    Assert.AreEqual<NativeInt>(2, Length(mOptions.Warnings));
    Assert.AreEqual<TCommandLineWarningKind>(TCommandLineWarningKind.UnknownParameter, mOptions.Warnings[0].Kind);
    TAtlasLocale.Use(TTextLanguage.English);
    Assert.AreEqual('Unknown parameter "--gibtsnicht" is ignored', mOptions.Warnings[0].Text);
    Assert.AreEqual('Unknown log level "laut", using info', mOptions.Warnings[1].Text);
    TAtlasLocale.Use(TTextLanguage.German);
    Assert.AreEqual('Unbekannter Parameter "--gibtsnicht" wird ignoriert', mOptions.Warnings[0].Text);
  finally
    TAtlasLocale.Use(mSaved);
  end;
end;

procedure TCommandLineOptionsTests.AcceptsSingleAndTypographicDashes;
var
  mOptions: TCommandLineOptions;
begin
  // So stand es in der Registry: Gedankenstrich statt "--" (#647).
  mOptions := TCommandLineOptions.Parse([#$2013'log', 'C:\Temp\atlas-server.log', '-log-level', 'debug']);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  Assert.AreEqual('C:\Temp\atlas-server.log', mOptions.LogFile);
  Assert.AreEqual<TLogLevel>(TLogLevel.Debug, mOptions.LogLevel);
end;

procedure TCommandLineOptionsTests.ReadsClientProcessId;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--stdio', '--clientProcessId=1234']);
  Assert.AreEqual(Cardinal(1234), mOptions.ClientProcessId);
  mOptions := TCommandLineOptions.Parse(['--clientProcessId', '99']);
  Assert.AreEqual(Cardinal(99), mOptions.ClientProcessId);
end;

procedure TCommandLineOptionsTests.WarnsAboutInvalidClientProcessId;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--clientProcessId=abc']);
  Assert.AreEqual(Cardinal(0), mOptions.ClientProcessId);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
  Assert.Contains(mOptions.Warnings[0].Text, 'abc');
end;

procedure TCommandLineOptionsTests.ReadsThreads;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj']);
  Assert.IsFalse(mOptions.ThreadsGiven, 'ohne --threads gilt die Einstellung');
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--threads', '4']);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  Assert.IsTrue(mOptions.ThreadsGiven);
  Assert.AreEqual(4, mOptions.Threads);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--threads=0']);
  Assert.IsTrue(mOptions.ThreadsGiven, '0 = automatisch ist eine Angabe');
  Assert.AreEqual(0, mOptions.Threads);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--THREADS=64']);
  Assert.AreEqual(64, mOptions.Threads);
  Assert.IsTrue(MatchStr('--threads', TCommandLineOptions.Switches), 'Schalter ist bekannt');
end;

procedure TCommandLineOptionsTests.WarnsAboutInvalidThreads;
var
  mValue: string;
  mOptions: TCommandLineOptions;
begin
  for mValue in TArray<string>.Create('acht', '-1', '65', '') do
  begin
    mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--threads=' + mValue]);
    Assert.IsFalse(mOptions.ThreadsGiven, mValue);
    Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings), mValue);
    Assert.AreEqual(Ord(TCommandLineWarningKind.Threads), Ord(mOptions.Warnings[0].Kind), mValue);
  end;
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--threads']);
  Assert.IsFalse(mOptions.ThreadsGiven);
  Assert.AreEqual(Ord(TCommandLineWarningKind.MissingValue), Ord(mOptions.Warnings[0].Kind));
end;

procedure TCommandLineOptionsTests.WarnsAboutInvalidLogLevel;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--log-level', 'laut']);
  Assert.AreEqual<TLogLevel>(TLogLevel.Info, mOptions.LogLevel);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
end;

procedure TCommandLineOptionsTests.WarnsAboutMissingValue;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--log']);
  Assert.AreEqual('', mOptions.LogFile);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
end;

procedure TCommandLineOptionsTests.ReadsLinterArguments;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--format=sarif', '--output', 'out.sarif',
    '--rules', 'syntax, empty-except', '--units=Main,Legacy/**', '--min-severity', 'warning', '--suppression-stats',
    '--baseline', 'alt.json', '--update-baseline', '--clear-cache']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  Assert.AreEqual(Ord(TFindingsFormat.Sarif), Ord(mOptions.CheckFormat));
  Assert.AreEqual('out.sarif', mOptions.OutputFile);
  Assert.AreEqual(2, Integer(Length(mOptions.RuleFilter)));
  Assert.AreEqual('empty-except', mOptions.RuleFilter[1]);
  Assert.AreEqual('Legacy/**', mOptions.UnitFilter[1]);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mOptions.MinSeverity));
  Assert.IsTrue(mOptions.SuppressionStats);
  Assert.AreEqual('alt.json', mOptions.BaselineFile);
  Assert.IsTrue(mOptions.UpdateBaseline);
  Assert.IsTrue(mOptions.ClearCache);
  Assert.IsFalse(mOptions.Metrics);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--metrics', '--format', 'json']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.Metrics, '--metrics (#66)');
  Assert.AreEqual(Ord(TFindingsFormat.Json), Ord(mOptions.CheckFormat));
  Assert.IsFalse(mOptions.Todos);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--todos']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.Todos, '--todos (#68)');
  // Symbolindex (#1112): Standard mit Index und dem Cache des Servers.
  Assert.IsFalse(mOptions.NoIndex);
  Assert.AreEqual('', mOptions.IndexCacheFolder);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--no-index', '--index-cache', 'C:\Cache']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.NoIndex, '--no-index (#1112)');
  Assert.AreEqual('C:\Cache', mOptions.IndexCacheFolder);
  Assert.AreEqual('', mOptions.ArchitectureFile);
  mOptions := TCommandLineOptions.Parse(['--architecture=Bericht.html']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('Bericht.html', mOptions.ArchitectureFile, '--architecture (#1118)');
  Assert.AreEqual('', mOptions.HotspotsFile);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--hotspots', 'hotspots.html']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('hotspots.html', mOptions.HotspotsFile, '--hotspots (#1354)');
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  // Mutanten (#1460): Datei, Routine und Operatoren ohne Warnung.
  mOptions := TCommandLineOptions.Parse(['--mutate', 'Preise.pas', '--routine', 'TPreise.Satz', '--operators',
    'boundary,not', '--format', 'json']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('Preise.pas', mOptions.MutateFile, '--mutate (#1460)');
  Assert.AreEqual('TPreise.Satz', mOptions.MutateRoutine);
  Assert.AreEqual('boundary,not', mOptions.MutateOperators);
  mOptions := TCommandLineOptions.Parse(['--architecture=Bericht.html']);
  Assert.AreEqual('', mOptions.CheckTarget);
  // Vergleich (#1121): Abweichungsarten bei --fail-on ohne Warnung, der Wert bleibt für den Bericht.
  mOptions := TCommandLineOptions.Parse(['--architecture', 'neu.json', '--compare', 'alt.json', '--fail-on',
    'newCycle,centralGrowth']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('alt.json', mOptions.CompareFile);
  Assert.AreEqual('newCycle,centralGrowth', mOptions.FailOnText);
  mOptions := TCommandLineOptions.Parse(['--fail-on', 'irgendwas']);
  Assert.AreEqual(1, Integer(Length(mOptions.Warnings)));
end;

procedure TCommandLineOptionsTests.ReadsMcpArguments;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--mcp', '--root', 'C:\Projekte\App']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.Mcp);
  Assert.AreEqual('C:\Projekte\App', mOptions.McpRoot);
  Assert.IsFalse(TCommandLineOptions.Parse([]).Mcp);
end;

procedure TCommandLineOptionsTests.ReadsRestricted;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--stdio', '--restricted']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.Restricted);
  Assert.IsFalse(TCommandLineOptions.Parse([]).Restricted);
end;

procedure TCommandLineOptionsTests.ReadsProfile;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--profile', 'strict']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('strict', mOptions.Profile);
  Assert.AreEqual('', TCommandLineOptions.Parse([]).Profile);
end;

procedure TCommandLineOptionsTests.ReadsLocale;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--locale', 'en']);
  Assert.AreEqual('en', mOptions.Locale);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse(['--locale=de-DE']);
  Assert.AreEqual('de-DE', mOptions.Locale);
  mOptions := TCommandLineOptions.Parse(['--locale', 'fr']);
  Assert.AreEqual('', mOptions.Locale);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse([]);
  Assert.AreEqual('', mOptions.Locale);
end;

procedure TCommandLineOptionsTests.ReadsTimings;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--timings']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.Timings);
  Assert.AreEqual('', mOptions.TimingsFile);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--timings', 'profil.md', '--profile', 'strict']);
  Assert.AreEqual('profil.md', mOptions.TimingsFile);
  Assert.AreEqual('strict', mOptions.Profile);
  mOptions := TCommandLineOptions.Parse(['--timings=profil.json', '--check', 'App.dproj']);
  Assert.AreEqual('profil.json', mOptions.TimingsFile);
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  mOptions := TCommandLineOptions.Parse(['--timings', '--check', 'App.dproj']);
  Assert.IsTrue(mOptions.Timings);
  Assert.AreEqual('', mOptions.TimingsFile);
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj']);
  Assert.IsFalse(mOptions.Timings);
end;

procedure TCommandLineOptionsTests.WarnsAboutInvalidLinterValues;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--format', 'xml', '--min-severity', 'off', '--fail-on', 'hint']);
  Assert.AreEqual(3, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual(Ord(TFailOn.Error), Ord(mOptions.FailOn));
  Assert.AreEqual(Ord(TFindingsFormat.Text), Ord(mOptions.CheckFormat));
  Assert.AreEqual(Ord(TRuleSeverity.Default), Ord(mOptions.MinSeverity));
  Assert.AreEqual('', mOptions.CheckTarget);
end;

procedure TCommandLineOptionsTests.MarkdownBelongsToRuleGaps;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--rule-gaps', 'dcc.txt', '--format', 'markdown']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('markdown', mOptions.FormatText);
  mOptions := TCommandLineOptions.Parse(['--format=Markdown', '--check', 'Src', '--rule-gaps', 'dcc.txt']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--format', 'markdown']);
  Assert.AreEqual(1, Integer(Length(mOptions.Warnings)), 'die Prüfung gibt text aus');
  Assert.Contains(mOptions.Warnings[0].Text, 'markdown');
end;

procedure TCommandLineOptionsTests.ReadsChangedArguments;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--changed', '--changed-lines']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('main', mOptions.ChangedRef);
  Assert.IsTrue(mOptions.ChangedMergeBase);
  Assert.IsTrue(mOptions.ChangedLines);
  Assert.IsFalse(mOptions.IncludeUncommitted);
  mOptions := TCommandLineOptions.Parse(['--changed', 'develop', '--check', 'App.dproj']);
  Assert.AreEqual('develop', mOptions.ChangedRef);
  Assert.AreEqual('App.dproj', mOptions.CheckTarget);
  mOptions := TCommandLineOptions.Parse(['--diff=HEAD~3', '--include-uncommitted']);
  Assert.AreEqual('HEAD~3', mOptions.ChangedRef);
  Assert.IsFalse(mOptions.ChangedMergeBase);
  Assert.IsTrue(mOptions.IncludeUncommitted);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj']);
  Assert.AreEqual('', mOptions.ChangedRef);
end;

procedure TCommandLineOptionsTests.ReadsAffectedTestsArguments;
var
  mOptions: TCommandLineOptions;
begin
  // #1353: Basis optional wie bei --changed; dunitx ist nur hier ein Format, ohne Warnung.
  mOptions := TCommandLineOptions.Parse(['--check', 'Tests.dproj', '--affected-tests', '--format', 'dunitx']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.AffectedTests);
  Assert.AreEqual('', mOptions.AffectedBase);
  Assert.AreEqual('dunitx', mOptions.FormatText);
  mOptions := TCommandLineOptions.Parse(['--affected-tests', 'develop', '--check', 'Tests.dproj']);
  Assert.AreEqual('develop', mOptions.AffectedBase);
  Assert.AreEqual('Tests.dproj', mOptions.CheckTarget);
  mOptions := TCommandLineOptions.Parse(['--affected-tests=HEAD', '--include-uncommitted', '--check', 'T.dproj']);
  Assert.AreEqual('HEAD', mOptions.AffectedBase);
  Assert.IsTrue(mOptions.IncludeUncommitted);
  // --include-uncommitted gehört hier zu --affected-tests, nicht zu --changed.
  Assert.AreEqual('', mOptions.ChangedRef);
  // #4053: --units statt einer Basis, fpclist ohne Warnung.
  mOptions := TCommandLineOptions.Parse(['--affected-tests', '--units', 'Kasse,Lager/Lager.pas', '--format',
    'fpclist']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('', mOptions.AffectedBase);
  Assert.AreEqual('Kasse,Lager/Lager.pas', string.Join(',', mOptions.UnitFilter));
  Assert.AreEqual('fpclist', mOptions.FormatText);
end;

procedure TCommandLineOptionsTests.ReadsFailOnAndSourceRoot;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App\App.dproj', '--fail-on', 'warning', '--source-root=C:\Repo']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual(Ord(TFailOn.Warning), Ord(mOptions.FailOn));
  Assert.AreEqual('C:\Repo', mOptions.SourceRoot);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj']);
  Assert.AreEqual(Ord(TFailOn.Error), Ord(mOptions.FailOn), 'Standard: nur Fehler');
  Assert.AreEqual('', mOptions.SourceRoot);
  mOptions := TCommandLineOptions.Parse(['--fail-on=never']);
  Assert.AreEqual(Ord(TFailOn.Never), Ord(mOptions.FailOn));
end;

procedure TCommandLineOptionsTests.ReadsTableOptions;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--trace=t.json', '--OUTPUT', 'o.txt', '--baseline', 'b.json', '--root=R',
    '--log-names', '--clear-cache', '--include-uncommitted', '--changed-lines', '--update-baseline',
    '--suppression-stats', '--metrics', '--todos']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('t.json', mOptions.TraceFile);
  Assert.AreEqual('o.txt', mOptions.OutputFile);
  Assert.AreEqual('b.json', mOptions.BaselineFile);
  Assert.AreEqual('R', mOptions.McpRoot);
  Assert.IsTrue(mOptions.LogNames and mOptions.ClearCache and mOptions.IncludeUncommitted and mOptions.ChangedLines);
  Assert.IsTrue(mOptions.UpdateBaseline and mOptions.SuppressionStats and mOptions.Metrics and mOptions.Todos);
  Assert.IsFalse(mOptions.Mcp or mOptions.Restricted);
  // --include-uncommitted ohne Ref: Standardbasis.
  Assert.AreEqual(TCommandLineOptions.cDefaultChangedBase, mOptions.ChangedRef);
end;

procedure TCommandLineOptionsTests.ReadsSuppressionPatterns;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', '.', '--suppression-patterns', '--min-pattern-size', '5']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.SuppressionPatterns);
  Assert.AreEqual('5', mOptions.MinPatternSizeText);
  Assert.IsFalse(TCommandLineOptions.Parse(['--check', '.']).SuppressionPatterns);
end;

procedure TCommandLineOptionsTests.ReadsReplayFile;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--replay', 'C:\Fall\anfrage.json']);
  Assert.AreEqual('C:\Fall\anfrage.json', mOptions.ReplayFile);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse(['--stdio']);
  Assert.AreEqual('', mOptions.ReplayFile);
end;

procedure TCommandLineOptionsTests.ReadsFixArguments;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--fix', 'redundant-cast, unused-uses',
    '--fix-dry-run']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('redundant-cast|unused-uses', string.Join('|', mOptions.FixRules));
  Assert.IsTrue(mOptions.FixDryRun);
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--fix=all']);
  Assert.AreEqual('all', string.Join('|', mOptions.FixRules));
  Assert.IsFalse(mOptions.FixDryRun);
  Assert.AreEqual(0, Integer(Length(TCommandLineOptions.Parse(['--check', 'App.dproj']).FixRules)));
  mOptions := TCommandLineOptions.Parse(['--check', 'App.dproj', '--fix', ',']);
  Assert.AreEqual(1, Integer(Length(mOptions.Warnings)));
end;

procedure TCommandLineOptionsTests.ReadsFormatterArguments;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--format-check', '--format', 'diff', '--changed-lines']);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.IsTrue(mOptions.FormatCheck);
  Assert.IsFalse(mOptions.FormatWrite);
  Assert.IsTrue(mOptions.FormatDiff);
  Assert.IsTrue(mOptions.ChangedLines);
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--format-write', '--format=DIFF', '--format', 'json']);
  Assert.IsTrue(mOptions.FormatWrite);
  Assert.IsFalse(mOptions.FormatDiff);
  Assert.AreEqual<TFindingsFormat>(TFindingsFormat.Json, mOptions.CheckFormat);
  Assert.IsFalse(TCommandLineOptions.Parse([]).FormatCheck);
end;

procedure TCommandLineOptionsTests.ReadsDuplicatesMode;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--check-duplicates']);
  Assert.IsTrue(mOptions.CheckDuplicates);
  Assert.IsFalse(mOptions.DuplicatesStructure, 'wortgleich ist Vorgabe');
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--check-duplicates=Structure']);
  Assert.IsTrue(mOptions.CheckDuplicates);
  Assert.IsTrue(mOptions.DuplicatesStructure);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse(['--check-duplicates=identical', '--check', 'Src']);
  Assert.IsFalse(mOptions.DuplicatesStructure);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--check-duplicates=aehnlich']);
  Assert.IsTrue(mOptions.CheckDuplicates);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
  Assert.Contains(mOptions.Warnings[0].Text, 'aehnlich');
end;

procedure TCommandLineOptionsTests.ReadsFileFormatMode;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check-file-format', '--check', 'Src']);
  Assert.IsTrue(mOptions.CheckFileFormat);
  Assert.IsFalse(mOptions.FixFileFormat);
  Assert.AreEqual('Src', mOptions.CheckTarget);
  Assert.AreEqual('check-file-format', mOptions.RunCommand);
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--check-file-format=fix']);
  Assert.IsTrue(mOptions.FixFileFormat);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--check-file-format=reparieren']);
  Assert.IsTrue(mOptions.CheckFileFormat);
  Assert.IsFalse(mOptions.FixFileFormat);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
  Assert.Contains(mOptions.Warnings[0].Text, 'reparieren');
end;

procedure TCommandLineOptionsTests.ReadsFindingsCacheSwitches;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', 'Src']);
  Assert.IsFalse(mOptions.NoFindingsCache);
  Assert.AreEqual(0, mOptions.VerifyFindingsCache, 'ohne Stichprobe');
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--no-findings-cache']);
  Assert.IsTrue(mOptions.NoFindingsCache);
  mOptions := TCommandLineOptions.Parse(['--verify-findings-cache', '--check', 'Src']);
  Assert.AreEqual(TCommandLineOptions.cDefaultVerifySample, mOptions.VerifyFindingsCache);
  Assert.AreEqual('Src', mOptions.CheckTarget, 'der Wert steht nur hinter =');
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--verify-findings-cache=5']);
  Assert.AreEqual(5, mOptions.VerifyFindingsCache);
  Assert.AreEqual<NativeInt>(0, Length(mOptions.Warnings));
  mOptions := TCommandLineOptions.Parse(['--check', 'Src', '--verify-findings-cache=viele']);
  Assert.AreEqual(TCommandLineOptions.cDefaultVerifySample, mOptions.VerifyFindingsCache);
  Assert.AreEqual<NativeInt>(1, Length(mOptions.Warnings));
  Assert.Contains(mOptions.Warnings[0].Text, 'viele');
  Assert.IsTrue(MatchStr('--verify-findings-cache', TCommandLineOptions.Switches), 'Schalter ist bekannt');
end;

procedure TCommandLineOptionsTests.NamesRunCommand;
begin
  Assert.AreEqual('', TCommandLineOptions.Parse([]).RunCommand);
  Assert.AreEqual('', TCommandLineOptions.Parse(['--mcp', '--root', 'Src']).RunCommand);
  Assert.AreEqual('check', TCommandLineOptions.Parse(['--check', 'Src']).RunCommand);
  Assert.AreEqual('fix', TCommandLineOptions.Parse(['--check', 'Src', '--fix', 'all']).RunCommand);
  Assert.AreEqual('format-check', TCommandLineOptions.Parse(['--check', 'Src', '--format-check']).RunCommand);
  Assert.AreEqual('format-write', TCommandLineOptions.Parse(['--check', 'Src', '--format-write']).RunCommand);
  // Vorrang wie in TLinterShell.Run: Das Formatieren geht beiden Prüfungen vor.
  Assert.AreEqual('format-write', TCommandLineOptions.Parse(['--check', 'Src', '--format-write',
    '--check-duplicates']).RunCommand);
  Assert.AreEqual('format-write', TCommandLineOptions.Parse(['--check', 'Src', '--format-write',
    '--check-file-format']).RunCommand);
  // #2615: Anweisungsdateien für KI-Assistenten, auch ohne --check.
  Assert.AreEqual('write-instructions', TCommandLineOptions.Parse(['--write-instructions']).RunCommand);
  Assert.AreEqual('check-instructions', TCommandLineOptions.Parse(['--check', 'Src', '--check-instructions',
    '--write-instructions']).RunCommand);
  Assert.AreEqual('metrics', TCommandLineOptions.Parse(['--check', 'Src', '--metrics']).RunCommand);
  Assert.AreEqual('check-duplicates', TCommandLineOptions.Parse(['--check', 'Src', '--check-duplicates']).RunCommand);
  Assert.AreEqual('todos', TCommandLineOptions.Parse(['--check', 'Src', '--todos']).RunCommand);
  Assert.AreEqual('architecture', TCommandLineOptions.Parse(['--check', 'Src', '--architecture', 'a.md']).RunCommand);
  Assert.AreEqual('affected-tests', TCommandLineOptions.Parse(['--check', 'T.dproj', '--affected-tests']).RunCommand);
  Assert.AreEqual('query', TCommandLineOptions.Parse(['--query', 'classes']).RunCommand);
  Assert.AreEqual('hotspots', TCommandLineOptions.Parse(['--hotspots', 'h.html']).RunCommand);
  Assert.AreEqual('mutate', TCommandLineOptions.Parse(['--mutate', 'Preise.pas', '--routine', 'Satz']).RunCommand);
  Assert.AreEqual('merge-risks', TCommandLineOptions.Parse(['--check', 'Src', '--merge-risks', 'main']).RunCommand);
end;

procedure TCommandLineOptionsTests.NamesRunTarget;
begin
  Assert.AreEqual('', TCommandLineOptions.Parse([]).RunTarget);
  Assert.AreEqual('Src', TCommandLineOptions.Parse(['--check', 'Src']).RunTarget);
  Assert.AreEqual('Kasse.dproj', TCommandLineOptions.Parse(['--build', 'Kasse.dproj']).RunTarget);
  Assert.AreEqual('Kasse.dproj', TCommandLineOptions.Parse(['--check', 'Src', '--build', 'Kasse.dproj']).RunTarget,
    'gebaut wird, nicht geprüft');
  Assert.AreEqual('Src', TCommandLineOptions.Parse(['--check', 'Src', '--query', 'classes', '--build',
    'Kasse.dproj']).RunTarget, 'die Abfrage geht vor');
  Assert.AreEqual('Kasse.dproj', TCommandLineOptions.Parse(['--sbom', 'Kasse.dproj']).RunTarget);
  Assert.AreEqual('Lib', TCommandLineOptions.Parse(['--doc-coverage', 'Lib']).RunTarget);
  Assert.AreEqual('Lib', TCommandLineOptions.Parse(['--doc-serve', 'Lib']).RunTarget);
  Assert.AreEqual('korpus.json', TCommandLineOptions.Parse(['--run-corpus', 'korpus.json']).RunTarget);
  Assert.AreEqual('Preise.pas', TCommandLineOptions.Parse(['--mutate', 'Preise.pas', '--check',
    'Kasse.dproj']).RunTarget);
  Assert.AreEqual('Cov', TCommandLineOptions.Parse(['--coverage', 'Cov']).RunTarget);
  Assert.AreEqual('Core', TCommandLineOptions.Parse(['--measure-coverage', '--area', 'Core']).RunTarget);
end;

procedure TCommandLineOptionsTests.MonitorKnowsEverySwitch;
var
  mSwitch: string;
  mKnown, mMonitor: TArray<string>;
begin
  mKnown := TCommandLineOptions.Switches;
  mMonitor := TMonitorCommands.CoveredSwitches + TMonitorCommands.SkippedSwitches;
  for mSwitch in mKnown do
  begin
    Assert.IsTrue(MatchStr(mSwitch, mMonitor), mSwitch + ' fehlt in TMonitorCommands (CoveredSwitches oder ' +
      'SkippedSwitches)');
  end;
  for mSwitch in mMonitor do
  begin
    Assert.IsTrue(MatchStr(mSwitch, mKnown), mSwitch + ' kennt der Server nicht');
  end;
  mKnown := nil;
  mMonitor := nil;
end;

procedure TCommandLineOptionsTests.MonitorCallsParse;
const
  cNames: array[TMonitorCommand] of string = ('check', 'metrics', 'todos', 'format-check', 'format-write', 'fix',
    'fix', 'affected-tests', 'architecture', 'architecture', 'architecture', 'hotspots', 'query', '');
var
  mCommand: TMonitorCommand;
  mOptions: TMonitorOptions;
  mParsed: TCommandLineOptions;
begin
  mOptions := Default(TMonitorOptions);
  mOptions.MinSeverity := 'warning';
  mOptions.Rules := 'a,b';
  mOptions.Changed := True;
  mOptions.ChangedBase := 'dev';
  mOptions.ChangedLines := True;
  mOptions.Timings := True;
  mOptions.Query := 'classes';
  mOptions.ArchitectureFile := 'alt.json';
  mOptions.ReplayFile := 'anfrage.json';
  mOptions.AffectedBase := 'main';
  for mCommand := Low(TMonitorCommand) to High(TMonitorCommand) do
  begin
    mParsed := TCommandLineOptions.Parse(TMonitorCommands.Arguments(mCommand, 'C:\Src', mOptions,
      'C:\Temp\out' + TMonitorCommands.OutputExtension(mCommand), 'de'));
    Assert.AreEqual(0, Integer(Length(mParsed.Warnings)), TMonitorCommands.Text(mCommand));
    Assert.AreEqual(cNames[mCommand], mParsed.RunCommand, TMonitorCommands.Text(mCommand));
  end;
  mParsed := TCommandLineOptions.Parse(TMonitorCommands.Arguments(TMonitorCommand.Check, 'C:\Src', mOptions,
    'C:\Temp\out.sarif', 'de'));
  Assert.AreEqual('dev', mParsed.ChangedRef);
  Assert.AreEqual<TFindingsFormat>(TFindingsFormat.Sarif, mParsed.CheckFormat);
  Assert.AreEqual<TFailOn>(TFailOn.Never, mParsed.FailOn);
  Assert.AreEqual('C:\Temp\out.timings.md', mParsed.TimingsFile);
  Assert.AreEqual('anfrage.json', TCommandLineOptions.Parse(TMonitorCommands.Arguments(TMonitorCommand.Replay, '',
    mOptions, '', '')).ReplayFile);
  mOptions := Default(TMonitorOptions);
  mParsed := Default(TCommandLineOptions);
end;

initialization
  TDUnitX.RegisterTestFixture(TCommandLineOptionsTests);

end.
