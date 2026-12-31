unit Atlas.IDE.Editor.Outline.Hosting.Frame.Tests;

// Gliederungsfenster (#537), Fensterinhalt: Zeilen aus der Gliederung,
// Filter nach Sichtbarkeit und Art über die Menüs, Auf- und Zuklappen,
// Eintrag am Cursor, Springen zu Deklaration und Implementierung, Marken
// und Hinweis ohne Gliederung.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Editor.Outline.Hosting.Frame;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasOutlineFrameTests = class
  private
    FForm: TForm;
    FFrame: TAtlasOutlineFrame;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsRowsWithMarks;
    [Test]
    procedure PublishedMenuShowsFormFieldsAndHandlers;
    [Test]
    procedure CollapsesAndKeepsStateOverRefresh;
    [Test]
    procedure HighlightsEntryAtCursorWithoutOpening;
    [Test]
    procedure OpensDeclarationAndImplementation;
    [Test]
    procedure SortButtonAndMessage;
    [Test]
    procedure ShowsConditionUnlessSwitchedOff;
    [Test]
    procedure ListKeepsRowsOnErase;
    [Test]
    procedure OffersMissingBodies;
    [Test]
    procedure CallOrderWithReferences;
    [Test]
    procedure InheritedRowsAndOpen;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Menus,
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Common.Pascal.Parser,
  Lsp.Adapters.DocumentSymbols,
  Atlas.Plugin.Outline.Model,
  Atlas.IDE.Editor.Outline.Contract.Bodies,
  Atlas.IDE.Editor.Outline.Contract.Calls,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Editor.Outline.TestSupport,
  Atlas.Plugin.Outline.TestSupport;

const
  cFormCode =
    'unit F;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    Button1: TButton;'#13#10 +
    '    procedure Button1Click(Sender: TObject);'#13#10 +
    '  private'#13#10 +
    '    FCount: Integer;'#13#10 +
    '    procedure Missing;'#13#10 +
    '  public'#13#10 +
    '    class function Make: TForm1;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'procedure TForm1.Button1Click(Sender: TObject);'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    'class function TForm1.Make: TForm1; begin Result := nil; end;'#13#10 +
    'end.';

function Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(cFormCode);
end;

function Names(AFrame: TAtlasOutlineFrame): string;
var
  mRow: TAtlasOutlineRow;
begin
  Result := '';
  for mRow in AFrame.Rows do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + AFrame.Nodes[mRow.Node].Name;
  end;
end;

function RowOf(AFrame: TAtlasOutlineFrame; const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(AFrame.Rows) do
  begin
    if AFrame.Nodes[AFrame.Rows[mIndex].Node].Name = AName then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function MenuItem(AMenu: TPopupMenu; const ACaption: string): TMenuItem;
var
  mItem: TMenuItem;
begin
  for mItem in AMenu.Items do
  begin
    if mItem.Caption = ACaption then
    begin
      Exit(mItem);
    end;
  end;
  Result := nil;
end;

{ TAtlasOutlineFrameTests }

procedure TAtlasOutlineFrameTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.Width := 400;
  FForm.Height := 600;
  FFrame := TAtlasOutlineFrame.Create(FForm);
  FFrame.Plans := OutlinePlans;
  FFrame.Parent := FForm;
  FFrame.Align := alClient;
  FFrame.SetNodes(Nodes);
end;

procedure TAtlasOutlineFrameTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FFrame := nil;
end;

procedure TAtlasOutlineFrameTests.ShowsRowsWithMarks;
begin
  Assert.AreEqual('interface,TForm1,Button1,Button1Click,FCount,Missing,Make', Names(FFrame));
  Assert.AreEqual(Integer(Length(FFrame.Rows)), FFrame.List.Count);
  Assert.AreEqual('◆ Button1', FFrame.RowText(RowOf(FFrame, 'Button1')));
  Assert.AreEqual('− Missing · ' + TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineUnimplemented),
    FFrame.RowText(RowOf(FFrame, 'Missing')));
  Assert.AreEqual('+ Make · class', FFrame.RowText(RowOf(FFrame, 'Make')));
  Assert.IsTrue(FFrame.List.Visible);
  Assert.IsFalse(FFrame.MessageLabel.Visible);
end;

procedure TAtlasOutlineFrameTests.PublishedMenuShowsFormFieldsAndHandlers;
var
  mItem: TMenuItem;
