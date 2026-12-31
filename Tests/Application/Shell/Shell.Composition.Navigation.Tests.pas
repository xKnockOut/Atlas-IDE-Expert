unit Shell.Composition.Navigation.Tests;

// Navigation des Servers: Lesezeichen der Projektdateien kommen über die Dienste der Komposition, die Namensräume
// des Projekts bei den Navigationen an.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Documents.Contract,
  Shell.Composition.Navigation;

type
  [TestFixture]
  TShellNavigationTests = class
  private
    FDocuments: IDocumentStore;
    FReads: Integer;
    function NewServices: TShellNavigationServices;
    function ReadMarked(const AFileName: string; out AText: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Die Symbolsuche findet Lesezeichen der Projektdateien und liest unveränderte nur einmal.</summary>
    [Test]
    procedure SymbolSearchFindsBookmarks;
    /// <summary>Gesetzte Namensräume liest die Navigation unverändert zurück.</summary>
    [Test]
    procedure SetNamespacesReachesNavigation;
    /// <summary>Die Symbolsuche fragt den Namensindex der Bibliothek über den Dienst (#4020).</summary>
    [Test]
    procedure SymbolSearchAsksLibraryNames;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Documents.Providers.DocumentStore;

const
  cFileName = '/tmp/atlas-navigation-tests/A.pas';
  cDiskText = '// @bookmark Platte'#10'unit A;'#10'end.'#10;

function OneProjectFile: TArray<string>;
begin
  Result := TArray<string>.Create(cFileName);
end;

/// <summary>Antwort von ANavigation auf workspace/symbol mit AQuery als JSON.</summary>
function AskSymbols(ANavigation: TShellNavigation; const AQuery: string): string;
var
  mDispatcher: TJsonRpcDispatcher;
  mRequest, mResponse: TJSONObject;
begin
  mRequest := nil;
  mResponse := nil;
  mDispatcher := TJsonRpcDispatcher.Create;
  try
    ANavigation.Attach(mDispatcher);
    mRequest := TJSONObject.ParseJSONValue(
      '{"jsonrpc":"2.0","id":1,"method":"workspace/symbol","params":{"query":"' + AQuery + '"}}') as TJSONObject;
    mResponse := mDispatcher.DispatchMessage(mRequest);
    Result := mResponse.ToJSON([]).Replace('\/', '/');
  finally
    mResponse.Free;
    mRequest.Free;
    mDispatcher.Free;
  end;
end;

{ TShellNavigationTests }

function TShellNavigationTests.NewServices: TShellNavigationServices;
begin
  Result := Default(TShellNavigationServices);
  Result.Documents := FDocuments;
  Result.ReadText := ReadMarked;
  Result.ProjectFiles := OneProjectFile;
end;

function TShellNavigationTests.ReadMarked(const AFileName: string; out AText: string): Boolean;
begin
  Inc(FReads);
  AText := cDiskText;
  Result := True;
end;

procedure TShellNavigationTests.Setup;
begin
  FDocuments := TDocumentStore.Create;
  FReads := 0;
end;

procedure TShellNavigationTests.TearDown;
begin
  FDocuments := nil;
end;

procedure TShellNavigationTests.SymbolSearchFindsBookmarks;
var
  mServices: TShellNavigationServices;
  mNavigation: TShellNavigation;
  mFirst: string;
begin
  mServices := NewServices;
  mServices.Index := TSymbolIndex.Create;
  mNavigation := TShellNavigation.Create(mServices);
  try
    mFirst := AskSymbols(mNavigation, 'Platte');
    Assert.Contains(mFirst, '"name":"Platte"');
    Assert.Contains(mFirst, 'atlas-navigation-tests/A.pas');
    Assert.AreEqual(mFirst, AskSymbols(mNavigation, 'Platte'));
    Assert.AreEqual(1, FReads);
  finally
    mNavigation.Free;
  end;
end;

procedure TShellNavigationTests.SetNamespacesReachesNavigation;
var
  mNavigation: TShellNavigation;
  mNamespaces: TArray<string>;
begin
  mNavigation := TShellNavigation.Create(NewServices);
  try
    mNavigation.SetNamespaces(TArray<string>.Create('System', 'Vcl'));
    mNamespaces := mNavigation.Namespaces;
    Assert.AreEqual(2, Integer(Length(mNamespaces)));
    Assert.AreEqual('Vcl', mNamespaces[1]);
  finally
    mNavigation.Free;
  end;
end;

procedure TShellNavigationTests.SymbolSearchAsksLibraryNames;
var
  mServices: TShellNavigationServices;
  mNavigation: TShellNavigation;
  mAsked: Integer;
begin
  mAsked := 0;
  mServices := NewServices;
  mServices.Index := TSymbolIndex.Create;
  mServices.LibraryNames :=
    function: TLibraryNames
    begin
      Inc(mAsked);
      Result := Default(TLibraryNames);
    end;
  mNavigation := TShellNavigation.Create(mServices);
  try
    AskSymbols(mNavigation, 'Shell');
    Assert.AreEqual(1, mAsked);
  finally
    mNavigation.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellNavigationTests);

end.
