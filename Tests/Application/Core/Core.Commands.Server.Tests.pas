unit Core.Commands.Server.Tests;

// Abläufe der Befehle am Server selbst: Kompilieren ohne Compiler, Projektwahl und Index ohne Projekte, Neuprüfen und
// erneut versuchen mit der URI aus dem Argument.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.Compiler.Backend,
  Core.Commands.Server,
  Core.Workspace;

type
  [TestFixture]
  TCoreServerCommandsTests = class
  private
    FLog: TArray<string>;
    FCompiled: TArray<string>;
    FRetried: string;
    FRechecks: Integer;
    function NewServices: TCoreServerCommandServices;
    /// <summary>Führt ACommand aus; gibt AArguments frei.</summary>
    function Execute(const ACommand: string; AArguments: TJSONArray): TJSONValue;
    procedure Logged(const AText: string);
    function Compile(const AFileName: string; out AChoice: TCompilerBackendChoice): Boolean;
    function Workspaces(const AUri: string): TArray<TCoreWorkspace>;
    function Retry(const AUri: string): Integer;
    procedure Recheck;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne nutzbaren Compiler meldet Kompilieren einen Fehler, mit URI geht der Pfad an den Compiler.
    /// </summary>
    [Test]
    procedure CompileWithoutBackendFails;
    /// <summary>Ohne Arbeitsbereiche liefert die Projektwahl eine leere Liste, und der Index baut für keinen Ordner
    /// neu auf.</summary>
    [Test]
    procedure WithoutWorkspacesNothingHappens;
    /// <summary>Der Status fragt den Dienst, mit "anonymize" ohne Namen.</summary>
    [Test]
    procedure StatusPassesAnonymize;
    /// <summary>Erneut versuchen gibt die URI weiter, Neuprüfen stößt eine neue Generation an und schreibt ins Log.
    /// </summary>
    [Test]
    procedure RetryAndRecheck;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.ServerStatus,
  Atlas.Common.Logging.Contract,
  Core.CrashCases,
  Lsp.Adapters.Commands;

const
  cRecheck = 'atlas.test.recheck';

type
  TLogLineProc = reference to procedure(const AText: string);

  /// <summary>Sammelt Logzeilen über eine Methodenreferenz.</summary>
  TCollectingLogger = class(TInterfacedObject, ILogger)
  private
    FSink: TLogLineProc;
  public
    constructor Create(const ASink: TLogLineProc);
    procedure Log(ALevel: TLogLevel; const AText: string);
    procedure Debug(const AText: string);
    procedure Info(const AText: string);
    procedure Warning(const AText: string);
    procedure Error(const AText: string);
  end;

{ TCollectingLogger }

constructor TCollectingLogger.Create(const ASink: TLogLineProc);
begin
  inherited Create;
  FSink := ASink;
end;

