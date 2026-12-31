unit Shell.Linter.Tests;

// Tests für den Linter-Modus ohne Editor (#95) (#415): TLinterShell.Run mit
// Optionen aus TCommandLineOptions.Parse auf Dateien in einem Temp-Ordner.
// Exit-Codes (0 sauber, 1 Treffer, 3 Aufruf- oder Lesefehler), Formate,
// Metriken (#66), TODOs (#68), Unterdrückungen (#147) und Baseline (#97),
// dazu der Lauf mit und ohne Symbolindex (#1112). Index-Caches liegen neben
// dem Testprogramm (--index-cache), nie bei denen des Benutzers. Dazu
// --format-check und --format-write (#1358): Exit-Codes, Formate, Kodierung
// und Zeilenenden beim Schreiben, Syntaxfehler, format.* aus atlas.json. Der Ordner
// bleibt zwischen den Läufen: Der Index der erreichbaren RTL (rund 1500 Units)
// kostete in einem leeren Cache je Aufbau gut drei Minuten. Ein neues
// Cache-Format verwirft er selbst.
// Jede Ausgabe geht in eine Datei (--output), nie auf stdout.
// TLinterShell.ClearCache bleibt ungetestet: Es löscht die echten Index-Caches
// des Benutzers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellLinterTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: Die globale settings.json des Benutzers (z. B. format.endOfLine) darf den
    /// Linter im Test nicht beeinflussen; Setup lenkt APPDATA in den Testordner um.</summary>
    FAppData: string;
    function Path(const AName: string): string;
    function Run(const AArgs: TArray<string>): Integer;
    function OutputText: string;
    /// <summary>Viele kleine Units mit Treffern, TODOs und Unterdrückungen im Ordner Many.</summary>
    procedure WriteManyUnits;
    /// <summary>Zwei strukturgleiche Kopien (Src/Zaehler1.pas, Src/Zaehler2.pas) aus cShapeBody.</summary>
    procedure WriteShapeCopies;
    /// <summary>Lauf mit 1 und mit 8 Threads: gleicher Exit-Code und gleiche Ausgabe; liefert die Ausgabe.</summary>
    function SameWithThreads(const AArgs: TArray<string>): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MissingTargetFails;
    [Test]
    procedure ExclusiveModesFail;
    [Test]
    procedure MissingSourceRootFails;
    [Test]
    procedure MissingBaselineFails;
    [Test]
    procedure CleanFileGivesZero;
    /// <summary>Eine nicht lesbare Unit macht den Lauf unvollständig: Exit-Code 3 statt 0 bzw. 1 (auch mit --metrics)
    /// und in JUnit, Checkstyle und JSON ein Fehler an der Datei.</summary>
    [Test]
    procedure UnreadableFileFailsTheRun;
    /// <summary>TLinterCheck.Run ohne die Weiche von TLinterShell: fehlende Datei 3, Syntaxfehler 1.</summary>
    [Test]
    procedure CheckRunsWithoutShell;
    /// <summary>TLinterShell.Host setzt alle Teile, die der Linter-Modus von außen braucht.</summary>
    [Test]
    procedure HostHasAllParts;
    /// <summary>Wie im Editor: atlas.json wird von der Datei aus nach oben gesucht bis zum Stamm des
    /// Repositorys.</summary>
    [Test]
    procedure ConfigurationFoundInParentFolder;
    /// <summary>Ausschlüsse aus atlas.json gelten relativ zum Konfigurationsordner, auch wenn nur ein
    /// Unterordner geprüft wird.</summary>
    [Test]
    procedure ExcludeRelativeToConfigurationInSubfolder;
    [Test]
    procedure SyntaxErrorGivesOne;
    [Test]
    procedure FailOnNeverGivesZero;
    [Test]
    procedure FolderAsSarif;
    [Test]
    procedure TextFormatNamesFile;
    [Test]
    procedure TodosAsJson;
    [Test]
    procedure MetricsAsMarkdownAndJson;
    [Test]
    procedure ArchitectureAsMarkdownAndHtml;
    [Test]
    procedure ArchitectureCompareFailsOnNewCycle;
    /// <summary>--query (#1351): Text, CSV, gespeicherte Abfrage mit failIfAny, --fail-on-match und Fehler mit
    /// Spalte (Exit-Code 3).</summary>
    [Test]
    procedure QueryFormatsAndExitCodes;
    /// <summary>--hotspots (#1354): ohne Versionsverwaltung Exit-Code 3, mit Git-Repository der Bericht.</summary>
    [Test]
    procedure HotspotsNeedVersionControl;
    /// <summary>--mutate (#1460): Markdown, JSON und Patch, Auswahl nach Routine und Operator, Exit-Code 3 bei
    /// fehlender Datei, Ordner, unbekanntem Format oder Operator.</summary>
    [Test]
    procedure MutateFormatsAndExitCodes;
    [Test]
    procedure SuppressionStatsGiveZero;
    /// <summary>#2952: --threads ändert nur die Dauer: SARIF, JSON, Text, --metrics, --todos und
    /// --suppression-stats sind mit 1 und mit 8 Threads gleich, auch mit Syntaxfehler in einer Unit.</summary>
    [Test]
    procedure ThreadsGiveTheSameOutput;
    /// <summary>#2952: --update-baseline schreibt mit 1 und mit 8 Threads dieselbe Datei; der Lauf mit dieser
    /// Baseline ist mit beiden gleich und sauber.</summary>
    [Test]
    procedure ThreadsGiveTheSameBaseline;
    /// <summary>#2952: Ein Lauf mit mehr Threads als Dateien und mit automatischer Zahl (0) geht ebenso.</summary>
    [Test]
    procedure ThreadsBeyondFileCountAndAutomatic;
    [Test]
    procedure UpdatedBaselineHidesFindings;
    /// <summary>Lässt sich eine Datei nicht lesen, bleibt die Baseline mit ihren Einträgen stehen (#4585).</summary>
    [Test]
    procedure UnreadableFileKeepsBaseline;
    [Test]
    procedure DefaultBaselineBesideConfiguration;
    /// <summary>SARIF nennt Einträge der Baseline zu einer gelöschten Datei als "absent" (Exit-Code 0); das
    /// Neuschreiben der Baseline lässt sie weg (#3990).</summary>
    [Test]
    procedure SarifNamesAbsentBaselineEntries;
    [Test]
    procedure DuplicatesAgainstBaseline;
    /// <summary>Eine nicht lesbare Datei ergibt Exit-Code 3 und lässt die Baseline stehen (#4585).</summary>
    [Test]
    procedure UnreadableFileFailsDuplicates;
    /// <summary>#3922: --check-duplicates=structure findet umbenannte Kopien; die wortgleiche Prüfung behält ihre
    /// Einträge in derselben Baseline.</summary>
    [Test]
    procedure StructureDuplicatesAgainstBaseline;
    /// <summary>Der Rat zu toten Einträgen nennt den Lauf, der sie entfernt: Der wortgleiche lässt die strukturgleichen
    /// stehen.</summary>
    [Test]
    procedure StaleAdviceNamesTheRunThatHelps;
    /// <summary>JSON nennt neue Kopien je Fassung und tote Einträge; eine unlesbare Baseline oder eine andere
    /// Mindestlänge gibt 3, exclude der Regel nimmt eine Fassung heraus.</summary>
    [Test]
    procedure DuplicatesAsJsonAndBaselineErrors;
    /// <summary>JSON der strukturgleichen Kopien mit Token und Namen je Fassung; eine andere Mindestgröße als in der
    /// Baseline gibt 3.</summary>
    [Test]
    procedure StructureDuplicatesAsJsonAndMinTokens;
    /// <summary>--timings schreibt das Zeitprofil in die Datei (Namen anonymisiert) oder ohne Datei auf stderr; die
    /// Treffer bleiben dieselben.</summary>
    [Test]
    procedure TimingsWriteProfile;
    /// <summary>Mit Index kennt legacy-stack-queue TObjectStack aus einer anderen Unit, mit --no-index nicht.
    /// </summary>
    [Test]
    procedure IndexKnowsTypesOfOtherUnits;
    /// <summary>JSON nennt die Units im Symbolindex: 0 ohne Projekt im Ordner, mit --no-index fehlt das Feld.</summary>
    [Test]
    procedure JsonNamesIndexUnits;
    /// <summary>#2993: --index-coverage schreibt nach der Prüfung die fehlenden Units aus uses mit Grund in die Datei;
    /// Treffer und Exit-Code bleiben dieselben, auch mit --no-index (dann ohne Bericht).</summary>
    [Test]
    procedure IndexCoverageReportsMissingUnitsAfterCheck;
    /// <summary>#1321 (Minimalfall F14): {$IF CompilerVersion} in einer Zeile ergibt keinen Syntaxfehler, auch
    /// ohne installiertes Delphi (Version aus ProjectVersion) und ohne .dproj.</summary>
    [Test]
    procedure InlineCompilerVersionWithoutInstallation;
    /// <summary>{$IF NOT DECLARED(X)} mit X aus einer anderen Unit des Projekts: Der Index beantwortet Declared,
    /// nur der {$ELSE}-Zweig gilt, kein Syntaxfehler aus dem anderen Zweig.</summary>
    [Test]
    procedure DeclaredInIfAsksIndex;
    /// <summary>#1358: formatierte Datei 0, falsche Einrückung 1 mit Zeile und Art; Diff und JSON.</summary>
    [Test]
    procedure FormatCheckReportsDeviations;
    /// <summary>Eine nicht lesbare Datei steht im Ergebnis und ergibt Exit-Code 3 (#4585).</summary>
    [Test]
    procedure UnreadableFileFailsFormatting;
    /// <summary>#1358: Schreiben behält UTF-8 mit/ohne BOM, ANSI und die Zeilenenden; danach ist die Prüfung sauber.
    /// </summary>
    [Test]
    procedure FormatWriteKeepsEncoding;
    /// <summary>#1358: Eine Datei mit Syntaxfehler bleibt Byte für Byte und wird gemeldet.</summary>
    [Test]
    procedure FormatWriteSkipsSyntaxErrors;
    /// <summary>#1358: format.indentSize aus atlas.json gilt; --units wählt aus.</summary>
    [Test]
    procedure FormatUsesProjectSettings;
    /// <summary>#1358: ungültige Kombinationen ergeben 3.</summary>
    [Test]
    procedure FormatOptionsConflict;
    /// <summary>#1892: Merge-Konflikte in Formularen und Projektdateien neben den Units meldet --check mit Zeile, für
    /// einen Ordner und für eine .dproj; ohne Marken und bei --metrics fehlen diese Dateien.</summary>
    [Test]
    procedure ConflictsInFormsAreReported;
    /// <summary>#1112: Ein zweiter Lauf liest den Index des Projekts aus dem Cache und ist schneller als der erste,
    /// der die Units zerlegt; geprüft wird nur eine Unit, damit die Zeit des Index zählt.</summary>
    [Test]
    [Category('Benchmark')]
    procedure WarmIndexCacheIsFaster;
  end;

