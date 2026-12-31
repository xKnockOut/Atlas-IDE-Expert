unit Lsp.Adapters.EditorCommands.Tests;

// Befehle des Plugins am Cursor: Anmeldung, Nebenläufigkeit und Einstellungen der Zeichenkettenliterale je Datei.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands;

type
  [TestFixture]
  TLspEditorCommandsTests = class
  private
    FFeature: IServerCommandFeature;
    FCommands: TLspCommands;
    FAsked: string;
    /// <summary>Einstellungen für AUri; merkt sich die Datei.</summary>
    function SettingsFor(const AUri: string): TServerSettings;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Lesende Befehle laufen nebenläufig, der resourcestring in der Reihenfolge der Nachrichten.</summary>
    [Test]
    procedure ReadingCommandsRunConcurrently;
    /// <summary>„Text in Literal“ holt die Einstellungen der Datei, bevor es die Argumente prüft.</summary>
    [Test]
    procedure ToLiteralAsksForSettings;
    /// <summary>„Text in Literal“ schreibt das Literal mit der Einrückung der Zeile.</summary>
    [Test]
    procedure ToLiteralWritesLiteral;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Lsp.Adapters.EditorCommands,
  Lsp.Internals.ExitPoints,
  Lsp.Internals.ExpressionType,
  Lsp.Internals.InterfaceMethods,
  Lsp.Internals.OverrideMarks,
  Lsp.Internals.Reassigned,
  Lsp.Internals.ResourceStringCommands,
  Lsp.Internals.ValueEdit;

const
  cUri = 'file:///tmp/A.pas';

function NewestLanguage(const AUri: string): string;
begin
  Result := '';
end;

{ TLspEditorCommandsTests }

procedure TLspEditorCommandsTests.Setup;
var
  mServices: TLspEditorCommandServices;
begin
  FAsked := '';
  mServices := Default(TLspEditorCommandServices);
  mServices.Base.Documents := TDocumentStore.Create;
  mServices.Base.Documents.Open(cUri, 'delphi', 1, 'unit A;'#10'  '#10'end.');
  mServices.SettingsFor := SettingsFor;
  mServices.LanguageLevelFor := NewestLanguage;
  FFeature := TLspEditorCommands.Create(mServices);
  FCommands := TLspCommands.Create;
  FFeature.RegisterCommands(FCommands);
end;

procedure TLspEditorCommandsTests.TearDown;
begin
  FreeAndNil(FCommands);
  FFeature := nil;
  FAsked := '';
end;

function TLspEditorCommandsTests.SettingsFor(const AUri: string): TServerSettings;
begin
  FAsked := AUri;
  Result := TServerSettings.Default;
end;

procedure TLspEditorCommandsTests.ReadingCommandsRunConcurrently;
var
  mName: string;
begin
  for mName in TArray<string>.Create(TLspExitPoints.cCommand, TLspReassigned.cCommand, TLspExpressionType.cCommand,
    TLspOverrideMarks.cCommand, TLspInterfaceMethods.cCommand, TLspEditorCommands.cEnumValueCommand,
    TLspValueEdit.cCommand, TLspEditorCommands.cPlainTextCommand, TLspEditorCommands.cToLiteralCommand) do
  begin
    Assert.IsTrue(FCommands.IsConcurrentCommand(mName), mName);
  end;
  Assert.IsFalse(FCommands.IsConcurrentCommand(TResourceStringCommands.cAddCommand));
end;

procedure TLspEditorCommandsTests.ToLiteralAsksForSettings;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(cUri);
    // Ohne Position lehnt der Befehl ab, die Einstellungen der Datei hat er da schon geholt.
    Assert.WillRaise(
      procedure
      var
        mResult: TJSONValue;
      begin
        mResult := FCommands.Execute(TLspEditorCommands.cToLiteralCommand, mArguments);
        mResult.Free;
      end, EJsonRpcError);
    Assert.AreEqual(cUri, FAsked);
  finally
    mArguments.Free;
  end;
end;

procedure TLspEditorCommandsTests.ToLiteralWritesLiteral;
var
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mArguments := TJSONObject.ParseJSONValue('["' + cUri + '", {"line": 1, "character": 2}, "it''s"]') as TJSONArray;
  mResult := nil;
  try
    mResult := FCommands.Execute(TLspEditorCommands.cToLiteralCommand, mArguments);
    Assert.AreEqual('''it''''s''', mResult.Value);
  finally
    mResult.Free;
    mArguments.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspEditorCommandsTests);

end.
