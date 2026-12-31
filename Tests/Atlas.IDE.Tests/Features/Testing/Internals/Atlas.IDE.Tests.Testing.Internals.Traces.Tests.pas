unit Atlas.IDE.Tests.Testing.Internals.Traces.Tests;

// Tests der Spurensuche (#2625): Orte und erlaubte Muster, Sammler mit Obergrenze, Stand und Vergleich über eine
// austauschbare Quelle, Dateiquelle im Temp-Ordner, Zuordnung zu Fixtures, Sicht und Entfernen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTraceScopesTests = class
  public
    [Test]
    procedure DefaultsNameProfileFoldersAndRegistry;
    [Test]
    procedure ExpandReplacesEnvironmentAndProject;
    [Test]
    procedure ExpandKeepsWhatIsUnknown;
    [Test]
    procedure ScopeWithoutConfigUsesDefaultsAndReducesRoots;
    [Test]
    procedure ConfiguredRootsReplaceDefaults;
    [Test]
    procedure RootsWithOpenVariablesFallAway;
    [Test]
    procedure EqualRootsKeepTheFirst;
    [Test]
    procedure AllowListHasBuiltInOwnAndApprovalFolder;
    [Test]
    procedure PatternsCoverThePlaceAndEverythingBelow;
    [Test]
    procedure PatternsWithWildcards;
    [Test]
    procedure ConfigFromSettingsText;
    [Test]
    procedure ConfigFromNearestSettingsFile;
    [Test]
    procedure RegistryRootsAreRecognized;
    [Test]
    procedure HashIsStableAndSensitive;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTraceMonitorTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SnapshotIsSortedAndSkipsAllowedPlaces;
    [Test]
    procedure SnapshotUsesTheFirstSourceThatHandlesTheRoot;
    [Test]
    procedure EntryLimitTruncates;
    [Test]
    procedure TimeLimitTruncates;
    [Test]
    procedure CompareFindsAddedChangedAndRemoved;
    [Test]
    procedure CompareOfEqualSnapshotsIsEmpty;
    [Test]
    procedure PathsCompareWithoutCase;
    [Test]
    procedure FilesSourceSeesNewChangedAndRemovedFiles;
    [Test]
    procedure FilesSourceSkipsAllowedFolders;
    [Test]
    procedure FilesSourceRemovesFilesOnly;
    [Test]
    procedure ViewOrdersRowsByStepAndPath;
    [Test]
    procedure ViewOfOneRunNamesTheRun;
    [Test]
    procedure ViewNamesTruncation;
    [Test]
    procedure OnlyNewEntriesAreRemovable;
    [Test]
    procedure DeepestEntriesAreRemovedFirst;
    [Test]
    procedure RemoveDeletesNewEntriesAndReportsFailures;
    [Test]
    procedure WithoutDropsRemovedEntries;
    [Test]
    procedure TargetsAreOneStepPerFixture;
    [Test]
    procedure TargetsTakeASingleFixtureOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.Tests.TempFolder,
  Atlas.IDE.Tests.Testing.Contract.Traces,
  Atlas.IDE.Tests.Testing.Internals.Traces;

type
  /// <summary>Quelle mit festen Einträgen für Wurzeln mit einem Namensanfang.</summary>
  TFakeSource = class(TInterfacedObject, IAtlasTraceSource)
  private
    FPrefix: string;
    FEntries: TArray<TAtlasTraceEntry>;
    FFailOn: string;
    FRemoved: TArray<string>;
    FRoots: Integer;
  public
    constructor Create(const APrefix: string; const AEntries: TArray<TAtlasTraceEntry>; const AFailOn: string);
    function Handles(const ARoot: string): Boolean;
    procedure Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
    function Remove(const AEntry: TAtlasTraceEntry): Boolean;
    property Removed: TArray<string> read FRemoved;
    property Roots: Integer read FRoots;
  end;

constructor TFakeSource.Create(const APrefix: string; const AEntries: TArray<TAtlasTraceEntry>;
  const AFailOn: string);
begin
  inherited Create;
  FPrefix := APrefix;
  FEntries := AEntries;
  FFailOn := AFailOn;
end;

function TFakeSource.Handles(const ARoot: string): Boolean;
begin
  Result := SameText(Copy(ARoot, 1, Length(FPrefix)), FPrefix);
end;

procedure TFakeSource.Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
var
  mEntry: TAtlasTraceEntry;
begin
  Inc(FRoots);
  for mEntry in FEntries do
  begin
    if SameText(Copy(mEntry.Path, 1, Length(ARoot)), ARoot) and not ACollector.Allowed(mEntry.Path) and
      not ACollector.Add(mEntry) then
    begin
      Exit;
    end;
  end;
end;

function TFakeSource.Remove(const AEntry: TAtlasTraceEntry): Boolean;
begin
  Result := AEntry.Path <> FFailOn;
  if Result then
  begin
    FRemoved := FRemoved + [AEntry.Path];
  end;
end;

function Entry(AKind: TAtlasTraceKind; const APath, AStamp: string): TAtlasTraceEntry;
begin
  Result.Kind := AKind;
  Result.Path := APath;
  Result.Stamp := AStamp;
end;

function FileEntry(const APath, AStamp: string): TAtlasTraceEntry;
begin
  Result := Entry(TAtlasTraceKind.Files, APath, AStamp);
end;

function KeyEntry(const APath, AStamp: string): TAtlasTraceEntry;
begin
  Result := Entry(TAtlasTraceKind.Registry, APath, AStamp);
end;

function SnapshotOf(const AEntries: TArray<TAtlasTraceEntry>): TAtlasTraceSnapshot;
begin
  Result := Default(TAtlasTraceSnapshot);
  Result.Entries := AEntries;
end;

