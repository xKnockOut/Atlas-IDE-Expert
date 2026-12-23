unit Core.Linter.ExportScip.Tests;

// Tests von --export-scip (#3959): Ordner als Ziel schreibt eine SCIP-Datei mit Metadaten, einem Dokument je Unit
// und den Symbolnamen; Befehl export-scip auf der Befehlszeile; ohne beschreibbare Zieldatei Exit-Code 3; mit einem
// und mit mehreren Arbeitsthreads dieselben Bytes, auch über ein Projekt mit nachgeladenen Units.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterExportScipTests = class
  private
    FFolder: string;
    FOutput: string;
    /// <summary>APPDATA vor dem Test: Setup lenkt es um, damit die globale settings.json des Benutzers nicht gilt.
    /// </summary>
    FAppData: string;
    function Run(const AOutput: string): Integer;
    /// <summary>Bytes des Exports mit AThreads Arbeitsthreads; je Zahl mit eigenem Index-Cache.</summary>
    function ExportWith(AThreads: Integer): TBytes;
    /// <summary>Schreibt AText als Src\AName.</summary>
    procedure WriteSource(const AName, AText: string);
    /// <summary>Projekt Src\App\App.dproj mit Units daneben und den Ordnern Src\Common und Fremd auf seinem Suchpfad.
    /// </summary>
    procedure WriteProject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ordner mit zwei Units: Exit-Code 0, Datei beginnt mit den Metadaten (Feld 1) und nennt beide
    /// Dokumente und das Symbol der Methode.</summary>
    [Test]
    procedure WritesIndexOfFolder;
    /// <summary>Viele Units, die sich gegenseitig, eine Include-Datei und unbekannte Units nennen: mit einem und mit
    /// vier Threads dieselben Bytes, auch beim zweiten Lauf.</summary>
    [Test]
    procedure SameBytesWithAnyThreadCount;
    /// <summary>Ordner mit einem Projekt, einer Unit daneben (..\), Units außerhalb des Projekts und einer Unit auf dem
    /// Suchpfad außerhalb des Ordners: je Unit des Ordners ein Dokument mit relativem Pfad, extern ist nur die andere,
    /// mit vier Threads dieselben Bytes. Nachgeladen kommt erst beim Export in den Index; das erste Dokument findet sie
    /// trotzdem schon, und sie ist kein externes Symbol.</summary>
    [Test]
    procedure ProjectWithLoadedUnits;
    /// <summary>--export-scip mit Datei: Befehl export-scip ohne Warnung.</summary>
    [Test]
    procedure CommandLineKnowsSwitch;
    /// <summary>Zieldatei in einem Ordner, der sich nicht anlegen lässt: Exit-Code 3.</summary>
    [Test]
    procedure FailsWithoutWritableFile;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.Files,
  Core.CommandLine,
  Core.VersionControl.TestSupport,
  Shell.Linter,
  Core.Workspace.Listings;

const
  cWerkzeug = 'unit Werkzeug;'#13#10'interface'#13#10'type'#13#10'  TRechner = class'#13#10 +
    '    function Summe(A, B: Integer): Integer;'#13#10'  end;'#13#10'implementation'#13#10 +
    'function TRechner.Summe(A, B: Integer): Integer;'#13#10'begin'#13#10'  Result := A + B;'#13#10'end;'#13#10 +
    'end.'#13#10;
  cHaupt = 'unit Haupt;'#13#10'interface'#13#10'uses Werkzeug;'#13#10'implementation'#13#10 +
    'procedure Lauf;'#13#10'var'#13#10'  R: TRechner;'#13#10'begin'#13#10'  R.Summe(1, 2);'#13#10'end;'#13#10 +
    'end.'#13#10;

/// <summary>ABytes einzeln als Zeichen: Die Texte der Datei sind ASCII, die Zahlen dazwischen beliebig.</summary>
function TextOf(const ABytes: TBytes): string;
var
  mByte: Byte;
begin
  Result := '';
  for mByte in ABytes do
  begin
    Result := Result + Char(mByte);
  end;
end;

/// <summary>Wie oft APart in AText steht.</summary>
function CountOf(const AText, APart: string): Integer;
begin
  Result := (Length(AText) - Length(AText.Replace(APart, ''))) div Length(APart);
end;

procedure TLinterExportScipTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasExportScip' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
  FOutput := TPath.Combine(FFolder, 'atlas.scip');
  WriteSource('Werkzeug.pas', cWerkzeug);
  WriteSource('Haupt.pas', cHaupt);
  FAppData := RedirectAppData(TPath.Combine(FFolder, 'appdata'));
