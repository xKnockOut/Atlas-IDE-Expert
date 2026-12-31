unit Shell.Composition.TestUnits.Tests;

// Testunits der Komposition: ohne Arbeitsbereich kein Umfeld und keine Code-Aktionen, Befehl angemeldet.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace,
  Shell.Composition.Contract,
  Shell.Composition.TestUnits;

type
  [TestFixture]
  TShellTestUnitsTests = class
  private
    FPicked: string;
    procedure VisitNone(const AVisit: TShellWorkspacesProc);
    function PickNone(const AFileName: string): TCoreWorkspace;
    function NoText(const AFileName: string; out AText: string): Boolean;
    function NewServices: TShellTestUnitServices;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Arbeitsbereich gibt es kein Umfeld; gefragt wird mit dem Pfad der Datei.</summary>
    [Test]
    procedure NoContextWithoutWorkspace;
    /// <summary>Lesende Befehle laufen nebenläufig, schreibende in der Reihenfolge der Nachrichten.
    /// </summary>
    [Test]
    procedure ReadingCommandsRunConcurrently;
    /// <summary>Der Befehl atlas.server.testUnit ist angemeldet, ohne Ordner gibt es keine Code-Aktionen.</summary>
    [Test]
    procedure RegistersCommandWithoutActions;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Lsp.Adapters.Commands,
  Editing.Contract.TestUnits,
  Editing.Internals.TestUnits.Protocol;

{ TShellTestUnitsTests }

procedure TShellTestUnitsTests.VisitNone(const AVisit: TShellWorkspacesProc);
begin
  AVisit(nil);
end;

function TShellTestUnitsTests.PickNone(const AFileName: string): TCoreWorkspace;
begin
  FPicked := AFileName;
  Result := nil;
end;

function TShellTestUnitsTests.NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function TShellTestUnitsTests.NewServices: TShellTestUnitServices;
begin
  Result := Default(TShellTestUnitServices);
  Result.Documents := TDocumentStore.Create;
  Result.Index := TSymbolIndex.Create;
  Result.ReadText := NoText;
  Result.VisitWorkspaces := VisitNone;
  Result.PickWorkspace := PickNone;
end;

procedure TShellTestUnitsTests.TearDown;
begin
  FPicked := '';
end;

procedure TShellTestUnitsTests.NoContextWithoutWorkspace;
var
  mTestUnits: TShellTestUnits;
  mProgram: TEditingTestProgram;
begin
  mTestUnits := TShellTestUnits.Create(NewServices);
  try
    Assert.IsFalse(mTestUnits.TestUnits.TestProgram('file:///tmp/A.pas', mProgram));
    Assert.AreEqual(TDocumentUris.ToPath('file:///tmp/A.pas'), FPicked);
    Assert.AreEqual('', mProgram.FileName);
  finally
    mTestUnits.Free;
  end;
end;

procedure TShellTestUnitsTests.ReadingCommandsRunConcurrently;
var
  mTestUnits: TShellTestUnits;
  mCommands: TLspCommands;
  mName: string;
begin
  mTestUnits := nil;
  mCommands := nil;
  try
    mTestUnits := TShellTestUnits.Create(NewServices);
    mCommands := TLspCommands.Create;
    mTestUnits.RegisterCommand(mCommands);
    for mName in TArray<string>.Create(TTestUnitsProtocol.cCommand) do
    begin
      Assert.IsTrue(mCommands.IsConcurrentCommand(mName), mName);
    end;
  finally
    mCommands.Free;
    mTestUnits.Free;
  end;
end;

procedure TShellTestUnitsTests.RegistersCommandWithoutActions;
var
  mTestUnits: TShellTestUnits;
  mCommands: TLspCommands;
  mCapability: TJSONObject;
  mText: string;
begin
  mTestUnits := nil;
  mCommands := nil;
  try
    mTestUnits := TShellTestUnits.Create(NewServices);
    mCommands := TLspCommands.Create;
    mTestUnits.RegisterCommand(mCommands);
    mCapability := mCommands.Capability;
    try
      mText := mCapability.ToJSON;
    finally
      mCapability.Free;
    end;
    Assert.IsTrue(Pos('"' + TTestUnitsProtocol.cCommand + '"', mText) > 0);
    Assert.AreEqual(0, Integer(Length(mTestUnits.TestUnits.Actions('file:///tmp/A.pas', 0))));
  finally
    mCommands.Free;
    mTestUnits.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TShellTestUnitsTests);

end.
