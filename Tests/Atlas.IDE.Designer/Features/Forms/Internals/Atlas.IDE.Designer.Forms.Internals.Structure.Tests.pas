unit Atlas.IDE.Designer.Forms.Internals.Structure.Tests;

// Tests für das Fenster „Atlas-Struktur“ (#609): Art nach Klasse und
// Vorfahren, Baum der Steuerelemente, Gruppen nach Klasse und nach Art,
// Verknüpfungen und Befunde auf einer Fixture-DFM, Filter, freie Stelle am
// unteren Rand, Schritte zum Ausblenden der Symbole auf der Formularfläche,
// Abgleich alter und neuer Zeilen für den Baum (TAtlasStructurePatch).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasStructureTests = class
  public
    [Test]
    procedure Kinds;
    [Test]
    procedure ControlTree;
    [Test]
    procedure GroupsByClass;
    [Test]
    procedure GroupsByKind;
    [Test]
    procedure LinksOfPopupMenu;
    [Test]
    procedure Findings;
    [Test]
    procedure Filter;
    [Test]
    procedure FreePositionBottomEdge;
    [Test]
    procedure FreePositionNextToOthers;
    [Test]
    procedure FreePositionFull;
    [Test]
    procedure SignatureFollowsChanges;
    [Test]
    procedure QualifiedNameForFrames;
    [Test]
    procedure OccupiedOnlyNonVisual;
    [Test]
    procedure DesignInfoRoundTrip;
    [Test]
    procedure HideWaitsForSettledDesigner;
    [Test]
    procedure HideExecutesOnlyWhenEnabled;
    [Test]
    procedure HideKeepsUserChoice;
    [Test]
    procedure HideNothingWhenReached;
    [Test]
    procedure PatchReplacesMiddleOnly;
    [Test]
    procedure PatchAppendsChild;
    [Test]
    procedure PatchInsertsBeforeSuffixSibling;
    [Test]
    procedure PatchMovesChildrenOfReplacedParent;
    [Test]
    procedure PatchKeepsIdenticalRows;
    [Test]
    procedure PatchRebuildsWhenMostlyNew;
    [Test]
    procedure PatchSeesKindAndLevel;
    [Test]
    procedure PatchHandlesTwoPlaces;
    [Test]
    procedure PatchMovesRowOutOfOrder;
    /// <summary>Zeilen mit Kindern aus den Ebenen: Der Baum muss nicht je Knoten gefragt werden.</summary>
    [Test]
    procedure RowsWithChildrenFromLevels;
    /// <summary>Zeile einer Komponente nach Namen; Verknüpfungen mit demselben Namen zählen nicht.</summary>
    [Test]
    procedure IndexOfNameSkipsLinks;
    [Test]
    [Category('Benchmark')]
    procedure ManyComponentsStayFast;
    [Test]
    [Category('Benchmark')]
    procedure PatchOfManyComponentsStaysSmall;
    [Test]
    procedure BuildsTreeForHosting;
    [Test]
    procedure HidesAndModelsForHosting;
    /// <summary>Der Dienst für das Hosting liefert Zeilen mit Kindern und Zeilen nach Namen wie TAtlasStructure.
    /// </summary>
    [Test]
    procedure FindsRowsForHosting;
  end;

implementation

uses
  System.Types,
  System.SysUtils,
  System.Diagnostics,
  Atlas.IDE.Designer.Forms.Internals.FormModel,
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.Tests.RecordText,
  Atlas.IDE.Designer.Forms.Internals.Structure,
  Atlas.IDE.Designer.Forms.Contract.Structure;

/// <summary>Prüfling als IAtlasStructureHide.</summary>
function StructureHideLogic: IAtlasStructureHide;
begin
  Result := TAtlasStructureHide.Create;
end;

/// <summary>Prüfling als IAtlasStructure.</summary>
function StructureLogic: IAtlasStructure;
begin
  Result := TAtlasStructure.Create;
end;

/// <summary>Prüfling als IAtlasStructureModel.</summary>
function StructureModelLogic: IAtlasStructureModel;
begin
  Result := TAtlasStructureModel.Create;
end;

/// <summary>Prüfling als IAtlasFormModel.</summary>
function FormModelLogic: IAtlasFormModel;
begin
  Result := TAtlasFormModel.Create;
end;

