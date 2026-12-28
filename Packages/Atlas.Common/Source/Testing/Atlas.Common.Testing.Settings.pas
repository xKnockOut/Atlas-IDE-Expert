/// <summary>Einstellungen der Tests: Abschnitt tests von atlas.json (#1353).</summary>
/// <remarks>
/// Rolle Root: Leser, Schichtung und Ablage, Typ und Vorgaben. Die Unit meldet den Abschnitt bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Atlas.Common.Testing.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Tests ("tests", #1353): betroffene Tests einer Änderung für --affected-tests, das MCP-Werkzeug
  /// get_affected_tests und den Plugin-Befehl „Betroffene Tests ausführen“; Ordner der Vergleichsdateien (#1881).
  /// </summary>
  TTestsSettings = record
  public const
    cMinAffectedDepth = 1;
    cMaxAffectedDepth = 5;
    /// <summary>Vorgabe für tests.approvalFolder (#1881), relativ zum Ordner der atlas.json.</summary>
    cDefaultApprovalFolder = 'Tests\Erwartet';
    /// <summary>Vorgabe für tests.benchmark.category (#2622).</summary>
    cDefaultBenchmarkCategory = 'Benchmark';
  public
    /// <summary>tests.affected: Befehl, MCP-Werkzeug und --affected-tests.</summary>
    Affected: Boolean;
    /// <summary>tests.leakSetup (#1880): Plugin-Befehl „Leckprüfung einrichten …“. Der Server liest den Wert nur,
    /// damit die globale Datei ihn kennt; der Befehl sitzt im Plugin.</summary>
    LeakSetup: Boolean;
    /// <summary>tests.affectedDepth: Tiefe der Verfolgung (1–5).</summary>
    AffectedDepth: Integer;
    /// <summary>tests.approvalFolder (#1881): Ordner der Vergleichsdateien (*.approved.*, *.received.*) der
    /// Hilfs-Unit Atlas.Testing.Approval, relativ zum Ordner der atlas.json oder absolut.</summary>
    ApprovalFolder: string;
    /// <summary>tests.benchmark.category (#2622): DUnitX-Kategorie der Benchmark-Tests; „Benchmark messen“ erscheint
    /// nur an Tests und Fixtures mit ihr.</summary>
    BenchmarkCategory: string;
    /// <summary>tests.traces.folders (#2625): Ordner, die „Tests mit Spurensuche ausführen“ durchsucht; leer = die
    /// Vorgabe des Plugins (%APPDATA%, %LOCALAPPDATA%, %USERPROFILE%, Projektordner).</summary>
    TracesFolders: TArray<string>;
    /// <summary>tests.traces.registry (#2625): Registry-Schlüssel der Spurensuche; leer = HKCU\Software.</summary>
    TracesRegistry: TArray<string>;
    /// <summary>tests.traces.allow (#2625): erlaubte Orte (mit * und ?), die nie als Spur gelten.</summary>
    TracesAllow: TArray<string>;
    /// <summary>Vorgaben: betroffene Tests bis Tiefe 3 und Leck-Setup an, Vergleichsdateien unter Tests\Erwartet,
    /// Benchmark-Kategorie "Benchmark", keine Trace-Angaben.</summary>
    class function Default: TTestsSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TTestsSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'tests';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TTestsSettingsText = (AffectedDepthMustBeAWhole, ApprovalFolderMustNotBeEmpty, BenchmarkCategoryMustNotBeEmpty);

const
  cTexts: array[TTestsSettingsText] of TAtlasText = (
    (De: '"affectedDepth" muss eine ganze Zahl von 1 bis 5 sein';
     En: '"affectedDepth" must be a whole number from 1 to 5'),
    (De: '"approvalFolder" darf nicht leer sein'; En: '"approvalFolder" must not be empty'),
    (De: '"tests.benchmark.category" darf nicht leer sein'; En: '"tests.benchmark.category" must not be empty'));

{$SCOPEDENUMS OFF}

{ TTestsSettings }

class function TTestsSettings.Default: TTestsSettings;
begin
  Result.Affected := True;
  Result.LeakSetup := True;
  Result.AffectedDepth := 3;
  Result.ApprovalFolder := cDefaultApprovalFolder;
  Result.BenchmarkCategory := cDefaultBenchmarkCategory;
  Result.TracesFolders := nil;
  Result.TracesRegistry := nil;
  Result.TracesAllow := nil;
