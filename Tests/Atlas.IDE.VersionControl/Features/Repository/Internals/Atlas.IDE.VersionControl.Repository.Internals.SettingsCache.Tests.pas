/// <summary>Tests des Zwischenspeichers für settings.json und .atlas der Versionsverwaltung.</summary>
unit Atlas.IDE.VersionControl.Repository.Internals.SettingsCache.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.Repository.Internals.SettingsCache;

type
  /// <summary>Neu gelesen wird bei anderem Zeitstempel und nach Forget, sonst gilt das Gemerkte.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasVcsSettingsCacheTests = class
  private
    FFolder: string;
    /// <summary>Ordner mit der .atlas.</summary>
    FTeamFolder: string;
    FCache: TAtlasVcsSettingsCache;
    /// <summary>Schreibt AText in AFileName im Testordner mit dem Zeitstempel ADay (Tag im Januar 2026).</summary>
    procedure Put(const AFileName, AText: string; ADay: Word);
    /// <summary>Schreibt die Einstellungsdatei mit dem Zeitlimit ASeconds.</summary>
    procedure PutTimeout(ASeconds: Integer; ADay: Word);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Datei gelten die Vorgaben; kommt sie, gelten ihre Werte, geht sie, wieder die Vorgaben.</summary>
    [Test]
    procedure MissingFileGivesDefaults;
    /// <summary>Gleicher Zeitstempel: gemerkte Werte; anderer: neue.</summary>
    [Test]
    procedure RereadsOnlyChangedFile;
    /// <summary>Forget liest auch bei gleichem Zeitstempel neu.</summary>
    [Test]
    procedure ForgetRereadsUnchangedFile;
    /// <summary>Der eingetragene Pfad zu git gilt nach dem Lesen ohne Neustart.</summary>
    [Test]
    procedure ToolPathIsConfigured;
    /// <summary>Die .atlas gilt nur mit TeamFileOn und nur für einen Ordner.</summary>
    [Test]
    procedure TeamFileOnlyWhenWanted;
    /// <summary>Eine ungültige .atlas liefert einen leeren Abschnitt, die berichtigte ihre Werte.</summary>
    [Test]
    procedure InvalidTeamFileIsEmpty;
    /// <summary>Auch die .atlas gilt bei gleichem Zeitstempel weiter, bis Forget kommt.</summary>
    [Test]
    procedure ForgetRereadsUnchangedTeamFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.TempFolder,
  Atlas.IDE.VersionControl.Repository.Internals.Settings,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools;

const
  cSettings = 'settings.json';
  cTeam = 'Kasse\.atlas';

{ TAtlasVcsSettingsCacheTests }

procedure TAtlasVcsSettingsCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-vcscache-' + TGUID.NewGuid.ToString.Substring(1, 8));
  FTeamFolder := TPath.Combine(FFolder, 'Kasse');
  TDirectory.CreateDirectory(FTeamFolder);
  FCache := TAtlasVcsSettingsCache.Create(
    function: string
    begin
      Result := TPath.Combine(FFolder, cSettings);
    end);
end;

procedure TAtlasVcsSettingsCacheTests.TearDown;
begin
  FreeAndNil(FCache);
  TAtlasVcsTools.Configure(TAtlasVcsKind.Git, '');
  TAtlasVcsTools.Configure(TAtlasVcsKind.Svn, '');
  TTestTempFolder.Remove(FFolder);
  FTeamFolder := '';
end;

procedure TAtlasVcsSettingsCacheTests.Put(const AFileName, AText: string; ADay: Word);
var
  mFile: string;
begin
  mFile := FFolder + PathDelim + AFileName;
  TFile.WriteAllText(mFile, AText, TEncoding.UTF8);
  TFile.SetLastWriteTime(mFile, EncodeDate(2026, 1, ADay));
end;

procedure TAtlasVcsSettingsCacheTests.PutTimeout(ASeconds: Integer; ADay: Word);
begin
  Put(cSettings, Format('{"vcs": {"timeoutSeconds": %d}}', [ASeconds]), ADay);
end;

