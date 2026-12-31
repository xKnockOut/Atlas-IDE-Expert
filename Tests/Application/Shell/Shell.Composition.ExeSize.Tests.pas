unit Shell.Composition.ExeSize.Tests;

// Befehl atlas.server.exeSize der Komposition (#559): angemeldet; für ein Projekt auf der Platte ohne Map-Datei
// kommt ein Eintrag mit dem Zustand „keine Map“ zurück, kein Fehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Logging.Contract,
  Atlas.Tests.SbomDiskProject,
  Shell.Composition.Workspaces;

type
  [TestFixture]
  TShellExeSizeTests = class
  private
    FProject: TSbomDiskProject;
    FRegistry: TShellWorkspaceRegistry;
    FLogger: ILogger;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AttachRegistersCommand;
    [Test]
    procedure ProjectWithoutMapGivesNoMapState;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands,
  Lsp.Adapters.ExeSize,
  Shell.Composition.ExeSize;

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

{ TShellExeSizeTests }

procedure TShellExeSizeTests.Setup;
var
  mServices: TShellWorkspaceRegistryServices;
begin
  FProject := TSbomDiskProject.Create;
  mServices := Default(TShellWorkspaceRegistryServices);
  FLogger := TLogger.Create;
  mServices.Logger := FLogger;
  mServices.SelectedProject := NoSelection;
  mServices.ActiveProject := NoActive;
  mServices.ReadText := NoText;
  FRegistry := TShellWorkspaceRegistry.Create(mServices);
end;

procedure TShellExeSizeTests.TearDown;
begin
  FreeAndNil(FRegistry);
  FLogger := nil;
  FreeAndNil(FProject);
end;

procedure TShellExeSizeTests.AttachRegistersCommand;
var
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
begin
  mCommands := TLspCommands.Create;
  mArguments := TJSONArray.Create;
  try
    mFeature := TShellExeSize.NewFeature(FRegistry, FLogger);
    mFeature.RegisterCommands(mCommands);
    // Ohne Arguments ist der Befehl bekannt und lehnt sie ab, statt als unbekannt zu gelten.
    Assert.WillRaise(
      procedure
      begin
        mCommands.Execute(TLspExeSize.cCommand, mArguments).Free;
      end, EJsonRpcError);
  finally
    mArguments.Free;
    mCommands.Free;
  end;
end;

procedure TShellExeSizeTests.ProjectWithoutMapGivesNoMapState;
var
  mFeature: IServerCommandFeature;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mResult: TJSONValue;
  mText: string;
begin
  mCommands := TLspCommands.Create;
  mArguments := TJSONArray.Create;
  try
    mFeature := TShellExeSize.NewFeature(FRegistry, FLogger);
    mFeature.RegisterCommands(mCommands);
    mArguments.AddElement(TJSONObject.Create(TJSONPair.Create('project',
      TDocumentUris.FromPath(FProject.ProjectFile))));
    mResult := mCommands.Execute(TLspExeSize.cCommand, mArguments);
    try
      mText := mResult.ToJSON([]);
      Assert.IsTrue(mText.Contains('"state":"noMap"'), mText);
    finally
      mResult.Free;
    end;
  finally
    mArguments.Free;
    mCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellExeSizeTests);

end.
