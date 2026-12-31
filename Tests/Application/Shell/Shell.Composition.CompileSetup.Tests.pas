unit Shell.Composition.CompileSetup.Tests;

// Compile-Host der Komposition: ohne Ordner kein Auftrag, Host ohne Compiler.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Registry,
  Shell.Composition.CompileSetup;

type
  [TestFixture]
  TShellCompileSetupTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Ordner kein Auftrag; der Grund steht in AError.</summary>
    [Test]
    procedure NoFolderNoJob;
    /// <summary>Der Host entsteht ohne laufenden Compiler und lässt sich freigeben.</summary>
    [Test]
    procedure HostWithoutCompiler;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Logging.Providers.Logger,
  Core.Compiler,
  Core.CompileHost;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TShellCompileSetupTests }

procedure TShellCompileSetupTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
end;

procedure TShellCompileSetupTests.TearDown;
begin
  FreeAndNil(FRegistry);
end;

procedure TShellCompileSetupTests.NoFolderNoJob;
var
  mJob: TCoreCompileJob;
  mError: string;
begin
  Assert.IsFalse(TShellCompileSetup.JobFor(FRegistry, '', mJob, mError));
  Assert.AreEqual('Kein Ordner mit Projekt geöffnet', mError);
  Assert.IsFalse(TShellCompileSetup.JobFor(FRegistry, '/tmp/Projekt/A.pas', mJob, mError));
  Assert.AreEqual('Kein Ordner mit Projekt geöffnet', mError);
end;

procedure TShellCompileSetupTests.HostWithoutCompiler;
var
  mServices: TShellCompileSetupServices;
  mHost: TCoreCompileHost;
begin
  mServices := Default(TShellCompileSetupServices);
  mServices.Logger := TLogger.Create;
  mServices.Workspaces :=
    function: TCoreWorkspaceRegistry
    begin
      Result := FRegistry;
    end;
  mHost := TShellCompileSetup.NewHost(mServices);
  try
    Assert.IsNotNull(mHost);
    Assert.IsFalse(mHost.Restricted);
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCompileSetupTests);

end.
