unit Adapters.Mcp.RefactorHost.Tests;

// Quelle des Werkzeugs refactor (#2150): Dateien im Dokumentspeicher öffnen und schließen, Aktionen und Befehle mit
// der URI der Datei weiterreichen, das Objekt dahinter bis zum Ende des Adapters halten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpRefactorHostAdapterTests = class
  public
    [Test]
    procedure OpenAndCloseUseTheStore;
    [Test]
    procedure ActionsGetTheUriAndTheRange;
    [Test]
    procedure ExecutePassesTheCommand;
    [Test]
    procedure OwnerLivesAsLongAsTheAdapter;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Documents.Uris,
  Mcp.Contract.Refactor,
  Adapters.Mcp.RefactorHost;

type
  TFreedProc = reference to procedure;

  /// <summary>Meldet seine Freigabe an AFreed.</summary>
  TOwnerProbe = class(TInterfacedObject)
  private
    FFreed: TFreedProc;
  public
    constructor Create(const AFreed: TFreedProc);
    destructor Destroy; override;
  end;

constructor TOwnerProbe.Create(const AFreed: TFreedProc);
begin
  inherited Create;
  FFreed := AFreed;
end;

destructor TOwnerProbe.Destroy;
begin
  FFreed();
  inherited;
end;

function SampleFile: string;
begin
  Result := IncludeTrailingPathDelimiter(GetCurrentDir) + 'Unit1.pas';
end;

/// <summary>Routinen, die ihre Argumente als Text im Ergebnis zurückgeben.</summary>
function EchoRoutines: TMcpRefactorRoutines;
begin
  Result := Default(TMcpRefactorRoutines);
  Result.ActionsAt :=
    function(const AUri: string; const ARange: TTextRange): TJSONArray
    begin
      Result := TJSONArray.Create;
      Result.Add(AUri);
      Result.Add(ARange.StartPos.Line);
      Result.Add(ARange.EndPos.Line);
    end;
  Result.Execute :=
    function(const ACommand: string; const AArguments: TJSONArray): TJSONValue
    begin
      Result := TJSONString.Create(ACommand + ':' + IntToStr(AArguments.Count));
    end;
end;

{ TMcpRefactorHostAdapterTests }

procedure TMcpRefactorHostAdapterTests.OpenAndCloseUseTheStore;
var
  mDocuments: IDocumentStore;
  mHost: IMcpRefactorHost;
  mDocument: ITextDocument;
begin
  mDocuments := TDocumentStore.Create;
  mHost := TMcpRefactorHostAdapter.Create(mDocuments, EchoRoutines);
  mHost.Open(SampleFile, 'unit Unit1;');
  Assert.IsTrue(mDocuments.TryGet(TDocumentUris.FromPath(SampleFile), mDocument), 'geöffnet');
  Assert.AreEqual('unit Unit1;', mDocument.Text);
  mHost.Close(SampleFile);
  Assert.IsFalse(mDocuments.TryGet(TDocumentUris.FromPath(SampleFile), mDocument), 'geschlossen');
end;

procedure TMcpRefactorHostAdapterTests.ActionsGetTheUriAndTheRange;
var
  mDocuments: IDocumentStore;
  mHost: IMcpRefactorHost;
  mActions: TJSONArray;
begin
  mDocuments := TDocumentStore.Create;
  mHost := TMcpRefactorHostAdapter.Create(mDocuments, EchoRoutines);
  mActions := mHost.Actions(SampleFile, TTextRange.Create(TTextPosition.Create(3, 1), TTextPosition.Create(7, 2)));
  try
    Assert.AreEqual(TDocumentUris.FromPath(SampleFile), mActions.Items[0].Value);
    Assert.AreEqual('3', mActions.Items[1].Value);
    Assert.AreEqual('7', mActions.Items[2].Value);
  finally
    mActions.Free;
  end;
end;

procedure TMcpRefactorHostAdapterTests.ExecutePassesTheCommand;
var
  mDocuments: IDocumentStore;
  mHost: IMcpRefactorHost;
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mDocuments := TDocumentStore.Create;
  mHost := TMcpRefactorHostAdapter.Create(mDocuments, EchoRoutines);
  mResult := nil;
  mArguments := TJSONArray.Create;
  try
    mArguments.Add('a');
    mArguments.Add('b');
    mResult := mHost.Execute('atlas.rename', mArguments);
    Assert.AreEqual('atlas.rename:2', mResult.Value);
  finally
    mResult.Free;
    mArguments.Free;
  end;
end;

procedure TMcpRefactorHostAdapterTests.OwnerLivesAsLongAsTheAdapter;
var
  mDocuments: IDocumentStore;
  mHost: IMcpRefactorHost;
  mRoutines: TMcpRefactorRoutines;
  mFreed: Boolean;
begin
  mFreed := False;
  mDocuments := TDocumentStore.Create;
  mRoutines := EchoRoutines;
  mRoutines.Owner := TOwnerProbe.Create(
    procedure
    begin
      mFreed := True;
    end);
  mHost := TMcpRefactorHostAdapter.Create(mDocuments, mRoutines);
  mRoutines := Default(TMcpRefactorRoutines);
  Assert.IsFalse(mFreed, 'Der Adapter hält das Objekt');
  mHost := nil;
  Assert.IsTrue(mFreed, 'mit dem Adapter freigegeben');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpRefactorHostAdapterTests);

end.
