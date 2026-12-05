unit Atlas.Vcl.Controls.FilterBar.Tests;

// Filterleiste: Tastenzuordnung (Enter filtert, Esc leert nur mit Text), Enter filtert sofort, Esc leert das Feld,
// Text wird getrimmt, Vorgabe der Verzögerung, Delay 0 filtert bei jeder Eingabe sofort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFilterBarTests = class
  private
    FFiltered: Integer;
    procedure BarFilter(Sender: TObject);
  public
    [Test]
    procedure KeyActionMapsEnterAndEscape;
    [Test]
    procedure EnterFiltersAtOnce;
    [Test]
    procedure EscapeClearsText;
    [Test]
    procedure DefaultsAndTrim;
    [Test]
    procedure ZeroDelayFiltersAtOnce;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Vcl.Controls.FilterBar;

type
  TEditAccess = class(TWinControl);

{ TAtlasFilterBarTests }

procedure TAtlasFilterBarTests.BarFilter(Sender: TObject);
begin
  Inc(FFiltered);
end;

procedure TAtlasFilterBarTests.KeyActionMapsEnterAndEscape;
begin
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_RETURN, [], False) = TAtlasFilterKey.Run, 'Enter');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_ESCAPE, [], True) = TAtlasFilterKey.Clear, 'Esc mit Text');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_ESCAPE, [], False) = TAtlasFilterKey.None, 'Esc ohne Text');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_RETURN, [ssCtrl], True) = TAtlasFilterKey.None, 'Strg+Enter');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(Ord('A'), [], True) = TAtlasFilterKey.None, 'Buchstabe');
end;

procedure TAtlasFilterBarTests.EnterFiltersAtOnce;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
  mKey: Word;
begin
  FFiltered := 0;
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    mBar.OnFilter := BarFilter;
    mKey := VK_RETURN;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual(1, FFiltered);
    Assert.AreEqual(Integer(0), Integer(mKey), 'Taste verschluckt');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.EscapeClearsText;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
  mKey: Word;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    mBar.Edit.Text := 'abc';
    mKey := VK_ESCAPE;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual('', mBar.Edit.Text);
    mKey := VK_ESCAPE;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual(Integer(VK_ESCAPE), Integer(mKey), 'leeres Feld gibt Esc weiter');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.DefaultsAndTrim;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    Assert.AreEqual(Cardinal(TAtlasFilterBar.cDelayMs), mBar.Delay);
    Assert.IsTrue(mBar.Edit.Align = alClient);
    mBar.Edit.Text := '  wert ';
    Assert.AreEqual('wert', mBar.FilterText);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.ZeroDelayFiltersAtOnce;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
begin
  FFiltered := 0;
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    mBar.Delay := 0;
    mBar.OnFilter := BarFilter;
    mBar.Edit.Text := 'a';
    Assert.AreEqual(1, FFiltered, 'Eingabe');
    mBar.Restart;
    Assert.AreEqual(2, FFiltered, 'Restart');
  finally
    mForm.Free;
  end;
end;

end.
