unit Atlas.IDE.Search.OutputSource.Hosting.Dialog.Tests;

// Eingabedialog „Herkunft einer Ausgabe“ (#2613): Texte vom Aufrufer, mehrzeiliger Text ohne Leerraum am Rand,
// „Suchen“ nur mit Text, Strg+Enter sucht, Esc bricht ab.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Search.OutputSource.Hosting.Dialog;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasOutputDialogTests = class
  private
    function Texts: TAtlasOutputDialogTexts;
  public
    [Test]
    procedure ShowsTextsAndCleansText;
    [Test]
    procedure SearchNeedsText;
    [Test]
    procedure CtrlEnterSearches;
  end;

implementation

uses
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Atlas.Tests.DialogSmoke;

{ TAtlasOutputDialogTests }

function TAtlasOutputDialogTests.Texts: TAtlasOutputDialogTexts;
begin
  Result := Default(TAtlasOutputDialogTexts);
  Result.Title := 'Herkunft einer Ausgabe';
  Result.Hint := 'Ausgabe einfügen';
  Result.Search := 'Suchen';
  Result.Cancel := 'Abbrechen';
end;

procedure TAtlasOutputDialogTests.ShowsTextsAndCleansText;
var
  mDialog: TAtlasOutputDialog;
begin
  mDialog := TAtlasOutputDialog.CreateDialog(nil, Texts, 'Erste' + #10 + 'Zweite');
  try
    Assert.IsTrue(TAtlasDialogSmoke.Realize(mDialog) > 1);
    Assert.AreEqual('Herkunft einer Ausgabe', mDialog.Caption);
    Assert.AreEqual('Ausgabe einfügen', mDialog.HintLabel.Caption);
    Assert.AreEqual('Suchen', mDialog.SearchButton.Caption);
    Assert.AreEqual('Abbrechen', mDialog.CancelButton.Caption);
    Assert.IsTrue(mDialog.CancelButton.Cancel, 'Esc bricht ab');
    Assert.IsTrue(mDialog.Memo.WantReturns, 'Enter beginnt eine neue Zeile');
    Assert.AreEqual(2, Integer(mDialog.Memo.Lines.Count), 'mehrzeilig');
    mDialog.Memo.Lines.Text := '  Eins' + #13#10 + 'Zwei  ' + #13#10#13#10;
    Assert.AreEqual('Eins' + #10 + 'Zwei', mDialog.OutputText);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOutputDialogTests.SearchNeedsText;
var
  mDialog: TAtlasOutputDialog;
begin
  mDialog := TAtlasOutputDialog.CreateDialog(nil, Texts, '');
  try
    mDialog.Memo.Lines.Text := '   ';
    mDialog.SearchButton.Click;
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'ohne Text keine Suche');
    mDialog.Memo.Lines.Text := 'Zeitgrenze von 600 s erreicht.';
    mDialog.SearchButton.Click;
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasOutputDialogTests.CtrlEnterSearches;
var
  mDialog: TAtlasOutputDialog;
  mKey: Word;
  mCh: Char;
begin
  mDialog := TAtlasOutputDialog.CreateDialog(nil, Texts, 'Lauf beendet');
  try
    mKey := VK_RETURN;
    mDialog.Memo.OnKeyDown(mDialog.Memo, mKey, []);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'Enter allein sucht nicht');
    Assert.AreEqual(Integer(VK_RETURN), Integer(mKey), 'Enter bleibt beim Textfeld');
    mDialog.Memo.OnKeyDown(mDialog.Memo, mKey, [ssCtrl]);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    Assert.AreEqual(0, Integer(mKey));
    mCh := #10;
    mDialog.Memo.OnKeyPress(mDialog.Memo, mCh);
    Assert.AreEqual<Char>(#0, mCh, 'kein Zeilenumbruch durch Strg+Enter');
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutputDialogTests);

end.
