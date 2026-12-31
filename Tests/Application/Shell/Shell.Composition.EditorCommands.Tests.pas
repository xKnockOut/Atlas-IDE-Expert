unit Shell.Composition.EditorCommands.Tests;

// Befehle des Plugins am Editor aus dem Feature Editing: Anmeldung in beiden Gruppen.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.EditorCommands;

type
  [TestFixture]
  TShellEditorCommandsTests = class
  private
    function NewServices: TShellEditorCommandServices;
  public
    /// <summary>Markierungs- und Textbefehle stehen in executeCommandProvider.</summary>
    [Test]
    procedure RegistersAllCommands;
    /// <summary>Alle lesen nur und laufen nebenläufig.
    /// </summary>
    [Test]
    procedure ReadingCommandsRunConcurrently;
    /// <summary>atlas.server.smartIndent (#1827): falsche Argumente ergeben InvalidParams.</summary>
    [Test]
    procedure SmartIndentRejectsMissingLine;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Lsp.Adapters.Commands,
  Editing.MethodOrder.Protocol,
  Editing.ReorderMember.Protocol,
  Atlas.Common.Semantics.QualifiedNames,
  Editing.SmartIndent.Protocol,
  Editing.LearnedSuggestions.Protocol;

{ TShellEditorCommandsTests }

function TShellEditorCommandsTests.NewServices: TShellEditorCommandServices;
begin
  Result := Default(TShellEditorCommandServices);
  Result.Documents := TDocumentStore.Create;
end;

procedure TShellEditorCommandsTests.RegistersAllCommands;
var
  mEditorCommands: TShellEditorCommands;
  mCommands: TLspCommands;
  mCapability: TJSONObject;
  mText: string;
  mName: string;
begin
  mEditorCommands := nil;
  mCommands := nil;
  try
    mEditorCommands := TShellEditorCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mEditorCommands.RegisterMarkCommands(mCommands);
    mEditorCommands.RegisterTextCommands(mCommands);
    mCapability := mCommands.Capability;
    try
      mText := mCapability.ToJSON;
    finally
      mCapability.Free;
    end;
    for mName in TArray<string>.Create(TMethodOrderProtocol.cCommand, TQualifiedNames.cCommand,
      TSmartIndentProtocol.cCommand, TLearnedSuggestionsProtocol.cSuggestCommand,
      TLearnedSuggestionsProtocol.cListCommand, TLearnedSuggestionsProtocol.cContextCommand,
      TLearnedSuggestionsProtocol.cCheckCommand, TReorderMemberProtocol.cCommand) do
    begin
      Assert.IsTrue(Pos('"' + mName + '"', mText) > 0, mName);
    end;
  finally
    mCommands.Free;
    mEditorCommands.Free;
  end;
end;

procedure TShellEditorCommandsTests.ReadingCommandsRunConcurrently;
var
  mEditorCommands: TShellEditorCommands;
  mCommands: TLspCommands;
  mName: string;
begin
  mEditorCommands := nil;
  mCommands := nil;
  try
    mEditorCommands := TShellEditorCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mEditorCommands.RegisterMarkCommands(mCommands);
    mEditorCommands.RegisterTextCommands(mCommands);
    for mName in TArray<string>.Create(TMethodOrderProtocol.cCommand, TQualifiedNames.cCommand,
      TSmartIndentProtocol.cCommand,
      TLearnedSuggestionsProtocol.cSuggestCommand, TLearnedSuggestionsProtocol.cListCommand,
      TLearnedSuggestionsProtocol.cContextCommand, TLearnedSuggestionsProtocol.cCheckCommand,
      TReorderMemberProtocol.cCommand) do
    begin
      Assert.IsTrue(mCommands.IsConcurrentCommand(mName), mName);
    end;
  finally
    mCommands.Free;
    mEditorCommands.Free;
  end;
end;

procedure TShellEditorCommandsTests.SmartIndentRejectsMissingLine;
var
  mEditorCommands: TShellEditorCommands;
  mCommands: TLspCommands;
  mArguments: TJSONArray;
  mResult: TJSONValue;
begin
  mEditorCommands := nil;
  mCommands := nil;
  mArguments := nil;
  try
    mEditorCommands := TShellEditorCommands.Create(NewServices);
    mCommands := TLspCommands.Create;
    mArguments := TJSONArray.Create;
    mEditorCommands.RegisterTextCommands(mCommands);
    mArguments.Add('file:///tmp/A.pas');
    Assert.WillRaise(
      procedure
      begin
        mResult := mCommands.Execute(TSmartIndentProtocol.cCommand, mArguments);
        mResult.Free;
      end, EJsonRpcError);
  finally
    mArguments.Free;
    mCommands.Free;
    mEditorCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellEditorCommandsTests);

end.
