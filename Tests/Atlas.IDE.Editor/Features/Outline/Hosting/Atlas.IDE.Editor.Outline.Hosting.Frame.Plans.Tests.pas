unit Atlas.IDE.Editor.Outline.Hosting.Frame.Plans.Tests;

// Geänderte Mitglieder im Gliederungsfenster (#2576): Punkte und Texte der Zeilen, Filter „Nur geänderte“, Zeile
// „Zeilen gelöscht“, Dateiwechsel mit aktivem Filter, Datei ohne Vergleich, neue Vergleichsstände im Takt samt Auswahl
// und Ziehen.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Hosting.Frame,
  Atlas.IDE.Editor.Outline.TestSupport;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineFramePlansTests = class
  private
    FForm: TForm;
    FFrame: TAtlasOutlineFrame;
    FFake: TFakeOutlineChanges;
    FSource: IAtlasLineChangesLookup;
    /// <summary>Datei AFileName mit cCode zeigen; AOld ist ihr früherer Stand, '' ohne Vergleich.</summary>
    procedure ShowFile(const AFileName, AOld: string);
    /// <summary>Ein Takt ohne neue Knoten; AOld ist der neue Stand der Vergleichsbasis. True, wenn die Liste neu
    /// gefüllt ist.</summary>
    function Tick(const AOld: string): Boolean;
    /// <summary>Texte aller Zeilen, mit „|“ getrennt.</summary>
    function RowsText: string;
    /// <summary>Eintrag „Nur geänderte“ im Menü „Art“.</summary>
    function OnlyChangedItem: TMenuItem;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarksChangedEntries;
    [Test]
    procedure WithoutComparisonNoMarksAndNoFilter;
    [Test]
    procedure FilterShowsOnlyChanged;
    [Test]
    procedure FilterWithSearchCollapsedAndInherited;
    [Test]
    procedure FilterWithoutChangesShowsMessage;
    [Test]
    procedure DeletedLinesAreNoEntry;
    [Test]
    procedure FilterSurvivesFilesWithoutComparison;
    [Test]
    procedure NewMarksKeepSelection;
    [Test]
    procedure NewRowsKeepSelectedEntry;
    [Test]
    procedure NewRowsKeepSelectedOverload;
    [Test]
    procedure TellsWhenRowsAreNew;
    [Test]
    procedure HighlightsEntryInOldRowOfSelection;
    [Test]
    procedure SwitchedOffRemovesMarks;
    [Test]
    procedure MessageClearsMarks;
    [Test]
    procedure DraggingHoldsRows;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Vcl.Controls,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Plugin.Outline.TestSupport;

const
  cFile = 'C:\Kasse.pas';
  cOtherFile = 'C:\Fremd.pas';
  cCode =
    'unit U;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '  private'#10 +
    '    FSumme: Integer;'#10 +
    '    FStand: Integer;'#10 +
    '  public'#10 +
    '    procedure Buchen;'#10 +
    '    procedure Leeren;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKasse.Buchen;'#10 +
    'begin'#10 +
    '  FSumme := 1;'#10 +
    'end;'#10 +
    #10 +
    'procedure TKasse.Leeren;'#10 +
    'begin'#10 +
    'end;'#10 +
    #10 +
    'end.';
  cAllNames = 'interface|TKasse · class|− FSumme|− FStand|+ Buchen|+ Leeren';

/// <summary>cCode, in dem AText früher AOldText hieß.</summary>
function Before(const AText, AOldText: string): string;
begin
  Assert.IsTrue(Pos(AText, cCode) > 0, 'nicht im Quelltext: ' + AText);
  Result := StringReplace(cCode, AText, AOldText, []);
end;