implementation

uses
  Atlas.Common.Projects.ConditionalSymbols,
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  Atlas.Tests.Files,
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Documents.FileEncoding,
  Atlas.VersionControl.Repository.Contract,
  Shell.Composition.Platform,
  Core.VersionControlChanges,
  Atlas.Common.Configuration.Contract,
  Core.CommandLine,
  Shell.Linter,
  Core.Linter.Check,
  Core.Linter.Host,
  Core.Linter.Duplicates,
  Core.Linter.Mutation,
  Core.Workspace.Listings;

const
  cCleanUnit = 'unit Gut;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  cBrokenUnit = 'unit Kaputt;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  if then;'#13#10'end;'#13#10'end.'#13#10;
  cIndentedUnit = 'unit Schief;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '   P;'#13#10'end;'#13#10'end.'#13#10;
  cTodoUnit = 'unit Offen;'#13#10'interface'#13#10'implementation'#13#10'// TODO: Aufräumen'#13#10'end.'#13#10;
  /// <summary>Wortgleicher Rumpf für --check-duplicates (7 Zeilen).</summary>
  cCopyBody = 'begin'#13#10'  if A > 0 then'#13#10'  begin'#13#10'    Inc(B);'#13#10'    Writeln(''x'');'#13#10 +
    '  end;'#13#10'end;'#13#10;
  /// <summary>Rumpf ab der Parameterliste für --check-duplicates=structure (72 Token).</summary>
  cShapeBody = '(const AName: string): Integer;'#13#10'var'#13#10'  mIndex: Integer;'#13#10'begin'#13#10 +
    '  Result := 0;'#13#10'  for mIndex := 1 to Length(AName) do'#13#10'  begin'#13#10 +
    '    if AName[mIndex] = ''x'' then'#13#10'      Inc(Result);'#13#10'    if AName[mIndex] = ''y'' then'#13#10 +
    '      Dec(Result);'#13#10'    if AName[mIndex] = ''z'' then'#13#10'      Inc(Result, 2);'#13#10 +
    '  end;'#13#10'  Result := Result * 2;'#13#10'end;'#13#10;

{ TShellLinterTests }

function TShellLinterTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

function TShellLinterTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.Run(TCommandLineOptions.Parse(AArgs + ['--output', FOutput, '--index-cache',
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
end;

function TShellLinterTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TShellLinterTests.Setup;
begin
  // Eindeutig je Lauf: Die Architekturübersicht merkt sich den letzten Stand je Ordner (#1367); Random ohne
  // Randomize gäbe jedes Mal denselben Ordner und damit den Stand des vorigen Laufs.
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-ShellLinter-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(TPath.Combine(FFolder, 'Src'));
  {$IFDEF MSWINDOWS}
  FAppData := GetEnvironmentVariable('APPDATA');
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FFolder));
  {$ENDIF}
  FOutput := TPath.Combine(FFolder, 'ergebnis.txt');
  TFile.WriteAllText(Path('Src/Gut.pas'), cCleanUnit);
  TFile.WriteAllText(Path('Src/Kaputt.pas'), cBrokenUnit);
end;

procedure TShellLinterTests.TearDown;
begin
  {$IFDEF MSWINDOWS}
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
  {$ENDIF}
  FAppData := '';
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  // Der Leckmonitor misst den Saldo von Setup und TearDown; Run merkt sich den Ordner in den Encoding-Vorgaben.
  TFileEncodingDefaults.Clear;
  TFileEncoding.Reader := nil;
  // Ebenso die Ordnerlisten der .pas-/.dcu-Dateien: je Testordner ein Eintrag (IndexKnowsTypesOfOtherUnits).
  TSharedUnitListings.Clear;
  // Ebenso die gemerkten .dproj der bedingten Symbole (DeclaredInIfAsksIndex).
  TProjectConditionals.Forget;
  FFolder := '';
  FOutput := '';
end;

procedure TShellLinterTests.MissingTargetFails;
begin
  Assert.AreEqual(3, Run(['--check', Path('Src/Fehlt.pas')]));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.ExclusiveModesFail;
begin
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--metrics', '--format', 'sarif']));
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--todos', '--format', 'sarif']));
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--todos', '--metrics']));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.MissingSourceRootFails;
begin
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--source-root', Path('Fehlt')]));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.MissingBaselineFails;
begin
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--baseline', Path('fehlt.json')]));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.CleanFileGivesZero;
begin
  Assert.AreEqual(0, Run(['--check', Path('Src/Gut.pas'), '--format', 'json']));
  Assert.IsTrue(TFile.Exists(FOutput));
  Assert.DoesNotContain(OutputText, 'Kaputt.pas');
end;

procedure TShellLinterTests.UnreadableFileFailsTheRun;
begin
  TFileEncoding.Reader := TTestData.ReaderWithout('Gut.pas');
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--no-index', '--format', 'junit']));
  Assert.Contains(OutputText, 'tests="1" failures="0" errors="1"');
  Assert.Contains(OutputText, '<error type="read" message="Gut.pas gesperrt"/>');
  Assert.AreEqual(3, Run(['--check', Path('Src'), '--no-index', '--format', 'checkstyle']), 'auch mit Treffern');
  Assert.Contains(OutputText, 'message="Gut.pas gesperrt" source="atlas.read-error"');
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--no-index', '--format', 'json', '--fail-on', 'never']));
  Assert.Contains(OutputText, '"error":"Gut.pas gesperrt"');
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--metrics']), '--metrics');
end;

procedure TShellLinterTests.CheckRunsWithoutShell;
var
  mCache: string;
begin
  mCache := TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache');
  Assert.AreEqual(3, TLinterCheck.Run(TCommandLineOptions.Parse(['--check', Path('Src/Fehlt.pas'), '--output', FOutput,
    '--index-cache', mCache]), TLinterShell.Host));
  Assert.AreEqual(1, TLinterCheck.Run(TCommandLineOptions.Parse(['--check', Path('Src/Kaputt.pas'), '--format=json',
    '--output', FOutput, '--index-cache', mCache]), TLinterShell.Host));
  Assert.Contains(OutputText, 'Kaputt.pas');
end;

procedure TShellLinterTests.HostHasAllParts;
var
  mHost: TCoreLinterHost;
begin
  mHost := TLinterShell.Host;
  Assert.IsTrue(Assigned(mHost.InstalledVersions), 'InstalledVersions');
  Assert.IsTrue(Assigned(mHost.Vcs), 'Vcs');
  Assert.IsTrue(Assigned(mHost.NewGroup), 'NewGroup');
  Assert.IsTrue(Assigned(mHost.Instructions), 'Instructions');
  Assert.IsTrue(Assigned(mHost.Rules.CheckAll), 'Rules');
  Assert.IsTrue(Assigned(mHost.Rules.IndexRules), 'IndexRules');
  Assert.IsTrue(Length(mHost.Rules.IndexRules()) > 0, 'Regeln mit IRuleIndexDependency');
end;

procedure TShellLinterTests.ConfigurationFoundInParentFolder;
const
  cUnitText = 'unit Tief;'#13#10'interface'#13#10'implementation'#13#10'procedure Lauf;'#13#10'begin'#13#10 +
    '  with TObject.Create do'#13#10'    Free;'#13#10'end;'#13#10'end.'#13#10;
begin
  ForceDirectories(Path('Repo/.git'));
  ForceDirectories(Path('Repo/Src/Tief'));
  TFile.WriteAllText(Path('Repo/Src/Tief/Tief.pas'), cUnitText);
  Assert.AreEqual(0, Run(['--check', Path('Repo/Src/Tief/Tief.pas'), '--format', 'json', '--fail-on', 'never',
    '--no-index']));
  Assert.IsTrue(Pos('"with-statement"', OutputText) > 0, OutputText);
  TFile.WriteAllText(Path('Repo/atlas.json'), '{"rules": {"with-statement": "off"}}');
  Assert.AreEqual(0, Run(['--check', Path('Repo/Src/Tief/Tief.pas'), '--format', 'json', '--fail-on', 'never',
    '--no-index']));
  Assert.IsFalse(Pos('"with-statement"', OutputText) > 0, OutputText);
end;

procedure TShellLinterTests.ExcludeRelativeToConfigurationInSubfolder;
const
  cUnitText = 'unit Tief;'#13#10'interface'#13#10'implementation'#13#10'procedure Lauf;'#13#10'begin'#13#10 +
    '  with TObject.Create do'#13#10'    Free;'#13#10'end;'#13#10'end.'#13#10;
begin
  ForceDirectories(Path('Repo/.git'));
  ForceDirectories(Path('Repo/Src/Tief'));
  TFile.WriteAllText(Path('Repo/Src/Tief/Tief.pas'), cUnitText);
  TFile.WriteAllText(Path('Repo/atlas.json'), '{"exclude": ["Src/Tief/**"]}');
  Assert.AreEqual(0, Run(['--check', Path('Repo/Src'), '--format', 'json', '--fail-on', 'never', '--no-index']));
  Assert.IsFalse(Pos('"with-statement"', OutputText) > 0, OutputText);
  Assert.AreEqual(0, Run(['--check', Path('Repo/Src/Tief/Tief.pas'), '--format', 'json', '--fail-on', 'never',
    '--no-index']));
  Assert.IsFalse(Pos('"with-statement"', OutputText) > 0, OutputText);
end;

procedure TShellLinterTests.SyntaxErrorGivesOne;
begin
  Assert.AreEqual(1, Run(['--check', Path('Src/Kaputt.pas'), '--format=json']));
  Assert.Contains(OutputText, 'Kaputt.pas');
end;

procedure TShellLinterTests.FailOnNeverGivesZero;
begin
  Assert.AreEqual(0, Run(['--check', Path('Src/Kaputt.pas'), '--format', 'json', '--fail-on', 'never']));
  Assert.Contains(OutputText, 'Kaputt.pas');
end;

procedure TShellLinterTests.FolderAsSarif;
var
  mText: string;
begin
  Assert.AreEqual(1, Run(['--check', FFolder, '--format', 'sarif', '--source-root', FFolder]));
  mText := OutputText;
  Assert.Contains(mText, '"version"');
  Assert.Contains(mText, '2.1.0');
  // Pfade relativ zur Quellwurzel.
  Assert.Contains(mText, 'Src/Kaputt.pas');
  Assert.Contains(mText, 'partialFingerprints');
end;

procedure TShellLinterTests.TextFormatNamesFile;
begin
  Assert.AreEqual(1, Run(['--check', TPath.Combine(FFolder, 'Src'), '--format', 'text']));
  Assert.Contains(OutputText, 'Kaputt.pas');
  Assert.DoesNotContain(OutputText, 'Gut.pas');
end;

procedure TShellLinterTests.TodosAsJson;
begin
  TFile.WriteAllText(Path('Src/Offen.pas'), cTodoUnit, TEncoding.UTF8);
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--todos', '--format', 'json']));
  Assert.Contains(OutputText, 'Aufräumen');
  Assert.Contains(OutputText, 'Offen.pas');
end;

procedure TShellLinterTests.MetricsAsMarkdownAndJson;
begin
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--metrics']));
  Assert.AreNotEqual('', Trim(OutputText));
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--metrics', '--format', 'json']));
  Assert.Contains(OutputText, 'Gut.pas');
end;

procedure TShellLinterTests.ArchitectureAsMarkdownAndHtml;
var
  mReport: string;
begin
  // Architekturbericht (#1118): Gut verwendet Kaputt nicht; ein eigener Zyklus A ↔ B über implementation.
  TFile.WriteAllText(Path('Src/A.pas'), 'unit A;'#13#10'interface'#13#10'uses B;'#13#10'implementation'#13#10'end.');
  TFile.WriteAllText(Path('Src/B.pas'), 'unit B;'#13#10'interface'#13#10'implementation'#13#10'uses A;'#13#10'end.');
  mReport := Path('Bericht/architektur.md');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--architecture', mReport])));
  Assert.Contains(TFile.ReadAllText(mReport, TEncoding.UTF8), '# Architektur: Src');
  Assert.Contains(TFile.ReadAllText(mReport, TEncoding.UTF8), 'A → B → A');
  mReport := Path('architektur.html');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--architecture', mReport])));
  Assert.Contains(TFile.ReadAllText(mReport, TEncoding.UTF8), '"name":"Gut"');
  Assert.AreEqual(3, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--architecture', Path('architektur.pdf')])));
  Assert.AreEqual(3, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', Path('Fehlt'),
    '--architecture', mReport])));
  // architecture gilt nur global (settings.json): in atlas.json am falschen Ort, gemeldet und ohne Wirkung.
  TFile.WriteAllText(Path('Src/atlas.json'), '{"architecture": {"enabled": false}}');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--architecture', mReport])), 'atlas.json schaltet nicht ab');
end;

procedure TShellLinterTests.ArchitectureCompareFailsOnNewCycle;
var
  mSource, mOlder, mNewer, mSecond: string;
begin
  // Architekturvergleich (#1121): Stand ohne Zyklus speichern, dann kommt A ↔ B dazu.
  mSource := TPath.Combine(FFolder, 'Src');
  TFile.WriteAllText(Path('Src/A.pas'), 'unit A;'#13#10'interface'#13#10'uses B;'#13#10'implementation'#13#10'end.');
  TFile.WriteAllText(Path('Src/B.pas'), 'unit B;'#13#10'interface'#13#10'implementation'#13#10'end.');
  mOlder := Path('Stand/alt.json');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mOlder])));
  Assert.Contains(TFile.ReadAllText(mOlder, TEncoding.UTF8), '"format": 2');
  // Gleicher Stand: byteweise gleiche Datei, kein Fehler.
  mSecond := Path('Stand/zweiter.json');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mSecond, '--compare', mOlder, '--output', FOutput])));
  Assert.AreEqual(TFile.ReadAllText(mOlder, TEncoding.UTF8), TFile.ReadAllText(mSecond, TEncoding.UTF8));
  Assert.Contains(OutputText, 'Neue Zyklen: 0');
  TFile.WriteAllText(Path('Src/B.pas'), 'unit B;'#13#10'interface'#13#10'implementation'#13#10'uses A;'#13#10'end.');
  mNewer := Path('Stand/neu.json');
  Assert.AreEqual(1, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mNewer, '--compare', mOlder, '--output', FOutput])), 'newCycle ist die Vorgabe');
  Assert.Contains(OutputText, 'Neue Zyklen: 1');
  Assert.Contains(OutputText, 'Ergebnis: Abweichung newCycle');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mNewer, '--compare', mOlder, '--fail-on', 'centralGrowth,subsystemChange', '--output', FOutput])));
  Assert.AreEqual(3, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mNewer, '--compare', mOlder, '--fail-on', 'error'])), 'unbekannte Abweichung');
  Assert.AreEqual(3, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mNewer, '--compare', Path('fehlt.json')])), 'Stand fehlt');
  // architecture.failOn aus atlas.json ersetzt die Vorgabe newCycle. A und B liegen in eigenen Teilsystemen, der
  // Zyklus ist also zugleich eine neue Querverbindung: darum centralGrowth. Bericht mit architecture.baseline
  // bekommt den Abschnitt „Vergleich“.
  TFile.WriteAllText(Path('Src/atlas.json'), '{"architecture": {"failOn": ["centralGrowth"], "baseline": "' +
    StringReplace(mOlder, '\', '/', [rfReplaceAll]) + '"}}');
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    mNewer, '--compare', mOlder, '--output', FOutput])));
  Assert.AreEqual(0, TLinterShell.Architecture(TCommandLineOptions.Parse(['--check', mSource, '--architecture',
    Path('bericht.md')])));
  Assert.Contains(TFile.ReadAllText(Path('bericht.md'), TEncoding.UTF8), '### Neue Zyklen (1)');
end;

