/// <summary>Baum des Fensters „Atlas-Commits aufteilen“ (#2589): Knoten, Auswahl, Ziehen, Tasten.</summary>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Tree.Tests;

interface

uses
  DUnitX.TestFramework,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Tree;

type
  /// <summary>TAtlasCommitSplitTree in einem Formular, das nicht gezeigt wird.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasCommitSplitTreeTests = class
  private
    FLanguage: TAtlasLanguage;
    FForm: TForm;
    FTree: TTreeView;
    FRows: TAtlasCommitSplitTree;
    FData: TAtlasCommitSplitData;
    /// <summary>Gemeldetes: „change|“, „drop 1|“, „open 2|“.</summary>
    FCalls: string;
    /// <summary>Texte der gewählten Zeilen, durch „|“ getrennt.</summary>
    function SelectedText: string;
    /// <summary>Aufklappzustand der Gruppen, z. B. „+-+“.</summary>
    function OpenState: string;
    /// <summary>Beispielaufteilung mit ACount weiteren Blöcken in der ersten Gruppe.</summary>
    function ManyBlocks(ACount: Integer): TAtlasCommitSplitData;
  public
    /// <summary>Gefüllter Baum mit Fenster; deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt das Formular frei und stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Gruppen oben, darunter Abhängigkeiten und Blöcke; gewählt ist die erste Gruppe.</summary>
    [Test]
    procedure FillsNodes;
    /// <summary>Die Auswahl folgt den Blöcken in ihre neue Gruppe; bei einem neuen Stand beginnt sie vorn.</summary>
    [Test]
    procedure SelectionFollowsBlocks;
    /// <summary>Bei vielen Zeilen ist nur die erste Gruppe offen, dazu jede mit einer Warnung.</summary>
    [Test]
    procedure ManyRowsStartClosed;
    /// <summary>Zugeklappte Gruppen bleiben beim Neuaufbau zu.</summary>
    [Test]
    procedure ClosedGroupStaysClosed;
    /// <summary>Ein neuer Titel ändert nur den Text seines Knotens.</summary>
    [Test]
    procedure UpdatesOneGroup;
    /// <summary>Ablegen meldet die Gruppe der Zeile unter der Maus; Fremdes wird nicht angenommen.</summary>
    [Test]
    procedure DropReportsGroup;
    /// <summary>Kam während des Ziehens eine andere Aufteilung, bewirkt das Loslassen nichts.</summary>
    [Test]
    procedure DropAfterNewSplitIsIgnored;
    /// <summary>Enter öffnet einen Block und klappt eine Gruppe um.</summary>
    [Test]
    procedure EnterOpensOrToggles;
    /// <summary>Ein Rechtsklick wählt die Zeile darunter, eine gewählte lässt er mit allen anderen gewählt.</summary>
    [Test]
    procedure RightClickSelects;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells.Tests;

const
  /// <summary>Knoten der Beispielaufteilung.</summary>
  cFirst = 0;
  cFirstBlock = 1;
  cSecond = 2;
  cSecondBlock = 4;
  cSkipped = 6;

{ TAtlasCommitSplitTreeTests }

procedure TAtlasCommitSplitTreeTests.Setup;
var
  mEvents: TAtlasCommitSplitTreeEvents;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  mEvents := Default(TAtlasCommitSplitTreeEvents);
  mEvents.Changed :=
    procedure
    begin
      FCalls := FCalls + 'change|';
    end;
  mEvents.Dropped :=
    procedure(AGroup: Integer)
    begin
      FCalls := FCalls + Format('drop %d|', [AGroup]);
    end;
  mEvents.Opened :=
    procedure(ABlock: Integer)
    begin
      FCalls := FCalls + Format('open %d|', [ABlock]);
    end;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 400;
  FForm.Height := 400;
  FTree := TTreeView.Create(FForm);
  FTree.Align := alClient;
  FTree.Parent := FForm;
  FRows := TAtlasCommitSplitTree.Create(FTree, mEvents);
  FData := SampleSplit;
  FRows.Fill(FData, nil);
  FCalls := '';