/// <summary>Früherer Stand: Leeren gab es nicht, der Rumpf von Buchen war anders.</summary>
function BeforeLeeren: string;
begin
  Result := Before('FSumme := 1;', 'FSumme := 2;');
  Result := StringReplace(Result, '    procedure Leeren;'#10, '', []);
  Result := StringReplace(Result, 'procedure TKasse.Leeren;'#10'begin'#10'end;'#10#10, '', []);
end;

/// <summary>Text der Gliederung zu AId.</summary>
function TextOf(AId: TAtlasOutlineWindowTextId): string;
begin
  Result := TAtlasOutlineWindowStrings.Text(AId);
end;

/// <summary>„ · neu“ in der Sprache der Texte.</summary>
function NewText: string;
begin
  Result := ' · ' + TextOf(TAtlasOutlineWindowTextId.OutlineChangeNew);
end;

/// <summary>„ · geändert“ in der Sprache der Texte.</summary>
function ModifiedText: string;
begin
  Result := ' · ' + TextOf(TAtlasOutlineWindowTextId.OutlineChangeModified);
end;

{ TAtlasOutlineFramePlansTests }

procedure TAtlasOutlineFramePlansTests.SetUp;
begin
  FFake := TFakeOutlineChanges.Create;
  FSource := FFake;
  FForm := TForm.CreateNew(nil);
  FForm.Width := 400;
  FForm.Height := 600;
  FFrame := TAtlasOutlineFrame.Create(FForm);
  FFrame.Plans := OutlinePlans;
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
end;

procedure TAtlasOutlineFramePlansTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FFrame := nil;
  FSource := nil;
  FFake := nil;
end;

procedure TAtlasOutlineFramePlansTests.ShowFile(const AFileName, AOld: string);
begin
  FFake.Forget;
  if AOld <> '' then
  begin
    FFake.Compare(AFileName, AOld, cCode);
  end;
  FFrame.TakeChanges(FSource, AFileName, cCode);
  FFrame.SetNodes(TOutlineTest.NodesOf(cCode));
end;

function TAtlasOutlineFramePlansTests.Tick(const AOld: string): Boolean;
begin
  FFake.Compare(cFile, AOld, cCode);
  Result := FFrame.FollowChanges(FSource, cFile, cCode);
end;

function TAtlasOutlineFramePlansTests.RowsText: string;
var
  mTexts: TStringList;
  mIndex: Integer;
begin
  mTexts := TStringList.Create;
  try
    mTexts.LineBreak := '|';
    mTexts.TrailingLineBreak := False;
    for mIndex := 0 to High(FFrame.Rows) do
    begin
      mTexts.Add(FFrame.RowText(mIndex));
    end;
    Result := mTexts.Text;
  finally
    mTexts.Free;
  end;
end;

function TAtlasOutlineFramePlansTests.OnlyChangedItem: TMenuItem;
var
  mItem: TMenuItem;
begin
  Result := nil;
  for mItem in FFrame.KindMenu.Items do
  begin
    if mItem.Caption = TextOf(TAtlasOutlineWindowTextId.OutlineOnlyChanged) then
    begin
      Result := mItem;
    end;
  end;
  Assert.IsNotNull(Result);
end;

procedure TAtlasOutlineFramePlansTests.MarksChangedEntries;
begin
  ShowFile(cFile, BeforeLeeren);
  // Der Typ trägt nur den Punkt.
  Assert.AreEqual('interface|● TKasse · class|− FSumme|− FStand|● + Buchen' + ModifiedText + '|● + Leeren' + NewText,
    RowsText);
  // Neue Knoten derselben Datei mit einem anderen Stand: Punkte und Knoten in einem Zug.
  ShowFile(cFile, Before('FStand: Integer', 'FStand: Word'));
  Assert.AreEqual('interface|● TKasse · class|− FSumme|● − FStand' + ModifiedText + '|+ Buchen|+ Leeren', RowsText);
end;

procedure TAtlasOutlineFramePlansTests.WithoutComparisonNoMarksAndNoFilter;
begin
  ShowFile(cFile, '');
  Assert.AreEqual(cAllNames, RowsText);
  Assert.IsFalse(OnlyChangedItem.Visible);
  // Vergleich fertig, ohne Unterschied (gilt ab dem zweiten Takt): Der Filter steht zur Wahl.
  Tick(cCode);
  Tick(cCode);
  Assert.AreEqual(cAllNames, RowsText);
  Assert.IsTrue(OnlyChangedItem.Visible);
end;

procedure TAtlasOutlineFramePlansTests.FilterShowsOnlyChanged;
begin
  ShowFile(cFile, BeforeLeeren);
  Assert.IsFalse(OnlyChangedItem.Checked);
  OnlyChangedItem.Click;
  Assert.AreEqual('interface|● TKasse · class|● + Buchen' + ModifiedText + '|● + Leeren' + NewText, RowsText);
  Assert.IsTrue(OnlyChangedItem.Checked);
  Assert.IsFalse(FFrame.Rows[1].Matched, 'TKasse selbst ist unverändert, nur Rahmen');
  // Zusammen mit der Sichtbarkeit: keine der geänderten Methoden ist private.
  FFrame.SetVisibilities([TAtlasOutlineVisibility.Private]);
  Assert.AreEqual('', RowsText);
  FFrame.SetVisibilities([]);
  OnlyChangedItem.Click;
  Assert.IsFalse(OnlyChangedItem.Checked);
  Assert.AreEqual(6, Integer(Length(FFrame.Rows)));
end;

procedure TAtlasOutlineFramePlansTests.FilterWithSearchCollapsedAndInherited;
var
  mInherited: TAtlasOutlineInherited;
begin
  ShowFile(cFile, BeforeLeeren);
  Assert.IsTrue(FFrame.Plans.Inheritance.FromJson('TKasse', '{"found": true, "missing": "", "ancestors": [{"name":' +
    ' "TBasis", "unit": "B", "uri": "file:///C:/B.pas", "depth": 1, "library": false, "members": []}]}', mInherited));
  FFrame.SetInherited([mInherited]);
  FFrame.ShowInherited := True;
  Assert.AreEqual(7, Integer(Length(FFrame.Rows)), 'Gruppe des Vorfahrs');
  FFrame.ToggleRow(1);
  Assert.AreEqual(2, Integer(Length(FFrame.Rows)));
  // Der Filter klappt auf wie der Suchtext und lässt Geerbtes weg.
  OnlyChangedItem.Click;
  Assert.AreEqual(4, Integer(Length(FFrame.Rows)));
  FFrame.Search.Text := 'Leer';
  Assert.AreEqual('interface|● TKasse · class|● + Leeren' + NewText, RowsText);
  FFrame.Search.Text := '';
  OnlyChangedItem.Click;
  Assert.AreEqual(2, Integer(Length(FFrame.Rows)), 'wieder zugeklappt');
end;

procedure TAtlasOutlineFramePlansTests.FilterWithoutChangesShowsMessage;
begin
  ShowFile(cFile, BeforeLeeren);
  OnlyChangedItem.Click;
  // Eingecheckt: keine Änderung mehr, ab dem zweiten Takt.
  Tick(cCode);
  Assert.AreEqual(4, Integer(Length(FFrame.Rows)));
  Tick(cCode);
  Assert.AreEqual(0, Integer(Length(FFrame.Rows)));
  Assert.IsTrue(FFrame.MessageLabel.Visible);
  Assert.AreEqual(TextOf(TAtlasOutlineWindowTextId.OutlineNoMatch), FFrame.MessageLabel.Caption);
end;

procedure TAtlasOutlineFramePlansTests.DeletedLinesAreNoEntry;
var
  mHint: string;
  mOpened: Boolean;
begin
  mOpened := False;
  FFrame.OnOpen :=
    procedure(ANode: Integer; AImplementation: Boolean)
    begin
      mOpened := True;
    end;
  ShowFile(cFile, Before('    FStand: Integer;'#10, '    FAlt: Integer;'#10'    FAelter: Integer;'#10 +
    '    FStand: Integer;'#10));
  mHint := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineDeletedLines, [2]);
  Assert.AreEqual('interface|● TKasse · class|− FSumme|− FStand|+ Buchen|+ Leeren|' + mHint, RowsText);
  // Die Zeile steht für keinen Eintrag und öffnet nichts.
  FFrame.SelectRow(High(FFrame.Rows));
  Assert.AreEqual(-1, FFrame.SelectedNode);
  FFrame.ListMenu.OnPopup(FFrame.ListMenu);
  Assert.IsFalse(FFrame.ListMenu.Items[0].Enabled);
  Assert.IsFalse(FFrame.ListMenu.Items[1].Enabled);
  FFrame.OpenSelected(False);
  Assert.IsFalse(mOpened);
  // Der Filter behält den Typ und die Zeile, der Suchtext nur Treffer.
  OnlyChangedItem.Click;
  Assert.AreEqual('interface|● TKasse · class|' + mHint, RowsText);
  Assert.IsTrue(FFrame.Rows[1].Matched, 'TKasse ist selbst geändert');
  FFrame.Search.Text := 'Kasse';
  Assert.AreEqual('interface|● TKasse · class', RowsText);
  FFrame.OnOpen := nil;
end;

procedure TAtlasOutlineFramePlansTests.FilterSurvivesFilesWithoutComparison;
begin
  ShowFile(cFile, BeforeLeeren);
  OnlyChangedItem.Click;
  // Datei ohne Repository: alles, ohne Punkte und ohne den Filter, aber der Wunsch bleibt.
  ShowFile(cOtherFile, '');
  Assert.AreEqual(cAllNames, RowsText);
  Assert.IsFalse(OnlyChangedItem.Visible);
  ShowFile(cFile, BeforeLeeren);
  Assert.AreEqual(4, Integer(Length(FFrame.Rows)));
  Assert.IsTrue(OnlyChangedItem.Visible);
  Assert.IsTrue(OnlyChangedItem.Checked);
end;

procedure TAtlasOutlineFramePlansTests.NewMarksKeepSelection;
begin
  ShowFile(cFile, BeforeLeeren);
  FFrame.SelectRow(4);
  FFrame.SetRowSelected(5, True);
  Assert.AreEqual(2, Integer(Length(FFrame.SelectedNodes)));
  // Nur die Punkte ändern sich: Die Mehrfachauswahl bleibt.
  Tick(Before('FSumme := 1;', 'FSumme := 2;'));
  Assert.AreEqual('interface|● TKasse · class|− FSumme|− FStand|● + Buchen' + ModifiedText + '|+ Leeren', RowsText);
  Assert.AreEqual(2, Integer(Length(FFrame.SelectedNodes)));
end;

procedure TAtlasOutlineFramePlansTests.NewRowsKeepSelectedEntry;
begin
  ShowFile(cFile, BeforeLeeren);
  OnlyChangedItem.Click;
  FFrame.SelectRow(3);
  Assert.AreEqual('Leeren', FFrame.Nodes[FFrame.SelectedNode].Name);
  // Mit dem Filter kommt eine Zeile davor dazu.
  Tick(StringReplace(BeforeLeeren, 'FStand: Integer', 'FStand: Word', []));
  Assert.AreEqual(5, Integer(Length(FFrame.Rows)));
  Assert.AreEqual('Leeren', FFrame.Nodes[FFrame.SelectedNode].Name);
end;

procedure TAtlasOutlineFramePlansTests.NewRowsKeepSelectedOverload;
const
  cOverloads =
    'unit U;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '    procedure Buchen(A: Integer); overload;'#10 +
    '    procedure Buchen; overload;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
begin
  FFrame.TakeChanges(FSource, cFile, cOverloads);
  FFrame.SetNodes(TOutlineTest.NodesOf(cOverloads));
  FFrame.SelectRow(3);
  Assert.AreEqual(3, FFrame.SelectedNode);
  // „Zeilen gelöscht“ kommt dazu: Beide Überladungen heißen gleich, gewählt bleibt die zweite.
  FFake.Compare(cFile, cOverloads.Replace('  end;', '    procedure Zu;'#10'  end;'), cOverloads);
  FFrame.FollowChanges(FSource, cFile, cOverloads);
  Assert.AreEqual(5, Integer(Length(FFrame.Rows)));
  Assert.AreEqual(3, FFrame.SelectedNode);
  Assert.AreEqual(1, Integer(Length(FFrame.SelectedNodes)));
  // Ebenso mit einer anderen Ordnung.
  FFrame.Sort := TAtlasOutlineSort.Alphabetical;
  Assert.AreEqual(3, FFrame.SelectedNode);
end;

procedure TAtlasOutlineFramePlansTests.TellsWhenRowsAreNew;
begin
  ShowFile(cFile, BeforeLeeren);
  // Nur andere Punkte bzw. nichts Neues: Die Zeilen stehen noch.
  Assert.IsFalse(Tick(Before('FSumme := 1;', 'FSumme := 2;')));
  Assert.IsFalse(Tick(Before('FSumme := 1;', 'FSumme := 2;')));
  Assert.IsTrue(Tick(Before('    FStand: Integer;'#10, '    FAlt: Integer;'#10'    FStand: Integer;'#10)));
  // Mit dem Filter fällt der Eintrag am Cursor weg; der Aufrufer wählt daraufhin den Typ darüber.
  OnlyChangedItem.Click;
  Assert.IsTrue(Tick(BeforeLeeren));
  Assert.IsTrue(FFrame.HighlightAt(9, 4));
  Assert.AreEqual('Leeren', FFrame.Nodes[FFrame.SelectedNode].Name);
  Assert.IsTrue(Tick(Before('FSumme := 1;', 'FSumme := 2;')));
  Assert.AreEqual(-1, FFrame.SelectedNode);
  Assert.IsTrue(FFrame.HighlightAt(9, 4));
  Assert.AreEqual('TKasse', FFrame.Nodes[FFrame.SelectedNode].Name);
end;

procedure TAtlasOutlineFramePlansTests.HighlightsEntryInOldRowOfSelection;
begin
  ShowFile(cFile, Before('    FSumme: Integer;', '    FSumme: Word;'));
  OnlyChangedItem.Click;
  FFrame.SelectRow(2);
  Assert.AreEqual('FSumme', FFrame.Nodes[FFrame.SelectedNode].Name);
  // Statt FSumme steht FStand in der Zeile: Die Schreibmarke der Liste ist noch dort, die Auswahl nicht.
  Assert.IsTrue(Tick(Before('    FStand: Integer;', '    FStand: Word;')));
  Assert.AreEqual(3, Integer(Length(FFrame.Rows)));
  Assert.IsTrue(FFrame.HighlightAt(6, 4));
  Assert.AreEqual(1, Integer(Length(FFrame.SelectedNodes)));
  Assert.AreEqual('FStand', FFrame.Nodes[FFrame.SelectedNodes[0]].Name);
end;

procedure TAtlasOutlineFramePlansTests.SwitchedOffRemovesMarks;
begin
  ShowFile(cFile, BeforeLeeren);
  OnlyChangedItem.Click;
  // outline.changeMarks aus: ab dem nächsten Takt.
  FFrame.ShowChanges := False;
  Tick(BeforeLeeren);
  Assert.AreEqual(cAllNames, RowsText);
  Assert.IsFalse(OnlyChangedItem.Visible);
  // Auch mit neuen Knoten.
  ShowFile(cFile, BeforeLeeren);
  Assert.AreEqual(cAllNames, RowsText);
  FFrame.ShowChanges := True;
  Tick(BeforeLeeren);
  Assert.AreEqual(4, Integer(Length(FFrame.Rows)), 'wieder an, mit dem gewählten Filter');
  // Ohne das Modul Versionsverwaltung gibt es keine Quelle.
  FFrame.FollowChanges(nil, cFile, cCode);
  Assert.AreEqual(cAllNames, RowsText);
end;

procedure TAtlasOutlineFramePlansTests.MessageClearsMarks;
begin
  ShowFile(cFile, BeforeLeeren);
  OnlyChangedItem.Click;
  // Kein Editor mehr offen.
  FFrame.TakeChanges(FSource, '', '');
  FFrame.SetMessage('Keine Gliederung');
  Assert.AreEqual(0, Integer(Length(FFrame.Rows)));
  Assert.AreEqual('Keine Gliederung', FFrame.MessageLabel.Caption);
  Assert.IsFalse(OnlyChangedItem.Visible);
end;

procedure TAtlasOutlineFramePlansTests.DraggingHoldsRows;
const
  cX = 200;
var
  mY: Integer;
  mOld: string;
begin
  ShowFile(cFile, BeforeLeeren);
  mOld := RowsText;
  FFrame.CanDragMembers := True;
  // Ohne sichtbares Formular eine feste Lage.
  FFrame.List.Align := alNone;
  FFrame.List.SetBounds(0, 0, 300, 400);
  mY := FFrame.List.ItemRect(4).Top + 1;
  FFrame.List.OnMouseDown(FFrame.List, TMouseButton.mbLeft, [ssLeft], cX, mY);
  // Unter der Maus darf sich nichts verschieben.
  Tick(Before('    FStand: Integer;'#10, '    FAlt: Integer;'#10'    FStand: Integer;'#10));
  Assert.AreEqual(mOld, RowsText);
  FFrame.List.OnMouseUp(FFrame.List, TMouseButton.mbLeft, [], cX, mY);
  Tick(Before('    FStand: Integer;'#10, '    FAlt: Integer;'#10'    FStand: Integer;'#10));
  Assert.AreEqual(7, Integer(Length(FFrame.Rows)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineFramePlansTests);

end.
