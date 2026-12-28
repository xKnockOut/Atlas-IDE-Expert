unit Atlas.IDE.VersionControl.FormCompare.Hosting.Frame.Tests;

// Inhalt des Fensters „Atlas-Formularvergleich“ (#2583): Zeilen je Komponente, Positionen aufklappen, Suche, Basis
// wählen, Einzelheiten, Zustände und die Befehle mit ihren Tasten.

interface

uses
  System.Classes,
  DUnitX.TestFramework,
  Atlas.Tests.FrameHost,
  Atlas.IDE.VersionControl.FormCompare.Contract,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasFormCompareFrameTests = class
  private
    FHost: TAtlasFrameHost;
    FFrame: TAtlasFormCompareFrame;
    FRefreshed: Integer;
    FTextCompared: Integer;
    FShown: string;
    procedure DoRefresh(ASender: TObject);
    procedure DoTextCompare(ASender: TObject);
    procedure DoShow(ASender: TObject; const AChange: TAtlasFormChange);
    /// <summary>Taste AKey mit AShift in der Liste.</summary>
    procedure PressInList(AKey: Word; AShift: TShiftState);
    /// <summary>Wählt Eintrag AIndex der Basis wie der Benutzer.</summary>
    procedure ChooseBase(AIndex: Integer);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsOneRowPerChangeAndJoinsPositions;
    [Test]
    procedure EnterExpandsPositionsAndKeepsTheSelection;
    [Test]
    procedure EnterShowsOtherRowsInTheDesigner;
    [Test]
    procedure SelectionShowsDetails;
    [Test]
    procedure SearchNarrowsTheList;
    [Test]
    procedure StatusLineCountsAndCarriesTheNotice;
    [Test]
    procedure NoteOnlyWithInheritedComponents;
    [Test]
    procedure StatesReplaceTheList;
    [Test]
    procedure LastStateComparesAtOnce;
    [Test]
    procedure BranchAsksForItsListAndNeedsAName;
    [Test]
    procedure HeadingNamesFileAndBase;
    [Test]
    procedure ButtonsAndKeysFireTheirEvents;
    [Test]
    procedure TextCompareNeedsAResult;
    [Test]
    procedure UnreadableVersionLeavesTheTextCompare;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract.Comparison;

const
  cBranch = 1;
  cRevision = 2;

function Change(AKind: TAtlasFormChangeKind; const AComponent, AProperty, AOld, ANew: string): TAtlasFormChange;
begin
  Result := Default(TAtlasFormChange);
  Result.Kind := AKind;
  Result.Component := AComponent;
  Result.TypeName := 'TButton';
  Result.Parent := 'KundenFrame';
  Result.PropertyName := AProperty;
  Result.OldValue := AOld;
  Result.NewValue := ANew;
end;

/// <summary>Neue Komponente, zwei Positionen und eine Beschriftung von btnOk.</summary>
function Sample: TAtlasFormChanges;
begin
  SetLength(Result, 4);
  Result[0] := Change(TAtlasFormChangeKind.Added, 'btnNeu', '', '', '');
  Result[1] := Change(TAtlasFormChangeKind.PropertyChanged, 'btnOk', 'Left', '8', '16');
  Result[1].IsPosition := True;
  Result[2] := Change(TAtlasFormChangeKind.PropertyChanged, 'btnOk', 'Top', '3', '5');
  Result[2].IsPosition := True;
  Result[3] := Change(TAtlasFormChangeKind.PropertyChanged, 'btnOk', 'Caption', '''OK''', '''Speichern''');
end;

{ TAtlasFormCompareFrameTests }

procedure TAtlasFormCompareFrameTests.DoRefresh(ASender: TObject);
begin
  Inc(FRefreshed);
end;

procedure TAtlasFormCompareFrameTests.DoTextCompare(ASender: TObject);
begin
  Inc(FTextCompared);
end;

procedure TAtlasFormCompareFrameTests.DoShow(ASender: TObject; const AChange: TAtlasFormChange);
begin
  FShown := AChange.Component + '.' + AChange.PropertyName;
end;

procedure TAtlasFormCompareFrameTests.SetUp;
begin
  FHost := TAtlasFrameHost.Create(TAtlasFormCompareFrame);
  FFrame := TAtlasFormCompareFrame(FHost.Frame);
  FFrame.BaseBox.HandleNeeded;
  FRefreshed := 0;
  FTextCompared := 0;
  FShown := '';
  FFrame.OnRefresh := DoRefresh;
  FFrame.OnTextCompare := DoTextCompare;
  FFrame.OnShowComponent := DoShow;
  FFrame.SetChanges(Sample);
