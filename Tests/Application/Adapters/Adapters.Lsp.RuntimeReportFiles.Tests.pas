unit Adapters.Lsp.RuntimeReportFiles.Tests;

// Dateien für atlas.server.runtimeReport (#74): Datei im Projekt über Unit- oder Dateiname, Ausgabedatei zum
// Hauptquelltext, ohne Projekt bleibt beides leer.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuntimeReportFilesAdapterTests = class
  public
    [Test]
    procedure FileOfByUnitOrFileName;
    [Test]
    procedure OutputFileOfProgramAndPackage;
    [Test]
    procedure ProjectGivesExecutableAndUnitFile;
    [Test]
    procedure WithoutProjectEmpty;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Leaks.Setup,
  Atlas.Common.Documents.Uris,
  Lsp.Contract,
  Adapters.Lsp.RuntimeReportFiles;

function Native(const APath: string): string;
begin
  Result := StringReplace(APath, '\', PathDelim, [rfReplaceAll]);
end;

/// <summary>Adapter mit dem Projekt C:\P\App.dproj (Ausgabe C:\P\Bin) bzw. ohne Projekt.</summary>
function NewFiles(AFound: Boolean): IRuntimeReportFiles;
begin
  Result := TRuntimeReportFilesAdapter.Create(
    function(const AUri: string; out AInput: TLeakSetupInput): Boolean
    begin
      AInput := Default(TLeakSetupInput);
      if AFound then
      begin
        AInput.OutputFolder := Native('C:\P\Bin');
        AInput.MainSource := Native('C:\P\App.dpr');
      end;
      Result := AFound;
    end,
    function(const AFileName: string; out AMainSource: string; out AFiles: TArray<string>): Boolean
    begin
      AMainSource := '';
      // Auch bei False gefüllt: Der Adapter darf die Dateien dann nicht nehmen.
      AFiles := TArray<string>.Create(Native('C:\P\Main.pas'));
      Result := AFound;
    end);
end;

{ TRuntimeReportFilesAdapterTests }

procedure TRuntimeReportFilesAdapterTests.FileOfByUnitOrFileName;
var
  mFiles: TArray<string>;
begin
  mFiles := TArray<string>.Create(Native('C:\P\Kunden.Liste.pas'), Native('C:\P\Main.pas'),
    Native('C:\P\Main.dfm'));
  Assert.AreEqual(Native('C:\P\Kunden.Liste.pas'), TRuntimeReportFilesAdapter.FileOf(mFiles, 'kunden.liste', ''));
  Assert.AreEqual(Native('C:\P\Main.pas'), TRuntimeReportFilesAdapter.FileOf(mFiles, '', 'D:\Build\Src\MAIN.PAS'));
  Assert.AreEqual('', TRuntimeReportFilesAdapter.FileOf(mFiles, 'System.SysUtils', 'System.SysUtils.pas'));
  Assert.AreEqual('', TRuntimeReportFilesAdapter.FileOf(nil, 'Main', ''));
end;

procedure TRuntimeReportFilesAdapterTests.OutputFileOfProgramAndPackage;
begin
  Assert.AreEqual(Native('C:\P\Win32\Debug\') + 'Kunden.exe',
    TRuntimeReportFilesAdapter.OutputFileOf(Native('C:\P\Win32\Debug'), Native('C:\P\Kunden.dpr')));
  Assert.AreEqual(Native('C:\P\Out\') + 'KundenPkg.bpl',
    TRuntimeReportFilesAdapter.OutputFileOf(Native('C:\P\Out\'), Native('C:\P\KundenPkg.dpk')));
end;

procedure TRuntimeReportFilesAdapterTests.ProjectGivesExecutableAndUnitFile;
var
  mFiles: IRuntimeReportFiles;
  mUri: string;
begin
  mFiles := NewFiles(True);
  mUri := TDocumentUris.FromPath(Native('C:\P\App.dproj'));
  Assert.AreEqual(Native('C:\P\Bin\App.exe'), mFiles.ExecutableOf(mUri));
  Assert.AreEqual(Native('C:\P\Main.pas'), mFiles.UnitFileOf(mUri)('Main', ''));
end;

procedure TRuntimeReportFilesAdapterTests.WithoutProjectEmpty;
var
  mFiles: IRuntimeReportFiles;
  mUri: string;
begin
  mFiles := NewFiles(False);
  mUri := TDocumentUris.FromPath(Native('C:\P\App.dproj'));
  Assert.AreEqual('', mFiles.ExecutableOf(mUri));
  Assert.AreEqual('', mFiles.UnitFileOf(mUri)('Main', ''));
end;

initialization
  TDUnitX.RegisterTestFixture(TRuntimeReportFilesAdapterTests);

end.