/// <summary>Umgebungsvariablen eines erfundenen Benutzers.</summary>
function Env: TFunc<string, string>;
begin
  Result := function(AName: string): string
    begin
      Result := '';
      if SameText(AName, 'APPDATA') then
      begin
        Result := '/u/Roaming';
      end
      else if SameText(AName, 'LOCALAPPDATA') then
      begin
        Result := '/u/Local';
      end
      else if SameText(AName, 'USERPROFILE') then
      begin
        Result := '/u';
      end
      else if SameText(AName, 'TEMP') or SameText(AName, 'TMP') then
      begin
        Result := '/u/Local/Temp';
      end;
    end;
end;

/// <summary>Uhr, die bei jedem Aufruf um AStep Millisekunden weiterläuft.</summary>
function TickingClock(AStep: Int64): TFunc<Int64>;
var
  mNow: Int64;
begin
  mNow := 0;
  Result := function: Int64
    begin
      Inc(mNow, AStep);
      Result := mNow;
    end;
end;

function Texts: TAtlasTraceTexts;
begin
  Result := Default(TAtlasTraceTexts);
  Result.Run := 'Lauf';
  Result.AddedFile := '+ %s (angelegt)';
  Result.AddedKey := '+ %s (angelegt, nicht gelöscht)';
  Result.Changed := '~ %s (geändert)';
  Result.Removed := '- %s (gelöscht)';
  Result.TitleSteps := 'Lauf je Fixture, %d Fixtures';
  Result.TitleRun := 'ein Lauf';
  Result.NoTraces := 'Keine Spuren';
  Result.NoteTruncated := 'abgeschnitten bei %d Einträgen';
  Result.NoteNotRemoved := '%d Einträge nicht entfernt';
end;

function Change(AKind: TAtlasTraceChangeKind; const AEntry: TAtlasTraceEntry; AStep: Integer): TAtlasTraceChange;
begin
  Result.Kind := AKind;
  Result.Entry := AEntry;
  Result.Step := AStep;
end;

function Scanned: TDUnitXUnit;
begin
  Result := TDUnitXSource.Scan(TArray<string>.Create(
    'unit Demo.Tests;', 'interface', 'type',
    '  [TestFixture]', '  TAlpha = class', '  public',
    '    [Test]', '    procedure A;', '    [Test]', '    procedure B;', '  end;',
    '  [TestFixture]', '  TBeta = class', '  public',
    '    [Test]', '    procedure C;', '  end;',
    'implementation', 'end.'));
end;

{ TAtlasTraceScopesTests }

procedure TAtlasTraceScopesTests.DefaultsNameProfileFoldersAndRegistry;
begin
  Assert.AreEqual(Integer(4), Integer(Length(TAtlasTraceScopes.DefaultFolders)));
  Assert.AreEqual('%APPDATA%', TAtlasTraceScopes.DefaultFolders[0]);
  Assert.AreEqual('%LOCALAPPDATA%', TAtlasTraceScopes.DefaultFolders[1]);
  Assert.AreEqual('%USERPROFILE%', TAtlasTraceScopes.DefaultFolders[2]);
  Assert.AreEqual('{project}', TAtlasTraceScopes.DefaultFolders[3]);
  Assert.AreEqual(Integer(1), Integer(Length(TAtlasTraceScopes.DefaultRegistry)));
  Assert.AreEqual('HKCU\Software', TAtlasTraceScopes.DefaultRegistry[0]);
end;

procedure TAtlasTraceScopesTests.ExpandReplacesEnvironmentAndProject;
begin
  Assert.AreEqual('/u/Roaming/Demo', TAtlasTraceScopes.Expand('%APPDATA%/Demo', '/proj', Env()));
  Assert.AreEqual('/u/Roaming/Demo', TAtlasTraceScopes.Expand('%appdata%/Demo', '/proj', Env()), 'ohne Schreibweise');
  Assert.AreEqual('/proj/out', TAtlasTraceScopes.Expand('{project}/out', '/proj', Env()));
  Assert.AreEqual('/u/Local/Temp|/u/Roaming', TAtlasTraceScopes.Expand('%TEMP%|%APPDATA%', '/proj', Env()),
    'mehrere Variablen');
  Assert.AreEqual('/proj' + PathDelim + 'x', TAtlasTraceScopes.Expand('{project}' + PathDelim + 'x',
    '/proj' + PathDelim, Env()), 'der Trenner am Ende des Projektordners entfällt');
end;

procedure TAtlasTraceScopesTests.ExpandKeepsWhatIsUnknown;
begin
  Assert.AreEqual('%NOPE%/x', TAtlasTraceScopes.Expand('%NOPE%/x', '/proj', Env()));
  Assert.AreEqual('50% sicher', TAtlasTraceScopes.Expand('50% sicher', '/proj', Env()), 'ein einzelnes %');
  Assert.AreEqual('%NOPE%/%APPDATA%', TAtlasTraceScopes.Expand('%NOPE%/%APPDATA%', '/proj', nil),
    'ohne Umgebung bleibt alles stehen');
  Assert.AreEqual('%%/x', TAtlasTraceScopes.Expand('%%/x', '/proj', Env()), 'leerer Name');
end;

procedure TAtlasTraceScopesTests.ScopeWithoutConfigUsesDefaultsAndReducesRoots;
var
  mScope: TAtlasTraceScope;
begin
  mScope := TAtlasTraceScopes.ScopeOf(Default(TAtlasTraceConfig), '/proj', '', Env());
  Assert.AreEqual(Integer(3), Integer(Length(mScope.Roots)), 'APPDATA und LOCALAPPDATA liegen im Profil');
  Assert.AreEqual('/u', mScope.Roots[0]);
  Assert.AreEqual('/proj', mScope.Roots[1]);
  Assert.AreEqual('HKCU\Software', mScope.Roots[2]);
  Assert.AreEqual(TAtlasTraceScopes.cMaxEntries, mScope.Limits.MaxEntries);
  Assert.AreEqual(TAtlasTraceScopes.cMaxMs, mScope.Limits.MaxMs);
