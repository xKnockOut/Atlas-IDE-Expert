unit Mcp.Internals.Tools.FileFormat.Tests;

// Tests von check_file_format (#4055): Anmeldung als schreibendes Werkzeug mit Schema, Prüfen ohne zu schreiben,
// Korrektur mit fix als JSON, in der IDE offene Dateien bleiben liegen, Eintrag im Protokoll und Pfade außerhalb des
// Arbeitsbereichs als Werkzeugfehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.IdePluginFake,
  Mcp.Contract.Process;

type
  [TestFixture]
  TMcpFileFormatToolTests = class
  private
    FFolder: string;
    /// <summary>Laufende IDE; FProcess hält sie.</summary>
    FPlugin: TIdePluginFake;
    FProcess: IMcpProcessHost;
    /// <summary>Protokollzeilen des letzten Aufrufs.</summary>
    FAudit: string;
    function PathOf(const AName: string): string;
    /// <summary>Text der Antwort auf check_file_format mit AArguments; AIsError aus isError.</summary>
    function Call(const AArguments: string; out AIsError: Boolean): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RegistersToolWithSchema;
    /// <summary>Ohne fix nennt die Antwort den Befund, die Datei bleibt.</summary>
    [Test]
    procedure ChecksWithoutWriting;
    /// <summary>fix korrigiert BOM und Zeilenenden; die JSON-Antwort nennt, was behoben ist.</summary>
    [Test]
    procedure FixCorrectsAndReportsJson;
    /// <summary>In der IDE offene Dateien, gespeichert oder nicht, lässt fix liegen und nennt den Grund; die übrigen
    /// korrigiert es und schreibt sie ins Protokoll.</summary>
    [Test]
    procedure FixLeavesFilesOpenInIde;
    [Test]
    procedure PathOutsideWorkspaceIsToolError;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Mcp.Internals.EditTools,
  Mcp.Internals.Paths,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.FileFormat;

function Bytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

{ TMcpFileFormatToolTests }