begin
  // Aus „alle“ heraus wählt der Klick genau diese Sichtbarkeit.
  mItem := MenuItem(FFrame.VisibilityMenu, 'published');
  Assert.IsNotNull(mItem);
  mItem.Click;
  Assert.AreEqual('interface,TForm1,Button1,Button1Click', Names(FFrame));
  Assert.IsTrue(mItem.Checked);
  Assert.IsFalse(MenuItem(FFrame.VisibilityMenu, 'private').Checked);
  // Art „Felder“ dazu: nur Button1.
  MenuItem(FFrame.KindMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineKindFields)).Click;
  Assert.AreEqual('interface,TForm1,Button1', Names(FFrame));
  // „Alle zeigen“ hebt den Filter auf.
  MenuItem(FFrame.VisibilityMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowAll)).Click;
  MenuItem(FFrame.KindMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineShowAll)).Click;
  Assert.IsTrue(FFrame.Filter.AllVisibilities);
  Assert.IsTrue(FFrame.Filter.AllCategories);
  // Suchtext.
  FFrame.Search.Text := 'Miss';
  Assert.AreEqual('interface,TForm1,Missing', Names(FFrame));
  FFrame.Search.Text := '';
end;

procedure TAtlasOutlineFrameTests.CollapsesAndKeepsStateOverRefresh;
begin
  FFrame.ToggleRow(RowOf(FFrame, 'TForm1'));
  Assert.AreEqual('interface,TForm1', Names(FFrame));
  // Neue Gliederung (nach dem Tippen): zugeklappt bleibt zugeklappt.
  FFrame.SetNodes(Nodes);
  Assert.AreEqual('interface,TForm1', Names(FFrame));
  // Mit Suchtext ist alles offen.
  FFrame.Search.Text := 'Make';
  Assert.AreEqual('interface,TForm1,Make', Names(FFrame));
  FFrame.Search.Text := '';
  FFrame.ToggleRow(RowOf(FFrame, 'TForm1'));
  Assert.AreEqual(7, Integer(Length(FFrame.Rows)));
end;

procedure TAtlasOutlineFrameTests.HighlightsEntryAtCursorWithoutOpening;
var
  mOpened: Integer;
begin
  mOpened := 0;
  FFrame.OnOpen :=
    procedure(ANode: Integer; AImplementation: Boolean)
    begin
      Inc(mOpened);
    end;
  FFrame.ToggleRow(RowOf(FFrame, 'TForm1'));
  // Cursor im Rumpf von Button1Click (Zeile 14): Deklaration gewählt, Eltern aufgeklappt.
  Assert.IsTrue(FFrame.HighlightAt(14, 0));
  Assert.AreEqual('Button1Click', FFrame.Nodes[FFrame.SelectedNode].Name);
  Assert.AreEqual(0, mOpened, 'Hervorheben springt nicht');
  // Ausgefiltert: der nächste gezeigte Elternknoten.
  FFrame.SetCategories([TAtlasOutlineCategory.Field]);
  Assert.IsTrue(FFrame.HighlightAt(8, 14));
  Assert.AreEqual('TForm1', FFrame.Nodes[FFrame.SelectedNode].Name);
  FFrame.SetCategories([]);
end;

procedure TAtlasOutlineFrameTests.OpensDeclarationAndImplementation;
var
  mNode: Integer;
  mImplementation_: Boolean;
begin
  mNode := -1;
  mImplementation_ := False;
  FFrame.OnOpen :=
    procedure(ANode: Integer; AImplementation: Boolean)
    begin
      mNode := ANode;
      mImplementation_ := AImplementation;
    end;
  FFrame.SelectRow(RowOf(FFrame, 'Make'));
  FFrame.OpenSelected(False);
  Assert.AreEqual('Make', FFrame.Nodes[mNode].Name);
  Assert.IsFalse(mImplementation_);
  FFrame.OpenSelected(True);
  Assert.IsTrue(mImplementation_);
  Assert.IsTrue(FFrame.Nodes[mNode].Body >= 0, 'Make hat einen Rumpf');
  // Kontextmenü: „Zur Implementierung“ nur mit Rumpf.
  FFrame.SelectRow(RowOf(FFrame, 'Missing'));
  FFrame.ListMenu.OnPopup(FFrame.ListMenu);
  Assert.IsFalse(MenuItem(FFrame.ListMenu,
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineGoToImplementation)).Enabled);
end;

procedure TAtlasOutlineFrameTests.OffersMissingBodies;
var
  mRequest: TAtlasOutlineBodyRequest;
  mBody, mAll: TMenuItem;
