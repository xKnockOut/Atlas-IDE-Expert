unit Shell.Composition.CodeActions.Tests;

// Code-Aktionen der Komposition: das uses-Umfeld kommt aus dem Arbeitsbereich der Datei; Aktionen an Dateien mit
// Merge-Konflikt entfallen.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.CodeActions;

type
  [TestFixture]
  TShellCodeActionsTests = class
  private
    FFound: Boolean;
    FAskedUri: string;
    function WorkspaceOf(const AUri: string): TShellCodeActionWorkspace;
    function NewServices: TShellCodeActionServices;
    /// <summary>Dienste mit leerem Index und der offenen Unit cVclUri.</summary>
    function OpenDocumentServices: TShellCodeActionServices;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>usesKeep und Namensräume stammen aus dem Arbeitsbereich der gefragten Datei.</summary>
    [Test]
    procedure UsesContextFromWorkspace;
    /// <summary>Aktionen, die eine andere Datei mit Merge-Konflikt ändern, bietet der Server nicht an.</summary>
    [Test]
    procedure DropsActionsOnConflictedFiles;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.CodeActions.Json,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Semantics.Contract;

const
  cVclUri = 'file:///C:/P/Fenster.pas';
  cVclText = 'unit Fenster;'#10'interface'#10'uses Vcl.Forms;'#10'implementation'#10'end.';

{ TShellCodeActionsTests }

function TShellCodeActionsTests.WorkspaceOf(const AUri: string): TShellCodeActionWorkspace;
begin
  FAskedUri := AUri;
  Result := Default(TShellCodeActionWorkspace);
  Result.Found := FFound;
  if FFound then
  begin
    Result.UsesList.Keep := TArray<string>.Create('Vcl.Forms');
    Result.UsesList.Namespaces := TArray<string>.Create('System', 'Vcl');
  end;
end;

function TShellCodeActionsTests.NewServices: TShellCodeActionServices;
begin
  Result := Default(TShellCodeActionServices);
  Result.WorkspaceOf := WorkspaceOf;
end;

function TShellCodeActionsTests.OpenDocumentServices: TShellCodeActionServices;
begin
  Result := NewServices;
  Result.Index := TSymbolIndex.Create;
  Result.Documents := TDocumentStore.Create;
  Result.Documents.Open(cVclUri, 'delphi', 1, cVclText);
end;

/// <summary>Weitere Aktionen, die Konflikt.pas und Sauber.pas ändern.</summary>
function ActionsOnTwoFiles(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mAction: TCodeAction;
begin
  mAction := Default(TCodeAction);
  mAction.Edits := [TTextEdit.Create(TTextRange.Create(0, 0, 0, 0), 'x')];
  mAction.Title := 'Mit Konflikt';
  Result := [TCodeActionsJson.ActionToJson('file:///C:/P/Konflikt.pas', mAction)];
  mAction.Title := 'Ohne Konflikt';
  Result := Result + [TCodeActionsJson.ActionToJson('file:///C:/P/Sauber.pas', mAction)];
end;

procedure TShellCodeActionsTests.DropsActionsOnConflictedFiles;
var
  mServices: TShellCodeActionServices;
  mCodeActions: TShellCodeActions;
  mDispatcher: TJsonRpcDispatcher;
  mRequest, mResponse: TJSONObject;
  mText: string;
begin
  mServices := OpenDocumentServices;
  mServices.ExtraActions := ActionsOnTwoFiles;
  mServices.LanguageLevelFor :=
    function(const AUri: string): string
    begin
      Result := '';
    end;
  mServices.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      if AFileName.Contains('Konflikt') then
      begin
        AText := '<<<<<<< HEAD'#10'======='#10'>>>>>>> x'#10;
      end;
      Result := True;
    end;
  mDispatcher := TJsonRpcDispatcher.Create;
  mCodeActions := TShellCodeActions.Create(mServices);
  try
    mCodeActions.Attach(mDispatcher);
    mRequest := TJSONObject.ParseJSONValue('{"jsonrpc":"2.0","id":1,"method":"textDocument/codeAction","params":' +
      '{"textDocument":{"uri":"' + cVclUri + '"},"range":{"start":{"line":0,"character":0},"end":{"line":0,' +
      '"character":0}},"context":{"diagnostics":[]}}}') as TJSONObject;
    try
      mResponse := mDispatcher.DispatchMessage(mRequest);
      try
        mText := mResponse.ToJSON;
      finally
        mResponse.Free;
      end;
    finally
      mRequest.Free;
    end;
  finally
    mCodeActions.Free;
    mDispatcher.Free;
  end;
  Assert.Contains(mText, 'Ohne Konflikt');
  Assert.DoesNotContain(mText, 'Mit Konflikt');
end;

procedure TShellCodeActionsTests.TearDown;
begin
  FAskedUri := '';
end;

procedure TShellCodeActionsTests.UsesContextFromWorkspace;
var
  mCodeActions: TShellCodeActions;
  mContext: TUsesContext;
begin
  FFound := True;
  mCodeActions := TShellCodeActions.Create(NewServices);
  try
    Assert.IsTrue(mCodeActions.UsesContextOf('file:///tmp/A.pas', mContext));
    Assert.AreEqual('file:///tmp/A.pas', FAskedUri);
    Assert.AreEqual(1, Integer(Length(mContext.Keep)));
    Assert.AreEqual('Vcl.Forms', mContext.Keep[0]);
    Assert.AreEqual(2, Integer(Length(mContext.Namespaces)));
    Assert.IsTrue(Assigned(mContext.Info));
    Assert.IsTrue(Assigned(mContext.Declaring));
  finally
    mCodeActions.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCodeActionsTests);

end.