end;

procedure TAtlasCommitSplitTreeTests.TearDown;
begin
  FreeAndNil(FForm);
  ClearSplit(FData, FCalls, FLanguage);
end;

function TAtlasCommitSplitTreeTests.SelectedText: string;
var
  mRow: TAtlasSplitRow;
begin
  Result := '';
  for mRow in FRows.SelectedRows do
  begin
    Result := Result + mRow.Text + '|';
  end;
end;

function TAtlasCommitSplitTreeTests.OpenState: string;
var
  mNode: TTreeNode;
begin
  Result := '';
  mNode := FTree.Items.GetFirstNode;
  while mNode <> nil do
  begin
    if mNode.Expanded then
    begin
      Result := Result + '+';
    end
    else
    begin
      Result := Result + '-';
    end;
    mNode := mNode.GetNextSibling;
  end;
end;

function TAtlasCommitSplitTreeTests.ManyBlocks(ACount: Integer): TAtlasCommitSplitData;
var
  mIndex: Integer;
begin
  Result := SampleSplit;
  for mIndex := 1 to ACount do
  begin
    Result.Blocks := Result.Blocks + [Result.Blocks[0]];
    Result.Groups[0].Blocks := Result.Groups[0].Blocks + [High(Result.Blocks)];
  end;
end;

procedure TAtlasCommitSplitTreeTests.FillsNodes;
begin
  Assert.AreEqual(8, Integer(FTree.Items.Count));
  Assert.AreEqual(0, Integer(FTree.Items[cSecond].Level));
  Assert.AreEqual(1, Integer(FTree.Items[cSecondBlock].Level));
  Assert.AreEqual('Src/A.pas:88–90  TA.Los · +3', FTree.Items[cSecondBlock].Text);
  Assert.AreEqual('1  Eins · 1 Block · 1 Datei|', SelectedText);
  Assert.AreEqual('+++', OpenState);
  FRows.Fill(Default(TAtlasCommitSplitData), nil);
  Assert.AreEqual('', SelectedText);
end;

procedure TAtlasCommitSplitTreeTests.SelectionFollowsBlocks;
begin
  FTree.Select([FTree.Items[cFirstBlock], FTree.Items[cSecondBlock]]);
  FData.Groups[0].Blocks := TArray<Integer>.Create(1);
  FData.Groups[1].Blocks := TArray<Integer>.Create(0, 2);
  FCalls := '';
  FRows.Fill(FData, nil);
  Assert.AreEqual('Src/A.pas:14  cX · +1 −1|Src/A.pas:88–90  TA.Los · +3|', SelectedText);
  Assert.AreEqual('', FCalls, 'Füllen meldet nichts');
  FData.Stamp := 'S2';
  FRows.Fill(FData, nil);
  Assert.AreEqual('1  Eins · 1 Block · 1 Datei|', SelectedText);
end;

procedure TAtlasCommitSplitTreeTests.ManyRowsStartClosed;
begin
  FRows.Fill(ManyBlocks(TAtlasCommitSplitTree.cOpenRows), nil);
  Assert.AreEqual('+--', OpenState);
  FData := ManyBlocks(TAtlasCommitSplitTree.cOpenRows);
  FData.Groups[1].Needs[0].Group := cAtlasSplitSkipped;
  FRows.Fill(FData, nil);
  Assert.AreEqual('++-', OpenState);
end;

procedure TAtlasCommitSplitTreeTests.ClosedGroupStaysClosed;
begin
  FTree.Items[cFirst].Expanded := False;
  FRows.Fill(FData, nil);
  Assert.AreEqual('-++', OpenState);
end;

