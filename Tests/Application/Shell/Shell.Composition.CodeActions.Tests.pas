unit Shell.Composition.CodeActions.Tests;

// Code-Aktionen der Komposition: das uses-Umfeld kommt aus dem Arbeitsbereich der Datei, ohne Arbeitsbereich
// bleibt es leer, Wissen des Index hängt immer daran.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Shell.Composition.CodeActions;

type
  [TestFixture]
  TShellCodeActionsTests = class
  private
    FFound: Boolean;
    FAskedUri: string;
    function WorkspaceOf(const AUri: string): TShellCodeActionWorkspace;
    function NewServices: TShellCodeActionServices;
    /// <summary>Dienste mit der Unit Bekannt im Index, der offenen VCL-Unit cVclUri und dem Namensindex AUnits.
    /// </summary>
    function LibraryServices(const AUnits: TArray<TLibraryNameUnit>): TShellCodeActionServices;
    /// <summary>Units, die UsesContextOf für AName in cVclUri vorschlägt.</summary>
    function Suggested(const AServices: TShellCodeActionServices; const AName: string): string;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>usesKeep und Namensräume stammen aus dem Arbeitsbereich der gefragten Datei.</summary>
    [Test]
    procedure UsesContextFromWorkspace;
    /// <summary>Ohne Arbeitsbereich bleibt das Umfeld leer, Index-Abfragen sind trotzdem gesetzt.</summary>
    [Test]
    procedure UsesContextWithoutWorkspace;
    /// <summary>„Unit einbinden“ kennt auch Units, die nur im Namensindex der Bibliothek stehen (#4020), passend zum
    /// Framework der Datei; was der Index kennt, auch als Mitglied, geht vor.</summary>
    [Test]
    procedure SuggestsUnitsFromLibraryNames;
    /// <summary>Höchstens zehn Units je Name aus dem Namensindex, RTL und VCL zuerst (#4020).</summary>
    [Test]
    procedure LimitsUnitsFromLibraryNames;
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
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Semantics.Contract;

const
  cVclUri = 'file:///C:/P/Fenster.pas';
  cVclText = 'unit Fenster;'#10'interface'#10'uses Vcl.Forms;'#10'implementation'#10'end.';
  cKnownText = 'unit Bekannt;'#10'interface'#10'type'#10'  TFoo = class'#10'    procedure Encode;'#10'  end;'#10 +
    'procedure Vorhanden;'#10'implementation'#10'end.';

/// <summary>Bibliotheks-Unit AUnitName mit einer Routine je Name aus ANames.</summary>
function LibraryUnit(const AUnitName: string; const ANames: TArray<string>): TLibraryNameUnit;
var
  mIndex: Integer;
begin
  Result := Default(TLibraryNameUnit);
  Result.UnitName := AUnitName;
  Result.FileName := 'C:\Lib\' + AUnitName + '.pas';
  SetLength(Result.Names, Length(ANames));
  for mIndex := 0 to High(ANames) do
  begin
    Result.Names[mIndex].Name := ANames[mIndex];
    Result.Names[mIndex].Kind := TIndexSymbolKind.Routine;
  end;
end;

{ TShellCodeActionsTests }

function TShellCodeActionsTests.WorkspaceOf(const AUri: string): TShellCodeActionWorkspace;
begin
  FAskedUri := AUri;
  Result := Default(TShellCodeActionWorkspace);
  Result.Found := FFound;
  if FFound then
  begin
    Result.UsesKeep := TArray<string>.Create('Vcl.Forms');
    Result.Namespaces := TArray<string>.Create('System', 'Vcl');
  end;
end;

function TShellCodeActionsTests.NewServices: TShellCodeActionServices;
begin
  Result := Default(TShellCodeActionServices);
  Result.WorkspaceOf := WorkspaceOf;
end;

function TShellCodeActionsTests.LibraryServices(const AUnits: TArray<TLibraryNameUnit>): TShellCodeActionServices;
var
  mNames: TLibraryNames;
begin
  Result := NewServices;
  Result.Index := TSymbolIndex.Create;
  Result.Index.AddUnit(TIndexExtractor.ExtractText(cKnownText, 'C:\P\Bekannt.pas', nil));
  Result.Documents := TDocumentStore.Create;
  Result.Documents.Open(cVclUri, 'delphi', 1, cVclText);
  mNames := TLibraryNameIndex.Snapshot(AUnits);
  Result.LibraryNamesFor :=
    function(const AUri: string): TLibraryNames
    begin
      Result := mNames;
    end;
end;

function TShellCodeActionsTests.Suggested(const AServices: TShellCodeActionServices; const AName: string): string;
var
  mCodeActions: TShellCodeActions;
  mContext: TUsesContext;
begin
  mCodeActions := TShellCodeActions.Create(AServices);
  try
    Assert.IsTrue(mCodeActions.UsesContextOf(cVclUri, mContext));
    Result := string.Join(' ', mContext.Suggesting(AName));
  finally
    mCodeActions.Free;
  end;
end;

procedure TShellCodeActionsTests.SuggestsUnitsFromLibraryNames;
var
  mServices: TShellCodeActionServices;
begin
  mServices := LibraryServices(TArray<TLibraryNameUnit>.Create(
    LibraryUnit('Fremd', TArray<string>.Create('ShellExecute', 'Vorhanden', 'Encode')),
    LibraryUnit('FMX.Werkzeug', TArray<string>.Create('ShellExecute')),
    LibraryUnit('Winapi.ShellAPI', TArray<string>.Create('ShellExecute'))));
  Assert.AreEqual('Winapi.ShellAPI Fremd', Suggested(mServices, 'shellexecute'));
  Assert.AreEqual('Bekannt', Suggested(mServices, 'Vorhanden'));
  Assert.AreEqual('', Suggested(mServices, 'Encode'));
  Assert.AreEqual('', Suggested(mServices, 'Unbekannt'));
  mServices.LibraryNamesFor := nil;
  Assert.AreEqual('', Suggested(mServices, 'ShellExecute'));
end;

procedure TShellCodeActionsTests.LimitsUnitsFromLibraryNames;
var
  mUnits: TArray<TLibraryNameUnit>;
  mIndex: Integer;
begin
  SetLength(mUnits, 13);
  for mIndex := 0 to 11 do
  begin
    mUnits[mIndex] := LibraryUnit('F' + IntToStr(mIndex), TArray<string>.Create('Laden'));
  end;
  mUnits[12] := LibraryUnit('System.Laden', TArray<string>.Create('Laden'));
  Assert.AreEqual('System.Laden F0 F1 F2 F3 F4 F5 F6 F7 F8', Suggested(LibraryServices(mUnits), 'Laden'));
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
  mServices := LibraryServices(nil);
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

procedure TShellCodeActionsTests.UsesContextWithoutWorkspace;
var
  mCodeActions: TShellCodeActions;
  mContext: TUsesContext;
begin
  FFound := False;
  mCodeActions := TShellCodeActions.Create(NewServices);
  try
    Assert.IsTrue(mCodeActions.UsesContextOf('file:///tmp/B.pas', mContext));
    Assert.AreEqual(0, Integer(Length(mContext.Keep)));
    Assert.AreEqual(0, Integer(Length(mContext.Namespaces)));
    Assert.IsTrue(Assigned(mContext.Info));
  finally
    mCodeActions.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellCodeActionsTests);

end.