end;

procedure TAtlasTraceScopesTests.ConfiguredRootsReplaceDefaults;
var
  mConfig: TAtlasTraceConfig;
  mScope: TAtlasTraceScope;
begin
  mConfig := Default(TAtlasTraceConfig);
  mConfig.Folders := TArray<string>.Create('/data/a', '/data/a/b', '{project}/out');
  mConfig.Registry := TArray<string>.Create('HKLM\Software\Demo');
  mScope := TAtlasTraceScopes.ScopeOf(mConfig, '/proj', '', Env());
  Assert.AreEqual(Integer(3), Integer(Length(mScope.Roots)));
  Assert.AreEqual('/data/a', mScope.Roots[0], '/data/a/b liegt darin');
  Assert.AreEqual('/proj/out', mScope.Roots[1]);
  Assert.AreEqual('HKLM\Software\Demo', mScope.Roots[2]);
end;

procedure TAtlasTraceScopesTests.RootsWithOpenVariablesFallAway;
var
  mConfig: TAtlasTraceConfig;
  mScope: TAtlasTraceScope;
begin
  mConfig := Default(TAtlasTraceConfig);
  mConfig.Folders := TArray<string>.Create('%NOPE%/x', '/ok');
  mScope := TAtlasTraceScopes.ScopeOf(mConfig, '/proj', '', Env());
  Assert.AreEqual(Integer(2), Integer(Length(mScope.Roots)));
  Assert.AreEqual('/ok', mScope.Roots[0]);
  Assert.AreEqual('HKCU\Software', mScope.Roots[1]);
end;

procedure TAtlasTraceScopesTests.EqualRootsKeepTheFirst;
var
  mConfig: TAtlasTraceConfig;
  mScope: TAtlasTraceScope;
begin
  mConfig := Default(TAtlasTraceConfig);
  mConfig.Folders := TArray<string>.Create('/a/b', '/A/B/');
  mScope := TAtlasTraceScopes.ScopeOf(mConfig, '/proj', '', Env());
  Assert.AreEqual(Integer(2), Integer(Length(mScope.Roots)), 'ein Ordner und die Registry');
  Assert.AreEqual('/a/b', mScope.Roots[0]);
end;

procedure TAtlasTraceScopesTests.AllowListHasBuiltInOwnAndApprovalFolder;
var
  mConfig: TAtlasTraceConfig;
  mScope: TAtlasTraceScope;
begin
  mConfig := Default(TAtlasTraceConfig);
  mConfig.Allow := TArray<string>.Create('{project}/gen/*');
  mScope := TAtlasTraceScopes.ScopeOf(mConfig, '/proj', '/proj/Approved', Env());
  Assert.IsTrue(TAtlasTraceScopes.Matches('/u/Local/Temp/run/x.tmp', mScope.Allow), 'Temp');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/u/Roaming/Atlas/state.json', mScope.Allow), 'Atlas');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/u/Local/Embarcadero/BDS/x.ini', mScope.Allow), 'IDE');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/proj/Win32/Debug/Tests.exe', mScope.Allow), 'Ausgabeordner');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/proj/src/__history/Demo.pas.~1~', mScope.Allow), 'Verlauf');
  Assert.IsTrue(TAtlasTraceScopes.Matches('HKCU\Software\Embarcadero\BDS\23.0', mScope.Allow), 'Registry der IDE');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/proj/Approved/a.approved.txt', mScope.Allow), 'Vergleichsdateien');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/proj/gen/x/y.pas', mScope.Allow), 'eigenes Muster');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/proj/out/result.csv', mScope.Allow), 'Projektordner zählt');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/u/Roaming/Demo/recent.json', mScope.Allow), 'AppData zählt');
  Assert.IsFalse(TAtlasTraceScopes.Matches('HKCU\Software\Demo\Profile', mScope.Allow), 'Registry zählt');
end;

procedure TAtlasTraceScopesTests.PatternsCoverThePlaceAndEverythingBelow;
var
  mPatterns: TArray<string>;
begin
  mPatterns := TArray<string>.Create('/u/Local/Temp');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/u/Local/Temp', mPatterns), 'der Ort selbst');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/u/Local/Temp/', mPatterns), 'mit Trenner am Ende');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/u/Local/Temp/a/b.txt', mPatterns), 'darunter');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/U/LOCAL/temp/a', mPatterns), 'ohne Groß- und Kleinschreibung');
  Assert.IsTrue(TAtlasTraceScopes.Matches('\u\Local\Temp\a', mPatterns), '\ und / gleich');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/u/Local/Tempo/a', mPatterns), 'ein anderer Ort mit gleichem Anfang');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/u/Local', mPatterns), 'darüber');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/u/Local/Temp/a', nil), 'ohne Muster');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/u/Local/Temp/a', TArray<string>.Create('')), 'leeres Muster');
end;

procedure TAtlasTraceScopesTests.PatternsWithWildcards;
var
  mPatterns: TArray<string>;
begin
  mPatterns := TArray<string>.Create('*/Win32', '/data/run-?/cache');
  Assert.IsTrue(TAtlasTraceScopes.Matches('/p/q/Win32', mPatterns));
  Assert.IsTrue(TAtlasTraceScopes.Matches('/p/q/Win32/Debug/x.exe', mPatterns));
  Assert.IsFalse(TAtlasTraceScopes.Matches('/p/q/Win32x/a', mPatterns));
  Assert.IsTrue(TAtlasTraceScopes.Matches('/data/run-1/cache/f', mPatterns), '? für ein Zeichen');
  Assert.IsFalse(TAtlasTraceScopes.Matches('/data/run-12/cache/f', mPatterns));