procedure TAtlasCommitSplitTreeTests.UpdatesOneGroup;
begin
  FData.Groups[1].Title := 'Anders';
  FRows.UpdateGroup(FData, nil, 1);
  Assert.AreEqual('2  Anders · 2 Blöcke · 2 Dateien', FTree.Items[cSecond].Text);
  Assert.AreEqual('1  Eins · 1 Block · 1 Datei|', SelectedText);
  FRows.SelectGroup(1);
  Assert.AreEqual('2  Anders · 2 Blöcke · 2 Dateien|', SelectedText);
  Assert.AreEqual('change|', FCalls.Replace('change|change|', 'change|'));
end;

procedure TAtlasCommitSplitTreeTests.DropReportsGroup;
var
  mRect: TRect;
  mAccept: Boolean;
  mDrag: TDragObject;
begin
  mDrag := nil;
  FTree.OnStartDrag(FTree, mDrag);
  mRect := FTree.Items[cSecondBlock].DisplayRect(False);
  FTree.OnDragOver(FTree, FTree, mRect.Left + 1, mRect.Top + 1, dsDragMove, mAccept);
  Assert.IsTrue(mAccept);
  FTree.OnDragOver(FTree, FForm, mRect.Left + 1, mRect.Top + 1, dsDragMove, mAccept);
  Assert.IsFalse(mAccept);
  FTree.OnDragDrop(FTree, FTree, mRect.Left + 1, mRect.Top + 1);
  mRect := FTree.Items[cSkipped].DisplayRect(False);
  FTree.OnDragDrop(FTree, FTree, mRect.Left + 1, mRect.Top + 1);
  Assert.AreEqual(Format('drop 1|drop %d|', [cAtlasSplitSkipped]), FCalls);
end;

procedure TAtlasCommitSplitTreeTests.DropAfterNewSplitIsIgnored;
var
  mRect: TRect;
  mAccept: Boolean;
  mDrag: TDragObject;
begin
  mDrag := nil;
  FTree.OnStartDrag(FTree, mDrag);
  FData.Stamp := 'S2';
  FRows.Fill(FData, nil);
  mRect := FTree.Items[cSecondBlock].DisplayRect(False);
  FTree.OnDragOver(FTree, FTree, mRect.Left + 1, mRect.Top + 1, dsDragMove, mAccept);
  Assert.IsFalse(mAccept);
  FTree.OnDragDrop(FTree, FTree, mRect.Left + 1, mRect.Top + 1);
  Assert.AreEqual('', FCalls);
  FTree.OnStartDrag(FTree, mDrag);
  FTree.OnDragDrop(FTree, FTree, mRect.Left + 1, mRect.Top + 1);
  Assert.AreEqual('drop 1|', FCalls);
end;

procedure TAtlasCommitSplitTreeTests.EnterOpensOrToggles;
var
  mKey: Word;
begin
  mKey := VK_RETURN;
  FTree.OnKeyDown(FTree, mKey, []);
  Assert.AreEqual('-++', OpenState);
  FTree.Select(FTree.Items[cSecondBlock]);
  FCalls := '';
  mKey := VK_RETURN;
  FTree.OnKeyDown(FTree, mKey, []);
  Assert.AreEqual('open 1|', FCalls);
end;

procedure TAtlasCommitSplitTreeTests.RightClickSelects;
var
  mRect: TRect;
  mHandled: Boolean;
begin
  mHandled := False;
  mRect := FTree.Items[cSecondBlock].DisplayRect(False);
  FTree.OnContextPopup(FTree, TPoint.Create(mRect.Left + 1, mRect.Top + 1), mHandled);
  Assert.AreEqual('Src/A.pas:88–90  TA.Los · +3|', SelectedText);
  FTree.Select([FTree.Items[cSecondBlock], FTree.Items[cFirstBlock]]);
  FTree.OnContextPopup(FTree, TPoint.Create(mRect.Left + 1, mRect.Top + 1), mHandled);
  Assert.AreEqual(2, Integer(FTree.SelectionCount));
  Assert.IsFalse(mHandled);
end;

end.
