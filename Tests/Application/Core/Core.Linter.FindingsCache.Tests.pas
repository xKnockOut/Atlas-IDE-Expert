unit Core.Linter.FindingsCache.Tests;

// Tests für den Befund-Cache von --check (#3957) über TLinterShell.Run wie Shell.Linter.Tests, auf einem kleinen
// Projekt mit .dproj (der Cache braucht den Index): Ein zweiter Lauf gibt dieselbe Ausgabe und übernimmt die
// Befunde aus dem Cache (nachgewiesen mit einem untergeschobenen Befund in der Cache-Datei);
// geänderte atlas.json, eine neue Formulardatei und eine geänderte Unit machen ihn ungültig; --no-findings-cache
// und check.cache = false lassen ihn liegen; --verify-findings-cache meldet die verfälschte Datei mit Exit-Code 1.
// Die Caches liegen wie in Shell.Linter.Tests neben dem Testprogramm (--index-cache), nie bei denen des Benutzers.
// Teil 2 mit Basis ← Mitte (interface-uses) und Fremd: Eine Änderung nur im implementation-Teil von Basis prüft nur
// Basis neu, eine im interface-Teil auch Mitte; projektweite Regeln rechnen trotzdem neu (ein untergeschobener
// Befund von unused-public-member verschwindet), und eine Unit mit Unterdrückung prüft der Lauf dann ganz.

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
    /// <summary>Wie CheckAndTamper mit dem Befund AFinding (JSON) für jede Datei.</summary>
    procedure CheckAndTamperWith(const AFinding: string);
    /// <summary>Legt Basis, Mitte (verwendet Basis im interface) und Fremd im Ordner Sauber an, alle im Projekt.
    /// </summary>
    procedure AddHullUnits;
    /// <summary>Namen der Dateien (ohne Endung, sortiert, mit Komma), in deren Ausgabezeilen AText steht.</summary>
    function UnitsWith(const AText: string): string;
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
    [Test]
    procedure ImplementationChangeChecksOnlyThatUnit;
    [Test]
    procedure InterfaceChangeChecksDependentUnits;
    [Test]
    procedure UnchangedProjectKeepsProjectFindings;
    [Test]
    procedure ProjectRulesRunAfterAnyChange;
    [Test]
    procedure UnitWithSuppressionIsCheckedWhole;
    /// <summary>Mit sbom.vulnerabilities (#3616) hängt der Befund am Programm vom Netz ab: Lauf.dpr kommt nie aus dem
    /// Cache, die Units weiter schon.</summary>
    [Test]
    procedure ProgramIsCheckedAgainWhileComparingComponents;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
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
  cHullProgram = 'program Lauf;'#13#10'uses'#13#10'  Gut in ''Gut.pas'','#13#10'  Basis in ''Basis.pas'','#13#10 +
    '  Mitte in ''Mitte.pas'','#13#10'  Fremd in ''Fremd.pas'';'#13#10'begin'#13#10'  Go;'#13#10'end.'#13#10;
  cBasis = 'unit Basis;'#13#10'interface'#13#10'procedure Run;'#13#10'implementation'#13#10'procedure Run;'#13#10 +
    'begin'#13#10'  Writeln(1);'#13#10'end;'#13#10'end.'#13#10;
  cMitte = 'unit Mitte;'#13#10'interface'#13#10'uses'#13#10'  Basis;'#13#10'procedure Go;'#13#10'implementation' +
    #13#10'procedure Go;'#13#10'begin'#13#10'  Run;'#13#10'end;'#13#10'end.'#13#10;
  cFremd = 'unit Fremd;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  cFake = 'Aus dem Cache';
  cFakeFinding = '{"rule":"fake-rule","range":[0,0,0,4],"message":"' + cFake +
    '","severity":5,"confidence":2,"details":"","fixes":[],"related":[],"path":[]}';
  /// <summary>Untergeschobener Befund einer projektweiten Regel (Rules.Scopes).</summary>
  cFakeProjectFinding = '{"rule":"unused-public-member","range":[0,0,0,4],"message":"' + cFake +
    '","severity":4,"confidence":2,"details":"","fixes":[],"related":[],"path":[]}';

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
begin
  CheckAndTamperWith(cFakeFinding);
end;

procedure TLinterFindingsCacheTests.CheckAndTamperWith(const AFinding: string);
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
  mText := StringReplace(mText, '"findings":[]', '"findings":[' + AFinding + ']', [rfReplaceAll]);
  mText := StringReplace(mText, '"findings":[{"rule":"', '"findings":[' + AFinding + ',{"rule":"', [rfReplaceAll]);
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
  // Lauf.dpr sieht von Gut nur den interface-Teil, der gleich blieb: Sein Eintrag gilt weiter (Teil 2).
  Assert.AreEqual('', UnitsWith(cFake));
  Assert.Contains(OutputText, 'Lauf.dpr(1,1): error fake-rule');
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

