/// <summary>Gezeichnete Tabelle mit Tasten (#4016): Pfeiltasten bewegen die Wahl, Enter und Strg+C melden sich nur mit
/// gewählter Zeile.</summary>
unit Atlas.IDE.Base.Platform.Diagnostics.KeyGrid.Tests;

interface

uses
  DUnitX.TestFramework,
  System.Classes,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Diagnostics.KeyGrid;

type
  /// <summary>Drückt Tasten, ohne dass die Tabelle den Fokus braucht.</summary>
  TKeyGridAccess = class(TAtlasKeyGrid)
  public
    /// <summary>Drückt AKey; Ergebnis die Taste danach (0 = verarbeitet).</summary>
    function Press(AKey: Word; AShift: TShiftState = []): Word;
  end;

  [TestFixture]
  TAtlasKeyGridTests = class
  private
    FForm: TForm;
    FGrid: TKeyGridAccess;
    FEvents: string;
    /// <summary>Enter in der Tabelle.</summary>
    procedure EnterKey(Sender: TObject);
    /// <summary>Strg+C in der Tabelle.</summary>
    procedure CopyKey(Sender: TObject);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArrowKeysMoveTheSelection;
    [Test]
    procedure EnterAndCopyNeedASelection;
    [Test]
    procedure UnknownKeysAreLeftAlone;
    [Test]
    procedure NarrowTableScrollsSideways;
    [Test]
    procedure LeftAndRightScrollANarrowTable;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.IDE.Base.Platform.Diagnostics.Grid;

/// <summary>ACount Zeilen mit ihrer Nummer als einziger Zelle.</summary>
function Rows(ACount: Integer): TArray<TAtlasGridRow>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex].Cells := TArray<string>.Create(IntToStr(mIndex));
    Result[mIndex].Bar := -1;
  end;
end;

{ TKeyGridAccess }

function TKeyGridAccess.Press(AKey: Word; AShift: TShiftState): Word;
begin
  Result := AKey;
  KeyDown(Result, AShift);
end;

{ TAtlasKeyGridTests }

procedure TAtlasKeyGridTests.Setup;
begin
  FEvents := '';
  FForm := TForm.CreateNew(nil);
  FGrid := TKeyGridAccess.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.SetColumns(TArray<TAtlasGridColumn>.Create(TAtlasGridColumn.Make('Nummer', 100, False)));
  FGrid.SetRows(Rows(30));
  FGrid.OnEnterKey := EnterKey;
  FGrid.OnCopyKey := CopyKey;
end;

procedure TAtlasKeyGridTests.TearDown;
begin
  FreeAndNil(FForm);
  FEvents := '';
end;

procedure TAtlasKeyGridTests.EnterKey(Sender: TObject);
begin
  FEvents := FEvents + 'E';
end;

procedure TAtlasKeyGridTests.CopyKey(Sender: TObject);
begin
  FEvents := FEvents + 'C';
end;

procedure TAtlasKeyGridTests.ArrowKeysMoveTheSelection;
begin
  Assert.AreEqual(0, Integer(FGrid.Press(VK_DOWN)), 'verarbeitet');
  Assert.AreEqual(0, FGrid.Selected, 'ohne Wahl beginnt es oben');
  FGrid.Press(VK_DOWN);
  Assert.AreEqual(1, FGrid.Selected);
  FGrid.Press(VK_END);
  Assert.AreEqual(29, FGrid.Selected);
  FGrid.Press(VK_DOWN);
  Assert.AreEqual(29, FGrid.Selected, 'unter der letzten Zeile geht es nicht weiter');
  FGrid.Press(VK_HOME);
  Assert.AreEqual(0, FGrid.Selected);
end;

procedure TAtlasKeyGridTests.EnterAndCopyNeedASelection;
begin
  FGrid.Press(VK_RETURN);
  FGrid.Press(Ord('C'), [ssCtrl]);
  Assert.AreEqual('', FEvents, 'ohne Wahl');
  FGrid.SelectRow(3);
  Assert.AreEqual(0, Integer(FGrid.Press(VK_RETURN)));
  Assert.AreEqual(0, Integer(FGrid.Press(Ord('C'), [ssCtrl])));
  Assert.AreEqual('EC', FEvents);
end;

procedure TAtlasKeyGridTests.UnknownKeysAreLeftAlone;
begin
  FGrid.SelectRow(3);
  Assert.AreEqual(Integer(VK_F5), Integer(FGrid.Press(VK_F5)));
  Assert.AreEqual(Integer(VK_DOWN), Integer(FGrid.Press(VK_DOWN, [ssAlt])), 'Alt+↓ gehört nicht der Tabelle');
  Assert.AreEqual(3, FGrid.Selected);
end;

/// <summary>Zeigt AGrid mit zwei Spalten, die zusammen mindestens 300 Pixel (96 dpi) brauchen, in der Breite AWidth.
/// </summary>
procedure ShowTwoColumns(AForm: TForm; AGrid: TAtlasKeyGrid; AWidth: Integer);
begin
  AGrid.SetColumns(TArray<TAtlasGridColumn>.Create(TAtlasGridColumn.Make('Version', 0, False),
    TAtlasGridColumn.Make('Zahl', 220, True)), 0, 80, 220);
  AGrid.SetRows(Rows(3));
  AForm.Show;
  AGrid.SetBounds(0, 0, AGrid.ScaleValue(AWidth), AGrid.ScaleValue(200));
  Application.ProcessMessages;
end;

procedure TAtlasKeyGridTests.NarrowTableScrollsSideways;
begin
  ShowTwoColumns(FForm, FGrid, 200);
  Assert.AreEqual(FGrid.LeastWidth, FGrid.Box.Width, 'schmal: so breit wie die Spalten brauchen');
  Assert.IsTrue(FGrid.HorzScrollBar.IsScrollBarVisible, 'rollt waagerecht');
  FGrid.Width := FGrid.ScaleValue(600);
  Application.ProcessMessages;
  Assert.AreEqual(FGrid.Width, FGrid.Box.Width, 'breit: ohne Rest');
  Assert.IsFalse(FGrid.HorzScrollBar.IsScrollBarVisible);
  FGrid.SetRows(Rows(30));
  Application.ProcessMessages;
  Assert.AreEqual(FGrid.Width - FGrid.ScrollBarSize, FGrid.Box.Width, 'neben dem senkrechten Rollbalken');
  Assert.IsFalse(FGrid.HorzScrollBar.IsScrollBarVisible, 'viele Zeilen rollen nur senkrecht');
  FGrid.SetRows(Rows(3));
  Application.ProcessMessages;
  Assert.AreEqual(FGrid.Width, FGrid.Box.Width, 'wieder wenige Zeilen: ohne Rest');
  Assert.IsFalse(FGrid.HorzScrollBar.IsScrollBarVisible);
  Assert.IsFalse(FGrid.VertScrollBar.IsScrollBarVisible);
end;

procedure TAtlasKeyGridTests.LeftAndRightScrollANarrowTable;
begin
  ShowTwoColumns(FForm, FGrid, 200);
  Assert.AreEqual(0, Integer(FGrid.Press(VK_RIGHT)));
  Assert.IsTrue(FGrid.HorzScrollBar.Position > 0);
  Assert.AreEqual(0, Integer(FGrid.Press(VK_LEFT)));
  Assert.AreEqual(0, FGrid.HorzScrollBar.Position);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasKeyGridTests);

end.
