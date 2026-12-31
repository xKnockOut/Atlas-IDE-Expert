unit Adapters.JsonRpc.AffectedTests.Tests;

// atlas/affectedTests der Komposition: fehlende URI, kein Arbeitsbereich, Testprogramm der Testunit zusätzlich.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Adapters.JsonRpc.AffectedTests;

type
  [TestFixture]
  TAffectedTestsRequestTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
    FServices: TAffectedTestsServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne textDocument.uri: Fehler InvalidParams.</summary>
    [Test]
    procedure MissingUriInvalidParams;
    /// <summary>Ohne Arbeitsbereich zur URI: Fehler RequestFailed.</summary>
    [Test]
    procedure NoWorkspaceRequestFailed;
    /// <summary>Das Testprogramm der Testunit kommt hinzu, auch wenn es unter den Projektdateien fehlt.</summary>
    [Test]
    procedure TestProgramOfContextAdded;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Impact,
  Editing.Contract.TestUnits,
  Atlas.Common.Testing.AffectedTests.Types,
  Atlas.Common.Logging.Providers.Logger;

const
  cUri = 'file:///C:/Projekt/ATest.pas';
  cProgram = 'C:\Projekt\Tests.dpr';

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

function NoLanguageLevel(const AUri: string): string;
begin
  Result := '';
end;

function NoFiles: TArray<string>;
begin
  Result := nil;
end;

function WithProgram(const AUri: string; out AProgram: TEditingTestProgram): Boolean;
begin
  AProgram := Default(TEditingTestProgram);
  AProgram.FileName := cProgram;
  Result := True;
end;

function DefaultImpact(const AUri: string): TImpactOptions;
begin
  Result := TImpactOptions.Default;
end;

{ TAffectedTestsRequestTests }

procedure TAffectedTestsRequestTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, NoLanguageLevel);
  FServices := Default(TAffectedTestsServices);
  FServices.Workspaces := FRegistry;
  FServices.Settings := FSettings;
  FServices.ReadText := NoText;
  FServices.ProjectFiles := NoFiles;
  FServices.TestProgramOf := WithProgram;
  FServices.ImpactOptions := DefaultImpact;
end;

procedure TAffectedTestsRequestTests.TearDown;
begin
  FServices := Default(TAffectedTestsServices);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
end;

procedure TAffectedTestsRequestTests.MissingUriInvalidParams;
var
  mParams: TJSONObject;
  mCode: Integer;
begin
  mParams := TJSONObject.Create;
  try
    mCode := 0;
    try
      TAffectedTestsRequest.Handle(FServices, mParams, nil).Free;
    except
      on E: EJsonRpcError do
        mCode := E.Code;
    end;
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mCode);
  finally
    mParams.Free;
  end;
end;

procedure TAffectedTestsRequestTests.NoWorkspaceRequestFailed;
var
  mParams: TJSONObject;
  mCode: Integer;
begin
  mParams := TJSONObject.Create;
  try
    mCode := 0;
    try
      TAffectedTestsRequest.QueryFor(FServices, mParams, cUri);
    except
      on E: EJsonRpcError do
        mCode := E.Code;
    end;
    Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, mCode);
  finally
    mParams.Free;
  end;
end;

procedure TAffectedTestsRequestTests.TestProgramOfContextAdded;
var
  mRequest: TAffectedRequest;
begin
  mRequest := TAffectedTestsRequest.RequestFor(FServices, cUri, TServerSettings.Default);
  Assert.AreEqual(1, Integer(Length(mRequest.TestPrograms)));
  Assert.AreEqual(cProgram, mRequest.TestPrograms[0]);
  Assert.AreEqual(0, Integer(Length(mRequest.Files)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAffectedTestsRequestTests);

end.
