/// <summary>Tests der gemeinsamen Basis der Dokumentbefehle: Prüfungen und Zugriff auf die Dienste.</summary>
unit Atlas.Common.Semantics.DocumentCommands.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Atlas.Common.Semantics.DocumentCommands,
  Atlas.Tests.LspRequests;

type
  /// <summary>Macht die geschützten Prüfungen der Basis erreichbar.</summary>
  TOpenCommands = class(TDocumentCommands)
  end;

  [TestFixture]
  TDocumentCommandsTests = class
  private
    FBench: TLspRequestBench;
    FServices: TDocumentCommandServices;
    /// <summary>Code des EJsonRpcError aus ACall; 0 ohne Fehler.</summary>
    function CodeOf(const ACall: TTestLocalMethod): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Code-Aktionen gelten nur eingeschaltet, geöffnet und für die genannten Endungen.</summary>
    [Test]
    procedure TryOpenNeedsSwitchDocumentAndExtension;
    /// <summary>Abgeschaltet oder nicht geöffnet ist RequestFailed.</summary>
    [Test]
    procedure OpenRaisesRequestFailed;
    /// <summary>Zu wenige Argumente sind InvalidParams.</summary>
    [Test]
    procedure RequireRaisesInvalidParams;
    /// <summary>Zahl und Länge einer Liste aus der Antwort, sonst 0.</summary>
    [Test]
    procedure NumberAndCountReadAnswer;
    /// <summary>Die Namensauflösung kennt die Namensräume des Projekts.</summary>
    [Test]
    procedure ResolverUsesNamespaces;
    /// <summary>Eine Datei gibt es auch, wenn sie nur geöffnet ist.</summary>
    [Test]
    procedure SourceExistsForOpenDocument;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Semantics.NameResolver;

const
  cOpenFile = 'C:\P\Kasse.pas';
  cFormFile = 'C:\P\Kasse.dfm';
  cMissingFile = 'C:\P\Fehlt.pas';
  cOff = 'aus';
  cAnswer = '{"zahl":7,"liste":[1,2,3],"text":"x"}';

{ TDocumentCommandsTests }

procedure TDocumentCommandsTests.Setup;
begin
  FBench := TLspRequestBench.Create;
  FBench.OpenText(cOpenFile, 'unit Kasse; end.');
  FBench.OpenText(cFormFile, 'object Kasse: TKasse end');
  FServices := Default(TDocumentCommandServices);
  FServices.Documents := FBench.Store;
  FServices.Index := FBench.Index;
  FServices.Namespaces :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('Atlas');
    end;
end;

procedure TDocumentCommandsTests.TearDown;
begin
  FServices := Default(TDocumentCommandServices);
  FreeAndNil(FBench);
end;

function TDocumentCommandsTests.CodeOf(const ACall: TTestLocalMethod): Integer;
begin
  Result := 0;
  try
    ACall();
  except
    on E: EJsonRpcError do
      Result := E.Code;
  end;
end;

procedure TDocumentCommandsTests.TryOpenNeedsSwitchDocumentAndExtension;
var
  mCommands: TOpenCommands;
  mDocument: ITextDocument;
begin
  mCommands := TOpenCommands.Create(FServices);
  try
    Assert.IsTrue(mCommands.TryOpen(TDocumentUris.FromPath(cOpenFile), True, mDocument), 'geöffnet');
    Assert.IsFalse(mCommands.TryOpen(TDocumentUris.FromPath(cOpenFile), False, mDocument), 'abgeschaltet');
    Assert.IsFalse(mCommands.TryOpen(TDocumentUris.FromPath(cMissingFile), True, mDocument), 'nicht geöffnet');
    Assert.IsFalse(mCommands.TryOpen(TDocumentUris.FromPath(cFormFile), True, mDocument), 'Formular ohne Endung');
    Assert.IsTrue(mCommands.TryOpen(TDocumentUris.FromPath(cFormFile), True, ['.dfm'], mDocument), 'Formular');
  finally
    mCommands.Free;
  end;
end;

procedure TDocumentCommandsTests.OpenRaisesRequestFailed;
var
  mCommands: TOpenCommands;
begin
  mCommands := TOpenCommands.Create(FServices);
  try
    Assert.AreEqual(0, CodeOf(
      procedure
      begin
        mCommands.Open(TDocumentUris.FromPath(cOpenFile), True, cOff);
      end), 'geöffnet');
    Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, CodeOf(
      procedure
      begin
        mCommands.Open(TDocumentUris.FromPath(cOpenFile), False, cOff);
      end), 'abgeschaltet');
    Assert.AreEqual(TJsonRpcErrorCode.cRequestFailed, CodeOf(
      procedure
      begin
        mCommands.Open(TDocumentUris.FromPath(cMissingFile));
      end), 'nicht geöffnet');
  finally
    mCommands.Free;
  end;
end;

procedure TDocumentCommandsTests.RequireRaisesInvalidParams;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add('uri');
    Assert.AreEqual(0, CodeOf(
      procedure
      begin
        TOpenCommands.Require(mArguments, 1, cOff);
      end), 'genug');
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOf(
      procedure
      begin
        TOpenCommands.Require(mArguments, ['uri', 'position']);
      end), 'Position fehlt');
    Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, CodeOf(
      procedure
      begin
        TOpenCommands.Require(nil, 1, cOff);
      end), 'keine Argumente');
  finally
    mArguments.Free;
  end;
end;

procedure TDocumentCommandsTests.NumberAndCountReadAnswer;
var
  mAnswer: TJSONObject;
begin
  mAnswer := TJSONObject.ParseJSONValue(cAnswer) as TJSONObject;
  try
    Assert.AreEqual(7, TOpenCommands.Number(mAnswer, 'zahl'));
    Assert.AreEqual(0, TOpenCommands.Number(mAnswer, 'text'));
    Assert.AreEqual(0, TOpenCommands.Number(mAnswer, 'fehlt'));
    Assert.AreEqual(3, TOpenCommands.Count(mAnswer, 'liste'));
    Assert.AreEqual(0, TOpenCommands.Count(mAnswer, 'zahl'));
  finally
    mAnswer.Free;
  end;
end;

procedure TDocumentCommandsTests.ResolverUsesNamespaces;
var
  mCommands: TOpenCommands;
  mResolver: TNameResolver;
begin
  mCommands := TOpenCommands.Create(FServices);
  try
    mResolver := mCommands.NewResolver;
    try
      Assert.AreEqual(1, Integer(Length(mResolver.Namespaces)));
      Assert.AreEqual('Atlas', mResolver.Namespaces[0]);
    finally
      mResolver.Free;
    end;
  finally
    mCommands.Free;
  end;
end;

procedure TDocumentCommandsTests.SourceExistsForOpenDocument;
var
  mCommands: TOpenCommands;
begin
  mCommands := TOpenCommands.Create(FServices);
  try
    Assert.IsTrue(mCommands.SourceExists(cOpenFile), 'nur geöffnet');
    Assert.IsFalse(mCommands.SourceExists(cMissingFile), 'weder geöffnet noch auf der Platte');
  finally
    mCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDocumentCommandsTests);

end.