begin
  mRequest := Default(TAtlasOutlineBodyRequest);
  FFrame.OnCreateBodies :=
    procedure(ARequest: TAtlasOutlineBodyRequest)
    begin
      mRequest := ARequest;
    end;
  mBody := MenuItem(FFrame.ListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineCreateBody));
  // Ohne CanCreateBodies: keine Einträge, kein Knopf.
  FFrame.SelectRow(RowOf(FFrame, 'Missing'));
  FFrame.ListMenu.OnPopup(FFrame.ListMenu);
  Assert.IsFalse(mBody.Visible);
  FFrame.CursorAt(8, 6);
  Assert.IsFalse(FFrame.BodiesButton.Visible);
  FFrame.CanCreateBodies := True;
  FFrame.ListMenu.OnPopup(FFrame.ListMenu);
  Assert.IsTrue(mBody.Visible, 'Missing hat keinen Rumpf');
  mBody.Click;
  Assert.AreEqual('Missing', FFrame.Nodes[mRequest.Nodes[0]].Name);
  Assert.AreEqual(8, mRequest.StartLine);
  // Nur ein Rumpf fehlt: kein zweiter Eintrag für alle.
  mAll := FFrame.ListMenu.Items[3];
  Assert.IsFalse(mAll.Visible);
  // Mit Rumpf: nichts anzulegen.
  FFrame.SelectRow(RowOf(FFrame, 'Make'));
  FFrame.ListMenu.OnPopup(FFrame.ListMenu);
  Assert.IsFalse(mBody.Visible);
  // Knopf unter der Liste für den Typ am Cursor.
  FFrame.CursorAt(10, 6);
  Assert.IsTrue(FFrame.BodiesButton.Visible);
  Assert.AreEqual(TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllMissing, [1]),
    FFrame.BodiesButton.Caption);
  FFrame.CursorAt(0, 0);
  Assert.IsFalse(FFrame.BodiesButton.Visible);
end;

procedure TAtlasOutlineFrameTests.SortButtonAndMessage;
var
  mSorted: TAtlasOutlineSort;
  mFollow: Boolean;
begin
  mSorted := TAtlasOutlineSort.Source;
  mFollow := True;
  FFrame.OnSortChanged :=
    procedure(AValue: TAtlasOutlineSort)
    begin
      mSorted := AValue;
    end;
  FFrame.OnFollowChanged :=
    procedure(AValue: Boolean)
    begin
      mFollow := AValue;
    end;
  FFrame.Sort := TAtlasOutlineSort.Alphabetical;
  Assert.AreEqual('interface,TForm1,Button1,Button1Click,FCount,Make,Missing', Names(FFrame));
  MenuItem(FFrame.ListMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineFollowCursor)).Click;
  Assert.IsFalse(mFollow);
  Assert.IsFalse(FFrame.FollowCursor);
  Assert.AreEqual(Ord(TAtlasOutlineSort.Source), Ord(mSorted));
  // Ordnung über das Menü des Knopfs (#2580).
  MenuItem(FFrame.SortMenu, TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineSortCalls)).Click;
  Assert.AreEqual(Ord(TAtlasOutlineSort.Calls), Ord(mSorted));
  Assert.AreEqual(Ord(TAtlasOutlineSort.Calls), Ord(FFrame.Sort));
  FFrame.SetMessage('Keine Gliederung');
  Assert.AreEqual(0, Integer(Length(FFrame.Rows)));
  Assert.IsTrue(FFrame.MessageLabel.Visible);
  Assert.AreEqual('Keine Gliederung', FFrame.MessageLabel.Caption);
end;

procedure TAtlasOutlineFrameTests.CallOrderWithReferences;
var
  mCalls: TAtlasOutlineCalls;
  mText: string;
  mIndex: Integer;
