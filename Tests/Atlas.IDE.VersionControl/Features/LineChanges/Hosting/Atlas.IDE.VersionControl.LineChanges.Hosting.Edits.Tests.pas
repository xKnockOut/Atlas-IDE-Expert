unit Atlas.IDE.VersionControl.LineChanges.Hosting.Edits.Tests;

// Textänderung an einem Block der Änderungsmarken als Änderung einer Datei (#507, #898).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineEditsTests = class
  public
    [Test]
    procedure CarriesTheWholeEdit;
  end;

implementation

uses
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Edits,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

{ TAtlasLineEditsTests }

procedure TAtlasLineEditsTests.CarriesTheWholeEdit;
var
  mLineEdit: TAtlasLineEdit;
  mEdit: TLspWorkspaceEdit;
  mTextEdit: TLspTextEdit;
begin
  mLineEdit.StartLine := 3;
  mLineEdit.StartCharacter := 1;
  mLineEdit.EndLine := 5;
  mLineEdit.EndCharacter := 2;
  mLineEdit.NewText := 'neu';
  mEdit := TAtlasLineEdits.InFile('Kasse.pas', mLineEdit);
  Assert.AreEqual(1, Integer(Length(mEdit.Files)));
  Assert.AreEqual('Kasse.pas', mEdit.Files[0].FileName);
  Assert.AreEqual(1, Integer(Length(mEdit.Files[0].Edits)));
  mTextEdit := mEdit.Files[0].Edits[0];
  Assert.AreEqual(3, mTextEdit.StartPos.Line);
  Assert.AreEqual(1, mTextEdit.StartPos.Character);
  Assert.AreEqual(5, mTextEdit.EndPos.Line);
  Assert.AreEqual(2, mTextEdit.EndPos.Character);
  Assert.AreEqual('neu', mTextEdit.NewText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineEditsTests);

end.
