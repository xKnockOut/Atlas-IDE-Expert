unit Atlas.IDE.CodeInsight.Manager.Paths.Tests;

// Server ohne eingestellten Pfad (#3164): Im Release-Ordner gilt der Server in
// <Ziel>, den das Update ersetzt, vor einer Kopie neben der BPL; im
// Ausgabeordner des Repos zuerst dieselbe Konfiguration wie die BPL.
// Zeilen des Diagnoselogs ohne Pfade und ohne Namen von Projektdateien.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCodeInsightPathsTests = class
  public
    [Test]
    procedure ReleaseFolderPrefersTargetOverCopyBesidePlugin;
    [Test]
    procedure BesidePluginOutsideReleaseFolder;
    [Test]
    procedure OutputFolderUsesSameConfiguration;
    [Test]
    procedure OutputFolderFallsBackToDebug;
    /// <summary>Namen von Units und Projekten fallen weg, die Endung bleibt; Atlas-Units und Module bleiben.</summary>
    [Test]
    procedure WithoutPathsHidesProjectFileNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.CodeInsight.Manager.Paths;

/// <summary>Prüffunktion: vorhanden sind genau AFiles (Groß-/Kleinschreibung egal).</summary>
function Existing(const AFiles: TArray<string>): TFunc<string, Boolean>;
begin
  Result :=
    function(APath: string): Boolean
    var
      mFile: string;
    begin
      Result := False;
      for mFile in AFiles do
      begin
        if SameText(mFile, APath) then
        begin
          Exit(True);
        end;
      end;
    end;
end;

{ TAtlasCodeInsightPathsTests }

procedure TAtlasCodeInsightPathsTests.ReleaseFolderPrefersTargetOverCopyBesidePlugin;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\Atlas\AtlasServer.exe', 'C:\Atlas\Win32\AtlasServer.exe');
  Assert.AreEqual('C:\Atlas\AtlasServer.exe', TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Atlas\Win32\',
    Existing(mFiles)), 'Den Server in <Ziel> ersetzt das Update');
  mFiles := TArray<string>.Create('C:\Atlas\Win64\AtlasServer.exe');
  Assert.AreEqual('C:\Atlas\Win64\AtlasServer.exe', TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Atlas\Win64',
    Existing(mFiles)), 'Ohne Server in <Ziel> die Kopie neben der BPL');
end;

procedure TAtlasCodeInsightPathsTests.BesidePluginOutsideReleaseFolder;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\Pakete\Atlas\AtlasServer.exe', 'C:\Pakete\AtlasServer.exe');
  Assert.AreEqual('C:\Pakete\Atlas\AtlasServer.exe', TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Pakete\Atlas\',
    Existing(mFiles)));
  mFiles := TArray<string>.Create('C:\Pakete\AtlasServer.exe');
  Assert.AreEqual('C:\Pakete\AtlasServer.exe', TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Pakete\Atlas\',
    Existing(mFiles)));
end;

procedure TAtlasCodeInsightPathsTests.OutputFolderUsesSameConfiguration;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\Repo\Output\Win64\Debug\Bin\AtlasServer.exe',
    'C:\Repo\Output\Win64\Release\Bin\AtlasServer.exe');
  Assert.AreEqual('C:\Repo\Output\Win64\Release\Bin\AtlasServer.exe',
    TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Repo\Output\Win32\Release\Bpl\', Existing(mFiles)),
    'Release-BPL nimmt den Release-Server');
  Assert.AreEqual('C:\Repo\Output\Win64\Debug\Bin\AtlasServer.exe',
    TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Repo\Output\Win32\Debug\Bpl\', Existing(mFiles)));
  mFiles := TArray<string>.Create('C:\Repo\Output\Win32\Release\Bin\AtlasServer.exe');
  Assert.AreEqual('C:\Repo\Output\Win32\Release\Bin\AtlasServer.exe',
    TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Repo\Output\Win32\Release\Bpl\', Existing(mFiles)),
    'Win32-Bau des Servers');
end;

procedure TAtlasCodeInsightPathsTests.OutputFolderFallsBackToDebug;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create('C:\Repo\Output\Win64\Debug\Bin\AtlasServer.exe');
  Assert.AreEqual('C:\Repo\Output\Win64\Debug\Bin\AtlasServer.exe',
    TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Repo\Output\Win32\Release\Bpl\', Existing(mFiles)));
  Assert.AreEqual('C:\Repo\Output\Win64\Release\Bin\AtlasServer.exe',
    TAtlasCodeInsightPaths.DefaultServerPathIn('C:\Repo\Output\Win32\Release\Bpl\', Existing(nil)),
    'Nichts vorhanden: Pfad in derselben Konfiguration');
end;

procedure TAtlasCodeInsightPathsTests.WithoutPathsHidesProjectFileNames;
begin
  Assert.AreEqual('Meldungsfenster: <datei>.pas Zeile 3',
    TAtlasCodeInsightPaths.WithoutPaths('Meldungsfenster: Wartung232.FormGross.pas Zeile 3'));
  Assert.AreEqual('<datei>.dproj, <datei>.dfm und <datei>.groupproj',
    TAtlasCodeInsightPaths.WithoutPaths('Wartung232.dproj, Größe.dfm und Alle.groupproj'));
  Assert.AreEqual('<pfad>', TAtlasCodeInsightPaths.WithoutPaths('C:\Projekte\Wartung\Unit1.pas'));
  Assert.AreEqual('Atlas.IDE.Base.Watchdog.pas Atlas.IDE.Base370.bpl+1A2B coreide370.bpl+FF',
    TAtlasCodeInsightPaths.WithoutPaths('Atlas.IDE.Base.Watchdog.pas Atlas.IDE.Base370.bpl+1A2B coreide370.bpl+FF'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeInsightPathsTests);

end.
