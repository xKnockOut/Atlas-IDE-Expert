unit Core.Linter.FileFormat.Tests;

// Tests von --check-file-format[=fix] (#4055): Exit-Codes, Ausschlüsse und Zeilenenden aus atlas.json, Korrektur und
// JSON an --output.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterFileFormatTests = class
  private
    FFolder: string;
    /// <summary>APPDATA vor dem Test: Die globale settings.json des Benutzers (format.endOfLine) darf den Lauf nicht
    /// beeinflussen; Setup lenkt APPDATA in den Testordner um.</summary>
    FAppData: string;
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
    /// <summary>format.endOfLine aus atlas.json gilt vor .editorconfig, für die Quelltexte, die auch --format-check
    /// prüft; Formulare und Projektdateien behalten .editorconfig bzw. CRLF.</summary>
    [Test]
    procedure ConfiguredEndOfLineWins;
    /// <summary>Eine nicht lesbare und eine nicht schreibbare Datei sind Fehler, keine Befunde: Exit-Code 3.
    /// </summary>
    [Test]
    procedure UnreadableAndUnwritableFilesAreFailures;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Winapi.Windows,
  Atlas.Text.AppData,
{$ENDIF}
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding,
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
{$IFDEF MSWINDOWS}
  FAppData := TAppData.Roaming;
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FFolder));
{$ENDIF}
end;

procedure TLinterFileFormatTests.TearDown;
begin
{$IFDEF MSWINDOWS}
  Winapi.Windows.SetEnvironmentVariable('APPDATA', PChar(FAppData));
{$ENDIF}
  FAppData := '';
  TFileEncoding.Reader := nil;
  TAtomicFile.Keeper := nil;
  TDirectory.Delete(FFolder, True);
  FFolder := '';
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

procedure TLinterFileFormatTests.ConfiguredEndOfLineWins;
begin
  TFile.WriteAllText(PathOf('atlas.json'), '{"exclude":["Faelle/**"],"format":{"endOfLine":"lf"}}');
  TFile.WriteAllText(PathOf('.editorconfig'), 'root = true'#10'[*]'#10'end_of_line = crlf'#10);
  TFile.WriteAllBytes(PathOf('A.pas'), TBytes.Create($EF, $BB, $BF) + Bytes('unit A;'#10'end.'#10));
  TFile.WriteAllBytes(PathOf('F.dfm'), Bytes('object F: TF'#13#10'end'#13#10));
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--check', FFolder, '--check-file-format']));
  TFile.WriteAllBytes(PathOf('A.pas'), TBytes.Create($EF, $BB, $BF) + Bytes('unit A;'#13#10'end.'#13#10));
  Assert.AreEqual(TFindingsOutput.cExitClean, Run(['--check', FFolder, '--check-file-format=fix']));
  Assert.AreEqual(16, Integer(Length(TFile.ReadAllBytes(PathOf('A.pas')))), 'wieder LF');
end;

/// <summary>Leser, der AName wie eine gesperrte Datei behandelt und alles andere liest.</summary>
function ReaderWithout(const AName: string): TFileBytesReader;
begin
  Result :=
    function(const AFileName: string): TBytes
    begin
      if SameText(ExtractFileName(AFileName), AName) then
      begin
        raise EFOpenError.CreateFmt('%s gesperrt', [AName]);
      end;
      Result := TFile.ReadAllBytes(AFileName);
    end;
end;

procedure TLinterFileFormatTests.UnreadableAndUnwritableFilesAreFailures;
begin
  TFileEncoding.Reader := ReaderWithout('A.pas');
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--check', FFolder, '--check-file-format']));
  Assert.Contains(TFile.ReadAllText(PathOf('out.txt'), TEncoding.UTF8), 'A.pas: ');
  TFileEncoding.Reader := nil;
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Result := TAtomicTargetKind.Replaceable;
      if SameText(ExtractFileName(ATarget), 'A.pas') then
      begin
        Result := TAtomicTargetKind.ReadOnly;
      end;
    end;
  Assert.AreEqual(TFindingsOutput.cExitFailure, Run(['--check', FFolder, '--check-file-format=fix']));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterFileFormatTests);

end.
