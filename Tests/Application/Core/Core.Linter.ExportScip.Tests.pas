unit Core.Linter.ExportScip.Tests;

// Tests von --export-scip (#3959): Ordner als Ziel schreibt eine SCIP-Datei mit Metadaten, einem Dokument je Unit
// und den Symbolnamen; Befehl export-scip auf der Befehlszeile; ohne beschreibbare Zieldatei Exit-Code 3; mit einem
// und mit mehreren Arbeitsthreads dieselben Bytes, auch über ein Projekt mit nachgeladenen Units.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Tests.Scip;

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
    /// <summary>Schreibt AText (Zeilen mit #10) als AName unter FFolder, Ordner mit /.</summary>
    procedure WriteFolderSource(const AName, AText: string);
    /// <summary>Exportiert ATarget unter FFolder mit einem und mit vier Threads, prüft gleiche Bytes und liest die
    /// Datei; gehört dem Aufrufer.</summary>
    function ExportOf(const ATarget: string): TScipTestFile;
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
    /// <summary>Projekt als Ziel mit einer Unit über ..\: Sie bekommt kein Dokument mit absolutem Pfad, ihre Symbole
    /// sind extern.</summary>
    [Test]
    procedure UnitOutsideTheFolderIsExternal;
    /// <summary>Ordner mit einem Projekt und Units, die in keinem stehen: Ihre Verweise untereinander und auf das
    /// Projekt lösen auf, auch Beziehungen; eine Unit daneben, die wie eine des Projekts heißt, verdeckt diese nicht.</summary>
    [Test]
    procedure UnitsWithoutProjectReferToEachOther;
    /// <summary>Eine Unit ohne Projekt heißt wie eine auf dem Suchpfad des Projekts: Das Projekt verweist auf die
    /// des Suchpfads (extern), die Units daneben auf ihre.</summary>
    [Test]
    procedure SearchPathUnitStaysWithItsProject;
    /// <summary>Ordner mit zwei Programmen, deren Unit Main gleich heißt: je Unit eigene Symbolnamen, und jedes
    /// Programm verweist auf seine, mit und ohne Projektgruppe.</summary>
    [Test]
    [TestCase('Ordner', 'False')]
    [TestCase('Projektgruppe', 'True')]
    procedure SameNamedUnitsStaySeparate(AWithGroup: Boolean);
    /// <summary>Projektgruppe als Ziel: je Unit und Programm ihrer Projekte ein Dokument, für die Gruppendatei selbst
    /// keins.</summary>
    [Test]
    procedure ProjectGroupExportsItsProjects;
    /// <summary>memoryBudgetMb gilt für den Export nicht: Auch Routinen, die nur im implementation-Abschnitt stehen,
    /// behalten in einer großen Unit ihren globalen Namen.</summary>
    [Test]
    procedure MemoryBudgetDropsNoSymbols;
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

/// <summary>Projektdatei mit dem Hauptquelltext AMain und den Units AUnits.</summary>
function ProjectText(const AMain: string; const AUnits: array of string): string;
var
  mUnit: string;
begin
  Result := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' + AMain +
    '</MainSource></PropertyGroup><ItemGroup><DelphiCompile Include="$(MainSource)"><MainSource>MainSource' +
    '</MainSource></DelphiCompile>';
  for mUnit in AUnits do
  begin
    Result := Result + '<DCCReference Include="' + mUnit + '"/>';
  end;
  Result := Result + '</ItemGroup></Project>'#13#10;
end;

procedure TLinterExportScipTests.WriteFolderSource(const AName, AText: string);
var
  mFile: string;
