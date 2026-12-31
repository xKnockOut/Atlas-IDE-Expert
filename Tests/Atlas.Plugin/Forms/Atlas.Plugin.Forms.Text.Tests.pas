unit Atlas.Plugin.Forms.Text.Tests;

// Tests für den Formulartext (TAtlasFormText); das Schreiben prüft Atlas.Plugin.Forms.Changes.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFormTextTests = class
  public
    [Test]
    procedure AncestorIsFoundInFormsAndFrames;
  end;

implementation

uses
  Atlas.Plugin.Forms.Text;

{ TAtlasFormTextTests }

procedure TAtlasFormTextTests.AncestorIsFoundInFormsAndFrames;
begin
  Assert.IsFalse(TAtlasFormText.HasAncestor(''), 'neues Formular');
  Assert.IsFalse(TAtlasFormText.HasAncestor('object MainForm: TMainForm'#13#10
    + '  Caption = ''inherited x'''#13#10'end'#13#10));
  Assert.IsTrue(TAtlasFormText.HasAncestor('inherited ChildForm: TChildForm'#13#10'end'#13#10));
  Assert.IsTrue(TAtlasFormText.HasAncestor('object MainForm: TMainForm'#10'  inline Frame1: TFrame1'#10
    + '  end'#10'end'#10), 'eingebetteter Frame');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormTextTests);

end.