end;

procedure TAtlasTraceScopesTests.ConfigFromSettingsText;
var
  mConfig: TAtlasTraceConfig;
begin
  mConfig := TAtlasTraceScopes.ConfigOfSettings('');
  Assert.AreEqual(Integer(0), Integer(Length(mConfig.Folders)), 'kein JSON');
  mConfig := TAtlasTraceScopes.ConfigOfSettings('{"tests": {"affected": true}}');
  Assert.AreEqual(Integer(0), Integer(Length(mConfig.Registry)), 'ohne traces');
  mConfig := TAtlasTraceScopes.ConfigOfSettings('{"tests": {"traces": {"folders": [" /a ", "", "/b"], ' +
    '"registry": ["HKCU\\Software\\X"], "allow": ["*/gen", 3]}}}');
  Assert.AreEqual(Integer(2), Integer(Length(mConfig.Folders)), 'leere fallen weg');
  Assert.AreEqual('/a', mConfig.Folders[0]);
  Assert.AreEqual('/b', mConfig.Folders[1]);
  Assert.AreEqual('HKCU\Software\X', mConfig.Registry[0]);
  Assert.AreEqual(Integer(1), Integer(Length(mConfig.Allow)), 'Zahlen werden übersprungen');
  Assert.AreEqual('*/gen', mConfig.Allow[0]);
  mConfig := TAtlasTraceScopes.ConfigOfSettings('{"tests": {"traces": 7}}');
  Assert.AreEqual(Integer(0), Integer(Length(mConfig.Folders)), 'falscher Typ');
end;

procedure TAtlasTraceScopesTests.ConfigFromNearestSettingsFile;
var
  mFolder, mUnit: string;
  mConfig: TAtlasTraceConfig;
begin
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-traces-cfg-' + IntToStr(Random(MaxInt)));
  try
    ForceDirectories(TPath.Combine(mFolder, 'Sub'));
    mUnit := TPath.Combine(mFolder, 'Sub' + PathDelim + 'Demo.Tests.pas');
    TFile.WriteAllText(mUnit, 'unit Demo.Tests;', TEncoding.UTF8);
    mConfig := TAtlasTraceScopes.ConfigOfFile(mUnit);
    Assert.AreEqual(Integer(0), Integer(Length(mConfig.Allow)), 'ohne atlas.json nichts angegeben');
    TFile.WriteAllText(TPath.Combine(mFolder, 'atlas.json'), '{"tests": {"traces": {"allow": ["/x"]}}}',
      TEncoding.UTF8);
    mConfig := TAtlasTraceScopes.ConfigOfFile(mUnit);
    Assert.AreEqual(Integer(1), Integer(Length(mConfig.Allow)), 'aufwärts gesucht');
    Assert.AreEqual('/x', mConfig.Allow[0]);
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

procedure TAtlasTraceScopesTests.RegistryRootsAreRecognized;
begin
  Assert.IsTrue(TAtlasTraceScopes.IsRegistry('HKCU\Software'));
  Assert.IsTrue(TAtlasTraceScopes.IsRegistry('hklm\Software'));
  Assert.IsFalse(TAtlasTraceScopes.IsRegistry('/home/hk'));
  Assert.IsFalse(TAtlasTraceScopes.IsRegistry('C:\Users'));
end;

procedure TAtlasTraceScopesTests.HashIsStableAndSensitive;
begin
  Assert.AreEqual('811C9DC5', TAtlasTraceStamp.Hash(''), 'FNV-1a ohne Zeichen');
  Assert.AreEqual('E40C292C', TAtlasTraceStamp.Hash('a'), 'FNV-1a von a');
  Assert.AreNotEqual(TAtlasTraceStamp.Hash('Wert=1'), TAtlasTraceStamp.Hash('Wert=2'));
  Assert.AreEqual(TAtlasTraceStamp.Hash('Wert=1'), TAtlasTraceStamp.Hash('Wert=1'));
end;

{ TAtlasTraceMonitorTests }

procedure TAtlasTraceMonitorTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-traces-' + IntToStr(Random(MaxInt)));
  ForceDirectories(FFolder);
end;

procedure TAtlasTraceMonitorTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function ScopeOver(const ARoots, AAllow: TArray<string>): TAtlasTraceScope;
begin
  Result := Default(TAtlasTraceScope);
  Result.Roots := ARoots;
  Result.Allow := AAllow;
  Result.Limits.MaxEntries := TAtlasTraceScopes.cMaxEntries;
  Result.Limits.MaxMs := TAtlasTraceScopes.cMaxMs;
end;

procedure TAtlasTraceMonitorTests.SnapshotIsSortedAndSkipsAllowedPlaces;
var
  mSource: IAtlasTraceSource;
  mSnapshot: TAtlasTraceSnapshot;
begin
  mSource := TFakeSource.Create('/', TArray<TAtlasTraceEntry>.Create(FileEntry('/u/b.txt', '1'),
    FileEntry('/u/Temp/x.tmp', '1'), FileEntry('/u/A.txt', '1')), '');
  mSnapshot := TAtlasTraceMonitor.Take(ScopeOver(TArray<string>.Create('/u'), TArray<string>.Create('/u/Temp')),
    TArray<IAtlasTraceSource>.Create(mSource), nil);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Entries)), 'Temp zählt nicht');
  Assert.AreEqual('/u/A.txt', mSnapshot.Entries[0].Path, 'nach Pfad ohne Schreibweise sortiert');
  Assert.AreEqual('/u/b.txt', mSnapshot.Entries[1].Path);
  Assert.IsFalse(mSnapshot.Truncated);
end;