const
  cFixture =
    'object MainForm: TMainForm' + #13#10 +
    '  PopupMenu = PopupMenu1' + #13#10 +
    '  object CenterPanel: TPanel' + #13#10 +
    '    Width = 400' + #13#10 +
    '  end' + #13#10 +
    '  object ToolbarPanel: TPanel' + #13#10 +
    '    Width = 400' + #13#10 +
    '    object SchemaPanel: TPanel' + #13#10 +
    '      Width = 200' + #13#10 +
    '      object SchemaCombo: TComboBox' + #13#10 +
    '        Width = 120' + #13#10 +
    '        PopupMenu = PopupMenu2' + #13#10 +
    '      end' + #13#10 +
    '      object SchemaLabel: TLabel' + #13#10 +
    '        Width = 40' + #13#10 +
    '        PopupMenu = PopupMenu2' + #13#10 +
    '      end' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    '  object PopupMenu1: TPopupMenu' + #13#10 +
    '  end' + #13#10 +
    '  object PopupMenu2: TPopupMenu' + #13#10 +
    '    Images = ImageList1' + #13#10 +
    '  end' + #13#10 +
    '  object PopupMenu3: TPopupMenu' + #13#10 +
    '  end' + #13#10 +
    '  object ImageList1: TImageList' + #13#10 +
    '  end' + #13#10 +
    '  object SQLConnection1: TSQLConnection' + #13#10 +
    '  end' + #13#10 +
    '  object KKKKKK: TSQLQuery' + #13#10 +
    '    SQLConnection = SQLConnection1' + #13#10 +
    '  end' + #13#10 +
    '  object SQLQuery1: TSQLQuery' + #13#10 +
    '  end' + #13#10 +
    '  object dsKKKKKK: TDataSource' + #13#10 +
    '    DataSet = KKKKKK' + #13#10 +
    '  end' + #13#10 +
    'end';

/// <summary>Komponenten der Fixture: Steuerelemente haben Width, Verweise sind Werte mit dem Namen einer
/// Komponente, Vorfahren wie die IDE sie liefert. Leere Verweise stehen nicht in der DFM; wie in der IDE
/// bekommt SQLQuery1 ein leeres SQLConnection.</summary>
function FixtureItems: TArray<TAtlasStructureItem>;
var
  mObjects: TArray<TAtlasFormObject>;
  mObject: TAtlasFormObject;
  mValue: TAtlasFormValue;
  mItem: TAtlasStructureItem;
  mDummy: string;
begin
  Result := nil;
  mObjects := FormModelLogic.Parse(cFixture);
  for mObject in mObjects do
  begin
    mItem := Default(TAtlasStructureItem);
    mItem.Name := mObject.Name;
    mItem.ClassChain := [mObject.TypeName];
    if mObject.TypeName = 'TSQLQuery' then
    begin
      mItem.ClassChain := mItem.ClassChain + ['TCustomSQLDataSet', 'TDataSet'];
    end
    else if mObject.TypeName = 'TSQLConnection' then
    begin
      mItem.ClassChain := mItem.ClassChain + ['TCustomConnection'];
    end;
    mItem.IsControl := (mObject.Depth = 0) or mObject.ValueOf('Width', mDummy);
    mItem.Parent := mObject.OwnerName;
    for mValue in mObject.Values do
    begin
      if FormModelLogic.IndexOf(mObjects, mValue.Value) >= 0 then
      begin
        mItem.Refs := mItem.Refs + [TAtlasStructureRef.Create(mValue.Path, mValue.Value)];
      end;
    end;
    if mItem.Name = 'SQLQuery1' then
    begin
      mItem.Refs := [TAtlasStructureRef.Create('SQLConnection', ''), TAtlasStructureRef.Create('Tag', '')];
    end;
    Result := Result + [mItem];
  end;
end;

function NodeOf(const ANodes: TArray<TAtlasStructureNode>; const AKey: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ANodes) do
  begin
    if ANodes[mIndex].Key = AKey then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function Fixture(AByKind: Boolean; const AFilter: string): TArray<TAtlasStructureNode>; overload;
begin
  Result := StructureLogic.Nodes(FixtureItems, 'MainForm', AByKind, AFilter);
end;

function Fixture(AByKind: Boolean): TArray<TAtlasStructureNode>; overload;
begin
  Result := Fixture(AByKind, '');
end;

/// <summary>Zeilen aus „Schlüssel+Ebene“, durch Leerzeichen getrennt: 'A0 B1 C1'. Ein Präfix „g:“ macht die
/// Zeile zur Gruppe.</summary>
function Rows(const ASpec: string): TArray<TAtlasStructureNode>;
var
  mPart, mText: string;
  mNode: TAtlasStructureNode;
begin
  Result := nil;
  for mPart in ASpec.Split([' '], TStringSplitOptions.ExcludeEmpty) do
  begin
    mNode := Default(TAtlasStructureNode);
    mText := mPart;
    mNode.Kind := TAtlasStructureNodeKind.Control;
    if mText.StartsWith('g:') then
    begin
      mNode.Kind := TAtlasStructureNodeKind.Group;
      mText := mText.Substring(2);
    end;
    mNode.Key := mText.Substring(0, mText.Length - 1);
    mNode.Level := StrToInt(mText.Substring(mText.Length - 1));
    mNode.Name := mNode.Key;
    Result := Result + [mNode];
  end;
