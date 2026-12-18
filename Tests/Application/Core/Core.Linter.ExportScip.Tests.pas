unit Core.Linter.ExportScip.Tests;

// Tests von --export-scip (#3959): Ordner als Ziel schreibt eine SCIP-Datei mit Metadaten, einem Dokument je Unit
// und den Symbolnamen; Befehl export-scip auf der Befehlszeile; ohne beschreibbare Zieldatei Exit-Code 3.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterExportScipTests = class
  private
    FFolder: string;
    FOutput: string;
    function Run(const AOutput: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ordner mit zwei Units: Exit-Code 0, Datei beginnt mit den Metadaten (Feld 1) und nennt beide
    /// Dokumente und das Symbol der Methode.</summary>
    [Test]
    procedure WritesIndexOfFolder;
    /// <summary>--export-scip mit Datei: Befehl export-scip ohne Warnung.</summary>
    [Test]
    procedure CommandLineKnowsSwitch;
    /// <summary>Zieldatei in einem Ordner, der sich nicht anlegen lässt: Exit-Code 3.</summary>
    [Test]
    procedure FailsWithoutWritableFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.Files,
  Core.CommandLine,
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
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'Werkzeug.pas'), cWerkzeug);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Src' + PathDelim + 'Haupt.pas'), cHaupt);
end;

procedure TLinterExportScipTests.TearDown;
begin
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
