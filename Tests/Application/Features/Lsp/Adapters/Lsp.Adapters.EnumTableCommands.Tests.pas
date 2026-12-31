unit Lsp.Adapters.EnumTableCommands.Tests;

// Befehle und Code-Aktionen zu Namenstabellen (#667), wie sie nach der Anmeldung laufen: Schalter
// refactoring.enumTables,
// Argumente, Edit an der Aufzählung. Die Tabellen selbst prüft Lsp.Internals.EnumTables.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ShellPartBench,
  Lsp.Adapters.EnumTableCommands;

type
  [TestFixture]
  TLspEnumTableCommandsTests = class
  private
    FBench: TShellPartBench;
    FCommands: TLspEnumTableCommands;
    /// <summary>Schaltet refactoring.enumTables.</summary>
    procedure Switch(AEnabled: Boolean);
    /// <summary>Zahl der Code-Aktionen am Namen der Aufzählung.</summary>
    function ActionCount: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ActionsNeedSetting;
    [Test]
    procedure CreatesTable;
    /// <summary>Abgeschaltet: Der Befehl scheitert statt still nichts zu tun.</summary>
    [Test]
    procedure SwitchedOffCommandFails;
    [Test]
    procedure WrongArgumentsAreErrors;
  end;

implementation

uses
  System.JSON,
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.Contract,
  Lsp.Internals.EnumTables,
  Shell.Composition.Refactorings.Services;

const
  cFile = 'C:\P\Farben.pas';
  cText =
    'unit Farben;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFarbe = (Rot, Gruen, Blau);'#10 +
    'implementation'#10 +
    'end.'#10;

/// <summary>Stelle des Namens TFarbe.</summary>
function Place: TTextPosition;
begin
  Result := TTextPosition.Create(3, 3);
end;

{ TLspEnumTableCommandsTests }

procedure TLspEnumTableCommandsTests.Switch(AEnabled: Boolean);
var
  mSettings: TRefactoringSettings;
begin
  mSettings := FBench.Settings;
  mSettings.EnumTables := AEnabled;
  FBench.Settings := mSettings;
end;

function TLspEnumTableCommandsTests.ActionCount: Integer;
var
  mActions: TArray<TJSONObject>;
  mAction: TJSONObject;
begin
  mActions := FCommands.Actions(TDocumentUris.FromPath(cFile), TTextRange.Create(Place, Place));
  for mAction in mActions do
  begin
    mAction.Free;
  end;
  Result := Length(mActions);
end;

procedure TLspEnumTableCommandsTests.Setup;
var
  mServices: TShellRefactoringServices;
begin
  FBench := TShellPartBench.Create;
  FBench.OpenUnit(cFile, cText);
  mServices := FBench.Services;
  FCommands := TLspEnumTableCommands.Create(BaseServices(mServices), mServices.SettingsFor, mServices.ProjectFiles);
  // Hält und gibt FCommands mit der Prüfbank frei.
  FBench.UseFeature(FCommands);
  Switch(True);
end;

procedure TLspEnumTableCommandsTests.TearDown;
begin
  FBench.Free;
  FCommands := nil;
end;

procedure TLspEnumTableCommandsTests.ActionsNeedSetting;
begin
  Assert.IsTrue(ActionCount > 0, 'an');
  Switch(False);
  Assert.AreEqual(0, ActionCount, 'aus');
end;

procedure TLspEnumTableCommandsTests.CreatesTable;
var
  mAnswer: string;
begin
  mAnswer := FBench.Answer(TLspEnumTables.cApplyCommand, TShellPartBench.At(cFile, Place) +
    Format(',"cFarbeNames","%s"', [TLspEnumTables.cAfterTypeName]));
  Assert.Contains(mAnswer, 'cFarbeNames');
  Assert.Contains(mAnswer, 'Gruen');
end;

procedure TLspEnumTableCommandsTests.SwitchedOffCommandFails;
begin
  Switch(False);
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cRequestFailed),
    FBench.Answer(TLspEnumTables.cSyncApplyCommand, TShellPartBench.At(cFile, Place)));
end;

procedure TLspEnumTableCommandsTests.WrongArgumentsAreErrors;
begin
  Assert.AreEqual(TShellPartBench.ErrorText(TJsonRpcErrorCode.cInvalidParams),
    FBench.Answer(TLspEnumTables.cApplyCommand, TShellPartBench.Uri(cFile)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspEnumTableCommandsTests);

end.
