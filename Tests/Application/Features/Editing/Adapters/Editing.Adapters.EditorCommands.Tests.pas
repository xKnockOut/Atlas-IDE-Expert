unit Editing.Adapters.EditorCommands.Tests;

// Befehle des Plugins am Editor: Anmeldung beider Features, alle nebenläufig, falsche Argumente als InvalidParams.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Adapters.Commands;

type
  [TestFixture]
  TEditingEditorCommandsTests = class
  private
    FCommands: TLspCommands;
    FMembers: IServerCommandFeature;
    FText: IServerCommandFeature;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Mitglieds- und Textbefehle sind angemeldet; alle lesen nur und laufen nebenläufig.</summary>
    [Test]
    procedure CommandsRunConcurrently;
    /// <summary>atlas.server.smartIndent (#1827): falsche Argumente ergeben InvalidParams.</summary>
    [Test]
    procedure SmartIndentRejectsMissingLine;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.QualifiedNames,
  Editing.Adapters.EditorCommands,
  Editing.Internals.LearnedSuggestions.Protocol,
  Editing.Internals.MethodOrder.Protocol,
  Editing.Internals.PasteAsTypes.Protocol,
  Editing.Internals.ReorderMember.Protocol,
  Editing.Internals.SmartIndent.Protocol;

{ TEditingEditorCommandsTests }

procedure TEditingEditorCommandsTests.Setup;
var
  mServices: TEditingEditorCommandServices;
begin
  mServices := Default(TEditingEditorCommandServices);
  mServices.Documents := TDocumentStore.Create;
  FCommands := TLspCommands.Create;
  FMembers := TEditingMemberCommands.Create(mServices);
  FMembers.RegisterCommands(FCommands);
  FText := TEditingTextCommands.Create(mServices);
  FText.RegisterCommands(FCommands);
end;

procedure TEditingEditorCommandsTests.TearDown;
begin
  FreeAndNil(FCommands);
  FMembers := nil;
  FText := nil;
end;

procedure TEditingEditorCommandsTests.CommandsRunConcurrently;
var
  mName: string;
begin
  for mName in TArray<string>.Create(TMethodOrderProtocol.cCommand, TReorderMemberProtocol.cCommand,
    TEditingTextCommands.cQualifiedNameCommand, TSmartIndentProtocol.cCommand, TLearnedSuggestionsProtocol.cSuggestCommand,
    TLearnedSuggestionsProtocol.cListCommand, TLearnedSuggestionsProtocol.cContextCommand,
    TLearnedSuggestionsProtocol.cCheckCommand, TPasteAsProtocol.cCommand) do
  begin
    Assert.IsTrue(FCommands.IsConcurrentCommand(mName), mName);
  end;
end;

procedure TEditingEditorCommandsTests.SmartIndentRejectsMissingLine;
var
  mArguments: TJSONArray;
  mCode: Integer;
begin
  mCode := 0;
  mArguments := TJSONArray.Create;
  try
    mArguments.Add('file:///tmp/A.pas');
    try
      FCommands.Execute(TSmartIndentProtocol.cCommand, mArguments).Free;
    except
      on E: EJsonRpcError do
        mCode := E.Code;
    end;
  finally
    mArguments.Free;
  end;
  Assert.AreEqual(TJsonRpcErrorCode.cInvalidParams, mCode);
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingEditorCommandsTests);

end.