procedure TMcpFileFormatToolTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-mcpformat-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
  TFile.WriteAllBytes(PathOf('A.pas'), Bytes('unit A;'#10'end.'#10));
  FPlugin := TIdePluginFake.Create;
  FProcess := FPlugin;
end;

procedure TMcpFileFormatToolTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
  FAudit := '';
  FPlugin := nil;
  FProcess := nil;
end;

function TMcpFileFormatToolTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

/// <summary>Text der Antwort von AServer auf check_file_format mit AArguments.</summary>
function CallTool(AServer: TMcpServer; const AArguments: string; out AIsError: Boolean): string;
var
  mParams: TJSONObject;
  mAnswer: TJSONObject;
begin
  mParams := TJsonRead.ParseObject('{"name":"check_file_format","arguments":' + AArguments + '}');
  try
    mAnswer := AServer.CallTool(mParams);
    try
      AIsError := mAnswer.GetValue<Boolean>('isError', False);
      Result := mAnswer.GetValue<TJSONArray>('content').Items[0].GetValue<string>('text');
    finally
      mAnswer.Free;
    end;
  finally
    mParams.Free;
  end;
end;

function TMcpFileFormatToolTests.Call(const AArguments: string; out AIsError: Boolean): string;
var
  mServer: TMcpServer;
  mGuard: TMcpPathGuard;
  mEdit: TMcpEditTools;
  mContext: TMcpToolContext;
begin
  FAudit := '';
  mServer := TMcpServer.Create('Atlas', '0');
  mEdit := TMcpEditTools.Create(nil, nil, nil, nil, nil);
  try
    mEdit.Audit :=
      procedure(const AText: string)
      begin
        FAudit := FAudit + AText + #10;
      end;
    mGuard := TMcpPathGuard.Create(FFolder);
    try
      mContext := Default(TMcpToolContext);
      mContext.Server := mServer;
      mContext.Root := FFolder;
      mContext.Guard := mGuard;
      mContext.Edit := mEdit;
      mContext.Adapters.Process := FProcess;
      RegisterFileFormatTool(mContext);
      Result := CallTool(mServer, AArguments, AIsError);
    finally
      mGuard.Free;
    end;
  finally
    mEdit.Free;
    mServer.Free;
  end;
end;

procedure TMcpFileFormatToolTests.RegistersToolWithSchema;
var
  mServer: TMcpServer;
  mContext: TMcpToolContext;
  mListed: TJSONObject;
  mTool: TJSONValue;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mContext := Default(TMcpToolContext);
    mContext.Server := mServer;
    RegisterFileFormatTool(mContext);
    mListed := mServer.ListTools;
    try
      Assert.AreEqual(1, Integer(mListed.GetValue<TJSONArray>('tools').Count));
      mTool := mListed.GetValue<TJSONArray>('tools').Items[0];
      Assert.AreEqual('check_file_format', mTool.GetValue<string>('name'));
      Assert.IsNotNull(mTool.GetValue<TJSONObject>('inputSchema').GetValue<TJSONObject>('properties').GetValue('fix'));
    finally
      mListed.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TMcpFileFormatToolTests.ChecksWithoutWriting;
var
  mIsError: Boolean;
  mText: string;
begin
  mText := Call('{}', mIsError);
  Assert.IsFalse(mIsError, mText);
  Assert.Contains(mText, 'A.pas: ');
  Assert.AreEqual(13, Integer(Length(TFile.ReadAllBytes(PathOf('A.pas')))));
end;

procedure TMcpFileFormatToolTests.FixCorrectsAndReportsJson;
var
  mIsError: Boolean;
  mJson: TJSONObject;
begin
  mJson := TJsonRead.ParseObject(Call('{"path":"A.pas","fix":true,"format":"json"}', mIsError));
  try
    Assert.IsFalse(mIsError);
    Assert.AreEqual(0, TJsonRead.Int(mJson, 'remaining'));
    Assert.AreEqual(1, TJsonRead.Int(mJson, 'fixedFiles'));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(18, Integer(Length(TFile.ReadAllBytes(PathOf('A.pas')))), 'BOM und zwei CR mehr');
end;

procedure TMcpFileFormatToolTests.FixLeavesFilesOpenInIde;
var
  mIsError: Boolean;
  mJson: TJSONObject;
  mEntries: TArray<TJSONObject>;
begin
  TFile.WriteAllBytes(PathOf('B.pas'), Bytes('unit B;'#10));
  TFile.WriteAllBytes(PathOf('C.pas'), Bytes('unit C;'#10));
  FPlugin.Publish('"files":[' + TJsonText.Quote(PathOf('A.pas')) + '],"open":[' + TJsonText.Quote(PathOf('A.pas')) +
    ',' + TJsonText.Quote(PathOf('B.pas')) + ']');
  mJson := TJsonRead.ParseObject(Call('{"fix":true,"format":"json"}', mIsError));
  try
    Assert.IsFalse(mIsError);
    Assert.AreEqual(1, TJsonRead.Int(mJson, 'fixedFiles'));
    Assert.AreEqual(2, TJsonRead.Int(mJson, 'remaining'));
    mEntries := TJsonRead.Objects(mJson, 'findings');
    Assert.AreNotEqual('', TJsonRead.Text(mEntries[0], 'notCorrected'));
    Assert.AreNotEqual('', TJsonRead.Text(mEntries[1], 'notCorrected'));
    Assert.AreEqual('', TJsonRead.Text(mEntries[2], 'notCorrected'));
  finally
    mJson.Free;
  end;
  Assert.AreEqual(13, Integer(Length(TFile.ReadAllBytes(PathOf('A.pas')))), 'ungespeichert');
  Assert.AreEqual(8, Integer(Length(TFile.ReadAllBytes(PathOf('B.pas')))), 'offen');
  Assert.AreEqual(12, Integer(Length(TFile.ReadAllBytes(PathOf('C.pas')))), 'korrigiert');
  Assert.Contains(FAudit, 'check_file_format');
  Assert.Contains(FAudit, 'C.pas');
  Assert.DoesNotContain(FAudit, 'B.pas');
  // Nur prüfen schreibt nichts ins Protokoll.
  Call('{}', mIsError);
  Assert.AreEqual('', FAudit);
end;

procedure TMcpFileFormatToolTests.PathOutsideWorkspaceIsToolError;
var
  mIsError: Boolean;
begin
  Call('{"path":' + TJsonText.Quote(TPath.GetTempPath) + '}', mIsError);
  Assert.IsTrue(mIsError);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpFileFormatToolTests);

end.
