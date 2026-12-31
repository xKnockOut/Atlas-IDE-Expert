unit Framework.Server.Tests;

// Tests für die Plattformdienste des Servers (#1109): kanonische Pfade,
// eigene Prozessnummer und die Dienste, die der Start vor jedem Modus einsetzt.
// Ersetzendes Umbenennen prüft Atlas.Common.Documents.AtomicFile.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TServerPlatformTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CanonicalizePathKeepsExistingFile;
    [Test]
    procedure CurrentProcessIdIsRunning;
    /// <summary>InstallGuards setzt TAtomicFile.Keeper: Rechte, Schreibschutz und Hardlinks bleiben. Was er je
    /// Plattform tut, prüfen die Tests von AtomicReplace.</summary>
    [Test]
    procedure GuardsKeepFileRights;
  end;

implementation

uses
{$IFDEF MSWINDOWS}
  Atlas.Windows.Diagnostics.StackGuard,
  Atlas.Windows.Documents.AtomicReplace,
  Atlas.Windows.Documents.SharedRead,
{$ELSE}
  Atlas.Linux.Documents.AtomicReplace,
{$ENDIF}
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.AtomicFile,
  Framework.Server,
  Atlas.Tests.TempFolder;

{ TServerPlatformTests }

procedure TServerPlatformTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasPlatform-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TServerPlatformTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

procedure TServerPlatformTests.CanonicalizePathKeepsExistingFile;
var
  mFileName, mCanonical: string;
begin
  mFileName := TPath.Combine(FFolder, 'Unit1.pas');
  TFile.WriteAllText(mFileName, 'unit Unit1;');
  mCanonical := TServerPlatform.CanonicalizePath(mFileName);
  Assert.IsTrue(TFile.Exists(mCanonical), mCanonical);
  Assert.AreEqual(mCanonical, TServerPlatform.CanonicalizePath(mCanonical), 'stabil');
  Assert.AreEqual('Unit1.pas', ExtractFileName(mCanonical));
end;

procedure TServerPlatformTests.CurrentProcessIdIsRunning;
begin
  Assert.IsTrue(TServerPlatform.CurrentProcessId > 0);
  Assert.IsTrue(TProcessInstances.Running(TServerPlatform.CurrentProcessId));
end;

/// <summary>Nimmt heraus, was InstallGuards eingesetzt hat, damit andere Tests ohne Plattform laufen.</summary>
procedure RemoveGuards;
begin
{$IFDEF MSWINDOWS}
  TWindowsAtomicReplace.Uninstall;
  TWindowsSharedRead.Uninstall;
  TWindowsStackGuard.Uninstall;
{$ELSE}
  TLinuxAtomicReplace.Uninstall;
{$ENDIF}
end;

procedure TServerPlatformTests.GuardsKeepFileRights;
begin
  RemoveGuards;
  Assert.IsFalse(Assigned(TAtomicFile.Keeper));
  TServerPlatform.InstallGuards;
  try
    Assert.IsTrue(Assigned(TAtomicFile.Keeper));
  finally
    RemoveGuards;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TServerPlatformTests);

end.
