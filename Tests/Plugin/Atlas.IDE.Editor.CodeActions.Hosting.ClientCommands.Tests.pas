/// <summary>Client-Befehle, die nur einen Dienst rufen.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, eine Editoransicht gibt es nicht.</remarks>
unit Atlas.IDE.Editor.CodeActions.Hosting.ClientCommands.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Dienste statt Fenster; kein Befehl ohne Argumente.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasIdeClientCommandsTests = class
  private
    FCalled: string;
    /// <summary>Liest ACommand und führt ihn mit mitschreibenden Diensten aus.</summary>
    function Run(const ACommand, AArgumentsJson: string): Boolean;
  public
    /// <summary>Leert das Protokoll.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Unit-Beziehungen und „Unit aufteilen“ rufen ihren Dienst.</summary>
    [Test]
    procedure CallsServices;
    /// <summary>Ohne Argumente gehört der Befehl trotzdem nicht zum Server.</summary>
    [Test]
    procedure IncompleteCommandIsTakenButDoesNothing;
    /// <summary>Andere Befehle bleiben für Umbauten und Server.</summary>
    [Test]
    procedure OtherCommandsPassOn;
  end;

implementation

uses
  Atlas.IDE.Editor.CodeActions.Internals.ClientCommand,
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.CodeActions.Hosting.ClientCommands;

{ TAtlasIdeClientCommandsTests }

procedure TAtlasIdeClientCommandsTests.TearDown;
begin
  FCalled := '';
end;

function TAtlasIdeClientCommandsTests.Run(const ACommand, AArgumentsJson: string): Boolean;
var
  mServices: TAtlasCodeActionServices;
begin
  mServices := Default(TAtlasCodeActionServices);
  mServices.SignatureHelp :=
    procedure
    begin
      FCalled := FCalled + 'signature;';
    end;
  mServices.UnitRelations :=
    procedure
    begin
      FCalled := FCalled + 'relations;';
    end;
  mServices.SplitUnit :=
    procedure
    begin
      FCalled := FCalled + 'split;';
    end;
  Result := TAtlasIdeClientCommands.TryRun(TAtlasClientCommandReader.Read(ACommand, AArgumentsJson), mServices, nil);
end;

procedure TAtlasIdeClientCommandsTests.CallsServices;
begin
  Assert.IsTrue(Run('atlas.showUnitRelations', '[]'));
  Assert.IsTrue(Run('atlas.splitUnit', '[]'));
  Assert.AreEqual('relations;split;', FCalled);
end;

procedure TAtlasIdeClientCommandsTests.IncompleteCommandIsTakenButDoesNothing;
begin
  Assert.IsTrue(Run('atlas.showSignatureHelp', '[]'));
  Assert.AreEqual('', FCalled);
end;

procedure TAtlasIdeClientCommandsTests.OtherCommandsPassOn;
begin
  Assert.IsFalse(Run('atlas.moveClass', '[]'));
  Assert.AreEqual('', FCalled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeClientCommandsTests);

end.
