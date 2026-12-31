unit Adapters.JsonRpc.ChangedLines.Tests;

// atlas/changedLines der Komposition (#2405): fehlende URI, kein Arbeitsbereich und die Felder der Anfrage
// (Basis, Tage, Nicht-Übertragenes mit Vorgaben).

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.Registry,
  Core.Workspace.Settings,
  Adapters.JsonRpc.AffectedTests;

type
  [TestFixture]
  TChangedLinesRequestTests = class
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
    /// <summary>Ohne Felder: Abzweig, 30 Tage, Nicht-Übertragenes zählt mit.</summary>
    [Test]
    procedure QueryDefaults;
    [Test]
    procedure QueryReadsFields;
    /// <summary>Ohne openDocuments zählen nur gespeicherte Dateien („Geänderter Code ohne Test“).</summary>
    [Test]
    procedure QueryReadsTheEditorFields;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.History.ChangedLinesReport,
  Core.ChangedLines,
  Core.VersionControlChanges,
  Adapters.JsonRpc.ChangedLines,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Text.Json;

const
  cUri = 'file:///C:/Projekt/Unit1.pas';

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

function NoAccess: TCoreVcsAccess;
begin
  Result := Default(TCoreVcsAccess);
end;

/// <summary>Code des Fehlers, den AHandle auslöst; 0 ohne Fehler.</summary>
function ErrorCodeOf(AHandle: TProc): Integer;
begin
  Result := 0;
  try
    AHandle();
  except
    on E: EJsonRpcError do
      Result := E.Code;
  end;
end;

{ TChangedLinesRequestTests }

procedure TChangedLinesRequestTests.Setup;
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
  FServices.VcsAccess := NoAccess;
end;

procedure TChangedLinesRequestTests.TearDown;
begin
  FServices := Default(TAffectedTestsServices);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
end;

procedure TChangedLinesRequestTests.MissingUriInvalidParams;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, ErrorCodeOf(
      procedure
      begin
        TChangedLinesRequest.Handle(FServices, mParams, nil, nil).Free;
      end));
  finally
    mParams.Free;
  end;
end;

procedure TChangedLinesRequestTests.NoWorkspaceRequestFailed;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('textDocument', TJSONObject.Create.AddPair('uri', cUri));
    Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, ErrorCodeOf(
      procedure
      begin
        TChangedLinesRequest.Handle(FServices, mParams, nil, nil).Free;
      end));
  finally
    mParams.Free;
  end;
end;

procedure TChangedLinesRequestTests.QueryDefaults;
var
  mParams: TJSONObject;
  mQuery: TCoreChangedQuery;
begin
  mParams := TJSONObject.Create;
  try
    mQuery := TChangedLinesRequest.QueryOf(mParams, 'C:\Projekt');
    Assert.AreEqual('C:\Projekt', mQuery.WorkingDir);
    Assert.IsTrue(TChangedBase.Branch = mQuery.Base);
    Assert.AreEqual('', mQuery.Ref);
    Assert.AreEqual(30, mQuery.Days);
    Assert.IsTrue(mQuery.IncludeUncommitted);
  finally
    mParams.Free;
  end;
end;

procedure TChangedLinesRequestTests.QueryReadsFields;
var
  mParams: TJSONObject;
  mQuery: TCoreChangedQuery;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('base', 'days');
    mParams.AddPair('days', TJSONNumber.Create(7));
    mParams.AddPair('ref', 'develop');
    mParams.AddPair('includeUncommitted', TJSONBool.Create(False));
    mQuery := TChangedLinesRequest.QueryOf(mParams, '');
    Assert.IsTrue(TChangedBase.Days = mQuery.Base);
    Assert.AreEqual(7, mQuery.Days);
    Assert.AreEqual('develop', mQuery.Ref);
    Assert.IsFalse(mQuery.IncludeUncommitted);
  finally
    mParams.Free;
  end;
end;

procedure TChangedLinesRequestTests.QueryReadsTheEditorFields;
var
  mParams: TJSONObject;
  mQuery: TCoreChangedQuery;
begin
  mParams := TJsonRead.ParseObject('{"base": "branch"}');
  try
    mQuery := TChangedLinesRequest.QueryOf(mParams, '');
    Assert.IsFalse(mQuery.OpenDocuments);
    Assert.IsFalse(mQuery.OnlyTexts);
    mParams.AddPair('openDocuments', TJSONBool.Create(True));
    mParams.AddPair('onlyTexts', TJSONBool.Create(True));
    mQuery := TChangedLinesRequest.QueryOf(mParams, '');
    Assert.IsTrue(mQuery.OpenDocuments);
    Assert.IsTrue(mQuery.OnlyTexts);
  finally
    mParams.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TChangedLinesRequestTests);

end.