end;

{ TAtlasStructureTests }

procedure TAtlasStructureTests.Kinds;
begin
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Data,
    TAtlasStructure.KindOf(['TMyQuery', 'TFDCustomQuery', 'TFDDataSet', 'TDataSet']), 'über den Vorfahren');
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Data,
    TAtlasStructure.KindOf(['TFDConnection']), 'Verbindung');
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Actions,
    TAtlasStructure.KindOf(['TActionList', 'TCustomActionList']));
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Actions,
    TAtlasStructure.KindOf(['TPopupMenu', 'TMenu']), 'Menü');
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Dialogs,
    TAtlasStructure.KindOf(['TSaveDialog', 'TOpenDialog', 'TCommonDialog']));
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Images,
    TAtlasStructure.KindOf(['TVirtualImageList', 'TCustomImageList']));
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Other, TAtlasStructure.KindOf(['TTimer', 'TComponent']));
  Assert.AreEqual('dialogs', TAtlasStructure.KindKey(TAtlasStructureKind.Dialogs));
end;

procedure TAtlasStructureTests.ControlTree;
var
  mNodes: TArray<TAtlasStructureNode>;
begin
  mNodes := Fixture(False);
  Assert.AreEqual<TAtlasStructureNodeKind>(TAtlasStructureNodeKind.Controls, mNodes[0].Kind);
  Assert.AreEqual(5, mNodes[0].Count, 'ohne das Formular');
  Assert.AreEqual('MainForm', mNodes[1].Name);
  Assert.AreEqual(1, mNodes[1].Level);
  Assert.AreEqual('CenterPanel', mNodes[2].Name);
  Assert.AreEqual(2, mNodes[2].Level);
  Assert.AreEqual('ToolbarPanel', mNodes[3].Name);
  Assert.AreEqual('SchemaPanel', mNodes[4].Name);
  Assert.AreEqual(3, mNodes[4].Level);
  Assert.AreEqual('SchemaCombo', mNodes[5].Name);
  Assert.AreEqual(4, mNodes[5].Level);
  Assert.AreEqual('TComboBox', mNodes[5].ClassName);
  Assert.AreEqual('SchemaLabel', mNodes[6].Name);
  Assert.AreEqual<TAtlasStructureNodeKind>(TAtlasStructureNodeKind.NonVisual, mNodes[7].Kind);
  Assert.AreEqual(8, mNodes[7].Count);
end;

procedure TAtlasStructureTests.GroupsByClass;
var
  mNodes: TArray<TAtlasStructureNode>;
  mPopup, mQuery: Integer;
begin
  mNodes := Fixture(False);
  mPopup := NodeOf(mNodes, 'class:tpopupmenu');
  mQuery := NodeOf(mNodes, 'class:tsqlquery');
  Assert.IsTrue(NodeOf(mNodes, 'class:tdatasource') < NodeOf(mNodes, 'class:timagelist'), 'nach Klassennamen');
  Assert.IsTrue(mPopup < NodeOf(mNodes, 'class:tsqlconnection'));
  Assert.AreEqual<TAtlasStructureNodeKind>(TAtlasStructureNodeKind.Group, mNodes[mPopup].Kind);
  Assert.AreEqual('TPopupMenu', mNodes[mPopup].ClassName);
  Assert.AreEqual(3, mNodes[mPopup].Count);
  Assert.AreEqual(2, mNodes[mQuery].Count);
  Assert.AreEqual('PopupMenu1', mNodes[mPopup + 1].Name, 'in der Gruppe nach Namen');
  Assert.AreEqual(2, mNodes[mPopup + 1].Level);
  Assert.AreEqual('KKKKKK', mNodes[mQuery + 1].Name);
end;

procedure TAtlasStructureTests.GroupsByKind;
var
  mNodes: TArray<TAtlasStructureNode>;
  mData: Integer;
begin
  mNodes := Fixture(True);
  mData := NodeOf(mNodes, 'kind:data');
  Assert.IsTrue(mData < NodeOf(mNodes, 'kind:actions'), 'Daten vor Aktionen');
  Assert.IsTrue(NodeOf(mNodes, 'kind:actions') < NodeOf(mNodes, 'kind:images'));
  Assert.AreEqual(4, mNodes[mData].Count, 'Verbindung, zwei Abfragen, DataSource');
  Assert.AreEqual<TAtlasStructureKind>(TAtlasStructureKind.Data, mNodes[mData].StructureKind);
  Assert.AreEqual(-1, NodeOf(mNodes, 'class:tsqlquery'));
end;

