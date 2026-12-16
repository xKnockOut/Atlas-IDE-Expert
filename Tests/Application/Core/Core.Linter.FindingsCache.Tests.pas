unit Core.Linter.FindingsCache.Tests;

// Tests für den Befund-Cache von --check (#3957) über TLinterShell.Run wie Shell.Linter.Tests, auf einem kleinen
// Projekt mit .dproj (der Cache braucht den Index): Ein zweiter Lauf gibt dieselbe Ausgabe und übernimmt die
// Befunde aus dem Cache (nachgewiesen mit einem untergeschobenen Befund in der Cache-Datei);
// geänderte atlas.json, eine neue Formulardatei und eine geänderte Unit machen ihn ungültig; --no-findings-cache
// und check.cache = false lassen ihn liegen; --verify-findings-cache meldet die verfälschte Datei mit Exit-Code 1.
// Die Caches liegen wie in Shell.Linter.Tests neben dem Testprogramm (--index-cache), nie bei denen des Benutzers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterFindingsCacheTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>Exit-Code und Ausgabe des ersten Laufs von CheckAndTamper.</summary>
    FFirstExit: Integer;
    FFirstOutput: string;
    function Path(const AName: string): string;
    function CacheRoot: string;
    function Run(const AArgs: TArray<string>): Integer;
    function OutputText: string;
    /// <summary>Jüngste Datei unter CacheRoot, deren Name auf APattern passt; '' ohne.</summary>
    function NewestFile(const APattern: string): string;
    /// <summary>Jüngste Befund-Cache-Datei unter CacheRoot; '' ohne.</summary>
    function NewestCacheFile: string;
    /// <summary>Prüft den Ordner Sauber und schiebt danach dem Cache einen Befund "Aus dem Cache" unter.</summary>
    procedure CheckAndTamper;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SecondRunGivesSameOutput;
    [Test]
    procedure SecondRunTakesFindingsFromCache;
    [Test]
    procedure ChangedUnitIsCheckedAgain;
    [Test]
    procedure ChangedSettingsInvalidateCache;
    [Test]
    procedure NewFormFileInvalidatesCache;
    [Test]
    procedure SwitchBypassesCache;
    [Test]
    procedure SettingOffWritesNoCache;
    [Test]
    procedure VerifyReportsTamperedCache;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.ConditionalSymbols,
  Core.CommandLine,
  Core.Workspace.Listings,
  Shell.Linter;

const
  cCleanUnit = 'unit Gut;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  cProgram = 'program Lauf;'#13#10'uses'#13#10'  Gut in ''Gut.pas'';'#13#10'begin'#13#10'end.'#13#10;
  cDproj = '<?xml version="1.0" encoding="utf-8"?>'#13#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup>'#13#10'    <MainSource>Lauf.dpr</MainSource>'#13#10'  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '    <DCCReference Include="Gut.pas"/>'#13#10'  </ItemGroup>'#13#10'</Project>'#13#10;
  cFake = 'Aus dem Cache';
  cFakeFinding = '{"rule":"fake-rule","range":[0,0,0,4],"message":"' + cFake +
    '","severity":5,"confidence":2,"details":"","fixes":[],"related":[],"path":[]}';

{ TLinterFindingsCacheTests }

function TLinterFindingsCacheTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

function TLinterFindingsCacheTests.CacheRoot: string;
begin
  Result := TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache');
end;

function TLinterFindingsCacheTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.Run(TCommandLineOptions.Parse(['--check', Path('Sauber')] + AArgs + ['--output', FOutput,
    '--index-cache', CacheRoot]));
end;

function TLinterFindingsCacheTests.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

function TLinterFindingsCacheTests.NewestCacheFile: string;
begin
  Result := NewestFile('findings-*.atlasidx');
end;

function TLinterFindingsCacheTests.NewestFile(const APattern: string): string;
var
  mName: string;
  mNewest: TDateTime;
begin
  Result := '';
  mNewest := 0;
  if not TDirectory.Exists(CacheRoot) then
  begin
    Exit;
  end;
  for mName in TDirectory.GetFiles(CacheRoot, APattern, TSearchOption.soAllDirectories) do
  begin
    if TFile.GetLastWriteTimeUtc(mName) >= mNewest then
    begin
      mNewest := TFile.GetLastWriteTimeUtc(mName);
      Result := mName;
    end;
  end;
end;

procedure TLinterFindingsCacheTests.CheckAndTamper;
var
  mFile, mText: string;
