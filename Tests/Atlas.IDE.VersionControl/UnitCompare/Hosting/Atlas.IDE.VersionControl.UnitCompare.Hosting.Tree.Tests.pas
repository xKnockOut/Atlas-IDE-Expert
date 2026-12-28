/// <summary>Baum des Fensters „Atlas-Vergleich“ (#2055): Knoten, Auswahl, Aufklappen, Sprünge, Tasten.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Tree.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.UnitCompare.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Tree;

type
  /// <summary>TAtlasUnitCompareTree in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasUnitCompareTreeTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FTree: TTreeView;
    FRows: TAtlasUnitCompareTree;
    /// <summary>Gemeldetes: „change|“, „open|“.</summary>
    FCalls: string;
    /// <summary>Knoten mit Einrückung, durch „|“ getrennt; zugeklappte mit „+“ davor.</summary>
    function Shape: string;
    /// <summary>Name des gewählten Eintrags bzw. die Überschrift.</summary>
    function Current: string;
    /// <summary>Enter im Baum.</summary>
    procedure PressEnter;
  public
    /// <summary>Gefüllter Baum mit Fenster; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Klassen und Mitglieder verschachtelt, alles offen; gewählt ist die erste Änderung.</summary>
    [Test]
    procedure FillsNodes;
    /// <summary>Beim Branch ist anfangs nur die erste Unit offen.</summary>
    [Test]
    procedure BranchOpensFirstUnit;
    /// <summary>Die Auswahl folgt ihrer Zeile, wenn der Filter andere wegnimmt; ein neuer Vergleich beginnt vorn.
    /// </summary>
    [Test]
    procedure SelectionFollowsRow;
    /// <summary>Ohne eigene Wahl rückt die Auswahl auf die erste Änderung nach.</summary>
    [Test]
    procedure UntouchedSelectionMovesOn;
    /// <summary>Zugeklapptes bleibt beim Neuaufbau zu, und die oberste sichtbare Zeile bleibt oben.</summary>
    [Test]
    procedure ClosedAndTopRowStay;
    /// <summary>F7 und F8 überspringen Gleiches und Verschobenes und halten an den Enden.</summary>
    [Test]
    procedure StepsToChanges;
    /// <summary>Enter öffnet einen Eintrag und klappt eine Klasse um; ein Doppelklick öffnet nur Einträge.</summary>
    [Test]
    procedure EnterOpensOrToggles;
    /// <summary>Ein Rechtsklick wählt die Zeile darunter.</summary>
    [Test]
    procedure RightClickSelects;
    /// <summary>Ohne Zeilen gibt es keine Auswahl.</summary>
    [Test]
    procedure EmptyHasNoCurrent;
    /// <summary>Wer nur geblättert hat, behält beim Neuaufbau die oberste Zeile, auch beim zweiten Mal.</summary>
    [Test]
    procedure ScrolledTopRowStaysUntouched;
    /// <summary>F8 hält auch an einer Unit, die nur nach Zeilen verglichen ist.</summary>
    [Test]
    procedure StepsToUnitsByLines;
  end;

/// <summary>Vergleich von ACount Units mit je TFoo (Go geändert, Quux gleich, Bar verschoben, Neu neu) und Los
/// entfernt; ab zwei ein Branch. Alles sichtbar, auch Gleiches.</summary>
function SampleCompare(ACount: Integer): TAtlasUnitCompareView;
/// <summary>Zeilen von AView nach AFilter neu bestimmen.</summary>
procedure FilterCompare(var AView: TAtlasUnitCompareView; AOnlyChanges, AHideMoved: Boolean);

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Providers.Plan;

const
  /// <summary>Zeilen von SampleCompare(1).</summary>
  cClass = 0;
  cChanged = 1;
  cSame = 2;
  cFresh = 4;
  cGone = 5;

/// <summary>Eintrag im Zustand AState; alt und neu in der Zeile ALine.</summary>
function Entry(AState: TAtlasCompareState; const AOwner, AName: string; ALine: Integer): TAtlasCompareEntry;
begin
  Result := Default(TAtlasCompareEntry);
  Result.State := AState;
  Result.Kind := TAtlasCompareKind.Routine;
  Result.Owner := AOwner;
  Result.Name := AName;
  if AName = '' then
  begin
    Result.Kind := TAtlasCompareKind.TypeDecl;
  end;
  if AState <> TAtlasCompareState.Added then
  begin
    SetLength(Result.OldSpans, 1);
    Result.OldSpans[0].First := ALine;
    Result.OldSpans[0].Last := ALine;
  end;
  if AState <> TAtlasCompareState.Removed then
  begin
    SetLength(Result.NewSpans, 1);
    Result.NewSpans[0].First := ALine;
    Result.NewSpans[0].Last := ALine;
  end;
end;

procedure FilterCompare(var AView: TAtlasUnitCompareView; AOnlyChanges, AHideMoved: Boolean);
var
  mPlan: IAtlasUnitComparePlan;