procedure TAtlasTraceMonitorTests.SnapshotUsesTheFirstSourceThatHandlesTheRoot;
var
  mKeys, mFiles: TFakeSource;
  mKeysHold, mFilesHold: IAtlasTraceSource;
  mSnapshot: TAtlasTraceSnapshot;
begin
  mKeys := TFakeSource.Create('HK', TArray<TAtlasTraceEntry>.Create(KeyEntry('HKCU\Software\Demo', 'h1')), '');
  mKeysHold := mKeys;
  mFiles := TFakeSource.Create('/', TArray<TAtlasTraceEntry>.Create(FileEntry('/u/a.txt', '1')), '');
  mFilesHold := mFiles;
  mSnapshot := TAtlasTraceMonitor.Take(ScopeOver(TArray<string>.Create('/u', 'HKCU\Software', 'D:\unbekannt'),
    nil), TArray<IAtlasTraceSource>.Create(mKeysHold, mFilesHold), nil);
  Assert.AreEqual(Integer(2), Integer(Length(mSnapshot.Entries)));
  Assert.AreEqual(Integer(1), mKeys.Roots, 'die Registry nur über ihre Quelle');
  Assert.AreEqual(Integer(1), mFiles.Roots, 'eine Wurzel ohne Quelle wird übergangen');
end;

procedure TAtlasTraceMonitorTests.EntryLimitTruncates;
var
  mScope: TAtlasTraceScope;
  mSnapshot: TAtlasTraceSnapshot;
  mSource: IAtlasTraceSource;
begin
  mSource := TFakeSource.Create('/', TArray<TAtlasTraceEntry>.Create(FileEntry('/u/1', 'a'), FileEntry('/u/2', 'a'),
    FileEntry('/u/3', 'a'), FileEntry('/u/4', 'a')), '');
  mScope := ScopeOver(TArray<string>.Create('/u'), nil);
  mScope.Limits.MaxEntries := 3;
  mSnapshot := TAtlasTraceMonitor.Take(mScope, TArray<IAtlasTraceSource>.Create(mSource), nil);
  Assert.AreEqual(Integer(3), Integer(Length(mSnapshot.Entries)), 'nicht mehr als die Obergrenze');
  Assert.IsTrue(mSnapshot.Truncated, 'der Stand meldet, dass er abgeschnitten ist');
  mScope.Limits.MaxEntries := 4;
  mSnapshot := TAtlasTraceMonitor.Take(mScope, TArray<IAtlasTraceSource>.Create(mSource), nil);
  Assert.AreEqual(Integer(4), Integer(Length(mSnapshot.Entries)), 'genau die Obergrenze ist noch vollständig');
  Assert.IsFalse(mSnapshot.Truncated);
end;

procedure TAtlasTraceMonitorTests.TimeLimitTruncates;
var
  mScope: TAtlasTraceScope;
  mSnapshot: TAtlasTraceSnapshot;
  mEntries: TArray<TAtlasTraceEntry>;
  mIndex: Integer;
begin
  SetLength(mEntries, 1000);
  for mIndex := 0 to High(mEntries) do
  begin
    mEntries[mIndex] := FileEntry('/u/' + Format('%.4d', [mIndex]), 'a');
  end;
  mScope := ScopeOver(TArray<string>.Create('/u'), nil);
  mScope.Limits.MaxMs := 1000;
  mSnapshot := TAtlasTraceMonitor.Take(mScope, TArray<IAtlasTraceSource>.Create(TFakeSource.Create('/', mEntries,
    '')), TickingClock(100));
  Assert.IsTrue(mSnapshot.Truncated, 'die Zeit ist um');
  Assert.IsTrue(Length(mSnapshot.Entries) < 1000, 'der Rest fehlt');
  Assert.IsTrue(Length(mSnapshot.Entries) > 0, 'ein Anfang ist da');
  mScope.Limits.MaxMs := 0;
  mSnapshot := TAtlasTraceMonitor.Take(mScope, TArray<IAtlasTraceSource>.Create(TFakeSource.Create('/', mEntries,
    '')), TickingClock(100));
  Assert.IsFalse(mSnapshot.Truncated, '0 heißt: keine Zeitgrenze');
  Assert.AreEqual(Integer(1000), Integer(Length(mSnapshot.Entries)));
end;

procedure TAtlasTraceMonitorTests.CompareFindsAddedChangedAndRemoved;
var
  mChanges: TArray<TAtlasTraceChange>;
begin
  mChanges := TAtlasTraceMonitor.Compare(
    SnapshotOf(TArray<TAtlasTraceEntry>.Create(FileEntry('/u/alt.txt', '1|1'), FileEntry('/u/recent.json', '5|1'),
      KeyEntry('HKCU\Software\Same', 'h'))),
    SnapshotOf(TArray<TAtlasTraceEntry>.Create(FileEntry('/u/neu.txt', '2|2'), FileEntry('/u/recent.json', '6|2'),
      KeyEntry('HKCU\Software\Same', 'h'))), 3);
  Assert.AreEqual(Integer(3), Integer(Length(mChanges)));
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Removed), Ord(mChanges[0].Kind));
  Assert.AreEqual('/u/alt.txt', mChanges[0].Entry.Path, 'gelöscht: der frühere Stand');
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Added), Ord(mChanges[1].Kind));
  Assert.AreEqual('/u/neu.txt', mChanges[1].Entry.Path);
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Changed), Ord(mChanges[2].Kind));
  Assert.AreEqual('6|2', mChanges[2].Entry.Stamp, 'geändert: der neue Stand');
  Assert.AreEqual(Integer(3), mChanges[2].Step, 'alle tragen den Schritt');
end;

procedure TAtlasTraceMonitorTests.CompareOfEqualSnapshotsIsEmpty;
var
  mSnapshot: TAtlasTraceSnapshot;
