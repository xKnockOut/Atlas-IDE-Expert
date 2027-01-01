/// <summary>Client-Befehle der Code-Aktionen mit ihren Argumenten.</summary>
unit Atlas.IDE.Editor.CodeActions.Internals.ClientCommand.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Jeder Befehl mit vollständigen und mit fehlenden Argumenten.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasClientCommandReaderTests = class
  public
    /// <summary>Kopiert wird nur ein Text.</summary>
    [Test]
    procedure ReadsCopyText;
    /// <summary>Die URI wird zum Pfad.</summary>
    [Test]
    procedure ReadsOpenFileAsPath;
    /// <summary>Zeile und Zeichen kommen als Text; eines allein reicht nicht.</summary>
    [Test]
    procedure ReadsPositions;
    /// <summary>Unit-Beziehungen und „Unit aufteilen“ gelten der Unit im Editor.</summary>
    [Test]
    procedure WindowsNeedNoArguments;
    /// <summary>Umbaudialoge und Serverbefehle erkennt der Leser nicht; kaputtes JSON ist unvollständig.</summary>
    [Test]
    procedure OtherCommandsAreNone;
  end;

implementation

uses
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.CodeActions.Internals.ClientCommand;

{ TAtlasClientCommandReaderTests }

procedure TAtlasClientCommandReaderTests.ReadsCopyText;
var
  mCommand: TAtlasClientCommand;
begin
  mCommand := TAtlasClientCommandReader.Read('atlas.copyText', '["abc"]');
  Assert.IsTrue(mCommand.Kind = TAtlasClientCommandKind.CopyText);
  Assert.IsTrue(mCommand.Complete);
  Assert.AreEqual('abc', mCommand.Text);
  Assert.IsFalse(TAtlasClientCommandReader.Read('atlas.copyText', '[{}]').Complete);
end;

procedure TAtlasClientCommandReaderTests.ReadsOpenFileAsPath;
var
  mCommand: TAtlasClientCommand;
begin
  mCommand := TAtlasClientCommandReader.Read('atlas.openFile', '["file:///C:/P/A.Tests.pas"]');
  Assert.IsTrue(mCommand.Kind = TAtlasClientCommandKind.OpenFile);
  Assert.IsTrue(mCommand.Complete);
  Assert.AreEqual('C:\P\A.Tests.pas', mCommand.Text);
end;

procedure TAtlasClientCommandReaderTests.ReadsPositions;
var
  mCommand: TAtlasClientCommand;
begin
  mCommand := TAtlasClientCommandReader.Read('atlas.goToPosition', '["12","4"]');
  Assert.IsTrue(mCommand.Kind = TAtlasClientCommandKind.GoToPosition);
  Assert.AreEqual(12, mCommand.Line);
  Assert.AreEqual(4, mCommand.Character);
  mCommand := TAtlasClientCommandReader.Read('atlas.showSignatureHelp', '["12"]');
  Assert.IsTrue(mCommand.Kind = TAtlasClientCommandKind.SignatureHelp);
  Assert.IsFalse(mCommand.Complete);
end;

procedure TAtlasClientCommandReaderTests.WindowsNeedNoArguments;
begin
  Assert.IsTrue(TAtlasClientCommandReader.Read('atlas.showUnitRelations', '').Complete);
  Assert.IsTrue(TAtlasClientCommandReader.Read('atlas.splitUnit', '[]').Complete);
end;

procedure TAtlasClientCommandReaderTests.OtherCommandsAreNone;
begin
  Assert.IsTrue(TAtlasClientCommandReader.Read('atlas.moveClass', '[]').Kind = TAtlasClientCommandKind.None);
  Assert.IsTrue(TAtlasClientCommandReader.Read('', '[]').Kind = TAtlasClientCommandKind.None);
  Assert.IsFalse(TAtlasClientCommandReader.Read('atlas.copyText', '{kaputt').Complete);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasClientCommandReaderTests);

end.
