unit Shell.Composition.Refactorings.Parts.Tests;

// Teile der Refactorings des Servers einzeln: Jeder Teil meldet nur seine eigenen Befehle an.

interface

uses
  DUnitX.TestFramework,
  Shell.Composition.Refactorings.Services;

type
  [TestFixture]
  TShellRefactoringPartsTests = class
  private
    FServices: TShellRefactoringServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Teil meldet nur seine eigenen Befehle an.</summary>
    [Test]
    procedure EachPartRegistersItsCommands;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Documents.Providers.DocumentStore,
  Lsp.Adapters.Commands,
  Editing.ChangeSignature.Protocol,
  Editing.SafeDelete.Protocol,
  Editing.TypeAlias.Protocol,
  Editing.DisableWarning.Protocol,
  Lsp.Internals.StepFilter,
  Lsp.Internals.MethodBreakpoints,
  Editing.UnitRename.Protocol,
  Editing.RaiseVisibility.Protocol,
  Editing.SplitUnit.Protocol,
  Shell.Composition.Refactorings.Structure,
  Shell.Composition.Refactorings.SplitUnit,
  Shell.Composition.Refactorings.Visibility,
  Shell.Composition.Refactorings.Conversions,
  Shell.Composition.Refactorings.Types,
  Shell.Composition.Refactorings.Fixes,
  Shell.Composition.Refactorings.Editing,
  Lsp.Adapters.Stepping,
  Lsp.Adapters.MethodBreakpoints,
  Shell.Composition.Refactorings.TestSupport,
  Atlas.Common.Semantics.Contract;

/// <summary>Einstellungen der Refactorings: alles aus.</summary>
function NoSettings(const AUri: string): TRefactoringSettings;
begin
  Result := Default(TRefactoringSettings);
end;

/// <summary>Befehle, die APart anmeldet, als JSON; gibt APart frei.</summary>
function CommandsOf(APart: TShellRefactoringPart): string; overload;
var
  mCommands: TLspCommands;
  mCapability: TJSONObject;
begin
  mCommands := TLspCommands.Create;
  try
    APart.Register(mCommands);
    mCapability := mCommands.Capability;
    try
      Result := mCapability.ToJSON;
    finally
      mCapability.Free;
    end;
  finally
    mCommands.Free;
    APart.Free;
  end;
end;

/// <summary>Befehle, die AFeature anmeldet, als JSON.</summary>
function CommandsOf(const AFeature: IServerCommandFeature): string; overload;
var
  mCommands: TLspCommands;
  mCapability: TJSONObject;
begin
  mCommands := TLspCommands.Create;
  try
    AFeature.RegisterCommands(mCommands);
    mCapability := mCommands.Capability;
    try
      Result := mCapability.ToJSON;
    finally
      mCapability.Free;
    end;
  finally
    mCommands.Free;
  end;
end;

{ TShellRefactoringPartsTests }

procedure TShellRefactoringPartsTests.Setup;
var
  mDocuments: IDocumentStore;
begin
  mDocuments := TDocumentStore.Create;
  FServices := NewRefactoringServices(mDocuments, NoSettings);
end;

procedure TShellRefactoringPartsTests.TearDown;
begin
  FServices := Default(TShellRefactoringServices);
end;

procedure TShellRefactoringPartsTests.EachPartRegistersItsCommands;
var
  mText: string;
begin
  mText := CommandsOf(TShellStructureRefactorings.Create(FServices));
  Assert.IsTrue(Pos(TChangeSignatureProtocol.cApplyCommand, mText) > 0, 'Aufbau');
  Assert.IsFalse(Pos(TLspStepFilter.cCommand, mText) > 0, 'Aufbau ohne Debugger');
  mText := CommandsOf(TShellConversionRefactorings.Create(FServices));
  Assert.IsFalse(Pos(TSafeDeleteProtocol.cApplyCommand, mText) > 0, 'Umwandlungen ohne Sicher löschen');
  Assert.IsTrue(Pos(TTypeAliasProtocol.cApplyCommand, CommandsOf(TShellTypeRefactorings.Create(FServices))) > 0, 'Typen');
  Assert.IsTrue(Pos(TDisableWarningProtocol.cApplyCommand, CommandsOf(TShellFixRefactorings.Create(FServices))) > 0,
    'Korrekturen');
  Assert.IsTrue(Pos(TUnitRenameProtocol.cCommand, CommandsOf(TShellEditingRefactorings.Create(FServices))) > 0,
    'Bearbeiten');
  Assert.IsTrue(Pos(TLspStepFilter.cCountsCommand, CommandsOf(TLspStepping.Create(BaseServices(FServices)))) > 0,
    'Debugger');
  Assert.IsTrue(Pos(TLspMethodBreakpoints.cCommand,
    CommandsOf(TLspMethodBreakpointCommands.Create(BaseServices(FServices)))) > 0,
    'Methodenhaltepunkte');
  Assert.IsTrue(Pos(TRaiseVisibilityProtocol.cCommand, CommandsOf(TShellVisibilityRefactorings.Create(FServices))) > 0,
    'Sichtbarkeit');
  mText := CommandsOf(TShellSplitUnitRefactorings.Create(FServices));
  Assert.IsTrue(Pos(TSplitUnitProtocol.cApplyCommand, mText) > 0, 'Unit aufteilen');
  Assert.IsFalse(Pos(TChangeSignatureProtocol.cApplyCommand, mText) > 0, 'Unit aufteilen ohne Aufbau');
end;

initialization
  TDUnitX.RegisterTestFixture(TShellRefactoringPartsTests);

end.
