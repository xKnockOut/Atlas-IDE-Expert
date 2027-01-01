unit Editing.Adapters.RefactoringCommands.Tests;

// Refactoring-Befehle: Jeder Teil meldet nur seine eigenen Befehle an, das Feature die aller Teile.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ShellPartBench;

type
  [TestFixture]
  TEditingRefactoringCommandsTests = class
  private
    FBench: TShellPartBench;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Teil meldet nur seine eigenen Befehle an.</summary>
    [Test]
    procedure EachPartRegistersItsCommands;
    [Test]
    procedure FeatureRegistersAllParts;
    /// <summary>Aktionen anderer Features stehen zwischen denen der Teile: Namenstabellen vor fehlenden Units.
    /// </summary>
    [Test]
    procedure ForeignActionsKeepTheirPlace;
    /// <summary>Marke „braucht kein Self“ (#686) am Ende des Kopfs.</summary>
    [Test]
    procedure MarksMethodsWithoutSelf;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Adapters.Commands,
  Editing.Contract.CommandServices,
  Editing.Internals.ChangeSignature.Protocol,
  Editing.Internals.CommandParts,
  Editing.Internals.CommandParts.Conversions,
  Editing.Internals.CommandParts.Fixes,
  Editing.Internals.CommandParts.Source,
  Editing.Internals.CommandParts.SplitUnit,
  Editing.Internals.CommandParts.Structure,
  Editing.Internals.CommandParts.Types,
  Editing.Internals.CommandParts.Visibility,
  Editing.Internals.DisableWarning.Protocol,
  Editing.Internals.RaiseVisibility.Protocol,
  Editing.Internals.SafeDelete.Protocol,
  Editing.Internals.SplitUnit.Protocol,
  Editing.Internals.TypeAlias.Protocol,
  Editing.Internals.UnitRename.Protocol,
  Editing.Adapters.RefactoringCommands;

const
  cFile = 'C:\P\Lager.pas';
  cUri = 'file:///C:/P/Lager.pas';
  cText = 'unit Lager;'#10'interface'#10'type'#10'  TLager = class'#10'    function Summe(A, B: Integer): Integer;'#10 +
    '  end;'#10'implementation'#10'function TLager.Summe(A, B: Integer): Integer;'#10'begin'#10'  Result := A + B;'#10 +
    'end;'#10'end.'#10;

/// <summary>Angemeldete Befehle von ACommands als JSON.</summary>
function NamesOf(ACommands: TLspCommands): string;
var
  mCapability: TJSONObject;
begin
  mCapability := ACommands.Capability;
  try
    Result := mCapability.ToJSON;
  finally
    mCapability.Free;
  end;
end;

/// <summary>Befehle, die APart anmeldet, als JSON; gibt APart frei.</summary>
function CommandsOf(APart: TEditingCommandPart): string; overload;
var
  mCommands: TLspCommands;
begin
  mCommands := TLspCommands.Create;
  try
    APart.Register(mCommands);
    Result := NamesOf(mCommands);
  finally
    mCommands.Free;
    APart.Free;
  end;
end;

/// <summary>Befehle, die AFeature anmeldet, als JSON.</summary>
function CommandsOf(const AFeature: IServerCommandFeature): string; overload;
var
  mCommands: TLspCommands;
begin
  mCommands := TLspCommands.Create;
  try
    AFeature.RegisterCommands(mCommands);
    Result := NamesOf(mCommands);
  finally
    mCommands.Free;
  end;
end;

/// <summary>Liefert eine Aktion mit dem Titel ATitle.</summary>
function OneAction(const ATitle: string): TEditingActionsFunc;
begin
  Result :=
    function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>
    begin
      SetLength(Result, 1);
      Result[0] := TJSONObject.Create;
      Result[0].AddPair('title', ATitle);
    end;
end;

{ TEditingRefactoringCommandsTests }

procedure TEditingRefactoringCommandsTests.Setup;
begin
  FBench := TShellPartBench.Create;
  FBench.OpenUnit(cFile, cText);
end;

procedure TEditingRefactoringCommandsTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TEditingRefactoringCommandsTests.EachPartRegistersItsCommands;
var
  mServices: TEditingCommandServices;
  mText: string;
begin
  mServices := FBench.EditingServices;
  Assert.IsTrue(Pos(TChangeSignatureProtocol.cApplyCommand, CommandsOf(TEditingStructureCommands.Create(mServices))) > 0,
    'Aufbau');
  mText := CommandsOf(TEditingConversionCommands.Create(mServices));
  Assert.IsFalse(Pos(TSafeDeleteProtocol.cApplyCommand, mText) > 0, 'Umwandlungen ohne Sicher löschen');
  Assert.IsTrue(Pos(TTypeAliasProtocol.cApplyCommand, CommandsOf(TEditingTypeCommands.Create(mServices))) > 0, 'Typen');
  Assert.IsTrue(Pos(TDisableWarningProtocol.cApplyCommand, CommandsOf(TEditingFixCommands.Create(mServices))) > 0,
    'Korrekturen');
  Assert.IsTrue(Pos(TUnitRenameProtocol.cCommand, CommandsOf(TEditingSourceCommands.Create(mServices))) > 0,
    'Bearbeiten');
  Assert.IsTrue(Pos(TRaiseVisibilityProtocol.cCommand, CommandsOf(TEditingVisibilityCommands.Create(mServices))) > 0,
    'Sichtbarkeit');
  mText := CommandsOf(TEditingSplitUnitCommands.Create(mServices));
  Assert.IsTrue(Pos(TSplitUnitProtocol.cApplyCommand, mText) > 0, 'Unit aufteilen');
  Assert.IsFalse(Pos(TChangeSignatureProtocol.cApplyCommand, mText) > 0, 'Unit aufteilen ohne Aufbau');
end;

procedure TEditingRefactoringCommandsTests.FeatureRegistersAllParts;
var
  mFeature: IServerCommandFeature;
  mText, mName: string;
begin
  mFeature := TEditingRefactoringCommands.Create(FBench.EditingServices);
  mText := CommandsOf(mFeature);
  for mName in TArray<string>.Create(TChangeSignatureProtocol.cApplyCommand, TSplitUnitProtocol.cApplyCommand,
    TRaiseVisibilityProtocol.cCommand, TTypeAliasProtocol.cApplyCommand, TDisableWarningProtocol.cApplyCommand,
    TUnitRenameProtocol.cCommand) do
  begin
    Assert.IsTrue(Pos('"' + mName + '"', mText) > 0, mName);
  end;
end;

procedure TEditingRefactoringCommandsTests.ForeignActionsKeepTheirPlace;
var
  mServices: TEditingCommandServices;
  mCommands: TEditingRefactoringCommands;
  mHold: IServerCommandFeature;
  mAction: TJSONObject;
  mTitles: string;
begin
  FBench.Settings := Default(TRefactoringSettings);
  mServices := FBench.EditingServices;
  mServices.EnumTableActions := OneAction('Tabelle');
  mServices.MissingUnitActions := OneAction('Unit');
  mCommands := TEditingRefactoringCommands.Create(mServices);
  mHold := mCommands;
  mTitles := '';
  for mAction in mCommands.Actions(cUri, Default(TTextRange)) do
  begin
    mTitles := mTitles + mAction.GetValue<string>('title') + '|';
    mAction.Free;
  end;
  Assert.AreEqual('Tabelle|Unit|', mTitles);
end;

procedure TEditingRefactoringCommandsTests.MarksMethodsWithoutSelf;
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mFound: TArray<TTextPosition>;
begin
  mTree := TSyntaxTreeCache.Parse(cText);
  mResolver := TNameResolver.Create(FBench.Index);
  try
    mFound := TEditingRefactoringCommands.MethodMarkers(mResolver, mTree, cText, cFile,
      TTextRange.Create(0, 0, 20, 0), FBench.Reader());
    Assert.AreEqual(1, Integer(Length(mFound)));
    Assert.AreEqual(7, mFound[0].Line);
  finally
    mResolver.Free;
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TEditingRefactoringCommandsTests);

end.