procedure TAtlasVcsSettingsCacheTests.MissingFileGivesDefaults;
begin
  Assert.AreEqual(TAtlasVcsPluginSettings.Default.TimeoutMs, FCache.Current.TimeoutMs);
  PutTimeout(42, 1);
  Assert.AreEqual(Cardinal(42000), FCache.Current.TimeoutMs);
  TFile.Delete(TPath.Combine(FFolder, cSettings));
  Assert.AreEqual(TAtlasVcsPluginSettings.Default.TimeoutMs, FCache.Current.TimeoutMs);
end;

procedure TAtlasVcsSettingsCacheTests.RereadsOnlyChangedFile;
begin
  PutTimeout(42, 1);
  Assert.AreEqual(Cardinal(42000), FCache.Current.TimeoutMs);
  PutTimeout(43, 1);
  Assert.AreEqual(Cardinal(42000), FCache.Current.TimeoutMs, 'gleicher Zeitstempel');
  PutTimeout(44, 2);
  Assert.AreEqual(Cardinal(44000), FCache.Current.TimeoutMs, 'anderer Zeitstempel');
end;

procedure TAtlasVcsSettingsCacheTests.ForgetRereadsUnchangedFile;
begin
  PutTimeout(42, 1);
  Assert.AreEqual(Cardinal(42000), FCache.Current.TimeoutMs);
  PutTimeout(43, 1);
  FCache.Forget;
  Assert.AreEqual(Cardinal(43000), FCache.Current.TimeoutMs);
end;

procedure TAtlasVcsSettingsCacheTests.ToolPathIsConfigured;
begin
  Put(cSettings, '{"vcs": {"git": {"path": "X:/eigenes/git.exe"}}}', 1);
  FCache.Current;
  Assert.AreEqual('X:/eigenes/git.exe', TAtlasVcsTools.Configured(TAtlasVcsKind.Git));
end;

procedure TAtlasVcsSettingsCacheTests.TeamFileOnlyWhenWanted;
begin
  // TAtlasTeamFile setzt Pfade mit „\“ zusammen: nur unter Windows eine echte Datei.
  if PathDelim <> '\' then
  begin
    Exit;
  end;
  Put(cTeam, '{"version": 1, "vcs": {"provider": "svn"}}', 1);
  Assert.AreEqual('', FCache.TeamOf(FTeamFolder).Provider, 'ausgeschaltet');
  FCache.TeamFileOn := True;
  Assert.AreEqual('svn', FCache.TeamOf(FTeamFolder).Provider);
  Assert.AreEqual('', FCache.TeamOf('').Provider, 'ohne Ordner');
end;

procedure TAtlasVcsSettingsCacheTests.InvalidTeamFileIsEmpty;
begin
  // TAtlasTeamFile setzt Pfade mit „\“ zusammen: nur unter Windows eine echte Datei.
  if PathDelim <> '\' then
  begin
    Exit;
  end;
  FCache.TeamFileOn := True;
  Put(cTeam, '{"version": 1, "vcs": ', 1);
  Assert.AreEqual('', FCache.TeamOf(FTeamFolder).Provider);
  Put(cTeam, '{"version": 1, "vcs": {"provider": "git"}}', 2);
  Assert.AreEqual('git', FCache.TeamOf(FTeamFolder).Provider);
end;

procedure TAtlasVcsSettingsCacheTests.ForgetRereadsUnchangedTeamFile;
begin
  // TAtlasTeamFile setzt Pfade mit „\“ zusammen: nur unter Windows eine echte Datei.
  if PathDelim <> '\' then
  begin
    Exit;
  end;
  FCache.TeamFileOn := True;
  Put(cTeam, '{"version": 1, "vcs": {"mainBranch": "develop"}}', 1);
  Assert.AreEqual('develop', FCache.TeamOf(FTeamFolder).MainBranch);
  Put(cTeam, '{"version": 1, "vcs": {"mainBranch": "main"}}', 1);
  Assert.AreEqual('develop', FCache.TeamOf(FTeamFolder).MainBranch, 'gleicher Zeitstempel');
  FCache.Forget;
  Assert.AreEqual('main', FCache.TeamOf(FTeamFolder).MainBranch);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsSettingsCacheTests);

end.