end;

class function TTestsSettings.From(const ASettings: TServerSettings): TTestsSettings;
begin
  Result := TConfigurationPart<TTestsSettings>.Get(ASettings, cSection, TTestsSettings.Default);
end;

procedure TTestsSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TTestsSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Glied "affectedDepth".</summary>
procedure ReadAffectedDepth(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
begin
  AReader.ExpectInteger(AValue, TTestsSettings.cMinAffectedDepth, TTestsSettings.cMaxAffectedDepth,
    cTexts[TTestsSettingsText.AffectedDepthMustBeAWhole].Text, AValues.AffectedDepth);
end;

/// <summary>tests.approvalFolder (#1881): Ordner der Vergleichsdateien; leer bleibt die Vorgabe.</summary>
procedure ReadApprovalFolder(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  if Trim(mText) = '' then
  begin
    AReader.ReportNode(AValue, cTexts[TTestsSettingsText.ApprovalFolderMustNotBeEmpty].Text);
  end
  else
  begin
    AValues.ApprovalFolder := mText;
  end;
end;

/// <summary>tests.benchmark.category (#2622): Kategorie der Benchmark-Tests; leer bleibt die Vorgabe.</summary>
procedure ReadBenchmarkCategory(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
var
  mText: string;
begin
  if not AReader.ExpectString(AValue, AKey, mText) then
  begin
    Exit;
  end;
  if Trim(mText) = '' then
  begin
    AReader.ReportNode(AValue, cTexts[TTestsSettingsText.BenchmarkCategoryMustNotBeEmpty].Text);
  end
  else
  begin
    AValues.BenchmarkCategory := Trim(mText);
  end;
end;

const
  cBenchmarkMembers: array[0..0] of TConfigurationMember<TTestsSettings> = (
    (Key: 'category'; Read: ReadBenchmarkCategory));

/// <summary>Glied "benchmark".</summary>
procedure ReadBenchmark(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
begin
  TConfigurationPart<TTestsSettings>.Read(AReader, AValue, 'tests.benchmark', [], [], cBenchmarkMembers, AValues);
end;

/// <summary>tests.traces.folders (#2625): Ordner der Spurensuche.</summary>
procedure ReadTracesFolders(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ParseStrings(AValue, 'tests.traces.' + AKey, mItems) then
  begin
    AValues.TracesFolders := mItems;
  end;
end;

/// <summary>tests.traces.registry (#2625): Registry-Schlüssel der Spurensuche.</summary>
procedure ReadTracesRegistry(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ParseStrings(AValue, 'tests.traces.' + AKey, mItems) then
  begin
    AValues.TracesRegistry := mItems;
  end;
end;

/// <summary>tests.traces.allow (#2625): erlaubte Orte.</summary>
procedure ReadTracesAllow(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ParseStrings(AValue, 'tests.traces.' + AKey, mItems) then
  begin
    AValues.TracesAllow := mItems;
  end;
end;

const
  cTracesMembers: array[0..2] of TConfigurationMember<TTestsSettings> = ((Key: 'folders'; Read: ReadTracesFolders),
    (Key: 'registry'; Read: ReadTracesRegistry), (Key: 'allow'; Read: ReadTracesAllow));

/// <summary>Glied "traces".</summary>
procedure ReadTraces(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TTestsSettings);
begin
  TConfigurationPart<TTestsSettings>.Read(AReader, AValue, 'tests.traces', [], [], cTracesMembers, AValues);
end;

const
  cTestsMembers: array[0..3] of TConfigurationMember<TTestsSettings> = ((Key: 'affectedDepth'; Read: ReadAffectedDepth),
    (Key: 'approvalFolder'; Read: ReadApprovalFolder), (Key: 'benchmark'; Read: ReadBenchmark),
    (Key: 'traces'; Read: ReadTraces));

/// <summary>Leser des Abschnitts.</summary>
procedure ReadTests(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TTestsSettings;
begin
  mValues := TTestsSettings.From(ASettings);
  TConfigurationPart<TTestsSettings>.Read(AReader, ANode, cSection,
    [TFlagOption.Create('affected', mValues.Affected), TFlagOption.Create('leakSetup', mValues.LeakSetup)], [],
    cTestsMembers, mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeTests(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TTestsSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'tests'; Read: ReadTests; Take: TakeTests);

initialization
  TAtlasTextTables.Add('Atlas.Common.Testing.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