begin
  mSnapshot := SnapshotOf(TArray<TAtlasTraceEntry>.Create(FileEntry('/u/a', '1')));
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTraceMonitor.Compare(mSnapshot, mSnapshot, -1))));
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTraceMonitor.Compare(SnapshotOf(nil), SnapshotOf(nil), -1))));
  Assert.AreEqual(Integer(1), Integer(Length(TAtlasTraceMonitor.Compare(SnapshotOf(nil), mSnapshot, -1))),
    'alles ist neu, wenn der frühere Stand leer ist');
end;

procedure TAtlasTraceMonitorTests.PathsCompareWithoutCase;
var
  mChanges: TArray<TAtlasTraceChange>;
begin
  mChanges := TAtlasTraceMonitor.Compare(SnapshotOf(TArray<TAtlasTraceEntry>.Create(FileEntry('/u/Demo.TXT', '1'))),
    SnapshotOf(TArray<TAtlasTraceEntry>.Create(FileEntry('/u/demo.txt', '1'))), -1);
  Assert.AreEqual(Integer(0), Integer(Length(mChanges)), 'derselbe Eintrag in anderer Schreibweise');
end;

procedure TAtlasTraceMonitorTests.FilesSourceSeesNewChangedAndRemovedFiles;
var
  mScope: TAtlasTraceScope;
  mSources: TArray<IAtlasTraceSource>;
  mBefore, mAfter: TAtlasTraceSnapshot;
  mChanges: TArray<TAtlasTraceChange>;
begin
  ForceDirectories(TPath.Combine(FFolder, 'Sub'));
  TFile.WriteAllText(TPath.Combine(FFolder, 'bleibt.txt'), 'eins', TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, 'wird-geaendert.txt'), 'eins', TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Sub' + PathDelim + 'geht.txt'), 'eins', TEncoding.UTF8);
  mScope := ScopeOver(TArray<string>.Create(FFolder), nil);
  mSources := TArray<IAtlasTraceSource>.Create(TAtlasTraceFiles.Create);
  mBefore := TAtlasTraceMonitor.Take(mScope, mSources, nil);
  Assert.AreEqual(Integer(3), Integer(Length(mBefore.Entries)), 'auch Unterordner');
  TFile.WriteAllText(TPath.Combine(FFolder, 'wird-geaendert.txt'), 'viel laenger als vorher', TEncoding.UTF8);
  TFile.Delete(TPath.Combine(FFolder, 'Sub' + PathDelim + 'geht.txt'));
  TFile.WriteAllText(TPath.Combine(FFolder, 'Sub' + PathDelim + 'neu.txt'), 'neu', TEncoding.UTF8);
  mAfter := TAtlasTraceMonitor.Take(mScope, mSources, nil);
  mChanges := TAtlasTraceMonitor.Compare(mBefore, mAfter, -1);
  Assert.AreEqual(Integer(3), Integer(Length(mChanges)));
  Assert.IsTrue(ExtractFileName(mChanges[0].Entry.Path) = 'geht.txt', 'gelöscht');
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Removed), Ord(mChanges[0].Kind));
  Assert.IsTrue(ExtractFileName(mChanges[1].Entry.Path) = 'neu.txt', 'neu');
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Added), Ord(mChanges[1].Kind));
  Assert.IsTrue(ExtractFileName(mChanges[2].Entry.Path) = 'wird-geaendert.txt', 'geändert (Größe)');
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Changed), Ord(mChanges[2].Kind));
end;

procedure TAtlasTraceMonitorTests.FilesSourceSkipsAllowedFolders;
var
  mScope: TAtlasTraceScope;
  mSnapshot: TAtlasTraceSnapshot;
begin
  ForceDirectories(TPath.Combine(FFolder, 'Win32' + PathDelim + 'Debug'));
  ForceDirectories(TPath.Combine(FFolder, 'src'));
  TFile.WriteAllText(TPath.Combine(FFolder, 'Win32' + PathDelim + 'Debug' + PathDelim + 'Tests.exe'), 'x',
    TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, 'src' + PathDelim + 'Demo.pas'), 'x', TEncoding.UTF8);
  mScope := ScopeOver(TArray<string>.Create(FFolder), TArray<string>.Create('*/Win32'));
  mSnapshot := TAtlasTraceMonitor.Take(mScope, TArray<IAtlasTraceSource>.Create(TAtlasTraceFiles.Create), nil);
  Assert.AreEqual(Integer(1), Integer(Length(mSnapshot.Entries)), 'der Ausgabeordner wird nicht gelesen');
  Assert.AreEqual('Demo.pas', ExtractFileName(mSnapshot.Entries[0].Path));
end;

procedure TAtlasTraceMonitorTests.FilesSourceRemovesFilesOnly;
var
  mSource: IAtlasTraceSource;
  mFile: string;
begin
  mSource := TAtlasTraceFiles.Create;
  mFile := TPath.Combine(FFolder, 'spur.txt');
  TFile.WriteAllText(mFile, 'x', TEncoding.UTF8);
  Assert.IsTrue(mSource.Handles(mFile));
  Assert.IsFalse(mSource.Handles('HKCU\Software\Demo'), 'die Registry gehört der anderen Quelle');
  Assert.IsFalse(mSource.Remove(KeyEntry(mFile, 'h')), 'ein Schlüssel ist keine Datei');
  Assert.IsTrue(FileExists(mFile));
  Assert.IsTrue(mSource.Remove(FileEntry(mFile, '1')));
  Assert.IsFalse(FileExists(mFile));
  Assert.IsFalse(mSource.Remove(FileEntry(mFile, '1')), 'es gibt sie nicht mehr');
end;