begin
  mPlan := TAtlasUnitComparePlan.Create;
  AView.Filter.OnlyChanges := AOnlyChanges;
  AView.Filter.HideMoved := AHideMoved;
  AView.Rows := mPlan.Rows(AView.Reading.Units, AView.Tree, AView.Filter);
  AView.Totals := mPlan.Totals(AView.Reading.Units);
end;

function SampleCompare(ACount: Integer): TAtlasUnitCompareView;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasUnitCompareView);
  Result.Phase := TAtlasComparePhase.Shown;
  Result.Reading.Outcome := TAtlasVcsOutcome.Ok;
  Result.Query.FileName := 'U0.pas';
  if ACount > 1 then
  begin
    Result.Query.Source := TAtlasCompareSource.BranchPoint;
  end;
  SetLength(Result.Reading.Units, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result.Reading.Units[mIndex].FileName := Format('U%d.pas', [mIndex]);
    Result.Reading.Units[mIndex].Progress := TAtlasCompareProgress.Ready;
    Result.Reading.Units[mIndex].OldText := 'a'#10'b'#10'c'#10'd'#10'e'#10'f';
    Result.Reading.Units[mIndex].NewText := 'a'#10'B'#10'c'#10'd'#10'E'#10'f';
    Result.Reading.Units[mIndex].Entries := TArray<TAtlasCompareEntry>.Create(
      Entry(TAtlasCompareState.Same, 'TFoo', '', 1), Entry(TAtlasCompareState.Changed, 'TFoo', 'Go', 2),
      Entry(TAtlasCompareState.Same, 'TFoo', 'Quux', 3), Entry(TAtlasCompareState.Moved, 'TFoo', 'Bar', 4),
      Entry(TAtlasCompareState.Added, 'TFoo', 'Neu', 5), Entry(TAtlasCompareState.Removed, '', 'Los', 6));
  end;
  FilterCompare(Result, False, False);
end;

{ TAtlasUnitCompareTreeTests }

procedure TAtlasUnitCompareTreeTests.Setup;
var
  mEvents: TAtlasUnitCompareTreeEvents;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mEvents.Changed :=
    procedure
    begin
      FCalls := FCalls + 'change|';
    end;
  mEvents.Opened :=
    procedure
    begin
      FCalls := FCalls + 'open|';
    end;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 400;
  FForm.Height := 400;
  FTree := TTreeView.Create(FForm);
  FTree.Align := alClient;
  FTree.Parent := FForm;
  FRows := TAtlasUnitCompareTree.Create(FTree, mEvents);
  FRows.Fill(SampleCompare(1));
end;

procedure TAtlasUnitCompareTreeTests.TearDown;
begin
  FreeAndNil(FForm);
  FCalls := '';
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasUnitCompareTreeTests.Shape: string;
var
  mNode: TTreeNode;
begin
  Result := '';
  mNode := FTree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    if mNode.HasChildren and not mNode.Expanded then
    begin
      Result := Result + '+';
    end;
    Result := Result + StringOfChar('>', Integer(mNode.Level)) + mNode.Text + '|';
    mNode := mNode.GetNext;
  end;
end;

function TAtlasUnitCompareTreeTests.Current: string;
var
  mRow: TAtlasCompareRow;
begin
  Result := '-';
  if FRows.Current(mRow) then
  begin
    Result := FTree.Selected.Text;
    Assert.AreEqual(Integer(FTree.Selected.Level), mRow.Level);
  end;
end;

procedure TAtlasUnitCompareTreeTests.PressEnter;
var
  mKey: Word;
begin
  mKey := VK_RETURN;
  FTree.OnKeyDown(FTree, mKey, []);
end;

procedure TAtlasUnitCompareTreeTests.FillsNodes;
begin
  Assert.AreEqual('TFoo|>Go · geändert|>Quux · gleich|>Bar · verschoben|>Neu · neu|Los · entfernt|', Shape);
  Assert.AreEqual('Go · geändert', Current);
  Assert.AreEqual('', FCalls, 'Füllen meldet nichts');
end;

procedure TAtlasUnitCompareTreeTests.BranchOpensFirstUnit;
begin
  FRows.Fill(SampleCompare(2));
  Assert.StartsWith('U0.pas', Shape);
  Assert.Contains(Shape, '|+U1.pas');
  Assert.AreEqual('Go · geändert', Current);
  FTree.Selected := FTree.Items[Integer(FTree.Items.Count) - 1];
  FTree.Items.GetFirstNode.GetNextSibling.Expanded := True;
  FRows.Fill(SampleCompare(2));
  Assert.DoesNotContain(Shape, '+U1.pas');
  Assert.AreEqual('Los · entfernt', Current);
end;

procedure TAtlasUnitCompareTreeTests.SelectionFollowsRow;
var
  mView: TAtlasUnitCompareView;
begin
  mView := SampleCompare(1);
  FTree.Selected := FTree.Items[cGone];
  FCalls := '';
  FilterCompare(mView, True, True);
  FRows.Fill(mView);
  Assert.AreEqual('TFoo|>Go · geändert|>Neu · neu|Los · entfernt|', Shape);
  Assert.AreEqual('Los · entfernt', Current);
  Assert.AreEqual('', FCalls);
  mView.Query.FileName := 'U1.pas';
  FRows.Fill(mView);
  Assert.AreEqual('Go · geändert', Current);
end;

procedure TAtlasUnitCompareTreeTests.UntouchedSelectionMovesOn;
var
  mView: TAtlasUnitCompareView;
begin
  mView := SampleCompare(1);
  mView.Reading.Units[0].Entries[cChanged].State := TAtlasCompareState.Same;
  FRows.Fill(mView);
  Assert.AreEqual('Neu · neu', Current);
  FTree.Selected := FTree.Items[cSame];
  FRows.Fill(SampleCompare(1));
  Assert.AreEqual('Quux · gleich', Current);
end;

procedure TAtlasUnitCompareTreeTests.ClosedAndTopRowStay;
const
  cUnits = 20;
  cTopUnit = 5;
var
  mUnit: TTreeNode;
  mIndex: Integer;
  mTop: string;
begin
  // Rollen kann nur ein gezeigter Baum mit mehr Zeilen, als hineinpassen.
  FForm.Height := FForm.ScaleValue(130);
  FForm.Show;
  FRows.Fill(SampleCompare(cUnits));
  mUnit := FTree.Items.GetFirstNode;
  mUnit.Expanded := False;
  for mIndex := 1 to cTopUnit do
  begin
    mUnit := mUnit.GetNextSibling;
  end;
  mTop := mUnit.Text;
  FTree.Selected := mUnit;
  FTree.TopItem := mUnit;
  Assert.AreEqual(mTop, FTree.TopItem.Text, 'Ausgangslage');
  FRows.Fill(SampleCompare(cUnits));
  Assert.StartsWith('+U0.pas', Shape);
  Assert.AreEqual(mTop, FTree.TopItem.Text, 'Bildlauf bleibt');
end;

procedure TAtlasUnitCompareTreeTests.StepsToChanges;
begin
  Assert.IsTrue(FRows.Step(1));
  Assert.AreEqual('Neu · neu', Current);
  Assert.IsTrue(FRows.Step(1));
  Assert.AreEqual('Los · entfernt', Current);
  Assert.IsFalse(FRows.Step(1));
  Assert.AreEqual('Los · entfernt', Current);
  FTree.Selected := FTree.Items[cFresh];
  Assert.IsTrue(FRows.Step(-1));
  Assert.AreEqual('Go · geändert', Current);
  Assert.IsFalse(FRows.Step(-1));
end;

procedure TAtlasUnitCompareTreeTests.EnterOpensOrToggles;
begin
  PressEnter;
  Assert.AreEqual('open|', FCalls);
  FTree.Selected := FTree.Items[cClass];
  FCalls := '';
  PressEnter;
  Assert.IsFalse(FTree.Items[cClass].Expanded);
  FTree.OnDblClick(FTree);
  Assert.AreEqual('', FCalls);
end;

procedure TAtlasUnitCompareTreeTests.RightClickSelects;
var
  mRect: TRect;
  mHandled: Boolean;
begin
  mHandled := False;
  mRect := FTree.Items[cFresh].DisplayRect(False);
  FTree.OnContextPopup(FTree, TPoint.Create(mRect.Left + 1, mRect.Top + 1), mHandled);
  Assert.AreEqual('Neu · neu', Current);
  Assert.AreEqual('change|', FCalls);
  Assert.IsFalse(mHandled);
end;

procedure TAtlasUnitCompareTreeTests.EmptyHasNoCurrent;
var
  mView: TAtlasUnitCompareView;
begin
  mView := SampleCompare(1);
  mView.Rows := nil;
  FRows.Fill(mView);
  Assert.AreEqual('-', Current);
  Assert.IsFalse(FRows.Step(1));
end;

procedure TAtlasUnitCompareTreeTests.ScrolledTopRowStaysUntouched;
var
  mTop: TTreeNode;
begin
  FRows.Fill(SampleCompare(60));
  mTop := FTree.Items.GetFirstNode;
  while mTop.Text.IndexOf('U30.pas') < 0 do
  begin
    mTop := mTop.GetNextSibling;
  end;
  FTree.TopItem := mTop;
  FRows.Fill(SampleCompare(60));
  Assert.StartsWith('U30.pas', FTree.TopItem.Text);
  FRows.Fill(SampleCompare(60));
  Assert.StartsWith('U30.pas', FTree.TopItem.Text, 'noch einmal');
  Assert.AreEqual('Go · geändert', Current);
end;

procedure TAtlasUnitCompareTreeTests.StepsToUnitsByLines;
var
  mView: TAtlasUnitCompareView;
begin
  mView := SampleCompare(2);
  mView.Reading.Units[1].Entries := nil;
  mView.Reading.Units[1].Progress := TAtlasCompareProgress.ByLines;
  mView.Reading.Units[1].LinesAdded := 1;
  FilterCompare(mView, False, False);
  FRows.Fill(mView);
  FTree.Selected := FTree.Items[cGone + 1];
  Assert.AreEqual('Los · entfernt', Current);
  Assert.IsTrue(FRows.Step(1));
  Assert.StartsWith('U1.pas', Current);
end;

end.