end;

procedure TLinterExportScipTests.WriteSource(const AName, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + AName), AText);
end;

procedure TLinterExportScipTests.TearDown;
begin
  RedirectAppData(FAppData);
  FAppData := '';
  TSharedUnitListings.Clear;
  TTestData.DeleteFolder(FFolder);
  FFolder := '';
  FOutput := '';
end;

function TLinterExportScipTests.Run(const AOutput: string): Integer;
begin
  Result := TLinterShell.ExportScip(TCommandLineOptions.Parse(['--export-scip', AOutput, '--check',
    TPath.Combine(FFolder, 'Src'), '--index-cache', TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')]));
end;

function TLinterExportScipTests.ExportWith(AThreads: Integer): TBytes;
begin
  Assert.AreEqual(0, TLinterShell.ExportScip(TCommandLineOptions.Parse(['--export-scip', FOutput, '--check',
    TPath.Combine(FFolder, 'Src'), '--threads', IntToStr(AThreads), '--index-cache',
    TPath.Combine(FFolder, 'Cache' + IntToStr(AThreads))])));
  Result := TFile.ReadAllBytes(FOutput);
end;

procedure TLinterExportScipTests.SameBytesWithAnyThreadCount;
const
  cUnits = 24;
var
  mIndex, mRun: Integer;
  mOne, mFour: TBytes;
begin
  WriteSource('Werte.inc', '  cGrenze = 5;'#13#10);
  for mIndex := 1 to cUnits do
  begin
    // Jede Unit nutzt die nächste, schreibt die unbekannte Unit anders, bindet dieselbe Include-Datei ein und
    // überschreibt eine Methode, die zugleich ein Interface umsetzt.
    WriteSource(Format('Teil%d.pas', [mIndex]), Format('unit Teil%0:d;'#13#10'interface'#13#10 +
      'uses Werkzeug, %2:s;'#13#10'type'#13#10'  ITeil%0:d = interface'#13#10'    procedure Lauf;'#13#10 +
      '  end;'#13#10'  TTeil%0:d<T> = class(TRechner, ITeil%0:d)'#13#10'    FWert: T;'#13#10 +
      '    procedure Lauf; virtual;'#13#10'  end;'#13#10'  TNeu%0:d = class(TTeil%0:d<Byte>)'#13#10 +
      '    procedure Lauf; override;'#13#10'  end;'#13#10'const'#13#10'{$I Werte.inc}'#13#10'implementation'#13#10 +
      'uses Teil%1:d;'#13#10'procedure TTeil%0:d<T>.Lauf;'#13#10'begin'#13#10'  Summe(cGrenze, Teil%1:d.cGrenze);' +
      #13#10'end;'#13#10'end.'#13#10, [mIndex, mIndex mod cUnits + 1, Format('Fremd.%s', [Copy('DINGding',
      1 + 4 * (mIndex mod 2), 4)])]));
  end;
  mOne := ExportWith(1);
  for mRun := 1 to 2 do
  begin
    mFour := ExportWith(4);
    Assert.AreEqual<Integer>(Length(mOne), Length(mFour));
    Assert.IsTrue(CompareMem(@mOne[0], @mFour[0], Length(mOne)), 'andere Bytes mit vier Threads');
  end;
end;

