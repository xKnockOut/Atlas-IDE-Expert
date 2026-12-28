/// <summary>Gezeichnete Tabelle des Diagnose-Fensters: Klick auf Kopfzeile und Zeilen, Doppelklick, Mausrad.</summary>
/// <remarks>Die Klicks kommen über die Ereignisse der Zeichenfläche, wie sie die VCL auslöst: bei einem Doppelklick
/// zuerst der einfache Klick, dann OnDblClick.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.Grid.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Base.Platform.Diagnostics.Grid;

type
  /// <summary>Dreht das Mausrad, ohne dass die Tabelle den Fokus braucht.</summary>
  TWheelGrid = class(TAtlasDiagnosticGrid)
  public const
    /// <summary>Eine Raste des Mausrads.</summary>
    cNotch = 120;
  public
    /// <summary>Dreht um ADelta; False, wenn die Tabelle es weitergibt.</summary>
    function Wheel(ADelta: Integer): Boolean;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasDiagnosticGridTests = class
  private
    FForm: TForm;
    FGrid: TWheelGrid;
    FEvents: string;
    /// <summary>Klick auf die Überschrift der Spalte AColumn.</summary>
    procedure Header(Sender: TObject; AColumn: Integer);
    /// <summary>Doppelklick auf eine Zeile.</summary>
    procedure Open(Sender: TObject);
    /// <summary>Drückt AButton auf der Zeichenfläche in der Spalte AColumn an der Höhe AY.</summary>
    procedure Press(AButton: TMouseButton; AColumn, AY: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeaderClickReportsItsColumn;
    [Test]
    procedure OtherButtonsDoNotSort;
    [Test]
    procedure DoubleClickOnTheHeaderOpensNoRow;
    [Test]
    procedure DoubleClickOpensTheRow;
    [Test]
    procedure WheelScrollsToTheEnds;
    [Test]
    procedure WheelWithoutWindowIsPassedOn;
  end;

implementation

uses
  System.SysUtils,
  System.Types;

{ TWheelGrid }

function TWheelGrid.Wheel(ADelta: Integer): Boolean;
begin
  Result := DoMouseWheel([], ADelta, TPoint.Create(0, 0));
end;

{ TAtlasDiagnosticGridTests }

procedure TAtlasDiagnosticGridTests.Setup;
var
  mIndex: Integer;
  mRows: TArray<TAtlasGridRow>;
begin
  FEvents := '';
  FForm := TForm.CreateNew(nil);
  FGrid := TWheelGrid.Create(FForm);
  FGrid.Parent := FForm;
  FGrid.SetBounds(0, 0, FGrid.ScaleValue(300), FGrid.ScaleValue(200));
  FGrid.Box.Width := FGrid.ScaleValue(300);
  FGrid.SetColumns(TArray<TAtlasGridColumn>.Create(TAtlasGridColumn.Make('Modul', 0, False),
    TAtlasGridColumn.Make('Zeit', 80, True)));
  SetLength(mRows, 30);
  for mIndex := 0 to High(mRows) do
  begin
    mRows[mIndex].Cells := TArray<string>.Create('Zeile', IntToStr(mIndex));
    mRows[mIndex].Bar := -1;
  end;
  FGrid.SetRows(mRows);
  FGrid.OnHeader := Header;
  FGrid.OnOpen := Open;
end;

procedure TAtlasDiagnosticGridTests.TearDown;
begin
  FreeAndNil(FForm);
  FEvents := '';
end;

procedure TAtlasDiagnosticGridTests.Header(Sender: TObject; AColumn: Integer);
begin
  FEvents := FEvents + 'H' + IntToStr(AColumn);
end;

procedure TAtlasDiagnosticGridTests.Open(Sender: TObject);
begin
  FEvents := FEvents + 'O' + IntToStr(FGrid.Selected);
end;

procedure TAtlasDiagnosticGridTests.Press(AButton: TMouseButton; AColumn, AY: Integer);
begin
  FGrid.Box.OnMouseDown(FGrid.Box, AButton, [], FGrid.ColumnSpan(AColumn, FGrid.Box.Width).X + 1, AY);
end;

procedure TAtlasDiagnosticGridTests.HeaderClickReportsItsColumn;
begin
  FGrid.SelectRow(2);
  Press(mbLeft, 1, 1);
  Press(mbLeft, 0, FGrid.RowHeight - 1);
  Assert.AreEqual('H1H0', FEvents);
  Assert.AreEqual(2, FGrid.Selected, 'die Wahl bleibt');
end;

procedure TAtlasDiagnosticGridTests.OtherButtonsDoNotSort;
begin
  Press(mbRight, 1, 1);
  Assert.AreEqual('', FEvents);
  Press(mbRight, 1, FGrid.RowHeight * 3 + 1);
  Assert.AreEqual(2, FGrid.Selected, 'das Kontextmenü gehört zur Zeile unter der Maus');
end;

procedure TAtlasDiagnosticGridTests.DoubleClickOnTheHeaderOpensNoRow;
begin
  FGrid.SelectRow(0);
  Press(mbLeft, 1, 1);
  FGrid.Box.OnDblClick(FGrid.Box);
  Assert.AreEqual('H1', FEvents);
end;

procedure TAtlasDiagnosticGridTests.DoubleClickOpensTheRow;
begin
  Press(mbLeft, 0, FGrid.RowHeight + 1);
  FGrid.Box.OnDblClick(FGrid.Box);
  Assert.AreEqual('O0', FEvents);
end;

procedure TAtlasDiagnosticGridTests.WheelScrollsToTheEnds;
var
  mTurns: Integer;
begin
  FForm.Show;
  Application.ProcessMessages;
  Assert.IsFalse(FGrid.Wheel(TWheelGrid.cNotch), 'oben ist nach oben Schluss');
  mTurns := 0;
  while FGrid.Wheel(-TWheelGrid.cNotch) and (mTurns < 100) do
  begin
    Inc(mTurns);
  end;
  Assert.IsTrue((mTurns > 1) and (mTurns < 100), 'rollt bis zum Ende und gibt dort weiter');
  Assert.AreEqual(FGrid.Box.Height - FGrid.ClientHeight, FGrid.VertScrollBar.Position);
  Assert.IsTrue(FGrid.Wheel(TWheelGrid.cNotch), 'zurück');
end;

procedure TAtlasDiagnosticGridTests.WheelWithoutWindowIsPassedOn;
begin
  Assert.IsFalse(FGrid.Wheel(-TWheelGrid.cNotch));
  Assert.IsFalse(FGrid.HandleAllocated, 'legt kein Fenster an');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDiagnosticGridTests);

end.