procedure TAtlasStructureTests.LinksOfPopupMenu;
var
  mLinks: TArray<TAtlasStructureNode>;
begin
  mLinks := TAtlasStructure.Links(FixtureItems, 'PopupMenu2', 3);
  Assert.AreEqual(3, Integer(Length(mLinks)));
  Assert.IsFalse(mLinks[0].Incoming, 'eigene Verweise zuerst');
  Assert.AreEqual('Images', mLinks[0].Prop);
  Assert.AreEqual('ImageList1', mLinks[0].Name);
  Assert.AreEqual('TImageList', mLinks[0].ClassName);
  Assert.IsTrue(mLinks[1].Incoming);
  Assert.AreEqual('PopupMenu', mLinks[1].Prop);
  Assert.AreEqual('SchemaCombo', mLinks[1].Name);
  Assert.AreEqual('SchemaLabel', mLinks[2].Name);
  Assert.AreEqual(3, mLinks[2].Level);
  Assert.AreEqual<TAtlasStructureNodeKind>(TAtlasStructureNodeKind.Link, mLinks[2].Kind);
  Assert.AreNotEqual(mLinks[1].Key, mLinks[2].Key);
end;

procedure TAtlasStructureTests.Findings;
var
  mItems: TArray<TAtlasStructureItem>;
  mLinks: TArray<TAtlasStructureNode>;
begin
  mItems := FixtureItems;
  mLinks := TAtlasStructure.Links(mItems, 'SQLQuery1', 3);
  Assert.AreEqual(1, Integer(Length(mLinks)), 'leeres Tag ist kein Pflichtverweis');
  Assert.AreEqual('SQLConnection', mLinks[0].Prop);
  Assert.AreEqual('', mLinks[0].Name);
  Assert.AreEqual<TAtlasStructureFinding>(TAtlasStructureFinding.Empty, mLinks[0].Finding);
  Assert.AreEqual<TAtlasStructureFinding>(TAtlasStructureFinding.Unused,
    TAtlasStructure.FindingOf(mItems, 'PopupMenu3'));
  Assert.AreEqual<TAtlasStructureFinding>(TAtlasStructureFinding.Unused, TAtlasStructure.FindingOf(mItems, 'dsKKKKKK'));
  Assert.AreEqual<TAtlasStructureFinding>(TAtlasStructureFinding.None, TAtlasStructure.FindingOf(mItems, 'PopupMenu1'),
    'vom Formular verwendet');
  Assert.AreEqual<TAtlasStructureFinding>(TAtlasStructureFinding.None,
    TAtlasStructure.FindingOf(mItems, 'SQLConnection1'),
    'Verbindungen ohne Befund');
  Assert.AreEqual<TAtlasStructureFinding>(TAtlasStructureFinding.Unused,
    Fixture(False)[NodeOf(Fixture(False), 'item:popupmenu3')].Finding);
end;

procedure TAtlasStructureTests.Filter;
var
  mNodes: TArray<TAtlasStructureNode>;
begin
  mNodes := Fixture(False, ' SQL ');
  Assert.AreEqual(0, mNodes[0].Count, 'kein Steuerelement');
  Assert.AreEqual(3, mNodes[1].Count, 'Name oder Klasse: SQLConnection1, KKKKKK, SQLQuery1');
  mNodes := Fixture(False, 'combo');
  Assert.AreEqual(1, mNodes[0].Count);
  Assert.AreEqual('SchemaCombo', mNodes[1].Name);
  Assert.AreEqual(1, mNodes[1].Level, 'ohne Baum');
  Assert.AreEqual(0, mNodes[2].Count);
end;

procedure TAtlasStructureTests.FreePositionBottomEdge;
var
  mPoint: TPoint;
begin
  mPoint := StructureLogic.FreePosition(nil, TSize.Create(400, 300));
  Assert.AreEqual(8, mPoint.X);
  Assert.AreEqual(300 - 28 - 8, mPoint.Y);
end;

procedure TAtlasStructureTests.FreePositionNextToOthers;
var
  mPoint: TPoint;
begin
  mPoint := StructureLogic.FreePosition([Point(8, 264), Point(44, 264), Point(80, 264), Point(200, 120)],
    TSize.Create(400, 300));
  Assert.AreEqual(116, mPoint.X, 'nächste freie Stelle rechts daneben');
  Assert.AreEqual(264, mPoint.Y);
end;

procedure TAtlasStructureTests.FreePositionFull;
var
  mPoint: TPoint;
begin
  // Untere Reihe voll (Platz für zwei Symbole): eine Reihe darüber.
  mPoint := StructureLogic.FreePosition([Point(8, 64), Point(44, 64)], TSize.Create(90, 100));
  Assert.AreEqual(8, mPoint.X);
  Assert.AreEqual(64 - 36, mPoint.Y);
  // Kein Platz: links oben.
  mPoint := StructureLogic.FreePosition(nil, TSize.Create(20, 20));
  Assert.AreEqual(8, mPoint.X);
  Assert.AreEqual(8, mPoint.Y);