procedure TCollectingLogger.Log(ALevel: TLogLevel; const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Debug(const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Info(const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Warning(const AText: string);
begin
  FSink(AText);
end;

procedure TCollectingLogger.Error(const AText: string);
begin
  FSink(AText);
end;

{ TCoreServerCommandsTests }

function TCoreServerCommandsTests.NewServices: TCoreServerCommandServices;
begin
  Result := Default(TCoreServerCommandServices);
  Result.Logger := TCollectingLogger.Create(Logged);
  Result.Status :=
    function(AAnonymize: Boolean): TJSONObject
    begin
      Result := TJSONObject.Create;
      Result.AddPair('anonymous', TJSONBool.Create(AAnonymize));
    end;
  Result.Compile := Compile;
  Result.Workspaces := Workspaces;
  Result.RetryCrashCase := Retry;
  Result.Recheck := Recheck;
  Result.ActiveProject :=
    function: string
    begin
      Result := '';
    end;
end;

function TCoreServerCommandsTests.Execute(const ACommand: string; AArguments: TJSONArray): TJSONValue;
var
  mServerCommands: TCoreServerCommands;
  mCommands: TLspCommands;
begin
  mServerCommands := nil;
  mCommands := nil;
  try
    mServerCommands := TCoreServerCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mServerCommands.RegisterStatusCommand(mCommands);
    mServerCommands.RegisterActionCommands(mCommands, cRecheck);
    Result := mCommands.Execute(ACommand, AArguments);
  finally
    AArguments.Free;
    mCommands.Free;
    mServerCommands.Free;
  end;
end;

procedure TCoreServerCommandsTests.Logged(const AText: string);
begin
  FLog := FLog + [AText];
end;

function TCoreServerCommandsTests.Compile(const AFileName: string; out AChoice: TCompilerBackendChoice): Boolean;
begin
  FCompiled := FCompiled + [AFileName];
  AChoice := TCompilerBackendChoice.Unavailable('Kein Compiler', 'Delphi installieren');
  Result := False;
end;

function TCoreServerCommandsTests.Workspaces(const AUri: string): TArray<TCoreWorkspace>;
begin
  Result := nil;
end;

function TCoreServerCommandsTests.Retry(const AUri: string): Integer;
begin
  FRetried := AUri;
  Result := 1;
end;

procedure TCoreServerCommandsTests.Recheck;
begin
  Inc(FRechecks);
end;

procedure TCoreServerCommandsTests.TearDown;
begin
  FLog := nil;
  FCompiled := nil;
  FRetried := '';
  FRechecks := 0;
end;

procedure TCoreServerCommandsTests.CompileWithoutBackendFails;
var
  mArguments: TJSONArray;
begin
  Assert.WillRaise(
    procedure
    begin
      Execute(TCoreServerCommands.cCompileCommand, TJSONArray.Create).Free;
    end, EJsonRpcError);
  mArguments := TJSONArray.Create;
  mArguments.Add('file:///tmp/Projekt.dpr');
  Assert.WillRaise(
    procedure
    begin
      Execute(TCoreServerCommands.cCompileCommand, mArguments).Free;
    end, EJsonRpcError);
  Assert.AreEqual(2, Integer(Length(FCompiled)));
  Assert.AreEqual('', FCompiled[0]);
  Assert.AreEqual(TDocumentUris.ToPath('file:///tmp/Projekt.dpr'), FCompiled[1]);
end;

procedure TCoreServerCommandsTests.WithoutWorkspacesNothingHappens;
var
  mAnswer: TJSONValue;
begin
  mAnswer := Execute(TCoreServerCommands.cSelectProjectCommand, TJSONArray.Create);
  try
    Assert.IsTrue(mAnswer is TJSONObject);
  finally
    mAnswer.Free;
  end;
  Execute(TCoreServerCommands.cRebuildIndexCommand, TJSONArray.Create).Free;
  Assert.AreEqual(1, Integer(Length(FLog)));
  Assert.AreEqual('Index wird für 0 Ordner neu aufgebaut', FLog[0]);
end;

procedure TCoreServerCommandsTests.StatusPassesAnonymize;
var
  mAnswer: TJSONValue;
begin
  mAnswer := Execute(cStatusCommand, TJSONArray.Create);
  try
    Assert.AreEqual('{"anonymous":false}', mAnswer.ToJSON([]));
  finally
    mAnswer.Free;
  end;
  mAnswer := Execute(cStatusCommand, TJSONObject.ParseJSONValue('[{"anonymize":true}]') as TJSONArray);
  try
    Assert.AreEqual('{"anonymous":true}', mAnswer.ToJSON([]));
  finally
    mAnswer.Free;
  end;
end;

procedure TCoreServerCommandsTests.RetryAndRecheck;
var
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  mArguments.Add('file:///tmp/A.pas');
  mAnswer := Execute(TCoreCrashCases.cRetryCommand, mArguments);
  try
    Assert.AreEqual('1', mAnswer.Value);
  finally
    mAnswer.Free;
  end;
  Assert.AreEqual('file:///tmp/A.pas', FRetried);
  Execute(cRecheck, TJSONArray.Create).Free;
  Assert.AreEqual(1, FRechecks);
  Assert.AreEqual('Alle Dateien werden neu geprüft', FLog[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreServerCommandsTests);

end.