begin
  mFile := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
  ForceDirectories(ExtractFileDir(mFile));
  TFile.WriteAllText(mFile, AText.Replace(#10, #13#10));
end;

function TLinterExportScipTests.ExportOf(const ATarget: string): TScipTestFile;
var
  mOne, mFour: TBytes;
  mThreads: string;
begin
  mOne := nil;
  for mThreads in TArray<string>.Create('1', '4') do
  begin
    TSharedUnitListings.Clear;
    Assert.AreEqual(0, TLinterShell.ExportScip(TCommandLineOptions.Parse(['--export-scip', FOutput, '--check',
      TPath.Combine(FFolder, ATarget.Replace('/', PathDelim)), '--threads', mThreads, '--index-cache',
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')])));
    mFour := TFile.ReadAllBytes(FOutput);
    if mOne = nil then
    begin
      mOne := mFour;
    end;
  end;
  Assert.AreEqual<Integer>(Length(mOne), Length(mFour));
  Assert.IsTrue(CompareMem(@mOne[0], @mFour[0], Length(mOne)), 'andere Bytes mit vier Threads');
  Result := TScipTestFile.Create(FOutput);
end;

procedure TLinterExportScipTests.UnitOutsideTheFolderIsExternal;
var
  mFile: TScipTestFile;
begin
  WriteFolderSource('Aussen/App/App.dproj', ProjectText('App.dpr', ['Anfang.pas', '..\Common\Teilen.pas']));
  WriteFolderSource('Aussen/App/App.dpr', 'program App;'#10'uses'#10'  Anfang in ''Anfang.pas'','#10 +
    '  Teilen in ''..\Common\Teilen.pas'';'#10'begin'#10'  Lauf;'#10'end.'#10);
  WriteFolderSource('Aussen/App/Anfang.pas', 'unit Anfang;'#10'interface'#10'uses Teilen;'#10'procedure Lauf;'#10 +
    'implementation'#10'procedure Lauf;'#10'begin'#10'  Teile;'#10'end;'#10'end.'#10);
  WriteFolderSource('Aussen/Common/Teilen.pas', 'unit Teilen;'#10'interface'#10'procedure Teile;'#10 +
    'implementation'#10'procedure Teile;'#10'begin'#10'end;'#10'end.'#10);
  mFile := ExportOf('Aussen/App/App.dproj');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('Anfang.pas|App.dpr', mFile.Paths);
    Assert.AreEqual('. . Teilen/Teile().', mFile.SymbolAt('Anfang.pas', 7, 2));
    Assert.AreEqual('. . Teilen/|. . Teilen/Teile().', mFile.Externals);
  finally
    mFile.Free;
  end;
  // Der gemeinsame Oberordner als Ziel enthält beide.
  mFile := ExportOf('Aussen');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('App/Anfang.pas|App/App.dpr|Common/Teilen.pas', mFile.Paths);
    Assert.AreEqual('', mFile.Externals);
  finally
    mFile.Free;
  end;
end;

procedure TLinterExportScipTests.UnitsWithoutProjectReferToEachOther;
var
  mFile: TScipTestFile;
begin
  WriteFolderSource('Werk/App.dproj', ProjectText('App.dpr', ['Basis.pas']));
  WriteFolderSource('Werk/App.dpr', 'program App;'#10'uses'#10'  Basis in ''Basis.pas'';'#10'begin'#10'end.'#10);
  WriteFolderSource('Werk/Basis.pas', 'unit Basis;'#10'interface'#10'type'#10'  TBasis = class'#10 +
    '    procedure Geh; virtual;'#10'  end;'#10'implementation'#10'uses Hilfe;'#10'procedure TBasis.Geh;'#10'begin'#10 +
    'end;'#10'end.'#10);
  WriteFolderSource('Werk/Tools/Extra.pas', 'unit Extra;'#10'interface'#10'uses Basis;'#10'type'#10 +
    '  TExtra = class(TBasis)'#10'    procedure Geh; override;'#10'  end;'#10'implementation'#10 +
    'procedure TExtra.Geh;'#10'begin'#10'  inherited Geh;'#10'end;'#10'end.'#10);
  WriteFolderSource('Werk/Tools/Noch.pas', 'unit Noch;'#10'interface'#10'uses Extra;'#10'type'#10 +
    '  TNoch = class(TExtra)'#10'    procedure Geh; override;'#10'  end;'#10'implementation'#10 +
    'procedure TNoch.Geh;'#10'var'#10'  E: TExtra;'#10'begin'#10'  inherited Geh;'#10'  E.Geh;'#10'end;'#10'end.'#10);
  WriteFolderSource('Werk/Andere/Basis.pas', 'unit Basis;'#10'interface'#10'type'#10'  TBasis = class'#10'  end;'#10 +
    'implementation'#10'end.'#10);
  mFile := ExportOf('Werk');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('Andere/Basis.pas|App.dpr|Basis.pas|Tools/Extra.pas|Tools/Noch.pas', mFile.Paths);
    Assert.AreEqual('Basis.pas . Basis/', mFile.SymbolAt('App.dpr', 2, 2));
    Assert.AreEqual('Basis.pas . Basis/TBasis#', mFile.SymbolAt('Tools/Extra.pas', 4, 17));
    Assert.AreEqual('Basis.pas . Basis/TBasis#Geh().', mFile.SymbolAt('Tools/Extra.pas', 10, 12));
    Assert.AreEqual('. . Extra/', mFile.SymbolAt('Tools/Noch.pas', 2, 5));
    Assert.AreEqual('. . Extra/TExtra#', mFile.SymbolAt('Tools/Noch.pas', 4, 16));
    Assert.AreEqual('. . Extra/TExtra#Geh().', mFile.SymbolAt('Tools/Noch.pas', 12, 12));
    Assert.AreEqual('. . Extra/TExtra#Geh().', mFile.SymbolAt('Tools/Noch.pas', 13, 4));
    Assert.AreEqual('. . Extra/TExtra#', mFile.RelationsOf('. . Noch/TNoch#'));
    Assert.AreEqual('. . Extra/TExtra#Geh().|Basis.pas . Basis/TBasis#Geh().',
      mFile.RelationsOf('. . Noch/TNoch#Geh().'));
  finally
    mFile.Free;
  end;
end;

procedure TLinterExportScipTests.SearchPathUnitStaysWithItsProject;
const
  cHilfe = 'unit Hilfe;'#10'interface'#10'procedure Hilf;'#10'implementation'#10'procedure Hilf;'#10'begin'#10'end;'#10 +
    'end.'#10;
  cUser = 'unit %s;'#10'interface'#10'procedure Tu;'#10'implementation'#10'uses Hilfe;'#10'procedure Tu;'#10'begin'#10 +
    '  Hilf;'#10'end;'#10'end.'#10;
var
  mFile: TScipTestFile;
begin
  WriteFolderSource('Pfad/Werk/App.dproj', ProjectText('App.dpr', ['Basis.pas']).Replace('</PropertyGroup>',
    '<DCC_UnitSearchPath>..\Fremd</DCC_UnitSearchPath></PropertyGroup>'));
  WriteFolderSource('Pfad/Werk/App.dpr', 'program App;'#10'uses'#10'  Basis in ''Basis.pas'';'#10'begin'#10'end.'#10);
  WriteFolderSource('Pfad/Werk/Basis.pas', Format(cUser, ['Basis']));
  WriteFolderSource('Pfad/Werk/Tools/Hilfe.pas', cHilfe);
  WriteFolderSource('Pfad/Werk/Tools/Extra.pas', Format(cUser, ['Extra']));
  WriteFolderSource('Pfad/Fremd/Hilfe.pas', cHilfe);
  mFile := ExportOf('Pfad/Werk');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('App.dpr|Basis.pas|Tools/Extra.pas|Tools/Hilfe.pas', mFile.Paths);
    Assert.AreEqual('D Tools/Hilfe.pas . Hilfe/Hilf().', mFile.SymbolAt('Tools/Hilfe.pas', 2, 10));
    Assert.AreEqual('Tools/Hilfe.pas . Hilfe/', mFile.SymbolAt('Tools/Extra.pas', 4, 5));
    Assert.AreEqual('Tools/Hilfe.pas . Hilfe/Hilf().', mFile.SymbolAt('Tools/Extra.pas', 7, 2));
    Assert.AreEqual('. . Hilfe/', mFile.SymbolAt('Basis.pas', 4, 5));
    Assert.AreEqual('. . Hilfe/Hilf().', mFile.SymbolAt('Basis.pas', 7, 2));
    Assert.AreEqual('. . Hilfe/|. . Hilfe/Hilf().', mFile.Externals);
  finally
    mFile.Free;
  end;
end;

procedure TLinterExportScipTests.SameNamedUnitsStaySeparate(AWithGroup: Boolean);
var
  mName, mPackage: string;
  mFile: TScipTestFile;
begin
  if AWithGroup then
  begin
    WriteFolderSource('Zwei/Zwei.groupproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
      '<ItemGroup><Projects Include="App\App.dproj"/><Projects Include="Two\Two.dproj"/></ItemGroup></Project>'#10);
  end;
  for mName in TArray<string>.Create('App', 'Two') do
  begin
    WriteFolderSource('Zwei/' + mName + '/' + mName + '.dproj', ProjectText(mName + '.dpr', ['Main.pas']));
    WriteFolderSource('Zwei/' + mName + '/' + mName + '.dpr', 'program ' + mName + ';'#10'uses'#10 +
      '  Main in ''Main.pas'';'#10'begin'#10'  Run;'#10'  Main.Run;'#10'end.'#10);
    WriteFolderSource('Zwei/' + mName + '/Main.pas', 'unit Main;'#10'interface'#10'procedure Run;'#10 +
      'implementation'#10'procedure Run;'#10'begin'#10'end;'#10'end.'#10);
  end;
  mFile := ExportOf('Zwei');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('App/App.dpr|App/Main.pas|Two/Main.pas|Two/Two.dpr', mFile.Paths);
    for mName in TArray<string>.Create('App', 'Two') do
    begin
      mPackage := mName + '/Main.pas . ';
      Assert.AreEqual('D ' + mPackage + 'Main/', mFile.SymbolAt(mName + '/Main.pas', 0, 5));
      Assert.AreEqual('D ' + mPackage + 'Main/Run().', mFile.SymbolAt(mName + '/Main.pas', 2, 10));
      Assert.AreEqual('D . . ' + mName + '/', mFile.SymbolAt(mName + '/' + mName + '.dpr', 0, 8), 'eindeutig');
      Assert.AreEqual(mPackage + 'Main/', mFile.SymbolAt(mName + '/' + mName + '.dpr', 2, 2));
      Assert.AreEqual(mPackage + 'Main/Run().', mFile.SymbolAt(mName + '/' + mName + '.dpr', 4, 2));
      Assert.AreEqual(mPackage + 'Main/', mFile.SymbolAt(mName + '/' + mName + '.dpr', 5, 2));
      Assert.AreEqual(mPackage + 'Main/Run().', mFile.SymbolAt(mName + '/' + mName + '.dpr', 5, 7));
    end;
  finally
    mFile.Free;
  end;
end;

procedure TLinterExportScipTests.ProjectGroupExportsItsProjects;
var
  mName: string;
  mFile: TScipTestFile;
begin
  WriteFolderSource('Gruppe/Alle.groupproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' +
    '<ItemGroup><Projects Include="App\App.dproj"/><Projects Include="Two\Two.dproj"/></ItemGroup></Project>'#10);
  for mName in TArray<string>.Create('App', 'Two') do
  begin
    WriteFolderSource('Gruppe/' + mName + '/' + mName + '.dproj', ProjectText(mName + '.dpr', ['M' + mName + '.pas',
      '..\Gemeinsam.pas']));
    WriteFolderSource('Gruppe/' + mName + '/' + mName + '.dpr', 'program ' + mName + ';'#10'uses'#10'  M' + mName +
      ' in ''M' + mName + '.pas'','#10'  Gemeinsam in ''..\Gemeinsam.pas'';'#10'begin'#10'  Run;'#10'end.'#10);
    WriteFolderSource('Gruppe/' + mName + '/M' + mName + '.pas', 'unit M' + mName + ';'#10'interface'#10 +
      'procedure Run;'#10'implementation'#10'procedure Run;'#10'begin'#10'end;'#10'end.'#10);
  end;
  WriteFolderSource('Gruppe/Gemeinsam.pas', 'unit Gemeinsam;'#10'interface'#10'implementation'#10'end.'#10);
  mFile := ExportOf('Gruppe/Alle.groupproj');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('App/App.dpr|App/MApp.pas|Gemeinsam.pas|Two/MTwo.pas|Two/Two.dpr', mFile.Paths);
    Assert.AreEqual('. . MTwo/Run().', mFile.SymbolAt('Two/Two.dpr', 5, 2));
  finally
    mFile.Free;
  end;
end;

procedure TLinterExportScipTests.MemoryBudgetDropsNoSymbols;
const
  cRoutines = 4000;
var
  mText: TStringBuilder;
  mIndex: Integer;
  mFile: TScipTestFile;
begin
  WriteFolderSource('appdata/Atlas/settings.json', '{"memoryBudgetMb": 1}');
  WriteFolderSource('Gross/App.dproj', ProjectText('App.dpr', ['Viel.pas']));
  WriteFolderSource('Gross/App.dpr', 'program App;'#10'uses'#10'  Viel in ''Viel.pas'';'#10'begin'#10'end.'#10);
  mText := TStringBuilder.Create;
  try
    mText.Append('unit Viel;'#10'interface'#10'implementation'#10);
    for mIndex := 1 to cRoutines do
    begin
      mText.Append(Format('procedure LangerName%d(AErster, AZweiter: Integer);'#10'begin'#10'end;'#10, [mIndex]));
    end;
    mText.Append('end.'#10);
    WriteFolderSource('Gross/Viel.pas', mText.ToString);
  finally
    mText.Free;
  end;
  mFile := ExportOf('Gross');
  try
    Assert.AreEqual('', mFile.Problems);
    Assert.AreEqual('D . . Viel/LangerName1().', mFile.SymbolAt('Viel.pas', 3, 10));
    Assert.AreEqual(Format('D . . Viel/LangerName%d().', [cRoutines]), mFile.SymbolAt('Viel.pas', 3 * cRoutines, 10));
  finally
    mFile.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterExportScipTests);

end.