end;

procedure TAtlasFormCompareFrameTests.TearDown;
begin
  FreeAndNil(FHost);
  FFrame := nil;
  FShown := '';
end;

procedure TAtlasFormCompareFrameTests.PressInList(AKey: Word; AShift: TShiftState);
begin
  TAtlasFrameHost.Press(FFrame.List, AKey, AShift);
end;

procedure TAtlasFormCompareFrameTests.ChooseBase(AIndex: Integer);
begin
  FFrame.BaseBox.ItemIndex := AIndex;
  FFrame.BaseBox.OnChange(FFrame.BaseBox);
end;

procedure TAtlasFormCompareFrameTests.ListsOneRowPerChangeAndJoinsPositions;
begin
  Assert.AreEqual(3, Integer(FFrame.List.Items.Count));
  Assert.AreEqual('btnNeu: TButton', FFrame.List.Items[0].Caption);
  Assert.AreEqual('btnOk', FFrame.List.Items[1].Caption);
  Assert.AreEqual('2 Positionen ▸', FFrame.List.Items[1].SubItems[0]);
  Assert.AreEqual('''Speichern''', FFrame.List.Items[2].SubItems[2]);
end;

procedure TAtlasFormCompareFrameTests.EnterExpandsPositionsAndKeepsTheSelection;
begin
  FFrame.List.SelectRow(1);
  PressInList(VK_RETURN, []);
  Assert.AreEqual(5, Integer(FFrame.List.Items.Count));
  Assert.AreEqual(1, Integer(FFrame.List.ItemIndex));
  Assert.AreEqual('', FShown);
  PressInList(VK_RETURN, []);
  Assert.AreEqual(3, Integer(FFrame.List.Items.Count));
end;

procedure TAtlasFormCompareFrameTests.EnterShowsOtherRowsInTheDesigner;
begin
  FFrame.List.SelectRow(2);
  PressInList(VK_RETURN, []);
  Assert.AreEqual('btnOk.Caption', FShown);
end;

procedure TAtlasFormCompareFrameTests.SelectionShowsDetails;
var
  mText: string;
begin
  Assert.AreEqual('', FFrame.Details.Text);
  FFrame.List.SelectRow(2);
  // TCaption hat unter Delphi keine String-Helfer.
  mText := FFrame.Details.Text;
  Assert.IsTrue(mText.Contains('''Speichern'''));
  FFrame.List.SelectRow(1);
  mText := FFrame.Details.Text;
  Assert.IsTrue(mText.Contains('Left: 8 → 16'));
end;

procedure TAtlasFormCompareFrameTests.SearchNarrowsTheList;
begin
  FFrame.Search.Edit.Text := 'speichern';
  FFrame.Search.FilterNow;
  Assert.AreEqual(1, Integer(FFrame.List.Items.Count));
  FFrame.Search.Edit.Text := 'gibtesnicht';
  FFrame.Search.FilterNow;
  Assert.IsTrue(FFrame.Empty.Visible);
  Assert.AreEqual('Keine Änderung passt zur Suche.', FFrame.Empty.Caption);
end;

procedure TAtlasFormCompareFrameTests.StatusLineCountsAndCarriesTheNotice;
var
  mStatus: string;
begin
  Assert.AreEqual('3 Änderungen · 2 Positionszeilen zusammengefasst', FFrame.Status.Caption);
  FFrame.ShowNotice('Hinweis.');
  Assert.AreEqual('3 Änderungen · 2 Positionszeilen zusammengefasst · Hinweis.', FFrame.Status.Caption);
  FFrame.SetChanges(Sample);
  mStatus := FFrame.Status.Caption;
  Assert.IsFalse(mStatus.Contains('Hinweis'));
  FFrame.ShowState(TAtlasFormCompareState.Loading, '', '');
  Assert.AreEqual('', FFrame.Status.Caption);
end;

procedure TAtlasFormCompareFrameTests.NoteOnlyWithInheritedComponents;
var
  mChanges: TAtlasFormChanges;
begin
  Assert.IsFalse(FFrame.Note.Visible);
  mChanges := Sample;
  mChanges[3].IsInherited := True;
  FFrame.SetChanges(mChanges);
  Assert.IsTrue(FFrame.Note.Visible);
  FFrame.ShowState(TAtlasFormCompareState.Loading, '', '');
  Assert.IsFalse(FFrame.Note.Visible);