procedure TLinterExportScipTests.WriteProject;
begin
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src' + PathDelim + 'App'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src' + PathDelim + 'Common'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Fremd'));
  WriteSource('atlas.json', '{"project": "App/App.dproj"}');
  WriteSource('App' + PathDelim + 'App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    '<PropertyGroup><MainSource>App.dpr</MainSource><DCC_UnitSearchPath>..\Common;..\..\Fremd' +
    '</DCC_UnitSearchPath></PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)">' +
    '<MainSource>MainSource</MainSource></DelphiCompile><DCCReference Include="Anfang.pas"/>' +
    '<DCCReference Include="..\Common\Teilen.pas"/></ItemGroup></Project>'#13#10);
  WriteSource('App' + PathDelim + 'App.dpr', 'program App;'#13#10'uses'#13#10'  Anfang in ''Anfang.pas'','#13#10 +
    '  Teilen in ''..\Common\Teilen.pas'';'#13#10'begin'#13#10'  Lauf;'#13#10'end.'#13#10);
  // Anfang ist das erste Dokument und nennt Nachgeladen, ohne die Unit einzubinden. Das tut nur Zwischen, die über den
  // Suchpfad im Index steht; deren uses im implementation-Abschnitt liest der Index nicht mit ein.
  WriteSource('App' + PathDelim + 'Anfang.pas', 'unit Anfang;'#13#10'interface'#13#10'procedure Lauf;'#13#10 +
    'implementation'#13#10'uses Teilen;'#13#10'procedure Lauf;'#13#10'begin'#13#10 +
    '  Teile(Nachgeladen.cWert);'#13#10'end;'#13#10'end.'#13#10);
  WriteSource('Common' + PathDelim + 'Teilen.pas', 'unit Teilen;'#13#10'interface'#13#10 +
    'procedure Teile(AWert: Integer);'#13#10'implementation'#13#10'uses Aussen;'#13#10 +
    'procedure Teile(AWert: Integer);'#13#10'begin'#13#10'  Inc(AWert, Aussen.cFern);'#13#10'end;'#13#10 +
    'end.'#13#10);
  WriteSource('Common' + PathDelim + 'Zwischen.pas', 'unit Zwischen;'#13#10'interface'#13#10'implementation'#13#10 +
    'uses Nachgeladen;'#13#10'procedure Nutze(AWert: Integer);'#13#10'begin'#13#10 +
    '  Inc(AWert, Nachgeladen.cWert);'#13#10'end;'#13#10'end.'#13#10);
  WriteSource('App' + PathDelim + 'Nachgeladen.pas', 'unit Nachgeladen;'#13#10'interface'#13#10'const'#13#10 +
    '  cWert = 1;'#13#10'implementation'#13#10'end.'#13#10);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Fremd' + PathDelim + 'Aussen.pas'), 'unit Aussen;'#13#10 +
    'interface'#13#10'const'#13#10'  cFern = 1;'#13#10'implementation'#13#10'end.'#13#10);
end;

procedure TLinterExportScipTests.ProjectWithLoadedUnits;
var
  mOne, mFour: TBytes;
  mText: string;
begin
  WriteProject;
  mOne := ExportWith(1);
  mText := TextOf(mOne);
  Assert.Contains(mText, 'App/Anfang.pas');
  Assert.Contains(mText, 'Common/Teilen.pas');
  Assert.Contains(mText, 'App/Nachgeladen.pas');
  Assert.Contains(mText, 'Werkzeug.pas', 'in keinem Projekt');
  Assert.AreEqual(0, CountOf(mText, '/Src/'), 'nur relative Pfade');
  Assert.AreEqual(0, CountOf(mText, 'Aussen.pas'), 'kein Dokument');
  Assert.AreEqual(2, CountOf(mText, 'atlas delphi . . Aussen/cFern.'), 'Verwendung und externes Symbol');
  Assert.AreEqual(4, CountOf(mText, 'atlas delphi . . Nachgeladen/cWert.'),
    'Definition mit Symbolinformation und zwei Verwendungen, nicht extern');
  mFour := ExportWith(4);
  Assert.AreEqual<Integer>(Length(mOne), Length(mFour));
  Assert.IsTrue(CompareMem(@mOne[0], @mFour[0], Length(mOne)), 'andere Bytes mit vier Threads');
end;

procedure TLinterExportScipTests.WritesIndexOfFolder;
var
  mBytes: TBytes;
  mText: string;
begin
  Assert.AreEqual(0, Run(FOutput));
  Assert.IsTrue(TFile.Exists(FOutput));
  mBytes := TFile.ReadAllBytes(FOutput);
  Assert.IsTrue(Length(mBytes) > 0);
  Assert.AreEqual<Integer>($0A, mBytes[0]);
  mText := TextOf(mBytes);
  Assert.Contains(mText, 'Werkzeug.pas');
  Assert.Contains(mText, 'Haupt.pas');
  Assert.Contains(mText, 'atlas delphi . . Werkzeug/TRechner#Summe().');
end;

procedure TLinterExportScipTests.CommandLineKnowsSwitch;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--export-scip', 'atlas.scip']);
  Assert.AreEqual('atlas.scip', mOptions.ExportScipFile);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
  Assert.AreEqual('export-scip', mOptions.RunCommand);
end;

procedure TLinterExportScipTests.FailsWithoutWritableFile;
begin
  // Eine Datei als Ordner der Zieldatei: lässt sich nicht anlegen.
  Assert.AreEqual(3, Run(TPath.Combine(TPath.Combine(FFolder, 'Src' + PathDelim + 'Haupt.pas'), 'x.scip')));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterExportScipTests);

end.