procedure TShellLinterTests.QueryFormatsAndExitCodes;

  function Query(const AArgs: TArray<string>): Integer;
  begin
    if TFile.Exists(FOutput) then
    begin
      TFile.Delete(FOutput);
    end;
    Result := TLinterShell.Query(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src')] + AArgs +
      ['--output', FOutput, '--index-cache', TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
  end;

begin
  TFile.WriteAllText(Path('Src/Klassen.pas'), 'unit Klassen;'#13#10'interface'#13#10'type'#13#10 +
    '  TBasis = class'#13#10'    procedure A;'#13#10'  end;'#13#10'  TKind = class(TBasis)'#13#10'  end;'#13#10 +
    'implementation'#13#10'procedure TBasis.A;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  Assert.AreEqual(0, Query(['--query', 'classes where inherits TBasis']));
  Assert.Contains(OutputText, 'TKind');
  Assert.Contains(OutputText, '1 Treffer');
  Assert.AreEqual(0, Query(['--query', 'classes where methods > 0', '--format', 'csv']));
  Assert.IsTrue(OutputText.StartsWith('name;unit;line;methods;path;inferred'), OutputText);
  Assert.Contains(OutputText, 'TBasis;Klassen;4;1;Klassen.pas;');
  // --fail-on-match: Exit-Code 1 nur mit Treffern.
  Assert.AreEqual(1, Query(['--query', 'classes where methods > 0', '--fail-on-match']));
  Assert.AreEqual(0, Query(['--query', 'classes where methods > 5', '--fail-on-match']));
  // Fehler mit Spalte: Exit-Code 3, nichts auf stdout.
  Assert.AreEqual(3, Query(['--query', 'classes where methds > 0']));
  Assert.IsFalse(TFile.Exists(FOutput));
  Assert.AreEqual(3, Query(['--query', 'classes where methods > 0', '--format', 'sarif']));
  // Gespeicherte Abfrage: failIfAny wirkt wie --fail-on-match; unbekannter Name ist ein Fehler.
  TFile.WriteAllText(Path('Src/atlas.json'), '{"queries": [{"name": "erben", "query": "classes where ' +
    'inherits TBasis", "failIfAny": true}]}');
  Assert.AreEqual(1, Query(['--query', '@erben']));
  Assert.Contains(OutputText, 'TKind');
  Assert.AreEqual(3, Query(['--query', '@fehlt']));
end;

procedure TShellLinterTests.HotspotsNeedVersionControl;
var
  mReport, mGit, mText: string;
  mRunner: IAtlasVcsRunner;
  mCommands: TArray<string>;
  mCommand: string;
begin
  mReport := Path('hotspots.md');
  // Der Temp-Ordner liegt in keiner Arbeitskopie: Grund auf stderr, Exit-Code 3.
  Assert.AreEqual(3, TLinterShell.Hotspots(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--hotspots', mReport])));
  Assert.IsFalse(TFile.Exists(mReport));
  Assert.AreEqual(3, TLinterShell.Hotspots(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--hotspots', Path('hotspots.pdf')])));
  mGit := TVcsChanges.ToolFor(TAtlasVcsKind.Git, '');
  if mGit = '' then
  begin
    Exit;
  end;
  mRunner := TShellPlatformAdapters.CreateVcsRunner(True, nil);
  mCommands := TArray<string>.Create('init -q', 'config user.name Atlas', 'config user.email test@example.org',
    'config commit.gpgsign false', 'add Src', 'commit -q -m Start');
  for mCommand in mCommands do
  begin
    Assert.AreEqual(0, mRunner.Run(mGit, mCommand.Split([' ']), FFolder, 60000).ExitCode, mCommand);
  end;
  Assert.AreEqual(0, TLinterShell.Hotspots(TCommandLineOptions.Parse(['--check', TPath.Combine(FFolder, 'Src'),
    '--hotspots', mReport])));
  mText := TFile.ReadAllText(mReport, TEncoding.UTF8);
  Assert.IsTrue(mText.StartsWith('# Hotspots'), mText);
  Assert.IsTrue(mText.Contains('1 Commits'), mText);
  Assert.IsTrue(mText.Contains('Kaputt'), 'geänderte Unit im Bericht');
end;

procedure TShellLinterTests.MutateFormatsAndExitCodes;

  function Mutate(const AArgs: TArray<string>): Integer;
  begin
    if TFile.Exists(FOutput) then
    begin
      TFile.Delete(FOutput);
    end;
    Result := TLinterMutation.Run(TCommandLineOptions.Parse(AArgs + ['--output', FOutput]), TLinterShell.Host);
  end;

begin
  TFile.WriteAllText(Path('Src/Preise.pas'), 'unit Preise;'#13#10'interface'#13#10'implementation'#13#10 +
    'function Satz(AMenge: Integer): Integer;'#13#10'begin'#13#10'  if AMenge >= 100 then'#13#10 +
    '    Result := 5'#13#10'  else'#13#10'    Result := 0;'#13#10'end;'#13#10'procedure Leer;'#13#10'begin'#13#10 +
    '  Leer;'#13#10'end;'#13#10'end.'#13#10);
  Assert.AreEqual(0, Mutate(['--mutate', Path('Src/Preise.pas')]));
  Assert.Contains(OutputText, '# Mutanten in Preise.pas');
  Assert.Contains(OutputText, '| Leer | statement |');
  Assert.AreEqual(0, Mutate(['--mutate', Path('Src/Preise.pas'), '--routine', 'Satz', '--operators', 'boundary',
    '--format', 'json']));
  Assert.Contains(OutputText, '"count": 1, "operators": {"boundary": 1}');
  Assert.AreEqual(0, Mutate(['--mutate', Path('Src/Preise.pas'), '--operators', 'boundary', '--format', 'diff']));
  Assert.Contains(OutputText, '+  if AMenge > 100 then');
  Assert.AreEqual(3, Mutate(['--mutate', Path('Src/Fehlt.pas')]));
  Assert.AreEqual(3, Mutate(['--mutate', Path('Src')]));
  Assert.AreEqual(3, Mutate(['--mutate', Path('Src/Preise.pas'), '--format', 'sarif']));
  Assert.AreEqual(3, Mutate(['--mutate', Path('Src/Preise.pas'), '--operators', 'boundary,gibtsnicht']));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.SuppressionStatsGiveZero;
begin
  Assert.AreEqual(0, Run(['--check', Path('Src/Kaputt.pas'), '--suppression-stats', '--format', 'json']));
  Assert.AreNotEqual('', Trim(OutputText));
end;

procedure TShellLinterTests.WriteManyUnits;
const
  cManyUnit = 'unit Viel%0:d;'#13#10'interface'#13#10'implementation'#13#10'// TODO: Nr. %0:d'#13#10 +
    'procedure Lauf;'#13#10'begin'#13#10'%1:s  with TObject.Create do'#13#10'    Free;'#13#10'end;'#13#10'end.'#13#10;
var
  mIndex: Integer;
  mIgnore: string;
begin
  ForceDirectories(Path('Many'));
  for mIndex := 1 to 40 do
  begin
    mIgnore := '';
    if mIndex mod 5 = 0 then
    begin
      mIgnore := '  // lsp-ignore: with-statement'#13#10;
    end;
    TFile.WriteAllText(Path(Format('Many/Viel%d.pas', [mIndex])), Format(cManyUnit, [mIndex, mIgnore]));
  end;
  TFile.WriteAllText(Path('Many/Kaputt.pas'), cBrokenUnit);
end;

function TShellLinterTests.SameWithThreads(const AArgs: TArray<string>): string;
var
  mArgs: TArray<string>;
  mCode: Integer;
  mText: string;
  mThreads: string;
begin
  Result := '';
  mCode := -1;
  for mThreads in TArray<string>.Create('1', '8') do
  begin
    mArgs := TArray<string>.Create('--check', Path('Many'), '--no-index', '--threads', mThreads);
    mArgs := mArgs + AArgs;
    if mThreads = '1' then
    begin
      mCode := Run(mArgs);
      Result := OutputText;
    end
    else
    begin
      mText := string.Join(' ', AArgs);
      Assert.AreEqual(mCode, Run(mArgs), 'Exit-Code ' + mText);
      Assert.IsTrue(Result = OutputText, 'Ausgabe weicht mit 8 Threads ab: ' + mText);
    end;
  end;
end;

procedure TShellLinterTests.ThreadsGiveTheSameOutput;
begin
  WriteManyUnits;
  Assert.Contains(SameWithThreads(TArray<string>.Create('--format', 'sarif')), 'with-statement');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--format', 'json')), 'Kaputt.pas');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--format', 'text')), 'Viel40.pas');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--metrics')), 'Viel1');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--metrics', '--format', 'json')), 'Viel1');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--todos')), 'Nr. 7');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--todos', '--format', 'json')), 'Nr. 7');
  Assert.Contains(SameWithThreads(TArray<string>.Create('--suppression-stats', '--format', 'json')),
    'with-statement');
end;

procedure TShellLinterTests.ThreadsGiveTheSameBaseline;
var
  mFirst, mSecond: string;
