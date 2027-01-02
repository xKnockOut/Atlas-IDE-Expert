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
// Teil 4: Ändern sich nur Rümpfe, gelten die Befunde projektweiter Regeln weiter, die keine fremden Rümpfe lesen
// (deprecated-symbol), außer sie zeigen auf Stellen in anderen Units; nach einer Änderung an Deklarationen rechnen
// auch sie neu. --timings nennt, was der Cache gebracht hat. Die Leckregeln lesen, ob eine gerufene Routine ihren
// Parameter freigibt; das steht in deren Rumpf und zählt zu den Deklarationen.
// TLinterFindingsCacheTargetTests: Was der Cache ausgibt, gleicht immer dem Lauf ohne ihn, auch wenn .dproj und Ordner
// denselben Stammordner haben, die Projektdatei über dem Ziel liegt oder eine Regel in Units sucht, die die geprüfte
// nicht verwendet.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Läufe von --check über einen Testordner mit eigener Ausgabedatei.</summary>
  TFindingsCacheRuns = class
  protected
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: CreateFolder lenkt es um, damit die globale settings.json des Benutzers nicht
    /// gilt.</summary>
    FAppData: string;
    /// <summary>Legt den Testordner an und lenkt APPDATA dorthin um.</summary>
    procedure CreateFolder;
    /// <summary>Setzt APPDATA zurück, löscht den Testordner und was die Läufe sich gemerkt haben.</summary>
    procedure RemoveFolder;
    function Path(const AName: string): string;
    function CacheRoot: string;
    /// <summary>Prüft ATarget (relativ zum Testordner) mit AArgs; Exit-Code.</summary>
    function RunOn(const ATarget: string; const AArgs: TArray<string>): Integer;
    function OutputText: string;
    /// <summary>Ändert die Datei AName auf AText mit späterem Zeitstempel: Der Index-Cache vergleicht nur ihn, und
    /// FileAge kennt unter Linux nur ganze Sekunden.</summary>
    procedure Change(const AName, AText: string);
    /// <summary>Jüngste Datei unter CacheRoot, deren Name auf APattern passt; '' ohne.</summary>
    function NewestFile(const APattern: string): string;
    /// <summary>Jüngste Befund-Cache-Datei unter CacheRoot; '' ohne.</summary>
    function NewestCacheFile: string;
  end;

  [TestFixture]
  TLinterFindingsCacheTests = class(TFindingsCacheRuns)
  private
    /// <summary>Exit-Code und Ausgabe des ersten Laufs von CheckAndTamper.</summary>
    FFirstExit: Integer;
    FFirstOutput: string;
    function Run(const AArgs: TArray<string>): Integer;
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
    [Test]
    procedure BodyChangeKeepsDeclarationRules;
    [Test]
    procedure DeclarationChangeRunsDeclarationRules;
    /// <summary>Eine übersetzte Unit ohne Quelltext im Suchpfad ist neu: Regeln wie uses-unit-not-found rechnen in
    /// allen Units neu.</summary>
    [Test]
    procedure CompiledUnitRunsDeclarationRules;
    [Test]
    procedure BodyChangeRechecksPlacesInOtherUnits;
    [Test]
    procedure TimingsCountCacheResults;
    /// <summary>Gibt eine Routine von Basis ihren Parameter nicht mehr frei, meldet der nächste Lauf das Leck in Mitte,
    /// obwohl sich nur ein Rumpf geändert hat.</summary>
    [Test]
    procedure BodyThatStopsFreeingReportsLeakInCaller;
    /// <summary>Die Stichprobe vergleicht Units mit Unterdrückungen nach einer Projektänderung nicht: Der Lauf hätte
    /// sie ohnehin ganz geprüft.</summary>
    [Test]
    procedure VerifySkipsSuppressionsAfterChange;
  end;

  [TestFixture]
  TLinterFindingsCacheTargetTests = class(TFindingsCacheRuns)
  private
    /// <summary>Ausgabe der Prüfung von ATarget wie in einem neuen Prozess: ohne gemerkte Verzeichnislisten und
    /// Projekte.</summary>
    function Check(const ATarget: string; const AArgs: TArray<string>): string;
    /// <summary>Zeile zum Befund-Cache aus --timings nach der Prüfung von ATarget.</summary>
    function CacheLine(const ATarget: string): string;
    /// <summary>Legt AName an.</summary>
    procedure Put(const AName, AText: string);
    /// <summary>Vergleicht den Lauf mit Cache mit dem ohne.</summary>
    procedure AssertSameAsFresh(const ATarget: string);
    /// <summary>Projekt P/App.dproj mit einer Unit, die nur mit seinem Symbol KUNDE fehlerfrei ist.</summary>
    procedure AddCustomerProject;
    /// <summary>Unit2 verwendet die veraltete Routine Alt aus Unit1, beide in AFolder; Programm und AProject daneben
    /// bzw. darüber mit den Einstellungen ASettings.</summary>
    procedure AddDeprecatedProject(const AFolder, ASettings: string);
    /// <summary>Programm App im Ordner AProgram, dessen Unit1 die Unit Foo der Bibliothek ALibrary verwendet; die exe
    /// entsteht in Aus. MIT ist nicht erlaubt.</summary>
    procedure AddLibraryUser(const AProgram, ALibrary: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die .dproj prüft mit ihren Defines, der Ordner ohne; beide haben denselben Stammordner.</summary>
    [Test]
    procedure FolderAfterProjectChecksWithoutItsDefines;
    [Test]
    procedure ProjectAfterFolderChecksWithItsDefines;
    /// <summary>Zwei Läufe über dasselbe Ziel übernehmen weiter alles.</summary>
    [Test]
    procedure SameTargetStillHits;
    /// <summary>Die Projektdatei über dem Ziel („project“ in atlas.json) gehört zum Laufschlüssel.</summary>
    [Test]
    procedure ProjectFileAboveTargetInvalidatesCache;
    /// <summary>implicit-package-import liest die uses-Listen fremder implementation-Teile.</summary>
    [Test]
    procedure ImplementationUsesReachImplicitPackageImport;
    /// <summary>Vorfahren sucht TAncestry im ganzen Index, nicht nur in der uses-Hülle.</summary>
    [Test]
    procedure SameNamedClassElsewhereRechecksAncestry;
    /// <summary>Der Lauf entfernt Einträge gelöschter Dateien, die übrigen bleiben.</summary>
    [Test]
    procedure DeletedFilesLeaveTheCache;
    /// <summary>Eine geänderte Lizenzdatei einer Bibliothek rechnet sbom-component-incomplete und license-not-allowed
    /// neu, auch wenn die Bibliothek über dem Ziel liegt.</summary>
    [Test]
    procedure ChangedLicenseFileRechecksLibraries;
    /// <summary>Auch die Bibliothek eines Programms im geprüften Ordner, zu dem kein Arbeitsbereich gehört, zählt zum
    /// Stand (#4338).</summary>
    [Test]
    procedure ChangedLicenseOfOtherProgramRechecksLibraries;
    /// <summary>Die Map-Datei neben der exe sagt, welche Units gelinkt sind: Eine andere prüft neu (#4338).</summary>
    [Test]
    procedure ChangedMapFileRechecksLibraries;
    /// <summary>Die Prüfung einer einzelnen Datei, eines Unterordners oder mit anderem Profil lässt den Cache des
    /// Projekts stehen, und jede hat danach ihren eigenen.</summary>
    [Test]
    procedure OtherTargetsKeepProjectCache;
    /// <summary>Neue Zeitstempel bei gleichem Inhalt (git checkout) übernehmen alles, auch Units mit Formular- und
    /// Include-Datei.</summary>
    [Test]
    procedure SameContentWithNewTimeStillHits;
    /// <summary>Eine geänderte Include-Datei gleicher Länge prüft ihre Unit neu.</summary>
    [Test]
    procedure ChangedIncludeIsCheckedAgain;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  Atlas.Tests.Files,
  Rules.Internals.DuplicateCatalog,
  Atlas.Common.Projects.ConditionalSymbols,
  Core.CommandLine,
  Core.VersionControl.TestSupport,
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
  /// <summary>Basis, deren Routine Nimm den übergebenen Parameter freigibt.</summary>
  cFreeingBasis = 'unit Basis;'#13#10'interface'#13#10'type'#13#10'  TDing = class'#13#10'  end;'#13#10 +
    'procedure Nimm(ADing: TDing);'#13#10'implementation'#13#10'procedure Nimm(ADing: TDing);'#13#10'begin'#13#10 +
    '  ADing.Free;'#13#10'end;'#13#10'end.'#13#10;
  /// <summary>Mitte, die ein neues Objekt nur an Nimm übergibt.</summary>
  cPassingMitte = 'unit Mitte;'#13#10'interface'#13#10'procedure Go;'#13#10'implementation'#13#10'uses'#13#10 +
    '  Basis;'#13#10'procedure Go;'#13#10'var'#13#10'  L: TDing;'#13#10'begin'#13#10'  L := TDing.Create;'#13#10 +
    '  Nimm(L);'#13#10'end;'#13#10'end.'#13#10;
  /// <summary>Basis, die Fremd im implementation-Teil verwendet, aber nichts daraus ruft.</summary>
  cUsingBasis = 'unit Basis;'#13#10'interface'#13#10'procedure Run;'#13#10'implementation'#13#10'uses'#13#10 +
    '  Fremd;'#13#10'procedure Run;'#13#10'begin'#13#10'  Inc(ExitCode);'#13#10'end;'#13#10'end.'#13#10;
  /// <summary>Fremd mit einer öffentlichen Routine, deren Hinweis unterdrückt ist.</summary>
  cSuppressedFremd = 'unit Fremd;'#13#10'interface'#13#10'// lsp-ignore: unused-public-member'#13#10 +
    'procedure Alt;'#13#10'implementation'#13#10'procedure Alt;'#13#10'begin'#13#10'  Inc(ExitCode);'#13#10 +
    'end;'#13#10'end.'#13#10;
  cFremd = 'unit Fremd;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  cFake = 'Aus dem Cache';
  cFakeFinding = '{"rule":"fake-rule","range":[0,0,0,4],"message":"' + cFake +
    '","severity":5,"confidence":2,"details":"","fixes":[],"related":[],"path":[]}';
  /// <summary>Untergeschobener Befund einer projektweiten Regel (Rules.Internals.Scopes).</summary>
  cFakeProjectFinding = '{"rule":"unused-public-member","range":[0,0,0,4],"message":"' + cFake +
    '","severity":4,"confidence":2,"details":"","fixes":[],"related":[],"path":[]}';
  /// <summary>Untergeschobener Befund einer projektweiten Regel, die keine fremden Rümpfe liest; %s: weitere
  /// Stellen.</summary>
  cFakeDeclarationFinding = '{"rule":"deprecated-symbol","range":[0,0,0,4],"message":"' + cFake +
    '","severity":4,"confidence":2,"details":"","fixes":[],"related":[%s],"path":[]}';

{ TFindingsCacheRuns }

procedure TFindingsCacheRuns.CreateFolder;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-FindingsCache-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(FFolder);
  FOutput := TPath.Combine(FFolder, 'ergebnis.txt');
  FAppData := RedirectAppData(TPath.Combine(FFolder, 'appdata'));
end;

procedure TFindingsCacheRuns.RemoveFolder;
begin
  RedirectAppData(FAppData);
  FAppData := '';
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  // Wie Shell.Linter.Tests: Der Lauf merkt sich Ordner in Listen und bedingten Symbolen.
  TSharedUnitListings.Clear;
  TProjectConditionals.Forget;
  TDuplicateBodyCatalog.Shared.Clear;
  FFolder := '';
  FOutput := '';
end;

function TFindingsCacheRuns.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, StringReplace(AName, '/', PathDelim, [rfReplaceAll]));
end;

