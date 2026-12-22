/// <summary>Tests für die Komposition von --build (#2303).</summary>
unit Shell.Composition.BackgroundBuild.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Host von --build und die Suche nach der PowerShell.</summary>
  [TestFixture]
  TShellBackgroundBuildTests = class
  private
    /// <summary>Ordner des Tests.</summary>
    FFolder: string;
    /// <summary>Legt das Programm AName im Ordner AParts an; sein Pfad.</summary>
    function AddProgram(const AName: string; const AParts: TArray<string>): string;
  public
    /// <summary>Leerer Ordner.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>PowerShell 7 aus dem Suchpfad geht vor, mit vollem Pfad.</summary>
    [Test]
    procedure PrefersPwshFromPath;
    /// <summary>Ohne PowerShell 7 die Windows PowerShell.</summary>
    [Test]
    procedure FallsBackToWindowsPowerShell;
    /// <summary>Ohne beide leer; der Bau nennt dann den Grund.</summary>
    [Test]
    procedure WithoutAnyItIsEmpty;
    /// <summary>Der Host bringt Prozessläufer, Protokoll, Ordner und die Datei der erkannten Ausgaben mit.</summary>
    [Test]
    procedure HostIsComplete;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Tests.TempFolder,
  Core.BackgroundBuild,
  Core.Workspace.Setup,
  Shell.Composition.BackgroundBuild;

const
  /// <summary>Endung von Programmen.</summary>
  cExtension = {$IFDEF MSWINDOWS}'.exe'{$ELSE}''{$ENDIF};

procedure TShellBackgroundBuildTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasShellBuild' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TShellBackgroundBuildTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
end;

function TShellBackgroundBuildTests.AddProgram(const AName: string; const AParts: TArray<string>): string;
var
  mPart: string;
begin
  Result := FFolder;
  for mPart in AParts do
  begin
    Result := TPath.Combine(Result, mPart);
  end;
  TDirectory.CreateDirectory(Result);
  Result := TPath.Combine(Result, AName + cExtension);
  TFile.WriteAllText(Result, 'MZ');
end;

procedure TShellBackgroundBuildTests.PrefersPwshFromPath;
var
  mProgram: string;
begin
  AddProgram('powershell', ['System32', 'WindowsPowerShell', 'v1.0']);
  mProgram := AddProgram('pwsh', ['PowerShell']);
  Assert.AreEqual(mProgram, TShellBackgroundBuild.PowerShellIn(ExtractFileDir(mProgram), FFolder));
end;

procedure TShellBackgroundBuildTests.FallsBackToWindowsPowerShell;
var
  mProgram: string;
begin
  mProgram := AddProgram('powershell', ['System32', 'WindowsPowerShell', 'v1.0']);
  Assert.AreEqual(mProgram, TShellBackgroundBuild.PowerShellIn(TPath.Combine(FFolder, 'leer'), FFolder));
end;

procedure TShellBackgroundBuildTests.WithoutAnyItIsEmpty;
begin
  Assert.AreEqual('', TShellBackgroundBuild.PowerShellIn('', FFolder));
  Assert.AreEqual('', TShellBackgroundBuild.PowerShellIn('', ''));
end;

procedure TShellBackgroundBuildTests.HostIsComplete;
var
  mHost: TCoreBuildHost;
  mCreated: Integer;
begin
  mCreated := 0;
  mHost := TShellBackgroundBuild.Host(Default(TCoreWorkspaceFactories),
    function: ICompilerProcess
    begin
      Inc(mCreated);
      Result := nil;
    end, TLogger.Create);
  mHost.NewProcess();
  Assert.AreEqual(1, mCreated);
  Assert.IsNotNull(mHost.Logger);
  Assert.AreNotEqual('', mHost.TempFolder);
  Assert.AreNotEqual('', mHost.EditionsFile);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellBackgroundBuildTests);

end.