end;

procedure TAtlasStructureTests.SignatureFollowsChanges;
var
  mItems: TArray<TAtlasStructureItem>;
  mBefore: string;
begin
  mItems := FixtureItems;
  mBefore := StructureModelLogic.Signature(mItems, 'Form1');
  Assert.AreEqual(mBefore, StructureModelLogic.Signature(FixtureItems, 'Form1'));
  Assert.AreNotEqual(mBefore, StructureModelLogic.Signature(mItems, 'Form2'));
  mItems[High(mItems)].Refs := mItems[High(mItems)].Refs + [TAtlasStructureRef.Create('Images', 'ImageList9')];
  Assert.AreNotEqual(mBefore, StructureModelLogic.Signature(mItems, 'Form1'));
  Assert.IsTrue(mBefore.StartsWith('Form1|'));
end;

procedure TAtlasStructureTests.QualifiedNameForFrames;
begin
  Assert.AreEqual('Frame1.Button1', StructureModelLogic.QualifiedName('Button1', 'Frame1', True));
  Assert.AreEqual('Button1', StructureModelLogic.QualifiedName('Button1', '', True));
  Assert.AreEqual('Button1', StructureModelLogic.QualifiedName('Button1', 'Form1', False));
end;

procedure TAtlasStructureTests.OccupiedOnlyNonVisual;
var
  mItems: TArray<TAtlasStructureItem>;
  mItem: TAtlasStructureItem;
  mCount: Integer;
begin
  mItems := FixtureItems;
  mCount := 0;
  for mItem in mItems do
  begin
    if not mItem.IsControl then
    begin
      Inc(mCount);
    end;
  end;
  Assert.AreEqual(mCount, Integer(Length(StructureModelLogic.Occupied(mItems))));
  Assert.AreEqual(0, Integer(Length(StructureModelLogic.Occupied(nil))));
end;

procedure TAtlasStructureTests.DesignInfoRoundTrip;
var
  mPoint: TPoint;
begin
  mPoint := StructureModelLogic.PositionOf(StructureModelLogic.DesignInfoOf(Point(120, 48)));
  Assert.AreEqual(120, mPoint.X);
  Assert.AreEqual(48, mPoint.Y);
  // Links oder oberhalb des Formulars: negative Werte bleiben erhalten.
  mPoint := StructureModelLogic.PositionOf(StructureModelLogic.DesignInfoOf(Point(-16, -3)));
  Assert.AreEqual(-16, mPoint.X);
  Assert.AreEqual(-3, mPoint.Y);
  Assert.AreEqual($00300078, StructureModelLogic.DesignInfoOf(Point(120, 48)));
end;

function HideState(AWanted, AHid, ASettled, AChecked, AEnabled: Boolean): TAtlasStructureHideState;
begin
  Result := Default(TAtlasStructureHideState);
  Result.Wanted := AWanted;
  Result.Hid := AHid;
  Result.Settled := ASettled;
  Result.Checked := AChecked;
  Result.Enabled := AEnabled;
end;

procedure TAtlasStructureTests.HideWaitsForSettledDesigner;
begin
  // Kein fertiges visuelles Formular (Datenmodul, Formularwechsel, Bauen): die Umgebungsoption nicht umschalten.
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Wait,
    StructureHideLogic.Step(HideState(True, False, False, False, True)));
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Wait,
    StructureHideLogic.Step(HideState(False, True, False, True, True)));
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Execute,
    StructureHideLogic.Step(HideState(True, False, True, False, True)));
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Execute,
    StructureHideLogic.Step(HideState(False, True, True, True, True)));
end;

procedure TAtlasStructureTests.HideExecutesOnlyWhenEnabled;
begin
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Wait,
    StructureHideLogic.Step(HideState(True, False, True, False, False)));
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Wait,
    StructureHideLogic.Step(HideState(False, True, True, True, False)));
end;

procedure TAtlasStructureTests.HideKeepsUserChoice;
begin
  // Vom Benutzer schon ausgeblendet: nichts tun (und später nichts zurückstellen).
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.None,
    StructureHideLogic.Step(HideState(True, False, True, True, True)));
  // Vom Benutzer selbst wieder eingeblendet: eigenes Ausblenden vergessen, nicht erneut umschalten.
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Forget,
    StructureHideLogic.Step(HideState(False, True, True, False, True)));
end;

procedure TAtlasStructureTests.HideNothingWhenReached;
begin
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.None,
    StructureHideLogic.Step(HideState(False, False, False, False, False)));
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.None,
    StructureHideLogic.Step(HideState(True, True, False, True, False)));