begin
  WriteManyUnits;
  Assert.AreEqual(0, Run(['--check', Path('Many'), '--no-index', '--threads', '1', '--update-baseline',
    '--baseline=' + Path('b1.json')]));
  Assert.AreEqual(0, Run(['--check', Path('Many'), '--no-index', '--threads', '8', '--update-baseline',
    '--baseline=' + Path('b8.json')]));
  mFirst := TFile.ReadAllText(Path('b1.json'));
  mSecond := TFile.ReadAllText(Path('b8.json'));
  Assert.IsTrue(mFirst <> '', 'Baseline geschrieben');
  Assert.IsTrue(mFirst = mSecond, 'Baseline-Datei weicht mit 8 Threads ab');
  // Mit der Baseline ist nichts neu: gleicher Exit-Code und gleiche Ausgabe.
  SameWithThreads(TArray<string>.Create('--baseline', Path('b1.json'), '--format', 'sarif'));
  SameWithThreads(TArray<string>.Create('--baseline', Path('b1.json'), '--format', 'json'));
end;

procedure TShellLinterTests.ThreadsBeyondFileCountAndAutomatic;
var
  mExpected: string;
begin
  mExpected := '';
  Assert.AreEqual(1, Run(['--check', Path('Src'), '--no-index', '--format', 'json', '--threads', '1']));
  mExpected := OutputText;
  Assert.AreEqual(1, Run(['--check', Path('Src'), '--no-index', '--format', 'json', '--threads', '64']));
  Assert.IsTrue(mExpected = OutputText, '64 Threads für zwei Dateien');
  Assert.AreEqual(1, Run(['--check', Path('Src'), '--no-index', '--format', 'json', '--threads', '0']));
  Assert.IsTrue(mExpected = OutputText, 'automatische Zahl');
  Assert.AreEqual(1, Run(['--check', Path('Src/Kaputt.pas'), '--no-index', '--format', 'json', '--threads', '8']));
  Assert.Contains(OutputText, 'Kaputt.pas');
end;

procedure TShellLinterTests.UpdatedBaselineHidesFindings;
var
  mBaseline: string;
begin
  mBaseline := Path('baseline.json');
  Assert.AreEqual(0, Run(['--check', Path('Src/Kaputt.pas'), '--update-baseline', '--baseline=' + mBaseline]));
  Assert.IsTrue(TFile.Exists(mBaseline));
  // Nur Zähler auf stderr, keine Ausgabedatei.
  Assert.IsFalse(TFile.Exists(FOutput));
  Assert.AreEqual(0, Run(['--check', Path('Src/Kaputt.pas'), '--format', 'json', '--baseline', mBaseline]));
  // Neue Treffer zählen weiter.
  TFile.WriteAllText(Path('Src/Kaputt.pas'), StringReplace(cBrokenUnit, 'end.',
    'procedure Q;'#13#10'begin'#13#10'  while do;'#13#10'end;'#13#10'end.', []));
  Assert.AreEqual(1, Run(['--check', Path('Src/Kaputt.pas'), '--format', 'json', '--baseline', mBaseline]));
end;

procedure TShellLinterTests.DefaultBaselineBesideConfiguration;
begin
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--update-baseline']));
  Assert.IsTrue(TFile.Exists(Path('Src/atlas-baseline.json')));
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--format', 'json']));
end;

procedure TShellLinterTests.SarifNamesAbsentBaselineEntries;
var
  mBaseline, mFolder, mText: string;
begin
  mBaseline := Path('baseline.json');
  mFolder := Path('Alt');
  ForceDirectories(mFolder);
  TFile.WriteAllText(Path('Alt/Gut.pas'), cCleanUnit);
  TFile.WriteAllText(Path('Alt/Leer.pas'), 'unit Leer;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure P;'#13#10'begin'#13#10'  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10);
  Assert.AreEqual(0, Run(['--check', mFolder, '--update-baseline', '--baseline', mBaseline]));
  Assert.Contains(TTestData.TextOrEmpty(mBaseline), 'Leer.pas');
  TFile.Delete(Path('Alt/Leer.pas'));
  Assert.AreEqual(0, Run(['--check', mFolder, '--format', 'sarif', '--baseline', mBaseline]));
  mText := OutputText;
  Assert.Contains(mText, '"uri":"Leer.pas"');
  Assert.Contains(mText, '"baselineState":"absent"');
  // Neu geschrieben fällt der Eintrag der gelöschten Datei weg.
  Assert.AreEqual(0, Run(['--check', mFolder, '--update-baseline', '--baseline', mBaseline]));
  Assert.DoesNotContain(TTestData.TextOrEmpty(mBaseline), 'Leer.pas');
  Assert.AreEqual(0, Run(['--check', mFolder, '--format', 'sarif', '--baseline', mBaseline]));
  Assert.DoesNotContain(OutputText, '"absent"');
end;

procedure TShellLinterTests.DuplicatesAgainstBaseline;
var
  mBaseline: string;
begin
  TFile.WriteAllText(Path('Src/Kopie1.pas'), 'unit Kopie1;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure P;'#13#10 + cCopyBody + 'end.'#13#10);
  TFile.WriteAllText(Path('Src/Kopie2.pas'), 'unit Kopie2;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure Q;'#13#10 + cCopyBody + 'end.'#13#10);
  mBaseline := Path('kopien.json');
  // Ohne Baseline ist jede Gruppe neu.
  Assert.AreEqual(1, Run(['--check', TPath.Combine(FFolder, 'Src'), '--check-duplicates', '--baseline', mBaseline]));
  Assert.Contains(OutputText, 'Kopie2.pas');
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--check-duplicates', '--update-baseline',
    '--baseline', mBaseline]));
  Assert.Contains(TFile.ReadAllText(mBaseline, TEncoding.UTF8), 'Kopie1.pas:P');
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--check-duplicates', '--format', 'json',
    '--baseline', mBaseline]));
  Assert.Contains(OutputText, '"newCopies": []');
  // Eine entfernte Kopie lässt einen toten Eintrag zurück.
  TFile.Delete(Path('Src/Kopie2.pas'));
  Assert.AreEqual(1, Run(['--check', TPath.Combine(FFolder, 'Src'), '--check-duplicates', '--baseline', mBaseline]));
  Assert.AreEqual(3, Run(['--check', TPath.Combine(FFolder, 'Src'), '--check-duplicates', '--format', 'sarif']));
  // Ohne --baseline liegt sie neben atlas.json, hier im Ziel.
  Assert.AreEqual(0, Run(['--check', TPath.Combine(FFolder, 'Src'), '--check-duplicates', '--update-baseline']));
  Assert.IsTrue(TFile.Exists(Path('Src/' + TLinterDuplicates.cBaselineName)));
end;

procedure TShellLinterTests.WriteShapeCopies;
begin
  TFile.WriteAllText(Path('Src/Zaehler1.pas'), 'unit Zaehler1;'#13#10'interface'#13#10'implementation'#13#10 +
    'function Zaehle' + cShapeBody + 'end.'#13#10);
  TFile.WriteAllText(Path('Src/Zaehler2.pas'), 'unit Zaehler2;'#13#10'interface'#13#10'implementation'#13#10 +
    'function Anzahl' + StringReplace(StringReplace(cShapeBody, 'AName', 'AText', [rfReplaceAll]), 'mIndex', 'I',
    [rfReplaceAll]) + 'end.'#13#10);
end;

procedure TShellLinterTests.StructureDuplicatesAgainstBaseline;
var
  mBaseline, mSource: string;
begin
  mSource := TPath.Combine(FFolder, 'Src');
  WriteShapeCopies;
  mBaseline := Path('kopien.json');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates', '--baseline', mBaseline]), 'nicht wortgleich');
  Assert.AreEqual(1, Run(['--check', mSource, '--check-duplicates=structure', '--baseline', mBaseline]));
  Assert.Contains(OutputText, 'mIndex -> I, AName -> AText');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--update-baseline', '--baseline',
    mBaseline]));
  Assert.Contains(TFile.ReadAllText(mBaseline, TEncoding.UTF8), '"minTokens": 60');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--format', 'json', '--baseline',
    mBaseline]));
  Assert.Contains(OutputText, '"newCopies": []');
  // Die wortgleiche Prüfung lässt die strukturgleichen Einträge stehen, auch beim Neuschreiben.
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates', '--update-baseline', '--baseline', mBaseline]));
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--baseline', mBaseline]));
end;

procedure TShellLinterTests.StaleAdviceNamesTheRunThatHelps;
var
  mBaseline, mSource: string;
begin
  mSource := TPath.Combine(FFolder, 'Src');
  WriteShapeCopies;
  mBaseline := Path('kopien.json');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--update-baseline', '--baseline',
    mBaseline]));
  TFile.Delete(Path('Src/Zaehler2.pas'));
  Assert.AreEqual(1, Run(['--check', mSource, '--check-duplicates=structure', '--baseline', mBaseline]));
  Assert.Contains(OutputText, '--check-duplicates=structure --update-baseline');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--update-baseline', '--baseline',
    mBaseline]));
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--baseline', mBaseline]));
end;

procedure TShellLinterTests.DuplicatesAsJsonAndBaselineErrors;
var
  mBaseline, mSource, mText: string;
