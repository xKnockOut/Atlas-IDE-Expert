unit Mcp.Internals.SourceFiles.Tests;

// Dateioperationen für refactor im MCP-Modus (#2150): neue Units als UTF-8 mit BOM und CRLF samt Ordner, Löschen
// mit Grund statt Ausnahme.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpSourceFilesTests = class
  public
    [Test]
    procedure CreatesUnitWithBomCrLfAndFolder;
    [Test]
    procedure DeleteReportsMissingFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Mcp.Internals.EditTools,
  Mcp.Internals.SourceFiles;

function NewFolder: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'atlas-refactor-dateien-' +
    TGUID.NewGuid.ToString.Replace('{', '').Replace('}', ''));
end;

{ TMcpSourceFilesTests }

procedure TMcpSourceFilesTests.CreatesUnitWithBomCrLfAndFolder;
var
  mFolder, mFile, mError: string;
  mBytes: TBytes;
  mBom: TBytes;
  mOperations: TMcpFileOperations;
begin
  mFolder := NewFolder;
  try
    mFile := TPath.Combine(TPath.Combine(mFolder, 'Neu'), 'Probe.Neu.pas');
    mOperations := TMcpSourceFiles.Operations;
    mOperations.CreateFile(mFile, 'unit Probe.Neu;'#10#10'end.'#10);
    mBytes := TFile.ReadAllBytes(mFile);
    mBom := TEncoding.UTF8.GetPreamble;
    Assert.IsTrue((Length(mBytes) > Length(mBom)) and CompareMem(@mBytes[0], @mBom[0], Length(mBom)), 'BOM');
    Assert.Contains(TFile.ReadAllText(mFile, TEncoding.UTF8), 'unit Probe.Neu;'#13#10#13#10'end.');
    Assert.IsTrue(mOperations.DeleteFile(mFile, mError), mError);
    Assert.IsFalse(TFile.Exists(mFile));
  finally
    if TDirectory.Exists(mFolder) then
    begin
      TDirectory.Delete(mFolder, True);
    end;
  end;
end;

procedure TMcpSourceFilesTests.DeleteReportsMissingFile;
var
  mError: string;
  mOperations: TMcpFileOperations;
begin
  mOperations := TMcpSourceFiles.Operations;
  Assert.IsFalse(mOperations.DeleteFile(TPath.Combine(NewFolder, 'Fehlt.pas'), mError));
  Assert.AreNotEqual('', mError, 'Grund des Fehlers');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpSourceFilesTests);

end.