end;

procedure TAtlasStructureTests.PatchReplacesMiddleOnly;
var
  mPatch: TAtlasStructurePatch;
begin
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C1 D1 E0'), Rows('A0 B1 X1 D1 E0'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,-1,3,4', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('2', TRecordText.Ints(mPatch.Deletes), 'C wird gelöscht');
  Assert.AreEqual('-1,0,0,0,-1', TRecordText.Ints(mPatch.Parents));
  Assert.AreEqual(3, mPatch.Before[2], 'X vor D einfügen');
end;

procedure TAtlasStructureTests.RowsWithChildrenFromLevels;
begin
  Assert.AreEqual('0,1,5', TRecordText.Ints(StructureLogic.RowsWithChildren(Rows('A0 B1 C2 D1 E0 F0 G1'))));
  Assert.AreEqual('', TRecordText.Ints(StructureLogic.RowsWithChildren(Rows('A0 B0'))), 'keine Kinder');
  Assert.AreEqual('', TRecordText.Ints(StructureLogic.RowsWithChildren(nil)), 'leer');
end;

procedure TAtlasStructureTests.IndexOfNameSkipsLinks;
var
  mRows: TArray<TAtlasStructureNode>;
begin
  mRows := Rows('A0 B1 C2 B0');
  mRows[1].Kind := TAtlasStructureNodeKind.Link;
  Assert.AreEqual(3, StructureLogic.IndexOfName(mRows, 'b'), 'B als Verknüpfung zählt nicht');
  Assert.AreEqual(2, StructureLogic.IndexOfName(mRows, 'C'));
  Assert.AreEqual(-1, StructureLogic.IndexOfName(mRows, 'X'));
  Assert.AreEqual(-1, StructureLogic.IndexOfName(nil, 'A'));
  mRows := nil;
end;

procedure TAtlasStructureTests.PatchAppendsChild;
var
  mPatch: TAtlasStructurePatch;
begin
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C0'), Rows('A0 B1 X1 C0'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,-1,2', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('', TRecordText.Ints(mPatch.Deletes));
  Assert.AreEqual(0, mPatch.Parents[2], 'X unter A');
  Assert.AreEqual(-1, mPatch.Before[2], 'X als letztes Kind von A');
end;

procedure TAtlasStructureTests.PatchInsertsBeforeSuffixSibling;
var
  mPatch: TAtlasStructurePatch;
begin
  // Zwei neue Geschwister hintereinander: beide vor C, das erste nicht vor dem zweiten (das gibt es noch nicht).
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C1 D1'), Rows('A0 B1 M1 N1 C1 D1'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,-1,-1,2,3', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('', TRecordText.Ints(mPatch.Deletes));
  Assert.AreEqual(4, mPatch.Before[2]);
  Assert.AreEqual(4, mPatch.Before[3]);
end;

procedure TAtlasStructureTests.PatchMovesChildrenOfReplacedParent;
var
  mPatch: TAtlasStructurePatch;