begin
  FFirstExit := Run([]);
  FFirstOutput := OutputText;
  Assert.AreEqual(0, FFirstExit, 'Das Projekt ist sauber: ' + FFirstOutput);
  mFile := NewestCacheFile;
  Assert.IsTrue(mFile <> '', 'Der erste Lauf schreibt den Befund-Cache');
  mText := TFile.ReadAllText(mFile, TEncoding.UTF8);
  Assert.Contains(mText, 'gut.pas');
  // Vor die Befunde jeder Datei, ob die Liste leer ist oder nicht.
  mText := StringReplace(mText, '"findings":[]', '"findings":[' + cFakeFinding + ']', [rfReplaceAll]);
  mText := StringReplace(mText, '"findings":[{"rule":"', '"findings":[' + cFakeFinding + ',{"rule":"', [rfReplaceAll]);
  Assert.Contains(mText, cFake);
  TFile.WriteAllText(mFile, mText, TEncoding.UTF8);
end;

procedure TLinterFindingsCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-FindingsCache-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(Path('Sauber'));
  FOutput := TPath.Combine(FFolder, 'ergebnis.txt');
  TFile.WriteAllText(Path('Sauber/Gut.pas'), cCleanUnit);
  TFile.WriteAllText(Path('Sauber/Lauf.dpr'), cProgram);
  TFile.WriteAllText(Path('Sauber/Lauf.dproj'), cDproj);
end;

procedure TLinterFindingsCacheTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  // Wie Shell.Linter.Tests: Der Lauf merkt sich Ordner in den Encoding-Vorgaben, Listen und bedingten Symbolen.
  TFileEncodingDefaults.Clear;
  TSharedUnitListings.Clear;
  TProjectConditionals.Forget;
  FFolder := '';
  FOutput := '';
end;

procedure TLinterFindingsCacheTests.SecondRunGivesSameOutput;
var
  mExit: Integer;
  mOutput: string;
begin
  mExit := Run([]);
  mOutput := OutputText;
  Assert.IsTrue(NewestCacheFile <> '', 'Der erste Lauf schreibt den Befund-Cache');
  Assert.AreEqual(mExit, Run([]));
  Assert.AreEqual(mOutput, OutputText, 'zeichengleich zum ersten Lauf');
end;

procedure TLinterFindingsCacheTests.SecondRunTakesFindingsFromCache;
begin
  CheckAndTamper;
  Assert.AreEqual(1, Run([]), 'Der untergeschobene Fehler kommt aus dem Cache');
  Assert.Contains(OutputText, cFake);
end;

procedure TLinterFindingsCacheTests.ChangedUnitIsCheckedAgain;
begin
  CheckAndTamper;
  TFile.WriteAllText(Path('Sauber/Gut.pas'), cCleanUnit + '// geaendert'#13#10);
  Run([]);
  Assert.DoesNotContain(OutputText, cFake);
end;

procedure TLinterFindingsCacheTests.ChangedSettingsInvalidateCache;
begin
  TFile.WriteAllText(Path('Sauber/atlas.json'), '{}');
  CheckAndTamper;
  TFile.WriteAllText(Path('Sauber/atlas.json'), '{ }');
  Run([]);
  Assert.DoesNotContain(OutputText, cFake);
end;

procedure TLinterFindingsCacheTests.NewFormFileInvalidatesCache;
begin
  CheckAndTamper;
  TFile.WriteAllText(Path('Sauber/Gut.dfm'), 'object Form1: TForm1'#13#10'end'#13#10);
  Run([]);
  Assert.DoesNotContain(OutputText, cFake);
end;

procedure TLinterFindingsCacheTests.SwitchBypassesCache;
begin
  CheckAndTamper;
  Assert.AreEqual(FFirstExit, Run(['--no-findings-cache']));
  Assert.AreEqual(FFirstOutput, OutputText);
end;

procedure TLinterFindingsCacheTests.SettingOffWritesNoCache;
var
  mIndexFile: string;
begin
  TFile.WriteAllText(Path('Sauber/atlas.json'), '{"check": {"cache": false}}');
  Run([]);
  Run([]);
  // Der Index-Cache des Projekts ist der jüngste; das Aufräumen kann ältere Caches anderer Tests entfernen.
  mIndexFile := NewestFile('index-*.atlasidx');
  Assert.IsTrue(mIndexFile <> '', 'Der Lauf schreibt den Index-Cache');
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(ExtractFileDir(mIndexFile), 'findings-*.atlasidx'))),
    'kein Befund-Cache neben dem Index-Cache');
end;

procedure TLinterFindingsCacheTests.VerifyReportsTamperedCache;
begin
  CheckAndTamper;
  Assert.AreEqual(1, Run(['--verify-findings-cache=5']), 'Abweichung in der Stichprobe');
  Assert.DoesNotContain(OutputText, cFake, 'Der Lauf nimmt die neu geprüften Befunde');
  Assert.AreEqual(FFirstExit, Run([]), 'Die Stichprobe hat den Cache berichtigt');
  Assert.AreEqual(FFirstOutput, OutputText);
end;

end.