begin
  SetLength(mCalls, 2);
  mCalls[0].Owner := 'TForm1';
  mCalls[0].Name := 'Button1Click';
  mCalls[0].Callees := TArray<string>.Create('Missing');
  mCalls[1].Owner := 'TForm1';
  mCalls[1].Name := 'Make';
  mCalls[1].Callees := TArray<string>.Create('Missing');
  FFrame.SetCalls(mCalls);
  FFrame.Sort := TAtlasOutlineSort.Calls;
  mText := '';
  for mIndex := 0 to High(FFrame.Rows) do
  begin
    mText := mText + StringOfChar(' ', FFrame.Rows[mIndex].Depth) + FFrame.RowText(mIndex) + '|';
  end;
  // Missing hat keinen Rumpf: „nicht implementiert“ (#2577).
  Assert.Contains(mText, 'Button1Click|   − Missing · ' +
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineUnimplemented) + '|  + Make · class|   ' +
    TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineReferenceAbove, ['Missing']) + '|  ' +
    TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineDataGroup) + '|', False);
  // Der Verweis steht für den Eintrag, auf den er zeigt; die Kopfzeile „Daten“ für kein Element.
  mIndex := 0;
  while FFrame.Rows[mIndex].Kind <> TAtlasOutlineRowKind.Reference do
  begin
    Inc(mIndex);
  end;
  FFrame.SelectRow(mIndex);
  Assert.AreEqual('Missing', FFrame.Nodes[FFrame.SelectedNode].Name);
  FFrame.SelectRow(mIndex + 1);
  Assert.AreEqual(-1, FFrame.SelectedNode);
end;

procedure TAtlasOutlineFrameTests.InheritedRowsAndOpen;
const
  cAnswer = '{"found": true, "missing": "", "ancestors": [{"name": "TForm", "unit": "Vcl.Forms",' +
    ' "uri": "file:///C:/RTL/Vcl.Forms.pas", "depth": 1, "library": false, "members": [{"name": "Loaded",' +
    ' "kind": "method", "visibility": "protected", "signature": "procedure Loaded; virtual; abstract;",' +
    ' "uri": "file:///C:/RTL/Vcl.Forms.pas", "line": 12, "character": 14, "abstract": true,' +
    ' "overridden": false}]}]}';
var
  mItem: TAtlasOutlineInherited;
  mText, mFile: string;
  mIndex, mLine: Integer;
begin
  Assert.IsTrue(FFrame.Plans.Inheritance.FromJson('TForm1', cAnswer, mItem));
  FFrame.SetInherited([mItem]);
  // Ohne Schalter keine geerbten Zeilen.
  for mIndex := 0 to High(FFrame.Rows) do
  begin
    Assert.AreNotEqual(Ord(TAtlasOutlineRowKind.Extra), Ord(FFrame.Rows[mIndex].Kind));
  end;
  FFrame.ShowInherited := True;
  mText := '';
  mLine := -1;
  for mIndex := 0 to High(FFrame.Rows) do
  begin
    mText := mText + FFrame.RowText(mIndex) + '|';
    if FFrame.Rows[mIndex].Kind = TAtlasOutlineRowKind.Extra then
    begin
      mLine := mIndex;
    end;
  end;
  Assert.Contains(mText, TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineInheritedFrom, ['TForm']) +
    ' · Vcl.Forms|# Loaded · ' + TAtlasOutlineWindowStrings.Text(TAtlasOutlineWindowTextId.OutlineInheritedOpen),
    False);
  // Klick auf das geerbte Mitglied öffnet seine Deklaration im Vorfahr, kein Knoten der Unit.
  mFile := '';
  FFrame.OnOpenLocation :=
    procedure(AUri: string; ALine, ACharacter: Integer)
    begin
      mFile := AUri + ':' + IntToStr(ALine);
    end;
  FFrame.SelectRow(mLine);
  Assert.AreEqual(-1, FFrame.SelectedNode);
  FFrame.OpenSelected(False);
  Assert.AreEqual('file:///C:/RTL/Vcl.Forms.pas:12', mFile);
  FFrame.OnOpenLocation := nil;
end;

procedure TAtlasOutlineFrameTests.ShowsConditionUnlessSwitchedOff;
var
  mList: TAtlasOutlineNodes;
  mIndex: Integer;
begin
  // #845: Bedingung des aktiven Zweigs hinter dem Eintrag, abschaltbar.
  mList := FFrame.Nodes;
  for mIndex := 0 to High(mList) do
  begin
    if mList[mIndex].Name = 'Make' then
    begin
      mList[mIndex].Condition := 'CPUX64';
    end;
  end;
  FFrame.SetNodes(mList);
  Assert.AreEqual('+ Make · class · CPUX64', FFrame.RowText(RowOf(FFrame, 'Make')));
  FFrame.ShowConditions := False;
  Assert.AreEqual('+ Make · class', FFrame.RowText(RowOf(FFrame, 'Make')));
end;

procedure TAtlasOutlineFrameTests.ListKeepsRowsOnErase;
begin
  // Unter dem Thema der IDE blitzte die Liste beim Klick und nach der Auswahl leer auf.
  Assert.IsTrue(FFrame.List is TAtlasListBox);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutlineFrameTests);

end.