begin
  mSource := TPath.Combine(FFolder, 'Src');
  TFile.WriteAllText(Path('Src/Kopie1.pas'), 'unit Kopie1;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure P;'#13#10 + cCopyBody + 'end.'#13#10);
  TFile.WriteAllText(Path('Src/Kopie2.pas'), 'unit Kopie2;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure Q;'#13#10 + cCopyBody + 'end.'#13#10);
  mBaseline := Path('kopien.json');
  Assert.AreEqual(1, Run(['--check', mSource, '--check-duplicates', '--format', 'json', '--baseline', mBaseline]));
  mText := OutputText;
  Assert.Contains(mText, '"lines": 7, "newGroup": true');
  Assert.Contains(mText, '{"path": "Kopie1.pas", "routine": "P", "line": 4, "new": true}');
  Assert.Contains(mText, '{"path": "Kopie2.pas", "routine": "Q", "line": 4, "new": true}');
  Assert.Contains(mText, '"stale": []');
  // exclude der Regel nimmt Kopie1 heraus: keine Gruppe mehr.
  TFile.WriteAllText(Path('Src/atlas.json'), '{"rules": {"duplicate-routine-body": {"exclude": ["Kopie1.pas"]}}}');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates', '--baseline', mBaseline]));
  TFile.Delete(Path('Src/atlas.json'));
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates', '--update-baseline', '--baseline', mBaseline]));
  // Eine entfernte Kopie steht als toter Eintrag mit beiden Fassungen der Baseline im JSON.
  TFile.Delete(Path('Src/Kopie2.pas'));
  Assert.AreEqual(1, Run(['--check', mSource, '--check-duplicates', '--format', 'json', '--baseline', mBaseline]));
  mText := OutputText;
  Assert.Contains(mText, '"newCopies": []');
  Assert.Contains(mText, '"members": ["Kopie1.pas:P", "Kopie2.pas:Q"]}]');
  // Andere Mindestlänge als in der Baseline und eine unlesbare Baseline brechen ab.
  TFile.WriteAllText(Path('Src/atlas.json'), '{"rules": {"duplicate-routine-body": {"minLines": 3}}}');
  Assert.AreEqual(3, Run(['--check', mSource, '--check-duplicates', '--baseline', mBaseline]));
  TFile.WriteAllText(mBaseline, 'kaputt');
  Assert.AreEqual(3, Run(['--check', mSource, '--check-duplicates', '--baseline', mBaseline]));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.StructureDuplicatesAsJsonAndMinTokens;
var
  mBaseline, mSource, mText: string;
begin
  mSource := TPath.Combine(FFolder, 'Src');
  WriteShapeCopies;
  mBaseline := Path('kopien.json');
  Assert.AreEqual(1, Run(['--check', mSource, '--check-duplicates=structure', '--format', 'json', '--baseline',
    mBaseline]));
  mText := OutputText;
  Assert.Contains(mText, '"groups": 1, "shapes": 1, "known": 0');
  Assert.Contains(mText, '"lines": 15, "structure": true, "tokens": 72, "newGroup": true');
  Assert.Contains(mText, '"routine": "Zaehle", "line": 4, "new": true, "names": ["mIndex", "AName"]}');
  Assert.Contains(mText, '"routine": "Anzahl", "line": 4, "new": true, "names": ["I", "AText"]}');
  Assert.AreEqual(0, Run(['--check', mSource, '--check-duplicates=structure', '--update-baseline', '--baseline',
    mBaseline]));
  TFile.WriteAllText(Path('Src/atlas.json'), '{"rules": {"duplicate-routine-body": {"minTokens": 80}}}');
  Assert.AreEqual(3, Run(['--check', mSource, '--check-duplicates=structure', '--baseline', mBaseline]));
  Assert.IsFalse(TFile.Exists(FOutput));
end;

procedure TShellLinterTests.TimingsWriteProfile;
var
  mProfile, mText: string;
begin
  mProfile := Path('profil.md');
  Assert.AreEqual(0, Run(['--check', Path('Src/Gut.pas'), '--timings=' + mProfile]));
  mText := TTestData.TextOrEmpty(mProfile);
  Assert.Contains(mText, '# Atlas --check');
  // Ohne --log-names stehen statt der Units anonyme Namen im Profil.
  Assert.Contains(mText, 'name#1');
  Assert.DoesNotContain(mText, 'Gut');
  Assert.IsTrue(TFile.Exists(FOutput));
  Assert.AreEqual(1, Run(['--check', Path('Src/Kaputt.pas'), '--timings']));
  Assert.Contains(OutputText, 'Kaputt.pas');
end;

procedure TShellLinterTests.IndexKnowsTypesOfOtherUnits;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Contnrs.pas"/>'#13#10'    <DCCReference Include="Suche.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  // RTL-Stub ohne Namespace wie in den Quellen von Free Pascal.
  cStub = 'unit Contnrs;'#13#10'interface'#13#10'type'#13#10'  TOrderedList = class(TObject)'#13#10 +
    '  public'#13#10'    function Push(AItem: Pointer): Pointer;'#13#10'    function Pop: Pointer;'#13#10 +
    '  end;'#13#10'  TStack = class(TOrderedList)'#13#10'  end;'#13#10'  TObjectStack = class(TStack)'#13#10 +
    '  public'#13#10'    function Pop: TObject;'#13#10'  end;'#13#10'implementation'#13#10 +
    'function TOrderedList.Push(AItem: Pointer): Pointer;'#13#10'begin'#13#10'  Result := AItem;'#13#10'end;'#13#10 +
    'function TOrderedList.Pop: Pointer;'#13#10'begin'#13#10'  Result := nil;'#13#10'end;'#13#10 +
    'function TObjectStack.Pop: TObject;'#13#10'begin'#13#10'  Result := nil;'#13#10'end;'#13#10'end.'#13#10;
  cSuche = 'unit Suche;'#13#10'interface'#13#10'uses'#13#10'  Contnrs;'#13#10'type'#13#10'  TKnoten = class'#13#10 +
    '  end;'#13#10'  TSuche = class'#13#10'  private'#13#10'    FOffen: TObjectStack;'#13#10'  public'#13#10 +
    '    procedure Lauf;'#13#10'  end;'#13#10'implementation'#13#10'procedure TSuche.Lauf;'#13#10'var'#13#10 +
    '  Knoten: TKnoten;'#13#10'begin'#13#10'  Knoten := TKnoten(FOffen.Pop);'#13#10'end;'#13#10'end.'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Suche in ''Suche.pas'';'#13#10'begin'#13#10'end.'#13#10;
begin
  ForceDirectories(Path('Idx'));
  TFile.WriteAllText(Path('Idx/Lauf.dproj'), cDproj);
  TFile.WriteAllText(Path('Idx/Lauf.dpr'), cProgramm);
  TFile.WriteAllText(Path('Idx/Contnrs.pas'), cStub);
  TFile.WriteAllText(Path('Idx/Suche.pas'), cSuche);
  TFile.WriteAllText(Path('Idx/atlas.json'), '{"rules": {"legacy-stack-queue": "info"}}');
  Assert.AreEqual(0, Run(['--check', Path('Idx/Lauf.dproj'), '--format', 'json', '--fail-on', 'never',
    '--units', 'Suche']));
  Assert.IsTrue(Pos('"legacy-stack-queue"', OutputText) > 0, OutputText);
  Assert.IsTrue(Pos('"indexUnits":', OutputText) > 0, OutputText);
  Assert.IsFalse(Pos('"indexUnits":0', OutputText) > 0, OutputText);
  Assert.AreEqual(0, Run(['--check', Path('Idx/Lauf.dproj'), '--format', 'json', '--fail-on', 'never',
    '--units', 'Suche', '--no-index']));
  Assert.IsFalse(Pos('"legacy-stack-queue"', OutputText) > 0, OutputText);
end;

procedure TShellLinterTests.JsonNamesIndexUnits;
begin
  Run(['--check', Path('Src'), '--format', 'json']);
  Assert.IsTrue(Pos('"indexUnits":0}', OutputText) > 0, OutputText);
  Run(['--check', Path('Src'), '--format', 'json', '--no-index']);
  Assert.IsFalse(Pos('indexUnits', OutputText) > 0, OutputText);
end;

procedure TShellLinterTests.IndexCoverageReportsMissingUnitsAfterCheck;
const
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10 +
    '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Suche.pas"/>'#13#10 +
    '  </ItemGroup>'#13#10'</Project>'#13#10;
  cSuche = 'unit Suche;'#13#10'interface'#13#10'uses'#13#10'  Fehlt.Komponente;'#13#10'implementation'#13#10'end.'#13#10;
  cProgramm = 'program Lauf;'#13#10'uses'#13#10'  Suche in ''Suche.pas'';'#13#10'begin'#13#10'end.'#13#10;
var
  mWithout: string;
  mReport: string;
begin
  ForceDirectories(Path('Luecke'));
  TFile.WriteAllText(Path('Luecke/Lauf.dproj'), cDproj);
  TFile.WriteAllText(Path('Luecke/Lauf.dpr'), cProgramm);
  TFile.WriteAllText(Path('Luecke/Suche.pas'), cSuche);
  Assert.AreEqual(0, Run(['--check', Path('Luecke/Lauf.dproj'), '--format', 'json', '--fail-on', 'never']));
  mWithout := OutputText;
  mReport := Path('luecken.json');
  Assert.AreEqual(0, Run(['--check', Path('Luecke/Lauf.dproj'), '--format', 'json', '--fail-on', 'never',
    '--index-coverage', mReport]));
  Assert.AreEqual(mWithout, OutputText, 'Treffer unverändert');
  Assert.IsTrue(TFile.Exists(mReport), 'Bericht geschrieben');
  Assert.IsTrue(Pos('"unit":"Fehlt.Komponente"', TFile.ReadAllText(mReport)) > 0, TFile.ReadAllText(mReport));
  Assert.IsTrue(Pos('"reason":"notOnPaths"', TFile.ReadAllText(mReport)) > 0, TFile.ReadAllText(mReport));
  TFile.Delete(mReport);
  Assert.AreEqual(0, Run(['--check', Path('Luecke/Lauf.dproj'), '--format', 'json', '--fail-on', 'never',
    '--no-index', '--index-coverage', mReport]));
  Assert.IsFalse(TFile.Exists(mReport), 'ohne Index kein Bericht');
end;

procedure TShellLinterTests.InlineCompilerVersionWithoutInstallation;
const
  cDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><ProjectVersion>20.3</ProjectVersion>' +
    '<Config Condition="''$(Config)''==''''">Release</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup>'#13#10 +
    '  <ItemGroup><DCCReference Include="T1.pas"/></ItemGroup>'#13#10'</Project>'#13#10;
  cUnitText = 'unit T1;'#13#10'interface'#13#10'type'#13#10'  TA = class'#13#10 +
    '    F: {$IF CompilerVersion >= 36}Int64{$ELSE}Integer{$ENDIF};'#13#10'  end;'#13#10'implementation'#13#10 +
    '{$IF CompilerVersion >= 36}'#13#10'const A = 1;'#13#10'{$ELSE}'#13#10'const A = 2;'#13#10'{$IFEND}'#13#10 +
    'end.'#13#10;
begin
  ForceDirectories(Path('Cv'));
  TFile.WriteAllText(Path('Cv/T.dproj'), cDproj);
  TFile.WriteAllText(Path('Cv/T1.pas'), cUnitText);
  Assert.AreEqual(0, Run(['--check', Path('Cv/T.dproj'), '--format', 'json', '--fail-on', 'never', '--no-index']));
  Assert.Contains(OutputText, 'T1.pas');
  Assert.IsFalse(Pos('"syntax"', OutputText) > 0, OutputText);
  // Ohne .dproj gilt die neueste bekannte Version.
  Assert.AreEqual(0, Run(['--check', Path('Cv/T1.pas'), '--format', 'json', '--fail-on', 'never', '--no-index']));
  Assert.IsFalse(Pos('"syntax"', OutputText) > 0, OutputText);
end;

procedure TShellLinterTests.DeclaredInIfAsksIndex;
const
  cDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><ProjectVersion>20.3</ProjectVersion>' +
    '<Config Condition="''$(Config)''==''''">Release</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup>'#13#10 +
    '  <ItemGroup><DCCReference Include="Nutzer.pas"/><DCCReference Include="Kodierung.pas"/></ItemGroup>'#13#10 +
    '</Project>'#13#10;
  cKodierung = 'unit Kodierung;'#13#10'interface'#13#10'function Kodiere: Integer;'#13#10'implementation'#13#10 +
    'function Kodiere: Integer;'#13#10'begin'#13#10'  Result := 1;'#13#10'end;'#13#10'end.'#13#10;
  // Der Zweig ohne Kodiere ist für sich kein gültiger Code: Gälten beide Zweige, gäbe es Syntaxfehler.
  cNutzer = 'unit Nutzer;'#13#10'interface'#13#10'function Wert: Integer;'#13#10'implementation'#13#10 +
    'uses Kodierung;'#13#10'function Wert: Integer;'#13#10'{$IF NOT DECLARED(Kodiere)}'#13#10'begin'#13#10 +
    '  Result := 0;'#13#10'end;'#13#10'{$ELSE}'#13#10'begin'#13#10'  Result := Kodiere;'#13#10'end;'#13#10 +
    '{$IFEND}'#13#10'end.'#13#10;
begin
  ForceDirectories(Path('Dcl'));
  TFile.WriteAllText(Path('Dcl/T.dproj'), cDproj);
  TFile.WriteAllText(Path('Dcl/Nutzer.pas'), cNutzer);
  TFile.WriteAllText(Path('Dcl/Kodierung.pas'), cKodierung);
  TFile.WriteAllText(Path('Dcl/atlas.json'), '{"rules": {"syntax": "error"}}');
  Assert.AreEqual(0, Run(['--check', Path('Dcl/T.dproj'), '--format', 'json', '--fail-on', 'never']));
  Assert.Contains(OutputText, 'Nutzer.pas');
  Assert.IsFalse(Pos('"syntax"', OutputText) > 0, OutputText);
end;

procedure TShellLinterTests.FormatCheckReportsDeviations;
var
  mText: string;
begin
  Assert.AreEqual(0, Run(['--check', Path('Src/Gut.pas'), '--format-check']));
  TFile.WriteAllText(Path('Src/Schief.pas'), cIndentedUnit);
  Assert.AreEqual(1, Run(['--check', Path('Src/Schief.pas'), '--format-check']));
  mText := OutputText;
  Assert.Contains(mText, 'Schief.pas: 1 Abweichungen');
  Assert.Contains(mText, 'Zeile 6: Einrückung 3 statt 2');
  Assert.AreEqual(1, Run(['--check', Path('Src/Schief.pas'), '--format-check', '--format', 'diff']));
  mText := OutputText;
  Assert.Contains(mText, '--- a/Schief.pas');
  Assert.Contains(mText, '-   P;');
  Assert.Contains(mText, '+  P;');
  Assert.AreEqual(1, Run(['--check', Path('Src/Schief.pas'), '--format-check', '--format', 'json']));
  Assert.Contains(OutputText, '"kind":"indent"');
  // Geprüft wird nur im Speicher.
  Assert.AreEqual(cIndentedUnit, TFile.ReadAllText(Path('Src/Schief.pas'), TEncoding.UTF8));
end;

procedure TShellLinterTests.FormatWriteKeepsEncoding;
const
  cUmlautUnit = 'unit Umlaut;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '   P; // Größe'#13#10'end;'#13#10'end.'#13#10;
var
  mAnsi, mBytes: TBytes;
  mFormat: TFileFormat;
  mText: string;
begin
  TDirectory.Delete(Path('Src'), True);
  ForceDirectories(Path('Src'));
  // UTF-8 mit BOM, UTF-8 ohne BOM mit LF, ANSI (Windows-1252: ö = $F6).
  TFile.WriteAllBytes(Path('Src/MitBom.pas'), TFileEncoding.Encode(cUmlautUnit,
    TFileFormat.Create(TFileEncodingKind.Utf8Bom, TLineBreakStyle.CRLF)));
  TFile.WriteAllBytes(Path('Src/OhneBom.pas'), TFileEncoding.Encode(cUmlautUnit,
    TFileFormat.Create(TFileEncodingKind.Utf8, TLineBreakStyle.LF)));
  mAnsi := TFileEncoding.Encode(cUmlautUnit, TFileFormat.Create(TFileEncodingKind.Ansi1252, TLineBreakStyle.CRLF));
  TFile.WriteAllBytes(Path('Src/Ansi.pas'), mAnsi);
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--format-write']));
  Assert.Contains(OutputText, 'MitBom.pas: formatiert');
  mBytes := TFile.ReadAllBytes(Path('Src/MitBom.pas'));
  mText := TFileEncoding.Decode(mBytes, mFormat);
  Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Utf8Bom, mFormat.Encoding);
  Assert.AreEqual<TLineBreakStyle>(TLineBreakStyle.CRLF, mFormat.LineBreak);
  Assert.Contains(mText, #13#10'  P; // Größe'#13#10);
  mText := TFileEncoding.Decode(TFile.ReadAllBytes(Path('Src/OhneBom.pas')), mFormat);
  Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Utf8, mFormat.Encoding);
  Assert.IsFalse(mText.Contains(#13));
  Assert.Contains(mText, #10'  P; // Größe'#10);
  mBytes := TFile.ReadAllBytes(Path('Src/Ansi.pas'));
  // Eine Spalte weniger Einrückung, sonst Byte für Byte gleich: das ö bleibt ein Byte.
  Assert.AreEqual(Integer(Length(mAnsi)) - 1, Integer(Length(mBytes)));
  mText := TFileEncoding.Decode(mBytes, mFormat);
  Assert.AreEqual<TFileEncodingKind>(TFileEncodingKind.Ansi1252, mFormat.Encoding);
  Assert.Contains(mText, 'Größe');
  // Stabil: danach weicht nichts mehr ab, und keine Nachbardatei bleibt liegen.
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--format-check']));
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(Path('Src'), '*.tmp'))));
end;

procedure TShellLinterTests.FormatWriteSkipsSyntaxErrors;
begin
  TFile.WriteAllText(Path('Src/Kaputt.pas'), StringReplace(cBrokenUnit, '  if then;', '     if then;', []));
  Assert.AreEqual(1, Run(['--check', Path('Src/Kaputt.pas'), '--format-write']));
  Assert.Contains(OutputText, 'Syntaxfehler, nicht formatiert');
  Assert.AreEqual(StringReplace(cBrokenUnit, '  if then;', '     if then;', []),
    TFile.ReadAllText(Path('Src/Kaputt.pas'), TEncoding.UTF8));
  Assert.AreEqual(1, Run(['--check', Path('Src/Kaputt.pas'), '--format-check']));
end;

procedure TShellLinterTests.FormatUsesProjectSettings;
begin
  TFile.Delete(Path('Src/Kaputt.pas'));
  TFile.WriteAllText(Path('Src/Schief.pas'), StringReplace(cIndentedUnit, '   P;', '    P;', []));
  // Mit Einrückung 2 weicht Schief.pas (4 Leerzeichen) ab, mit 4 aus atlas.json nicht mehr.
  Assert.AreEqual(1, Run(['--check', Path('Src'), '--format-check']));
  TFile.WriteAllText(Path('Src/atlas.json'), '{"format":{"indentSize":4}}');
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--format-check']));
  // --units nimmt Schief.pas aus.
  TFile.WriteAllText(Path('Src/atlas.json'), '{}');
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--format-check', '--units', 'Gut']));
end;

procedure TShellLinterTests.FormatOptionsConflict;
begin
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--format-check', '--format-write']));
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--format-check', '--format', 'sarif']));
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--format-check', '--metrics']));
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--format', 'diff']));
  Assert.AreEqual(3, Run(['--check', Path('Src/Fehlt.pas'), '--format-check']));
end;

/// <summary>Unit AName mit einer Klasse aus AMethods Methoden samt Rümpfen.</summary>
function BenchmarkUnit(const AName: string; AMethods: Integer): string;
var
  mMethod: Integer;
  mDeclarations, mBodies: string;
begin
  mDeclarations := '';
  mBodies := '';
  for mMethod := 1 to AMethods do
  begin
    mDeclarations := mDeclarations + Format('    function M%d(AWert: Integer): Integer;'#13#10, [mMethod]);
    mBodies := mBodies + Format('function T%s.M%d(AWert: Integer): Integer;'#13#10'begin'#13#10 +
      '  Result := AWert + %d;'#13#10'end;'#13#10#13#10, [AName, mMethod, mMethod]);
  end;
  Result := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  T%s = class'#13#10'  public'#13#10 +
    '%s  end;'#13#10#13#10'implementation'#13#10#13#10'%send.'#13#10, [AName, AName, mDeclarations, mBodies]);
end;

procedure TShellLinterTests.WarmIndexCacheIsFaster;
const
  cUnits = 300;
  cMethods = 40;
var
  mReferences: string;
  mUnit: Integer;
  mWatch: TStopwatch;
  mCold, mWarm: Int64;
begin
  ForceDirectories(Path('Bench'));
  mReferences := '';
  for mUnit := 1 to cUnits do
  begin
    TFile.WriteAllText(Path(Format('Bench/U%d.pas', [mUnit])), BenchmarkUnit(Format('U%d', [mUnit]), cMethods));
    mReferences := mReferences + Format('    <DCCReference Include="U%d.pas"/>'#13#10, [mUnit]);
  end;
  TFile.WriteAllText(Path('Bench/Bench.dproj'), '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    #13#10'  <PropertyGroup><Config Condition="''$(Config)''==''''">Debug</Config>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup>'#13#10'  <ItemGroup>'#13#10 +
    mReferences + '  </ItemGroup>'#13#10'</Project>'#13#10);
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(0, Run(['--check', Path('Bench/Bench.dproj'), '--units', 'U1', '--fail-on', 'never']));
  mCold := mWatch.ElapsedMilliseconds;
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(0, Run(['--check', Path('Bench/Bench.dproj'), '--units', 'U1', '--fail-on', 'never']));
  mWarm := mWatch.ElapsedMilliseconds;
  Assert.IsTrue(mWarm < mCold, Format('Mit warmem Cache %d ms, ohne %d ms', [mWarm, mCold]));
end;

procedure TShellLinterTests.ConflictsInFormsAreReported;
const
  cMarked = 'object Gut: TGut'#13#10'<<<<<<< HEAD'#13#10'  Left = 1'#13#10'======='#13#10'  Left = 2'#13#10 +
    '>>>>>>> x'#13#10'end'#13#10;
begin
  TFile.Delete(Path('Src/Kaputt.pas'));
  TFile.WriteAllText(Path('Src/Rein.dfm'), 'object Rein: TRein'#13#10'end'#13#10);
  Assert.AreEqual(0, Run(['--check', FFolder, '--format', 'text']));
  TFile.WriteAllText(Path('Src/Gut.dfm'), cMarked);
  Assert.AreEqual(1, Run(['--check', FFolder, '--format', 'text']));
  Assert.Contains(OutputText, 'Gut.dfm(2,1): error merge-conflict-marker');
  Assert.Contains(OutputText, 'merge-conflict-marker');
  Assert.DoesNotContain(OutputText, 'Rein.dfm');
  TFile.WriteAllText(Path('Src/Gut.dproj'), '<Project><ItemGroup><DCCReference Include="Gut.pas"/></ItemGroup></Project>');
  Assert.AreEqual(1, Run(['--check', Path('Src/Gut.dproj'), '--format', 'text']));
  Assert.Contains(OutputText, 'Gut.dfm(2,1): error merge-conflict-marker');
  // Marken in der Projektdatei selbst: gemeldet, geprüft wird mit der eigenen Fassung.
  TFile.WriteAllText(Path('Src/Gut.dproj'), '<Project><ItemGroup>'#13#10'<<<<<<< HEAD'#13#10 +
    '<DCCReference Include="Gut.pas"/>'#13#10'======='#13#10'<DCCReference Include="Fremd.pas"/>'#13#10 +
    '>>>>>>> x'#13#10'</ItemGroup></Project>');
  Assert.AreEqual(1, Run(['--check', Path('Src/Gut.dproj'), '--format', 'text']));
  Assert.Contains(OutputText, 'Gut.dproj(2,1): error merge-conflict-marker');
  Assert.Contains(OutputText, 'Gut.dfm(2,1): error merge-conflict-marker');
  Assert.AreEqual(0, Run(['--check', FFolder, '--metrics']));
  Assert.DoesNotContain(OutputText, 'Gut.dfm');
end;

procedure TShellLinterTests.UnreadableFileKeepsBaseline;
var
  mBaseline, mBefore: string;
begin
  mBaseline := Path('baseline.json');
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--update-baseline', '--baseline=' + mBaseline]));
  mBefore := TFile.ReadAllText(mBaseline, TEncoding.UTF8);
  Assert.Contains(mBefore, 'Kaputt.pas');
  TFileEncoding.Reader := TTestData.ReaderWithout('Kaputt.pas');
  Assert.AreEqual(3, Run(['--check', Path('Src'), '--update-baseline', '--baseline=' + mBaseline]));
  Assert.AreEqual(mBefore, TFile.ReadAllText(mBaseline, TEncoding.UTF8));
end;

procedure TShellLinterTests.UnreadableFileFailsDuplicates;
var
  mBaseline, mBefore: string;
begin
  TFile.WriteAllText(Path('Src/Kopie1.pas'), 'unit Kopie1;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure P;'#13#10 + cCopyBody + 'end.'#13#10);
  TFile.WriteAllText(Path('Src/Kopie2.pas'), 'unit Kopie2;'#13#10'interface'#13#10'implementation'#13#10 +
    'procedure Q;'#13#10 + cCopyBody + 'end.'#13#10);
  mBaseline := Path('kopien.json');
  Assert.AreEqual(0, Run(['--check', Path('Src'), '--check-duplicates', '--update-baseline', '--baseline',
    mBaseline]));
  mBefore := TFile.ReadAllText(mBaseline, TEncoding.UTF8);
  TFileEncoding.Reader := TTestData.ReaderWithout('Kopie2.pas');
  Assert.AreEqual(3, Run(['--check', Path('Src'), '--check-duplicates', '--baseline', mBaseline]));
  Assert.AreEqual(3, Run(['--check', Path('Src'), '--check-duplicates', '--update-baseline', '--baseline',
    mBaseline]));
  Assert.AreEqual(mBefore, TFile.ReadAllText(mBaseline, TEncoding.UTF8));
end;

procedure TShellLinterTests.UnreadableFileFailsFormatting;
begin
  TFileEncoding.Reader := TTestData.ReaderWithout('Gut.pas');
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--format-check']));
  Assert.Contains(OutputText, 'Gut.pas: nicht gelesen: Gut.pas gesperrt');
  Assert.AreEqual(3, Run(['--check', Path('Src/Gut.pas'), '--format-write']));
end;

initialization
  TDUnitX.RegisterTestFixture(TShellLinterTests);

end.