function TFindingsCacheRuns.CacheRoot: string;
begin
  Result := TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache');
end;

function TFindingsCacheRuns.RunOn(const ATarget: string; const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterShell.Run(TCommandLineOptions.Parse(['--check', Path(ATarget)] + AArgs + ['--output', FOutput,
    '--index-cache', CacheRoot]));
end;

function TFindingsCacheRuns.OutputText: string;
begin
  Result := TTestData.TextOrEmpty(FOutput);
end;

procedure TFindingsCacheRuns.Change(const AName, AText: string);
begin
  TFile.WriteAllText(Path(AName), AText);
  TFile.SetLastWriteTime(Path(AName), IncSecond(TFile.GetLastWriteTime(Path(AName)), 2));
end;

function TFindingsCacheRuns.NewestCacheFile: string;
begin
  Result := NewestFile('findings-*.atlasidx');
end;

function TFindingsCacheRuns.NewestFile(const APattern: string): string;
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

{ TLinterFindingsCacheTests }

function TLinterFindingsCacheTests.Run(const AArgs: TArray<string>): Integer;
begin
  Result := RunOn('Sauber', AArgs);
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
  Assert.Contains(mText, 'GUT.PAS');
  // Vor die Befunde jeder Datei, ob die Liste leer ist oder nicht.
  mText := StringReplace(mText, '"findings":[]', '"findings":[' + AFinding + ']', [rfReplaceAll]);
  mText := StringReplace(mText, '"findings":[{"rule":"', '"findings":[' + AFinding + ',{"rule":"', [rfReplaceAll]);
  Assert.Contains(mText, cFake);
  TFile.WriteAllText(mFile, mText, TEncoding.UTF8);
end;

procedure TLinterFindingsCacheTests.Setup;
begin
  CreateFolder;
  ForceDirectories(Path('Sauber'));
  TFile.WriteAllText(Path('Sauber/Gut.pas'), cCleanUnit);
  TFile.WriteAllText(Path('Sauber/Lauf.dpr'), cProgram);
  TFile.WriteAllText(Path('Sauber/Lauf.dproj'), cDproj);
end;

procedure TLinterFindingsCacheTests.TearDown;
begin
  RemoveFolder;
  FFirstOutput := '';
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
  Change('Sauber/Gut.pas', cCleanUnit + '// geaendert'#13#10);
  Run([]);
  // Lauf.dpr sieht von Gut nur den interface-Teil, der gleich blieb: Sein Eintrag gilt weiter (Teil 2).
  Assert.AreEqual('', UnitsWith(cFake));
  Assert.Contains(OutputText, 'Lauf.dpr(1,1): error fake-rule');
end;

procedure TLinterFindingsCacheTests.ChangedSettingsInvalidateCache;
begin
  TFile.WriteAllText(Path('Sauber/atlas.json'), '{}');
  CheckAndTamper;
  Change('Sauber/atlas.json', '{ }');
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
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('Fremd,Gut,Mitte', UnitsWith(cFake), 'nur Basis neu geprüft');
end;

procedure TLinterFindingsCacheTests.InterfaceChangeChecksDependentUnits;
begin
  AddHullUnits;
  CheckAndTamper;
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'procedure Run;'#13#10'implementation',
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
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('', UnitsWith(cFake), 'projektweite Regeln rechnen für jede Unit neu');
end;

procedure TLinterFindingsCacheTests.BodyChangeKeepsDeclarationRules;
begin
  AddHullUnits;
  CheckAndTamperWith(Format(cFakeDeclarationFinding, ['']));
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('Fremd,Gut,Mitte', UnitsWith(cFake), 'nur die geänderte Unit rechnet neu');
end;

procedure TLinterFindingsCacheTests.DeclarationChangeRunsDeclarationRules;
begin
  AddHullUnits;
  CheckAndTamperWith(Format(cFakeDeclarationFinding, ['']));
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'procedure Run;'#13#10'implementation',
    'procedure Run;'#13#10'procedure Halt2;'#13#10'implementation', []));
  Run([]);
  Assert.AreEqual('', UnitsWith(cFake), 'auch Fremd und Gut, die Basis nicht verwenden');
end;

procedure TLinterFindingsCacheTests.CompiledUnitRunsDeclarationRules;
begin
  AddHullUnits;
  TFile.WriteAllText(Path('Sauber/Lauf.dproj'), StringReplace(TFile.ReadAllText(Path('Sauber/Lauf.dproj'),
    TEncoding.UTF8),
    '<MainSource>Lauf.dpr</MainSource>',
    '<MainSource>Lauf.dpr</MainSource><DCC_UnitSearchPath>lib</DCC_UnitSearchPath>', []));
  ForceDirectories(Path('Sauber/lib'));
  CheckAndTamperWith(Format(cFakeDeclarationFinding, ['']));
  Run([]);
  Assert.AreEqual('Basis,Fremd,Gut,Mitte', UnitsWith(cFake), 'ohne Änderung');
  TFile.WriteAllText(Path('Sauber/lib/Fertig.dcu'), 'dcu');
  // Wie ein neuer Prozess: Der Lauf merkt sich die Dateien der Suchordner.
  TSharedUnitListings.Clear;
  Run([]);
  Assert.AreEqual('', UnitsWith(cFake));
end;

procedure TLinterFindingsCacheTests.BodyChangeRechecksPlacesInOtherUnits;
begin
  AddHullUnits;
  CheckAndTamperWith(Format(cFakeDeclarationFinding,
    ['{"file":"Basis.pas","range":[6,2,6,9],"message":"Stelle"}']));
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  Run([]);
  Assert.AreEqual('', UnitsWith(cFake), 'Die Stelle in Basis kann sich verschoben haben');
end;

procedure TLinterFindingsCacheTests.TimingsCountCacheResults;
var
  mTimings: string;
begin
  AddHullUnits;
  Run([]);
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
  mTimings := Path('zeiten.md');
  Run(['--timings', mTimings]);
  // Lauf.dpr und vier Units: Basis geändert, bei den übrigen rechnen nur die Regeln für fremde Rümpfe.
  Assert.Contains(TTestData.TextOrEmpty(mTimings), 'Befund-Cache: 0 von 5 Dateien');
  Assert.Contains(TTestData.TextOrEmpty(mTimings), 'Ganz geprüft: 1 Dateien (geändert 1)');
  Run(['--timings', mTimings]);
  Assert.Contains(TTestData.TextOrEmpty(mTimings), 'Befund-Cache: 5 von 5 Dateien');
end;

procedure TLinterFindingsCacheTests.BodyThatStopsFreeingReportsLeakInCaller;
begin
  AddHullUnits;
  TFile.WriteAllText(Path('Sauber/Basis.pas'), cFreeingBasis);
  TFile.WriteAllText(Path('Sauber/Mitte.pas'), cPassingMitte);
  Run([]);
  Assert.DoesNotContain(OutputText, 'local-object-not-freed');
  Change('Sauber/Basis.pas', StringReplace(cFreeingBasis, 'ADing.Free;', 'Writeln(ADing.ClassName);', []));
  Run([]);
  Assert.AreEqual('Mitte', UnitsWith('local-object-not-freed'), OutputText);
end;

procedure TLinterFindingsCacheTests.VerifySkipsSuppressionsAfterChange;
begin
  AddHullUnits;
  TFile.WriteAllText(Path('Sauber/atlas.json'), '{"rules": {"unused-suppression": "warning", "unused-public-member": "hint"}}');
  TFile.WriteAllText(Path('Sauber/Fremd.pas'), cSuppressedFremd);
  TFile.WriteAllText(Path('Sauber/Basis.pas'), cUsingBasis);
  Run([]);
  Assert.DoesNotContain(OutputText, 'unused-suppression', 'niemand ruft Alt, die Unterdrückung wirkt');
  Change('Sauber/Basis.pas', StringReplace(cUsingBasis, 'Inc(ExitCode)', 'Alt', []));
  Assert.AreEqual(0, Run(['--verify-findings-cache=9']), 'keine Abweichung');
  Assert.AreEqual('Fremd', UnitsWith('unused-suppression'), OutputText);
end;

procedure TLinterFindingsCacheTests.UnitWithSuppressionIsCheckedWhole;
begin
  AddHullUnits;
  TFile.WriteAllText(Path('Sauber/Fremd.pas'), StringReplace(cFremd, 'implementation',
    'implementation'#13#10'// lsp-ignore: empty-except', []));
  CheckAndTamper;
  Change('Sauber/Basis.pas', StringReplace(cBasis, 'Writeln(1)', 'Writeln(2)', []));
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

const
  cNl = #13#10;
  /// <summary>.dproj; %0:s Hauptdatei, %1:s Einstellungen, %2:s DCCReference-Einträge.</summary>
  cTargetDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + cNl +
    '<PropertyGroup><MainSource>%0:s</MainSource><DCC_UnitSearchPath>.</DCC_UnitSearchPath>%1:s' +
    '</PropertyGroup>' + cNl +
    '<ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>%2:s' +
    '</ItemGroup></Project>' + cNl;
  /// <summary>Unit, die nur mit dem Symbol KUNDE fehlerfrei ist.</summary>
  cCustomerUnit = 'unit Unit1;' + cNl + 'interface' + cNl + 'procedure Lauf;' + cNl + 'implementation' + cNl +
    'procedure Lauf;' + cNl + 'begin' + cNl + '  {$IFDEF KUNDE}' + cNl + '  Halt(1);' + cNl + '  {$ELSE}' + cNl +
    '  Halt(1;' + cNl + '  {$ENDIF}' + cNl + 'end;' + cNl + 'end.' + cNl;
  cDeprecatedUnit = 'unit Unit1;' + cNl + 'interface' + cNl + 'procedure Alt; deprecated;' + cNl + 'implementation' +
    cNl + 'procedure Alt;' + cNl + 'begin' + cNl + '  Inc(ExitCode);' + cNl + 'end;' + cNl + 'end.' + cNl;
  cCallingUnit = 'unit Unit2;' + cNl + 'interface' + cNl + 'procedure Lauf;' + cNl + 'implementation' + cNl + 'uses' +
    cNl + '  Unit1;' + cNl + 'procedure Lauf;' + cNl + 'begin' + cNl + '  Alt;' + cNl + 'end;' + cNl + 'end.' + cNl;
  cEmptyUnit = 'unit %s;' + cNl + 'interface' + cNl + 'implementation' + cNl + 'end.' + cNl;
  /// <summary>Unit mit Formular und Include-Datei.</summary>
  cFormUnit = 'unit uForm;' + cNl + 'interface' + cNl + '{$I Werte.inc}' + cNl + 'type' + cNl + '  TMaske = class' +
    cNl + '  end;' + cNl + 'implementation' + cNl + '{$R *.dfm}' + cNl + 'end.' + cNl;
  cFormText = 'object Maske: TMaske' + cNl + '  Caption = ''Alt''' + cNl + 'end' + cNl;
  /// <summary>Unit, die nur mit VOLL fehlerfrei ist; das Symbol kommt aus Werte.inc.</summary>
  cIncludingUnit = 'unit Unit1;' + cNl + 'interface' + cNl + 'procedure Lauf;' + cNl + 'implementation' + cNl +
    '{$I Werte.inc}' + cNl + 'procedure Lauf;' + cNl + 'begin' + cNl + '  {$IFDEF VOLL}' + cNl + '  Halt(1);' + cNl +
    '  {$ELSE}' + cNl + '  Halt(1;' + cNl + '  {$ENDIF}' + cNl + 'end;' + cNl + 'end.' + cNl;
  cNoDeprecated = '<DCC_SYMBOL_DEPRECATED>false</DCC_SYMBOL_DEPRECATED>';

/// <summary>.dproj zu AMain mit den Einstellungen ASettings und den Units AUnits.</summary>
function ProjectText(const AMain, ASettings: string; const AUnits: TArray<string>): string;
var
  mUnit, mItems: string;
begin
  mItems := '';
  for mUnit in AUnits do
  begin
    mItems := mItems + '<DCCReference Include="' + mUnit + '"/>';
  end;
  Result := Format(cTargetDproj, [AMain, ASettings, mItems]);
end;

/// <summary>Programm App mit den Units AUnits (Dateien relativ zum Programm).</summary>
function ProgramText(const AUnits: TArray<string>): string;
var
  mUnit, mList: string;
begin
  mList := '';
  for mUnit in AUnits do
  begin
    if mList <> '' then
    begin
      mList := mList + ',' + cNl;
    end;
    mList := mList + '  ' + ChangeFileExt(mUnit.Substring(mUnit.LastIndexOf('\') + 1), '') + ' in ''' + mUnit + '''';
  end;
  Result := 'program App;' + cNl + 'uses' + cNl + mList + ';' + cNl + 'begin' + cNl + '  Lauf;' + cNl + 'end.' + cNl;
end;

/// <summary>Unit AName mit den Typen ATypes, ohne Rümpfe.</summary>
function TypesUnit(const AName, ATypes: string): string;
begin
  Result := 'unit ' + AName + ';' + cNl + 'interface' + cNl + 'type' + cNl + ATypes + cNl + 'implementation' + cNl +
    'end.' + cNl;
end;

{ TLinterFindingsCacheTargetTests }

procedure TLinterFindingsCacheTargetTests.Setup;
begin
  CreateFolder;
end;

procedure TLinterFindingsCacheTargetTests.TearDown;
begin
  RemoveFolder;
end;

function TLinterFindingsCacheTargetTests.Check(const ATarget: string; const AArgs: TArray<string>): string;
begin
  TSharedUnitListings.Clear;
  TProjectConditionals.Forget;
  RunOn(ATarget, AArgs);
  Result := OutputText;
end;

function TLinterFindingsCacheTargetTests.CacheLine(const ATarget: string): string;
var
  mLines: TStringList;
  mLine: string;
begin
  Result := '';
  Check(ATarget, ['--timings', Path('zeiten.md')]);
  mLines := TStringList.Create;
  try
    mLines.Text := TTestData.TextOrEmpty(Path('zeiten.md'));
    for mLine in mLines do
    begin
      if Pos('Befund-Cache:', mLine) > 0 then
      begin
        Result := mLine;
      end;
    end;
  finally
    mLines.Free;
  end;
end;

procedure TLinterFindingsCacheTargetTests.Put(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText);
end;

procedure TLinterFindingsCacheTargetTests.AssertSameAsFresh(const ATarget: string);
var
  mCached: string;
begin
  mCached := Check(ATarget, []);
  Assert.AreEqual(Check(ATarget, ['--no-findings-cache']), mCached);
end;

procedure TLinterFindingsCacheTargetTests.AddCustomerProject;
begin
  Put('P/App.dproj', ProjectText('App.dpr', '<DCC_Define>KUNDE</DCC_Define>', ['Unit1.pas']));
  Put('P/App.dpr', ProgramText(['Unit1.pas']));
  Put('P/Unit1.pas', cCustomerUnit);
end;

procedure TLinterFindingsCacheTargetTests.AddDeprecatedProject(const AFolder, ASettings: string);
var
  mUnits: TArray<string>;
begin
  mUnits := TArray<string>.Create(AFolder + 'Unit1.pas', AFolder + 'Unit2.pas');
  Put('P/App.dproj', ProjectText('App.dpr', ASettings, mUnits));
  Put('P/App.dpr', ProgramText(mUnits));
  Put('P/' + AFolder.Replace('\', '/') + 'Unit1.pas', cDeprecatedUnit);
  Put('P/' + AFolder.Replace('\', '/') + 'Unit2.pas', cCallingUnit);
end;

procedure TLinterFindingsCacheTargetTests.FolderAfterProjectChecksWithoutItsDefines;
begin
  AddCustomerProject;
  Check('P/App.dproj', []);
  AssertSameAsFresh('P');
  Assert.Contains(OutputText, 'error syntax');
end;

procedure TLinterFindingsCacheTargetTests.ProjectAfterFolderChecksWithItsDefines;
begin
  AddCustomerProject;
  Check('P', []);
  AssertSameAsFresh('P/App.dproj');
  Assert.DoesNotContain(OutputText, 'error syntax');
end;

procedure TLinterFindingsCacheTargetTests.SameTargetStillHits;
begin
  AddCustomerProject;
  Check('P/App.dproj', []);
  Assert.Contains(CacheLine('P/App.dproj'), '2 von 2');
  Check('P', []);
  Assert.Contains(CacheLine('P'), '2 von 2');
end;

procedure TLinterFindingsCacheTargetTests.ProjectFileAboveTargetInvalidatesCache;
begin
  Put('P/atlas.json', '{"project": "App.dproj"}');
  AddDeprecatedProject('Source\', '');
  Assert.Contains(Check('P/Source', []), 'deprecated-symbol');
  Assert.Contains(CacheLine('P/Source'), '2 von 2');
  Change('P/App.dproj', ProjectText('App.dpr', cNoDeprecated, ['Source\Unit1.pas', 'Source\Unit2.pas']));
  Assert.DoesNotContain(Check('P/Source', []), 'deprecated-symbol');
end;

procedure TLinterFindingsCacheTargetTests.ImplementationUsesReachImplicitPackageImport;
const
  cMain = 'unit uHaupt;' + cNl + 'interface' + cNl + 'procedure Lauf;' + cNl + 'implementation' + cNl +
    '%sprocedure Lauf;' + cNl + 'begin' + cNl + '  Halt(%s);' + cNl + 'end;' + cNl + 'end.' + cNl;
  cConstUnit = 'unit %s;' + cNl + 'interface' + cNl + 'const' + cNl + '  %s;' + cNl + 'implementation' + cNl + 'end.' +
    cNl;
begin
  Put('P/Basis.dpk', 'package Basis;' + cNl + 'contains' + cNl + '  uBasis in ''uBasis.pas'';' + cNl + 'end.' + cNl);
  Put('P/uBasis.pas', Format(cConstUnit, ['uBasis', 'cEins = 1']));
  Put('P/uMathe.pas', Format(cConstUnit, ['uMathe', 'cZwei = 2']));
  Put('P/Werk.dpk', 'package Werk;' + cNl + 'requires' + cNl + '  Basis;' + cNl + 'contains' + cNl +
    '  uHaupt in ''uHaupt.pas'';' + cNl + 'end.' + cNl);
  Put('P/Werk.dproj', ProjectText('Werk.dpk', '<AppType>Package</AppType>', ['uHaupt.pas']));
  Put('P/uHaupt.pas', Format(cMain, ['', '1']));
  Assert.DoesNotContain(Check('P', []), 'implicit-package-import');
  Change('P/uHaupt.pas', Format(cMain, ['uses' + cNl + '  uMathe;' + cNl, 'cZwei']));
  Assert.Contains(Check('P', []), 'implicit-package-import');
end;

procedure TLinterFindingsCacheTargetTests.SameNamedClassElsewhereRechecksAncestry;
var
  mUnits: TArray<string>;
begin
  mUnits := TArray<string>.Create('uA.pas', 'uB.pas', 'uC.pas', 'uD.pas');
  Put('P/App.dproj', ProjectText('App.dpr', '', mUnits));
  Put('P/App.dpr', ProgramText(mUnits));
  Put('P/uA.pas', TypesUnit('uA', '  TBasis = class(TInterfacedObject)' + cNl + '  end;'));
  Put('P/uB.pas', 'unit uB;' + cNl + 'interface' + cNl + 'uses' + cNl + '  uA;' + cNl + 'type' + cNl +
    '  IPlus = interface' + cNl + '    procedure Plus;' + cNl + '  end;' + cNl + '  TPlus = class(TBasis, IPlus)' + cNl +
    '    procedure Plus;' + cNl + '  end;' + cNl + 'implementation' + cNl + 'procedure TPlus.Plus;' + cNl + 'begin' +
    cNl + '  Inc(ExitCode);' + cNl + 'end;' + cNl + 'end.' + cNl);
  Put('P/uC.pas', 'unit uC;' + cNl + 'interface' + cNl + 'procedure Lauf;' + cNl + 'implementation' + cNl + 'uses' +
    cNl + '  uB;' + cNl + 'procedure Lauf;' + cNl + 'var' + cNl + '  O: TPlus;' + cNl + '  I: IPlus;' + cNl + 'begin' +
    cNl + '  O := TPlus.Create;' + cNl + '  I := O;' + cNl + '  I.Plus;' + cNl + '  O.Free;' + cNl + 'end;' + cNl +
    'end.' + cNl);
  Put('P/uD.pas', TypesUnit('uD', '  TAnderes = class' + cNl + '  end;'));
  Assert.Contains(Check('P', []), 'interface-object-mixed');
  Change('P/uD.pas', TypesUnit('uD', '  TBasis = class' + cNl + '  end;'));
  AssertSameAsFresh('P');
end;

procedure TLinterFindingsCacheTargetTests.DeletedFilesLeaveTheCache;
var
  mCacheFile: string;
begin
  AddDeprecatedProject('', '');
  Put('P/Alt9.pas', Format(cEmptyUnit, ['Alt9']));
  Check('P', []);
  mCacheFile := NewestCacheFile;
  Assert.IsTrue(ContainsText(TFile.ReadAllText(mCacheFile, TEncoding.UTF8), 'alt9.pas'));
  TFile.Delete(Path('P/Alt9.pas'));
  Check('P', []);
  Assert.IsFalse(ContainsText(TFile.ReadAllText(mCacheFile, TEncoding.UTF8), 'alt9.pas'));
  Assert.IsTrue(ContainsText(TFile.ReadAllText(mCacheFile, TEncoding.UTF8), 'unit1.pas'));
end;

/// <summary>Der Text der MIT-Lizenz.</summary>
function MitText: string;
begin
  Result := 'MIT License' + cNl + cNl + 'Copyright (c) 2024 Foo' + cNl + cNl +
    'Permission is hereby granted, free of charge, to any person obtaining a copy' + cNl +
    'of this software and associated documentation files (the "Software"), to deal' + cNl +
    'in the Software without restriction, including without limitation the rights' + cNl +
    'to use, copy, modify, merge, publish, distribute, sublicense, and/or sell' + cNl +
    'copies of the Software, and to permit persons to whom the Software is' + cNl +
    'furnished to do so, subject to the following conditions:' + cNl + cNl +
    'The above copyright notice and this permission notice shall be included in all' + cNl +
    'copies or substantial portions of the Software.' + cNl + cNl +
    'THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR' + cNl +
    'IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,' + cNl +
    'FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE' + cNl +
    'AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER' + cNl +
    'LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,' + cNl +
    'OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE' + cNl + 'SOFTWARE.' + cNl;
end;

procedure TLinterFindingsCacheTargetTests.AddLibraryUser(const AProgram, ALibrary: string);
const
  cUser = 'unit Unit1;' + cNl + 'interface' + cNl + 'procedure Lauf;' + cNl + 'implementation' + cNl + 'uses' + cNl +
    '  Foo;' + cNl + 'procedure Lauf;' + cNl + 'begin' + cNl + '  FooLauf;' + cNl + 'end;' + cNl + 'end.' + cNl;
  cFoo = 'unit Foo;' + cNl + 'interface' + cNl + 'procedure FooLauf;' + cNl + 'implementation' + cNl +
    'procedure FooLauf;' + cNl + 'begin' + cNl + '  Inc(ExitCode);' + cNl + 'end;' + cNl + 'end.' + cNl;
begin
  Put('P/atlas.json', '{"sbom": {"licenses": {"deny": ["MIT"]}}}');
  Put(AProgram + '/App.dproj', ProjectText('App.dpr', '<DCC_UnitSearchPath>' + Path(ALibrary + '/Source') +
    '</DCC_UnitSearchPath><DCC_ExeOutput>' + Path('Aus') + '</DCC_ExeOutput>', ['Unit1.pas']));
  Put(AProgram + '/App.dpr', ProgramText(['Unit1.pas']));
  Put(AProgram + '/Unit1.pas', cUser);
  Put(ALibrary + '/Source/Foo.pas', cFoo);
end;

procedure TLinterFindingsCacheTargetTests.ChangedLicenseOfOtherProgramRechecksLibraries;
begin
  AddLibraryUser('P/Eins', 'Vendor/Foo');
  Put('P/atlas.json', '{"project": "Zwei/Zwei.dproj"}');
  Put('P/Zwei/Zwei.dproj', ProjectText('Zwei.dpr', '', []));
  Put('P/Zwei/Zwei.dpr', 'program Zwei;' + cNl + 'begin' + cNl + 'end.' + cNl);
  Put('Vendor/Foo/LICENSE', 'Eigene Bedingungen.' + cNl);
  Assert.Contains(Check('P', []), 'sbom-component-incomplete');
  Assert.DoesNotContain(OutputText, 'MIT (LICENSE)');
  Put('Vendor/Foo/LICENSE', MitText);
  Assert.Contains(Check('P', []), 'MIT (LICENSE)');
  AssertSameAsFresh('P');
end;

procedure TLinterFindingsCacheTargetTests.ChangedMapFileRechecksLibraries;
const
  cMap = ' Detailed map of segments' + cNl + cNl +
    ' 0001:00000000 00001000 C=CODE     S=.text    G=(none)   M=App      ACBP=A9' + cNl +
    ' 0001:00001000 00000100 C=CODE     S=.text    G=(none)   M=Unit1    ACBP=A9' + cNl;
  cMapFoo = ' 0001:00001100 00000100 C=CODE     S=.text    G=(none)   M=Foo      ACBP=A9' + cNl;
begin
  AddLibraryUser('P', 'Vendor/Foo');
  Put('Vendor/Foo/LICENSE', MitText);
  Put('Aus/App.map', cMap + cMapFoo);
  Assert.Contains(Check('P/App.dproj', []), 'license-not-allowed');
  Put('Aus/App.map', cMap);
  Assert.DoesNotContain(Check('P/App.dproj', []), 'license-not-allowed');
  AssertSameAsFresh('P/App.dproj');
  // Eine Map, die älter ist als die Quellen, gilt nicht: Derselbe Inhalt mit neuer Zeit ändert das Ergebnis.
  TFile.SetLastWriteTime(Path('Aus/App.map'), Now - 1);
  Assert.Contains(Check('P/App.dproj', []), 'license-not-allowed');
  AssertSameAsFresh('P/App.dproj');
end;

procedure TLinterFindingsCacheTargetTests.ChangedLicenseFileRechecksLibraries;
var
  mFolder: string;
begin
  for mFolder in TArray<string>.Create('P/Vendor/Foo', 'Vendor/Foo') do
  begin
    AddLibraryUser('P', mFolder);
    Put(mFolder + '/LICENSE', 'Eigene Bedingungen.' + cNl);
    Assert.Contains(Check('P/App.dproj', []), 'sbom-component-incomplete', mFolder);
    Assert.DoesNotContain(OutputText, 'license-not-allowed', mFolder);
    Put(mFolder + '/LICENSE', MitText);
    Assert.Contains(Check('P/App.dproj', []), 'license-not-allowed', mFolder);
    AssertSameAsFresh('P/App.dproj');
    TDirectory.Delete(Path('P'), True);
  end;
end;

procedure TLinterFindingsCacheTargetTests.OtherTargetsKeepProjectCache;
begin
  Put('P/atlas.json', '{"project": "App.dproj"}');
  AddDeprecatedProject('Source\', '');
  Check('P/App.dproj', []);
  Assert.Contains(CacheLine('P/App.dproj'), '3 von 3');
  Check('P/Source/Unit1.pas', []);
  Assert.Contains(CacheLine('P/App.dproj'), '3 von 3', 'nach einer Datei');
  Check('P/Source', []);
  Assert.Contains(CacheLine('P/App.dproj'), '3 von 3', 'nach einem Ordner');
  Check('P/App.dproj', ['--profile', 'strict']);
  Assert.Contains(CacheLine('P/App.dproj'), '3 von 3', 'nach einem anderen Profil');
  Assert.Contains(CacheLine('P/Source/Unit1.pas'), '1 von 1', 'die Datei hat ihren eigenen Cache');
  AssertSameAsFresh('P/App.dproj');
end;

procedure TLinterFindingsCacheTargetTests.SameContentWithNewTimeStillHits;
var
  mFile: string;
begin
  Put('P/App.dproj', ProjectText('App.dpr', '', ['uForm.pas', 'Unit1.pas', 'Unit2.pas']));
  Put('P/App.dpr', ProgramText(['uForm.pas', 'Unit1.pas', 'Unit2.pas']));
  Put('P/uForm.pas', cFormUnit);
  Put('P/uForm.dfm', cFormText);
  Put('P/Werte.inc', '{$DEFINE VOLL}' + cNl);
  Put('P/Unit1.pas', cDeprecatedUnit);
  Put('P/Unit2.pas', cCallingUnit);
  Check('P/App.dproj', []);
  for mFile in TDirectory.GetFiles(Path('P')) do
  begin
    TFile.SetLastWriteTime(mFile, IncMinute(TFile.GetLastWriteTime(mFile), 5));
  end;
  Assert.Contains(CacheLine('P/App.dproj'), '4 von 4');
  AssertSameAsFresh('P/App.dproj');
  Change('P/uForm.dfm', cFormText.Replace('Alt', 'Neu'));
  Assert.Contains(CacheLine('P/App.dproj'), '0 von 4', 'geändertes Formular gleicher Länge');
end;

procedure TLinterFindingsCacheTargetTests.ChangedIncludeIsCheckedAgain;
begin
  Put('P/App.dproj', ProjectText('App.dpr', '', ['Unit1.pas']));
  Put('P/App.dpr', ProgramText(['Unit1.pas']));
  Put('P/Unit1.pas', cIncludingUnit);
  Put('P/Werte.inc', '{$DEFINE VOLL}' + cNl);
  Assert.DoesNotContain(Check('P/App.dproj', []), 'error syntax');
  Assert.Contains(CacheLine('P/App.dproj'), '2 von 2');
  Change('P/Werte.inc', '{$DEFINE LEER}' + cNl);
  AssertSameAsFresh('P/App.dproj');
  Assert.Contains(OutputText, 'error syntax');
end;

end.
