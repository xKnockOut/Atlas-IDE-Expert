unit Atlas.Vcl.Controls.FilterBar.Tests;

// Filterleiste: Tastenzuordnung (Enter filtert, Esc leert nur mit Text), Enter filtert sofort, Esc leert das Feld,
// Text wird getrimmt, Vorgabe der Verzögerung, Delay 0 filtert bei jeder Eingabe sofort; OnAccept statt Filtern,
// EscMode PassThrough, Pfeil runter in die Liste, OnEditKeyDown kommt zuerst.

interface

uses
  System.Classes,
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasFilterBarTests = class
  private
    FFiltered: Integer;
    FAccepted: Integer;
    procedure BarFilter(Sender: TObject);
    procedure BarAccept(Sender: TObject);
    procedure SwallowKey(Sender: TObject; var Key: Word; Shift: TShiftState);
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
    [Test]
    procedure KeyActionHonoursEscModeAndList;
    [Test]
    procedure AcceptReplacesFilterOnEnter;
    [Test]
    procedure PassThroughKeepsEscape;
    [Test]
    procedure EditKeyDownComesFirst;
    [Test]
    procedure FitToEditTakesEditHeight;
    [Test]
    procedure PassEnterKeepsReturn;
  end;

implementation

uses
  Winapi.Windows,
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

procedure TAtlasFilterBarTests.BarAccept(Sender: TObject);
begin
  Inc(FAccepted);
end;

procedure TAtlasFilterBarTests.SwallowKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  Key := 0;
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

procedure TAtlasFilterBarTests.KeyActionHonoursEscModeAndList;
begin
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_ESCAPE, [], True, TAtlasFilterEsc.PassThrough, False) =
    TAtlasFilterKey.None, 'Esc weiter');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_ESCAPE, [], True, TAtlasFilterEsc.Clear, False) =
    TAtlasFilterKey.Clear, 'Esc leert');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_DOWN, [], False, TAtlasFilterEsc.Clear, True) =
    TAtlasFilterKey.List, 'Pfeil in Liste');
  Assert.IsTrue(TAtlasFilterBar.KeyAction(VK_DOWN, [], False, TAtlasFilterEsc.Clear, False) =
    TAtlasFilterKey.None, 'ohne Liste');
end;

procedure TAtlasFilterBarTests.AcceptReplacesFilterOnEnter;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
  mKey: Word;
begin
  FFiltered := 0;
  FAccepted := 0;
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    mBar.OnFilter := BarFilter;
    mBar.OnAccept := BarAccept;
    mKey := VK_RETURN;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual(1, FAccepted, 'Enter-Aktion');
    Assert.AreEqual(0, FFiltered, 'kein Filtern');
    Assert.AreEqual(Integer(0), Integer(mKey), 'Taste verschluckt');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.PassThroughKeepsEscape;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
  mKey: Word;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    mBar.EscMode := TAtlasFilterEsc.PassThrough;
    mBar.Edit.Text := 'abc';
    mKey := VK_ESCAPE;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual('abc', mBar.Edit.Text);
    Assert.AreEqual(Integer(VK_ESCAPE), Integer(mKey), 'Esc geht ans Fenster');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.EditKeyDownComesFirst;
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
    mBar.OnEditKeyDown := SwallowKey;
    mKey := VK_RETURN;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual(0, FFiltered, 'eigene Behandlung gewinnt');
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.FitToEditTakesEditHeight;
var
  mForm: TForm;
  mBar: TAtlasFilterBar;
begin
  mForm := TForm.CreateNew(nil);
  try
    mBar := TAtlasFilterBar.Create(mForm);
    mBar.Parent := mForm;
    mBar.Align := alTop;
    mBar.FitToEdit;
    Assert.AreEqual(mBar.Edit.Height + mBar.Edit.Margins.Top + mBar.Edit.Margins.Bottom, mBar.Height);
    mBar.Edit.AlignWithMargins := False;
    mBar.FitToEdit;
    Assert.AreEqual(mBar.Edit.Height, mBar.Height);
  finally
    mForm.Free;
  end;
end;

procedure TAtlasFilterBarTests.PassEnterKeepsReturn;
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
    mBar.PassEnter := True;
    mKey := VK_RETURN;
    TEditAccess(mBar.Edit).KeyDown(mKey, []);
    Assert.AreEqual(Integer(VK_RETURN), Integer(mKey), 'Enter geht ans Fenster');
    Assert.AreEqual(0, FFiltered);
  finally
    mForm.Free;
  end;
end;

end.
