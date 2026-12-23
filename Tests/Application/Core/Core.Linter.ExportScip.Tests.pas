unit Core.Linter.ExportScip.Tests;

// Tests von --export-scip (#3959): Ordner als Ziel schreibt eine SCIP-Datei mit Metadaten, einem Dokument je Unit
// und den Symbolnamen; Befehl export-scip auf der Befehlszeile; ohne beschreibbare Zieldatei Exit-Code 3; mit einem
// und mit mehreren Arbeitsthreads dieselben Bytes.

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
    /// <summary>Bytes des Exports mit AThreads Arbeitsthreads.</summary>
    function ExportWith(AThreads: Integer): TBytes;
    /// <summary>Schreibt AText als Src\AName.</summary>
    procedure WriteSource(const AName, AText: string);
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
    TPath.Combine(ExtractFilePath(ParamStr(0)), 'TestIndexCache')])));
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

procedure TLinterExportScipTests.WritesIndexOfFolder;
var
  mBytes: TBytes;
  mText: string;
  mByte: Byte;
begin
  Assert.AreEqual(0, Run(FOutput));
  Assert.IsTrue(TFile.Exists(FOutput));
  mBytes := TFile.ReadAllBytes(FOutput);
  Assert.IsTrue(Length(mBytes) > 0);
  Assert.AreEqual<Integer>($0A, mBytes[0]);
  // Bytes einzeln als Zeichen: Die Texte der Datei sind ASCII, die Zahlen dazwischen beliebig.
  mText := '';
  for mByte in mBytes do
  begin
    mText := mText + Char(mByte);
  end;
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