begin
  // P heißt jetzt Q: c und d gab es schon, aber unter P; sie verschwinden mit P und kommen unter Q neu.
  mPatch := StructureLogic.PatchOf(Rows('R0 a1 b1 e1 f1 A0 P1 c2 d2 B0'), Rows('R0 a1 b1 e1 f1 A0 Q1 c2 d2 B0'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,2,3,4,5,-1,-1,-1,9', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('6', TRecordText.Ints(mPatch.Deletes), 'nur P, c und d gehen mit');
  Assert.AreEqual(5, mPatch.Parents[6]);
  Assert.AreEqual(6, mPatch.Parents[7]);
  Assert.AreEqual(-1, mPatch.Before[6]);
  Assert.AreEqual(-1, mPatch.Before[7]);
end;

procedure TAtlasStructureTests.PatchHandlesTwoPlaces;
var
  mPatch: TAtlasStructurePatch;
begin
  // Ein Steuerelement oben weg und seine Verknüpfung unten weg: der Rest bleibt.
  mPatch := StructureLogic.PatchOf(Rows('S0 e1 x1 f1 g1 N0 p1 l2 k2 q1'), Rows('S0 e1 f1 g1 N0 p1 l2 q1'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,3,4,5,6,7,9', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('2,8', TRecordText.Ints(mPatch.Deletes));
end;

procedure TAtlasStructureTests.PatchMovesRowOutOfOrder;
var
  mPatch: TAtlasStructurePatch;
begin
  // D springt vor B: D wird gelöscht und vor B neu eingefügt, B und C bleiben.
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C1 D1'), Rows('A0 D1 B1 C1'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,-1,1,2', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('3', TRecordText.Ints(mPatch.Deletes));
  Assert.AreEqual(2, mPatch.Before[1]);
end;

procedure TAtlasStructureTests.PatchKeepsIdenticalRows;
var
  mPatch: TAtlasStructurePatch;
begin
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C1'), Rows('A0 B1 C1'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,2', TRecordText.Ints(mPatch.OldIndex));
  Assert.AreEqual('', TRecordText.Ints(mPatch.Deletes));
end;

procedure TAtlasStructureTests.PatchRebuildsWhenMostlyNew;
begin
  Assert.IsTrue(StructureLogic.PatchOf(nil, Rows('A0 B1')).Rebuild, 'vorher leer');
  Assert.IsTrue(StructureLogic.PatchOf(Rows('A0 B1'), nil).Rebuild, 'nachher leer');
  Assert.IsTrue(StructureLogic.PatchOf(Rows('A0 B1 C1 D0'), Rows('X0 Y1 Z1 D0')).Rebuild, 'fast alles neu');
end;

procedure TAtlasStructureTests.PatchSeesKindAndLevel;
var
  mPatch: TAtlasStructurePatch;
begin
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C1 D0 E0'), Rows('A0 B1 C2 D0 E0'));
  Assert.AreEqual(-1, mPatch.OldIndex[2], 'andere Ebene');
  mPatch := StructureLogic.PatchOf(Rows('A0 B1 C1 D0 E0'), Rows('A0 B1 g:C1 D0 E0'));
  Assert.AreEqual(-1, mPatch.OldIndex[2], 'andere Art');
  Assert.AreEqual('2', TRecordText.Ints(mPatch.Deletes));
end;

/// <summary>Großes Formular: 40 Panels mit je 60 Steuerelementen (jedes mit PopupMenu), dazu je 100 Abfragen,
/// DataSources und Popup-Menüs, die aufeinander verweisen.</summary>
function ManyItems: TArray<TAtlasStructureItem>;
const
  cPanels = 40;
  cPerPanel = 60;
  cNonVisual = 100;
var
  mPanel, mChild, mIndex, mCount: Integer;

  procedure Add(const AName, AClass, AParent: string; AIsControl: Boolean;
    const ARefs: TArray<TAtlasStructureRef>);
  begin
    Result[mCount] := Default(TAtlasStructureItem);
    Result[mCount].Name := AName;
    Result[mCount].ClassChain := TArray<string>.Create(AClass, 'TComponent');
    Result[mCount].IsControl := AIsControl;
    Result[mCount].Parent := AParent;
    Result[mCount].Refs := ARefs;
    Inc(mCount);
  end;

begin
  Result := nil;
  SetLength(Result, 1 + cPanels * (cPerPanel + 1) + 3 * cNonVisual);
  mCount := 0;
  Add('MainForm', 'TMainForm', '', True, nil);
  for mPanel := 1 to cPanels do
  begin
    Add(Format('Panel%d', [mPanel]), 'TPanel', 'MainForm', True, nil);
    for mChild := 1 to cPerPanel do
    begin
      Add(Format('Edit%d_%d', [mPanel, mChild]), 'TEdit', Format('Panel%d', [mPanel]), True,
        TArray<TAtlasStructureRef>.Create(TAtlasStructureRef.Create('PopupMenu',
        Format('PopupMenu%d', [mChild mod cNonVisual + 1]))));
    end;
  end;
  for mIndex := 1 to cNonVisual do
  begin
    Add(Format('Query%d', [mIndex]), 'TFDQuery', '', False,
      TArray<TAtlasStructureRef>.Create(TAtlasStructureRef.Create('Connection', '')));
    Add(Format('Source%d', [mIndex]), 'TDataSource', '', False,
      TArray<TAtlasStructureRef>.Create(TAtlasStructureRef.Create('DataSet', Format('Query%d', [mIndex]))));
    Add(Format('PopupMenu%d', [mIndex]), 'TPopupMenu', '', False, nil);
  end;
end;

procedure TAtlasStructureTests.ManyComponentsStayFast;
var
  mItems: TArray<TAtlasStructureItem>;
  mNodes: TArray<TAtlasStructureNode>;
  mWatch: TStopwatch;
begin
  mItems := ManyItems;
  mWatch := TStopwatch.StartNew;
  mNodes := StructureLogic.Nodes(mItems, 'MainForm', False, '');
  mWatch.Stop;
  Assert.AreEqual(40 * 61, mNodes[0].Count, 'alle Steuerelemente ohne das Formular');
  Assert.AreEqual(300, mNodes[40 * 61 + 2].Count, 'alle nichtvisuellen Komponenten');
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 150,
    Format('Zeilen für %d Komponenten in %d ms', [Length(mItems), mWatch.ElapsedMilliseconds]));
  mItems := nil;
  mNodes := nil;
end;

procedure TAtlasStructureTests.PatchOfManyComponentsStaysSmall;
var
  mItems: TArray<TAtlasStructureItem>;
  mOld, mNew: TArray<TAtlasStructureNode>;
  mPatch: TAtlasStructurePatch;
  mWatch: TStopwatch;
begin
  mItems := ManyItems;
  mOld := StructureLogic.Nodes(mItems, 'MainForm', False, '');
  // Ein Edit in der Mitte gelöscht.
  Delete(mItems, 20 * 61 + 5, 1);
  mNew := StructureLogic.Nodes(mItems, 'MainForm', False, '');
  mWatch := TStopwatch.StartNew;
  mPatch := StructureLogic.PatchOf(mOld, mNew);
  mWatch.Stop;
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual(2, Integer(Length(mPatch.Deletes)), 'das Edit und seine Verknüpfung unter dem Popup-Menü');
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 100, Format('Abgleich in %d ms', [mWatch.ElapsedMilliseconds]));
  mItems := nil;
  mOld := nil;
  mNew := nil;
  mPatch := Default(TAtlasStructurePatch);
end;

procedure TAtlasStructureTests.BuildsTreeForHosting;
var
  mStructure: IAtlasStructure;
  mNodes: TArray<TAtlasStructureNode>;
  mPoint: TPoint;
  mPatch: TAtlasStructurePatch;
begin
  mStructure := TAtlasStructure.Create;
  mNodes := mStructure.Nodes(FixtureItems, 'MainForm', False, 'combo');
  Assert.AreEqual(1, mNodes[0].Count);
  Assert.AreEqual('SchemaCombo', mNodes[1].Name);
  mNodes := mStructure.Nodes(FixtureItems, 'MainForm', True, '');
  Assert.AreEqual(4, mNodes[NodeOf(mNodes, 'kind:data')].Count, 'nach Art gruppiert');
  mPoint := mStructure.FreePosition([Point(8, 264), Point(44, 264)], TSize.Create(400, 300));
  Assert.AreEqual(80, mPoint.X);
  Assert.AreEqual(264, mPoint.Y);
  mPatch := mStructure.PatchOf(Rows('A0 B1 C0'), Rows('A0 B1 X1 C0'));
  Assert.IsFalse(mPatch.Rebuild);
  Assert.AreEqual('0,1,-1,2', TRecordText.Ints(mPatch.OldIndex));
end;

procedure TAtlasStructureTests.HidesAndModelsForHosting;
var
  mHide: IAtlasStructureHide;
  mModel: IAtlasStructureModel;
  mItems: TArray<TAtlasStructureItem>;
  mPoint: TPoint;
begin
  mHide := TAtlasStructureHide.Create;
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Forget,
    mHide.Step(HideState(False, True, True, False, True)));
  Assert.AreEqual<TAtlasStructureHideStep>(TAtlasStructureHideStep.Execute,
    mHide.Step(HideState(True, False, True, False, True)));
  mModel := TAtlasStructureModel.Create;
  mItems := FixtureItems;
  Assert.AreEqual(StructureModelLogic.Signature(mItems, 'Form1'), mModel.Signature(mItems, 'Form1'));
  Assert.AreNotEqual(mModel.Signature(mItems, 'Form1'), mModel.Signature(mItems, 'Form2'));
  Assert.AreEqual('Frame1.Button1', mModel.QualifiedName('Button1', 'Frame1', True));
  Assert.AreEqual('Button1', mModel.QualifiedName('Button1', 'Frame1', False));
  Assert.AreEqual(Integer(Length(StructureModelLogic.Occupied(mItems))), Integer(Length(mModel.Occupied(mItems))));
  Assert.AreEqual($00300078, mModel.DesignInfoOf(Point(120, 48)));
  mPoint := mModel.PositionOf($00300078);
  Assert.AreEqual(120, mPoint.X);
  Assert.AreEqual(48, mPoint.Y);
end;

procedure TAtlasStructureTests.FindsRowsForHosting;
var
  mStructure: IAtlasStructure;
  mRows: TArray<TAtlasStructureNode>;
begin
  mStructure := TAtlasStructure.Create;
  mRows := Rows('A0 B1 C2 B0');
  mRows[1].Kind := TAtlasStructureNodeKind.Link;
  Assert.AreEqual('0,1', TRecordText.Ints(mStructure.RowsWithChildren(mRows)));
  Assert.AreEqual('', TRecordText.Ints(mStructure.RowsWithChildren(nil)), 'leer');
  Assert.AreEqual(3, mStructure.IndexOfName(mRows, 'b'), 'B als Verknüpfung zählt nicht');
  Assert.AreEqual(-1, mStructure.IndexOfName(mRows, 'X'));
  mRows := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasStructureTests);

end.
