unit Core.Linter.FileFormat.Tests;

// Tests von --check-file-format[=fix] (#4055): Exit-Codes, Ausschlüsse aus atlas.json, Korrektur und JSON an
// --output.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterFileFormatTests = class
  private
    FFolder: string;
    function PathOf(const AName: string): string;
    function Run(const AArgs: TArray<string>): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne fix Exit-Code 1 und nichts geändert; mit fix Exit-Code 0, BOM und CRLF gesetzt; der
    /// ausgeschlossene Ordner bleibt unberührt.</summary>
    [Test]
    procedure ChecksThenFixes;
    /// <summary>JSON an --output nennt die Datei und den Befund; ungültiges UTF-8 bleibt mit Exit-Code 1.</summary>
    [Test]
    procedure WritesJsonAndKeepsInvalidUtf8;
    /// <summary>--format sarif gibt es hier nicht, ein fehlendes Ziel auch nicht: Exit-Code 3.</summary>
    [Test]
    procedure FailsWithExitCode3;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Findings.Output,
  Core.CommandLine,
  Core.Linter.FileFormat;

function Bytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

{ TLinterFileFormatTests }

procedure TLinterFileFormatTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-checkformat-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Faelle'));
  TFile.WriteAllText(PathOf('atlas.json'), '{"exclude": ["Faelle/**"]}');
  TFile.WriteAllBytes(PathOf('A.pas'), Bytes('unit A;'#10'end.'#10));
  TFile.WriteAllBytes(PathOf('Faelle' + PathDelim + 'F.pas'), Bytes('x'#10));
end;

procedure TLinterFileFormatTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
end;

function TLinterFileFormatTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

function TLinterFileFormatTests.Run(const AArgs: TArray<string>): Integer;
begin
  Result := TLinterFileFormat.Run(TCommandLineOptions.Parse(AArgs + ['--output', PathOf('out.txt')]));
end;

procedure TLinterFileFormatTests.ChecksThenFixes;
begin
  Assert.AreEqual(TFindingsOutput.cExitFindings, Run(['--check', FFolder, '--check-file-format']));
  Assert.Contains(TFile.ReadAllText(PathOf('out.txt'), TEncoding.UTF8), 'A.pas: ');
  Assert.AreEqual(13, Integer(Length(TFile.ReadAllBytes(PathOf('A.pas')))), 'unverändert');
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--check', FFolder, '--check-file-format=fix']));
  Assert.AreEqual(TEncoding.UTF8.GetString(TBytes.Create($EF, $BB, $BF) + Bytes('unit A;'#13#10'end.'#13#10)),
    TEncoding.UTF8.GetString(TFile.ReadAllBytes(PathOf('A.pas'))));
  Assert.AreEqual(2, Integer(Length(TFile.ReadAllBytes(PathOf('Faelle' + PathDelim + 'F.pas')))), 'ausgeschlossen');
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--check', FFolder, '--check-file-format']));
end;

procedure TLinterFileFormatTests.WritesJsonAndKeepsInvalidUtf8;
var
  mJson: TJSONObject;
begin
  TFile.WriteAllBytes(PathOf('A.pas'), Bytes('unit A;'#13#10'// ') + TBytes.Create($FC) + Bytes(#13#10));
  Assert.AreEqual(TFindingsOutput.cExitFindings,
    Run(['--check', FFolder, '--check-file-format=fix', '--format', 'json']));
  mJson := TJsonRead.ParseObject(TFile.ReadAllText(PathOf('out.txt'), TEncoding.UTF8));
  try
    Assert.AreEqual(1, TJsonRead.Int(mJson, 'remaining'));
    Assert.AreEqual('A.pas', TJsonRead.Text(TJsonRead.Objects(mJson, 'findings')[0], 'path'));
  finally
    mJson.Free;
  end;
end;

procedure TLinterFileFormatTests.FailsWithExitCode3;
begin
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--check', FFolder, '--check-file-format', '--format',
    'sarif']));
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--check', PathOf('fehlt'), '--check-file-format']));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterFileFormatTests);

end.