procedure TLinterFindingsCacheTests.AddHullUnits;
begin
  TFile.WriteAllText(Path('Sauber/Basis.pas'), cBasis);
  TFile.WriteAllText(Path('Sauber/Mitte.pas'), cMitte);
  TFile.WriteAllText(Path('Sauber/Fremd.pas'), cFremd);
  TFile.WriteAllText(Path('Sauber/Lauf.dpr'), cHullProgram);
  TFile.WriteAllText(Path('Sauber/Lauf.dproj'), StringReplace(cDproj, '<DCCReference Include="Gut.pas"/>',
    '<DCCReference Include="Gut.pas"/><DCCReference Include="Basis.pas"/><DCCReference Include="Mitte.pas"/>' +
    '<DCCReference Include="Fremd.pas"/>', []));
end;

function TLinterFindingsCacheTests.UnitsWith(const AText: string): string;
var
  mLines, mNames: TStringList;
  mLine, mName: string;
begin
  mLines := TStringList.Create;
  mNames := TStringList.Create;
  try
    mNames.Sorted := True;
    mNames.Duplicates := dupIgnore;
    mLines.Text := OutputText;
    for mLine in mLines do
    begin
      for mName in TArray<string>.Create('Basis', 'Fremd', 'Gut', 'Mitte') do
      begin
        if (Pos(AText, mLine) > 0) and (Pos(mName + '.pas', mLine) > 0) then
        begin
          mNames.Add(mName);
        end;
      end;
    end;
    mNames.Delimiter := ',';
    mNames.StrictDelimiter := True;
    Result := mNames.DelimitedText;
  finally
    mNames.Free;
    mLines.Free;
  end;
end;

procedure TLinterFindingsCacheTests.ImplementationChangeChecksOnlyThatUnit;
begin
  AddHullUnits;
  CheckAndTamper;
  TFile.WriteAllText(Path('Sauber/Basis.pas'), StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('Fremd,Gut,Mitte', UnitsWith(cFake), 'nur Basis neu geprüft');
end;

procedure TLinterFindingsCacheTests.InterfaceChangeChecksDependentUnits;
begin
  AddHullUnits;
  CheckAndTamper;
  TFile.WriteAllText(Path('Sauber/Basis.pas'), StringReplace(cBasis, 'procedure Run;'#13#10'implementation',
    'procedure Run;'#13#10'procedure Halt2;'#13#10'implementation', []));
  Run([]);
  Assert.AreEqual('Fremd,Gut', UnitsWith(cFake), 'Basis und Mitte (verwendet Basis) neu geprüft');
end;

procedure TLinterFindingsCacheTests.UnchangedProjectKeepsProjectFindings;
begin
  AddHullUnits;
  CheckAndTamperWith(cFakeProjectFinding);
  Run([]);
  Assert.AreEqual('Basis,Fremd,Gut,Mitte', UnitsWith(cFake), 'ohne Änderung kommt alles aus dem Cache');
end;

procedure TLinterFindingsCacheTests.ProjectRulesRunAfterAnyChange;
begin
  AddHullUnits;
  CheckAndTamperWith(cFakeProjectFinding);
  TFile.WriteAllText(Path('Sauber/Basis.pas'), StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('', UnitsWith(cFake), 'projektweite Regeln rechnen für jede Unit neu');
end;

procedure TLinterFindingsCacheTests.UnitWithSuppressionIsCheckedWhole;
begin
  AddHullUnits;
  TFile.WriteAllText(Path('Sauber/Fremd.pas'), StringReplace(cFremd, 'implementation',
    'implementation'#13#10'// lsp-ignore: empty-except', []));
  CheckAndTamper;
  TFile.WriteAllText(Path('Sauber/Basis.pas'), StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('Gut,Mitte', UnitsWith(cFake), 'Fremd mit Unterdrückung ganz neu geprüft');
end;

procedure TLinterFindingsCacheTests.ProgramIsCheckedAgainWhileComparingComponents;
begin
  TFile.WriteAllText(Path('Sauber/atlas.json'), '{"sbom": {"vulnerabilities": "osv"}}');
  CheckAndTamper;
  Run([]);
  Assert.AreEqual('Gut', UnitsWith(cFake), 'Units kommen weiter aus dem Cache');
  Assert.DoesNotContain(OutputText, 'Lauf.dpr(1,1): error fake-rule');
end;

end.