end;

procedure TAtlasFormCompareFrameTests.StatesReplaceTheList;
begin
  FFrame.ShowState(TAtlasFormCompareState.Loading, 'KundenFrame.dfm', 'Lädt …');
  Assert.IsTrue(FFrame.Empty.Visible);
  Assert.IsFalse(FFrame.List.Visible);
  Assert.AreEqual('Lädt …', FFrame.Empty.Caption);
  Assert.IsFalse(FFrame.RefreshButton.Enabled);
  FFrame.SetChanges(nil);
  Assert.AreEqual('Keine Änderungen an Komponenten', FFrame.Empty.Caption);
  Assert.IsTrue(FFrame.RefreshButton.Enabled);
end;

procedure TAtlasFormCompareFrameTests.LastStateComparesAtOnce;
var
  mBase: TAtlasVcsBase;
begin
  Assert.IsTrue(FFrame.SelectedBase(mBase));
  Assert.IsTrue(mBase.Kind = TAtlasVcsBaseKind.WorkingCopy);
  Assert.IsFalse(FFrame.NameBox.Visible);
  ChooseBase(0);
  Assert.AreEqual(1, FRefreshed);
  Assert.IsFalse(FFrame.NeedsBranches);
end;

procedure TAtlasFormCompareFrameTests.BranchAsksForItsListAndNeedsAName;
var
  mBase: TAtlasVcsBase;
begin
  ChooseBase(cBranch);
  Assert.IsTrue(FFrame.NameBox.Visible);
  Assert.AreEqual(1, FRefreshed, 'Fenster fragt beim Aktualisieren nach den Branches');
  Assert.IsTrue(FFrame.NeedsBranches);
  Assert.IsFalse(FFrame.SelectedBase(mBase));
  FFrame.NameBox.HandleNeeded;
  FFrame.NameBox.Text := 'main';
  FFrame.SetBranches(['main', 'feature/x']);
  Assert.IsFalse(FFrame.NeedsBranches, 'Liste ist da');
  Assert.AreEqual(2, Integer(FFrame.NameBox.Items.Count));
  Assert.AreEqual('main', FFrame.NameBox.Text);
  Assert.IsTrue(FFrame.SelectedBase(mBase));
  Assert.AreEqual('branch:main', mBase.ToText);
  FFrame.SetBranches(nil);
  Assert.IsTrue(FFrame.NeedsBranches, 'anderes Formular');
  ChooseBase(cRevision);
  Assert.AreEqual(0, Integer(FFrame.NameBox.Items.Count));
  Assert.AreEqual('', FFrame.NameBox.Text);
end;

procedure TAtlasFormCompareFrameTests.HeadingNamesFileAndBase;
begin
  FFrame.ShowState(TAtlasFormCompareState.Loading, 'C:\Kasse\KundenFrame.dfm', '');
  Assert.AreEqual('KundenFrame.dfm · Arbeitskopie ↔ HEAD/BASE', FFrame.Heading.Caption);
end;

procedure TAtlasFormCompareFrameTests.ButtonsAndKeysFireTheirEvents;
begin
  FFrame.RefreshButton.Click;
  PressInList(VK_F5, []);
  Assert.AreEqual(2, FRefreshed);
  FFrame.TextCompareButton.Click;
  PressInList(Ord('T'), [ssCtrl]);
  Assert.AreEqual(2, FTextCompared);
end;

procedure TAtlasFormCompareFrameTests.TextCompareNeedsAResult;
begin
  FFrame.ShowState(TAtlasFormCompareState.Failed, '', 'Grund.');
  Assert.IsFalse(FFrame.TextCompareButton.Enabled);
  PressInList(Ord('T'), [ssCtrl]);
  Assert.AreEqual(0, FTextCompared);
end;

procedure TAtlasFormCompareFrameTests.UnreadableVersionLeavesTheTextCompare;
begin
  FFrame.ShowState(TAtlasFormCompareState.Unreadable, 'C:\Kasse\Kunden.dfm', 'nicht lesbar');
  Assert.IsTrue(FFrame.TextCompareButton.Enabled);
  Assert.IsTrue(FFrame.RefreshButton.Enabled);
  Assert.IsFalse(FFrame.List.Visible);
  Assert.AreEqual('nicht lesbar', FFrame.Empty.Caption);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormCompareFrameTests);

end.
