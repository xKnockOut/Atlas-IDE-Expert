unit Shell.Composition.ChangedLines.Tests;

// atlas/changedLines der Komposition (#2405): fehlende URI, kein Arbeitsbereich und die Felder der Anfrage
// (Basis, Tage, Nicht-Übertragenes mit Vorgaben).

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Workspaces,
  Shell.Composition.Settings,
  Shell.Composition.AffectedTests;

type
  [TestFixture]
  TShellChangedLinesRequestTests = class
  private
    FRegistry: TShellWorkspaceRegistry;
    FSettings: TShellSettings;
    FServices: TShellAffectedTestsServices;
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
  Shell.Composition.ChangedLines,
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

{ TShellChangedLinesRequestTests }

procedure TShellChangedLinesRequestTests.Setup;
var
  mRegistry: TShellWorkspaceRegistryServices;
begin
  mRegistry := Default(TShellWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TShellWorkspaceRegistry.Create(mRegistry);
  FSettings := TShellSettings.Create(FRegistry, NoLanguageLevel);
  FServices := Default(TShellAffectedTestsServices);
  FServices.Workspaces := FRegistry;
  FServices.Settings := FSettings;
end;

procedure TShellChangedLinesRequestTests.TearDown;
begin
  FServices := Default(TShellAffectedTestsServices);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
end;

procedure TShellChangedLinesRequestTests.MissingUriInvalidParams;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, ErrorCodeOf(
      procedure
      begin
        TShellChangedLinesRequest.Handle(FServices, mParams, nil, nil).Free;
      end));
  finally
    mParams.Free;
  end;
end;

procedure TShellChangedLinesRequestTests.NoWorkspaceRequestFailed;
var
  mParams: TJSONObject;
begin
  mParams := TJSONObject.Create;
  try
    mParams.AddPair('textDocument', TJSONObject.Create.AddPair('uri', cUri));
    Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, ErrorCodeOf(
      procedure
      begin
        TShellChangedLinesRequest.Handle(FServices, mParams, nil, nil).Free;
      end));
  finally
    mParams.Free;
  end;
end;

procedure TShellChangedLinesRequestTests.QueryDefaults;
var
  mParams: TJSONObject;
  mQuery: TCoreChangedQuery;
begin
  mParams := TJSONObject.Create;
  try
    mQuery := TShellChangedLinesRequest.QueryOf(mParams, 'C:\Projekt');
    Assert.AreEqual('C:\Projekt', mQuery.WorkingDir);
    Assert.IsTrue(TChangedBase.Branch = mQuery.Base);
    Assert.AreEqual('', mQuery.Ref);
    Assert.AreEqual(30, mQuery.Days);
    Assert.IsTrue(mQuery.IncludeUncommitted);
  finally
    mParams.Free;
  end;
end;

procedure TShellChangedLinesRequestTests.QueryReadsFields;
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
    mQuery := TShellChangedLinesRequest.QueryOf(mParams, '');
    Assert.IsTrue(TChangedBase.Days = mQuery.Base);
    Assert.AreEqual(7, mQuery.Days);
    Assert.AreEqual('develop', mQuery.Ref);
    Assert.IsFalse(mQuery.IncludeUncommitted);
  finally
    mParams.Free;
  end;
end;

procedure TShellChangedLinesRequestTests.QueryReadsTheEditorFields;
var
  mParams: TJSONObject;
  mQuery: TCoreChangedQuery;
begin
  mParams := TJsonRead.ParseObject('{"base": "branch"}');
  try
    mQuery := TShellChangedLinesRequest.QueryOf(mParams, '');
    Assert.IsFalse(mQuery.OpenDocuments);
    Assert.IsFalse(mQuery.OnlyTexts);
    mParams.AddPair('openDocuments', TJSONBool.Create(True));
    mParams.AddPair('onlyTexts', TJSONBool.Create(True));
    mQuery := TShellChangedLinesRequest.QueryOf(mParams, '');
    Assert.IsTrue(mQuery.OpenDocuments);
    Assert.IsTrue(mQuery.OnlyTexts);
  finally
    mParams.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellChangedLinesRequestTests);

end.
