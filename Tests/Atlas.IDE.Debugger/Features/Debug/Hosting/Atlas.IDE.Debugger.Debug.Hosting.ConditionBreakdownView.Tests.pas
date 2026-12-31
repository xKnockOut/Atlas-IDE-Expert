unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownView.Tests;

// Tests für das Fenster mit der zerlegten Bedingung (#3927): Klickflächen der Kopfzeile und der Zeilen, eingeklappt,
// nur Kopfzeile, Bildlauf, Farbe der Astlinien.

interface

uses
  System.Types,
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownView;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConditionWindowTests = class
  private
    FWindow: TAtlasConditionWindow;
    FTree: TAtlasConditionTree;
    /// <summary>Gemeldete Klicks: Aktion, Teil und Ausdruck, mit „;“ getrennt.</summary>
    FClicks: string;
    /// <summary>Zeile des Teils APart im Stand AState mit dem anklickbaren Text ALink.</summary>
    procedure AddRow(APart: Integer; const AText: string; AState: TAtlasConditionRowState; const ALink: string);
    /// <summary>Zeigt FTree unter einer Bedingung.</summary>
    procedure Show(ACollapsed: Boolean);
    /// <summary>Erste Stelle, an der ein Klick AAction in Zeile ARow auslöst; False ohne.</summary>
    function Find(AAction: TAtlasConditionAction; ARow: Integer; out APoint: TPoint): Boolean;
    /// <summary>Gibt es AAction in Zeile ARow?</summary>
    function Offers(AAction: TAtlasConditionAction; ARow: Integer): Boolean;
    /// <summary>Klickt auf AAction in Zeile ARow.</summary>
    procedure Click(AAction: TAtlasConditionAction; ARow: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeadFoldsAndCloses;
    [Test]
    procedure CollapsedShowsOnlyTheHead;
    [Test]
    procedure WithoutRowsNothingToFold;
    [Test]
    procedure LinkEvaluatesItsPart;
    [Test]
    procedure TextOpensTheWholeExpression;
    [Test]
    procedure TextIsDeadWithoutEvaluateWindow;
    [Test]
    procedure HeadCanOfferEvaluate;
    [Test]
    procedure MoreRowShowsAll;
    [Test]
    procedure LongRowsKeepTheirLink;
    [Test]
    procedure ManyRowsScroll;
    [Test]
    procedure OutsideIsNothing;
    [Test]
    procedure BranchesStandOut;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.TypInfo,
  Vcl.Controls,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette;

type
  /// <summary>Macht den Mausklick und die Farbe der Astlinien aufrufbar.</summary>
  TClickWindow = class(TAtlasConditionWindow)
  public
    /// <summary>Klick mit der linken Taste.</summary>
    procedure ClickAt(const APoint: TPoint);
    /// <summary>Kontrast der Astlinien zur Fläche des Fensters in AColors.</summary>
    function BranchContrast(const AColors: TAtlasColors): Double;
  end;

procedure TClickWindow.ClickAt(const APoint: TPoint);
begin
  MouseDown(TMouseButton.mbLeft, [], APoint.X, APoint.Y);
end;

function TClickWindow.BranchContrast(const AColors: TAtlasColors): Double;
begin
  Colors := AColors;
  Result := TAtlasColorMath.Contrast(BranchColor, AColors.Surface);
end;

{ TAtlasConditionWindowTests }

procedure TAtlasConditionWindowTests.Setup;
begin
  FClicks := '';
  FWindow := TClickWindow.Create(nil);
  FWindow.Colors := TAtlasColors.Light;
  FWindow.SetScaling(96, 1, 'Consolas', 10);
  FWindow.CanOpen := True;
  FWindow.OnAction :=
    procedure(AAction: TAtlasConditionAction; const ARow: TAtlasConditionRow)
    begin
      FClicks := FClicks + GetEnumName(TypeInfo(TAtlasConditionAction), Ord(AAction)) + ' ' + IntToStr(ARow.Part) +
        ' ' + ARow.Expression + ';';
    end;
  FTree := Default(TAtlasConditionTree);
  FTree.Head.Text := 'Ergebnis: offen';
  FTree.Head.State := TAtlasConditionRowState.Open;
end;

procedure TAtlasConditionWindowTests.TearDown;
begin
  FreeAndNil(FWindow);
  FTree := Default(TAtlasConditionTree);
  FClicks := '';
end;

procedure TAtlasConditionWindowTests.AddRow(APart: Integer; const AText: string; AState: TAtlasConditionRowState;
  const ALink: string);
var
  mRow: TAtlasConditionRow;
begin
  mRow := Default(TAtlasConditionRow);
  mRow.Part := APart;
  mRow.Branch := '├ ';
  mRow.Text := AText;
  mRow.Expression := AText + ' ganz';
  mRow.State := AState;
  mRow.Link := ALink;
  FTree.Rows := FTree.Rows + [mRow];
end;

procedure TAtlasConditionWindowTests.Show(ACollapsed: Boolean);
begin
  FWindow.Load(FTree, ACollapsed);
  FWindow.ShowBelow(TRect.Create(100, 100, 300, 118));
end;

function TAtlasConditionWindowTests.Find(AAction: TAtlasConditionAction; ARow: Integer; out APoint: TPoint): Boolean;
var
  mX, mY, mRow: Integer;
begin
  for mY := 0 to FWindow.Height - 1 do
  begin
    for mX := 0 to FWindow.Width - 1 do
    begin
      if (FWindow.ActionAt(mX, mY, mRow) = AAction) and (mRow = ARow) then
      begin
        APoint := TPoint.Create(mX, mY);
        Exit(True);
      end;
    end;
  end;
  APoint := TPoint.Create(-1, -1);
  Result := False;
end;

function TAtlasConditionWindowTests.Offers(AAction: TAtlasConditionAction; ARow: Integer): Boolean;
var
  mPoint: TPoint;
begin
  Result := Find(AAction, ARow, mPoint);
end;

procedure TAtlasConditionWindowTests.Click(AAction: TAtlasConditionAction; ARow: Integer);
var
  mPoint: TPoint;
begin
  Assert.IsTrue(Find(AAction, ARow, mPoint), 'Klickfläche fehlt');
  TClickWindow(FWindow).ClickAt(mPoint);
end;

procedure TAtlasConditionWindowTests.HeadFoldsAndCloses;
begin
  AddRow(1, 'A', TAtlasConditionRowState.Value, '');
  Show(False);
  Assert.IsTrue(FWindow.IsShown);
  Click(TAtlasConditionAction.Fold, TAtlasConditionWindow.cHeadRow);
  Click(TAtlasConditionAction.Close, TAtlasConditionWindow.cHeadRow);
  Assert.AreEqual('Fold 0 ;Close 0 ;', FClicks);
end;

procedure TAtlasConditionWindowTests.CollapsedShowsOnlyTheHead;
var
  mOpen: Integer;
begin
  AddRow(1, 'IstA', TAtlasConditionRowState.NotEvaluated, 'auswerten');
  AddRow(2, 'B', TAtlasConditionRowState.Value, '');
  Show(False);
  mOpen := FWindow.Height;
  Show(True);
  Assert.IsTrue(FWindow.Height < mOpen, 'niedriger');
  Assert.IsTrue(Offers(TAtlasConditionAction.Fold, TAtlasConditionWindow.cHeadRow), 'wieder aufklappen');
  Assert.IsFalse(Offers(TAtlasConditionAction.Evaluate, 0));
  Assert.IsFalse(Offers(TAtlasConditionAction.Close, TAtlasConditionWindow.cHeadRow), 'zu = nur die Kopfzeile');
end;

procedure TAtlasConditionWindowTests.WithoutRowsNothingToFold;
begin
  // Auch wenn frühere Bäume eingeklappt waren: Es bleibt etwas zum Schließen.
  Show(True);
  Assert.IsFalse(Offers(TAtlasConditionAction.Fold, TAtlasConditionWindow.cHeadRow));
  Assert.IsTrue(Offers(TAtlasConditionAction.Close, TAtlasConditionWindow.cHeadRow));
end;

procedure TAtlasConditionWindowTests.LinkEvaluatesItsPart;
begin
  AddRow(1, 'A', TAtlasConditionRowState.Value, '');
  AddRow(2, 'IstB', TAtlasConditionRowState.NotEvaluated, 'auswerten');
  Show(False);
  Assert.IsFalse(Offers(TAtlasConditionAction.Evaluate, 0));
  Click(TAtlasConditionAction.Evaluate, 1);
  Assert.AreEqual('Evaluate 2 IstB ganz;', FClicks);
end;

procedure TAtlasConditionWindowTests.TextOpensTheWholeExpression;
begin
  AddRow(3, 'Lang…', TAtlasConditionRowState.Value, '');
  Show(False);
  Click(TAtlasConditionAction.Open, 0);
  Assert.AreEqual('Open 3 Lang… ganz;', FClicks);
end;

procedure TAtlasConditionWindowTests.TextIsDeadWithoutEvaluateWindow;
begin
  AddRow(3, 'A', TAtlasConditionRowState.Value, '');
  FWindow.CanOpen := False;
  Show(False);
  Assert.IsFalse(Offers(TAtlasConditionAction.Open, 0));
end;

procedure TAtlasConditionWindowTests.HeadCanOfferEvaluate;
begin
  FTree.Head.State := TAtlasConditionRowState.NotEvaluated;
  FTree.Head.Extra := 'Aufruf, nicht ausgewertet';
  FTree.Head.Link := 'auswerten';
  FTree.Head.Expression := 'Hole(X) > 0';
  Show(False);
  Click(TAtlasConditionAction.Evaluate, TAtlasConditionWindow.cHeadRow);
  Assert.AreEqual('Evaluate 0 Hole(X) > 0;', FClicks);
end;

procedure TAtlasConditionWindowTests.MoreRowShowsAll;
begin
  AddRow(1, 'A', TAtlasConditionRowState.Value, '');
  AddRow(-1, '', TAtlasConditionRowState.More, '3 weitere Teile zeigen');
  Show(False);
  Assert.IsFalse(Offers(TAtlasConditionAction.Open, 1));
  Click(TAtlasConditionAction.ShowAll, 1);
  Assert.AreEqual('ShowAll -1  ganz;', FClicks);
end;

procedure TAtlasConditionWindowTests.LongRowsKeepTheirLink;
begin
  AddRow(1, StringOfChar('X', 400), TAtlasConditionRowState.NotEvaluated, 'auswerten');
  FTree.Rows[0].Extra := StringOfChar('Y', 400);
  Show(False);
  Assert.IsTrue(Offers(TAtlasConditionAction.Evaluate, 0), 'Link neben gekürztem Text');
  Assert.IsTrue(FWindow.Width <= 1000, 'Breite begrenzt: ' + IntToStr(FWindow.Width));
end;

procedure TAtlasConditionWindowTests.ManyRowsScroll;
var
  mIndex: Integer;
begin
  for mIndex := 1 to 400 do
  begin
    AddRow(mIndex, 'A' + IntToStr(mIndex), TAtlasConditionRowState.Value, '');
  end;
  Show(False);
  Assert.IsTrue(FWindow.ShownRows < 400, 'mehr Zeilen als auf den Bildschirm passen');
  Assert.IsTrue(FWindow.ShownRows > 0);
  Assert.AreEqual(0, FWindow.TopRow);
  FWindow.ScrollWheel(-120, 3);
  Assert.AreEqual(3, FWindow.TopRow);
  Click(TAtlasConditionAction.Open, 3);
  Assert.AreEqual('Open 4 A4 ganz;', FClicks, 'gerollte Zeile');
  FWindow.ScrollWheel(-120 * 1000, 3);
  Assert.AreEqual(400 - FWindow.ShownRows, FWindow.TopRow);
  Show(False);
  Assert.AreEqual(400 - FWindow.ShownRows, FWindow.TopRow, 'neuer Stand rollt nicht zurück');
  FWindow.Clear;
  Assert.IsFalse(FWindow.IsShown, 'Schritt: Fenster weg');
  Show(False);
  Assert.AreEqual(0, FWindow.TopRow, 'nächster Halt beginnt oben');
end;

procedure TAtlasConditionWindowTests.OutsideIsNothing;
var
  mRow: Integer;
begin
  AddRow(1, 'A', TAtlasConditionRowState.Value, '');
  Show(False);
  Assert.AreEqual<TAtlasConditionAction>(TAtlasConditionAction.None, FWindow.ActionAt(5, FWindow.Height + 5, mRow));
  Assert.AreEqual(TAtlasConditionWindow.cNoRow, mRow);
end;

procedure TAtlasConditionWindowTests.BranchesStandOut;
var
  mWindow: TClickWindow;
begin
  // Wie im Entwurf: gut zu sehen (Trennlinien haben nur Kontrast 1,3), aber blasser als der graue Text (über 6).
  mWindow := TClickWindow(FWindow);
  Assert.IsTrue(mWindow.BranchContrast(TAtlasColors.Light) > 2, 'hell');
  Assert.IsTrue(mWindow.BranchContrast(TAtlasColors.Light) < 3, 'hell, nicht wie Text');
  Assert.IsTrue(mWindow.BranchContrast(TAtlasColors.Dark) > 2, 'dunkel');
  Assert.IsTrue(mWindow.BranchContrast(TAtlasColors.Dark) < 3, 'dunkel, nicht wie Text');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionWindowTests);

end.