procedure TAtlasTraceMonitorTests.ViewOrdersRowsByStepAndPath;
var
  mSteps: TArray<TAtlasTraceStep>;
  mView: TAtlasTraceView;
begin
  SetLength(mSteps, 2);
  mSteps[0].Caption := 'Demo.TFirst';
  mSteps[0].FileName := '/p/Demo.pas';
  mSteps[0].Line := 12;
  mSteps[1].Caption := 'Demo.TSecond';
  mSteps[1].FileName := '/p/Demo.pas';
  mSteps[1].Line := 40;
  mView := TAtlasTraceReports.ViewOf(TArray<TAtlasTraceChange>.Create(
    Change(TAtlasTraceChangeKind.Added, KeyEntry('HKCU\Software\Demo\B', 'h'), 1),
    Change(TAtlasTraceChangeKind.Changed, FileEntry('/u/recent.json', '1|1'), 0),
    Change(TAtlasTraceChangeKind.Added, FileEntry('/u/out.csv', '1|1'), 0),
    Change(TAtlasTraceChangeKind.Removed, FileEntry('/u/gone.txt', '1|1'), -1)), mSteps, False, 0, Texts);
  Assert.AreEqual('Lauf je Fixture, 2 Fixtures', mView.Title);
  Assert.AreEqual(Integer(4), Integer(Length(mView.Rows)));
  Assert.AreEqual('Lauf', mView.Rows[0].Fixture, 'der Lauf als Ganzes zuerst');
  Assert.AreEqual('- /u/gone.txt (gelöscht)', mView.Rows[0].Text);
  Assert.IsFalse(mView.Rows[0].Removable);
  Assert.AreEqual('', mView.Rows[0].FileName, 'der Lauf hat keine Fixture zum Anspringen');
  Assert.AreEqual('Demo.TFirst', mView.Rows[1].Fixture);
  Assert.AreEqual('+ /u/out.csv (angelegt)', mView.Rows[1].Text);
  Assert.IsTrue(mView.Rows[1].Removable);
  Assert.AreEqual(Integer(12), mView.Rows[1].Line);
  Assert.AreEqual('~ /u/recent.json (geändert)', mView.Rows[2].Text);
  Assert.IsFalse(mView.Rows[2].Removable, 'geänderte Dateien bleiben');
  Assert.AreEqual('Demo.TSecond', mView.Rows[3].Fixture);
  Assert.AreEqual('+ HKCU\Software\Demo\B (angelegt, nicht gelöscht)', mView.Rows[3].Text);
  Assert.AreEqual(Integer(40), mView.Rows[3].Line);
  Assert.AreEqual(Integer(0), Integer(Length(mView.Notes)));
end;

procedure TAtlasTraceMonitorTests.ViewOfOneRunNamesTheRun;
var
  mView: TAtlasTraceView;
begin
  mView := TAtlasTraceReports.ViewOf(TArray<TAtlasTraceChange>.Create(
    Change(TAtlasTraceChangeKind.Added, FileEntry('/u/a.txt', '1'), -1)), nil, False, 0, Texts);
  Assert.AreEqual('ein Lauf', mView.Title);
  Assert.AreEqual('Lauf', mView.Rows[0].Fixture);
  Assert.AreEqual(Integer(-1), mView.Rows[0].Line);
  mView := TAtlasTraceReports.ViewOf(nil, nil, False, 0, Texts);
  Assert.AreEqual(Integer(0), Integer(Length(mView.Rows)), 'ohne Spuren keine Zeilen');
  Assert.AreEqual(Integer(1), Integer(Length(mView.Notes)));
  Assert.AreEqual('Keine Spuren', mView.Notes[0], 'ein Hinweis statt einer leeren Liste');
end;

procedure TAtlasTraceMonitorTests.ViewNamesTruncation;
var
  mView: TAtlasTraceView;
begin
  mView := TAtlasTraceReports.ViewOf(nil, nil, True, 200000, Texts);
  Assert.AreEqual(Integer(2), Integer(Length(mView.Notes)));
  Assert.AreEqual('abgeschnitten bei 200000 Einträgen', mView.Notes[1], 'nach dem Hinweis „Keine Spuren“');
end;

procedure TAtlasTraceMonitorTests.OnlyNewEntriesAreRemovable;
var
  mRemovable: TArray<TAtlasTraceEntry>;
begin
  mRemovable := TAtlasTraceReports.Removable(TArray<TAtlasTraceChange>.Create(
    Change(TAtlasTraceChangeKind.Added, FileEntry('/u/neu.txt', '1'), 0),
    Change(TAtlasTraceChangeKind.Changed, FileEntry('/u/alt.txt', '2'), 0),
    Change(TAtlasTraceChangeKind.Removed, FileEntry('/u/weg.txt', '3'), 0)));
  Assert.AreEqual(Integer(1), Integer(Length(mRemovable)));
  Assert.AreEqual('/u/neu.txt', mRemovable[0].Path);
end;

procedure TAtlasTraceMonitorTests.DeepestEntriesAreRemovedFirst;
var
  mRemovable: TArray<TAtlasTraceEntry>;
begin
  mRemovable := TAtlasTraceReports.Removable(TArray<TAtlasTraceChange>.Create(
    Change(TAtlasTraceChangeKind.Added, KeyEntry('HKCU\Software\Demo', 'h'), 0),
    Change(TAtlasTraceChangeKind.Added, KeyEntry('HKCU\Software\Demo\Profile\Test1', 'h'), 0),
    Change(TAtlasTraceChangeKind.Added, KeyEntry('HKCU\Software\Demo\Profile', 'h'), 0)));
  Assert.AreEqual('HKCU\Software\Demo\Profile\Test1', mRemovable[0].Path, 'Unterschlüssel vor ihrem Schlüssel');
  Assert.AreEqual('HKCU\Software\Demo\Profile', mRemovable[1].Path);
  Assert.AreEqual('HKCU\Software\Demo', mRemovable[2].Path);
end;

procedure TAtlasTraceMonitorTests.RemoveDeletesNewEntriesAndReportsFailures;
var
  mKeys, mFiles: TFakeSource;
  mKeysHold, mFilesHold: IAtlasTraceSource;
  mRemoval: TAtlasTraceRemoval;
begin
  mKeys := TFakeSource.Create('HK', nil, 'HKCU\Software\Demo\Locked');
  mKeysHold := mKeys;
  mFiles := TFakeSource.Create('/', nil, '');
  mFilesHold := mFiles;
  mRemoval := TAtlasTraceReports.Remove(TArray<TAtlasTraceChange>.Create(
    Change(TAtlasTraceChangeKind.Added, KeyEntry('HKCU\Software\Demo\Locked', 'h'), 0),
    Change(TAtlasTraceChangeKind.Added, KeyEntry('HKCU\Software\Demo', 'h'), 0),
    Change(TAtlasTraceChangeKind.Added, FileEntry('/u/neu.txt', '1'), 1),
    Change(TAtlasTraceChangeKind.Changed, FileEntry('/u/alt.txt', '2'), 1)),
    TArray<IAtlasTraceSource>.Create(mKeysHold, mFilesHold));
  Assert.AreEqual(Integer(2), Integer(Length(mRemoval.Removed)));
  Assert.AreEqual(Integer(1), Integer(Length(mRemoval.Failed)));
  Assert.AreEqual('HKCU\Software\Demo\Locked', mRemoval.Failed[0].Path);
  Assert.AreEqual(Integer(1), Integer(Length(mKeys.Removed)));
  Assert.AreEqual('HKCU\Software\Demo', mKeys.Removed[0]);
  Assert.AreEqual(Integer(1), Integer(Length(mFiles.Removed)));
  Assert.AreEqual('/u/neu.txt', mFiles.Removed[0], 'die geänderte Datei bleibt unberührt');
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasTraceReports.Remove(nil, nil).Removed)));
end;

procedure TAtlasTraceMonitorTests.WithoutDropsRemovedEntries;
var
  mChanges: TArray<TAtlasTraceChange>;
begin
  mChanges := TAtlasTraceReports.Without(TArray<TAtlasTraceChange>.Create(
    Change(TAtlasTraceChangeKind.Added, FileEntry('/u/neu.txt', '1'), 0),
    Change(TAtlasTraceChangeKind.Added, FileEntry('/u/bleibt.txt', '1'), 0),
    Change(TAtlasTraceChangeKind.Changed, FileEntry('/u/neu.txt', '2'), 0)),
    TArray<TAtlasTraceEntry>.Create(FileEntry('/U/NEU.TXT', '1')));
  Assert.AreEqual(Integer(2), Integer(Length(mChanges)));
  Assert.AreEqual('/u/bleibt.txt', mChanges[0].Entry.Path);
  Assert.AreEqual(Ord(TAtlasTraceChangeKind.Changed), Ord(mChanges[1].Kind), 'nur Neues fällt weg');
end;

procedure TAtlasTraceMonitorTests.TargetsAreOneStepPerFixture;
var
  mUnit: TDUnitXUnit;
  mSteps: TArray<TAtlasTraceStep>;
  mGroups: TArray<TArray<string>>;
begin
  mUnit := Scanned;
  TAtlasTraceTargets.Add(mUnit, '/p/Demo.Tests.pas', -1, mSteps, mGroups);
  Assert.AreEqual(Integer(2), Integer(Length(mSteps)), 'je Fixture ein Schritt');
  Assert.AreEqual(Integer(2), Integer(Length(mGroups)));
  Assert.AreEqual('Demo.Tests.TAlpha', mSteps[0].Caption);
  Assert.AreEqual('Demo.Tests.TBeta', mSteps[1].Caption);
  Assert.AreEqual('/p/Demo.Tests.pas', mSteps[1].FileName);
  Assert.AreEqual(mUnit.Fixtures[1].Line, mSteps[1].Line, 'Sprung zur Deklaration der Fixture');
  Assert.AreEqual('Demo.Tests.TAlpha', string.Join('|', mGroups[0]), 'Namen für --run');
  Assert.AreEqual('Demo.Tests.TBeta', string.Join('|', mGroups[1]));
end;

procedure TAtlasTraceMonitorTests.TargetsTakeASingleFixtureOnce;
var
  mSteps: TArray<TAtlasTraceStep>;
  mGroups: TArray<TArray<string>>;
begin
  TAtlasTraceTargets.Add(Scanned, '/p/Demo.Tests.pas', 1, mSteps, mGroups);
  TAtlasTraceTargets.Add(Scanned, '/p/Demo.Tests.pas', 1, mSteps, mGroups);
  Assert.AreEqual(Integer(1), Integer(Length(mSteps)), 'dieselbe Fixture nur einmal');
  Assert.AreEqual(Integer(1), Integer(Length(mGroups)));
  TAtlasTraceTargets.Add(Scanned, '/p/Demo.Tests.pas', 7, mSteps, mGroups);
  Assert.AreEqual(Integer(1), Integer(Length(mSteps)), 'ein ungültiger Index fügt nichts an');
  TAtlasTraceTargets.Add(Scanned, '/p/Demo.Tests.pas', -1, mSteps, mGroups);
  Assert.AreEqual(Integer(2), Integer(Length(mSteps)), 'alle Fixtures ohne die schon genannte');
  Assert.AreEqual('Demo.Tests.TAlpha', mSteps[1].Caption);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTraceScopesTests);
  TDUnitX.RegisterTestFixture(TAtlasTraceMonitorTests);

end.
