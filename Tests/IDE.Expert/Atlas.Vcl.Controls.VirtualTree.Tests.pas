unit Atlas.Vcl.Controls.VirtualTree.Tests;

// Virtual Trees über RTTI (TAtlasVirtualTree) und der Sprung im Optionsbaum von Delphi 13 (#3501,
// TAtlasOptionsVirtualTree): Ein Nachbau mit den öffentlichen Methoden und Eigenschaften des Virtual Tree steht
// für den Baum der IDE, den Atlas nicht einbinden kann.

interface

uses
  System.Classes,
  Vcl.Controls,
  DUnitX.TestFramework;

type
  PFakeNode = ^TFakeNode;

  /// <summary>Knoten des Nachbaus; Lazy-Kinder entstehen erst beim Aufklappen (wie Delphi 13).</summary>
  TFakeNode = record
    Caption: string;
    Parent: PFakeNode;
    FirstChild: PFakeNode;
    LastChild: PFakeNode;
    NextSibling: PFakeNode;
    Expanded: Boolean;
    Lazy: TArray<string>;
    Data: TObject;
  end;

  /// <summary>Daten eines Knotens mit Caption (Text über die Knotendaten).</summary>
  TFakeItem = class
  private
    FCaption: string;
  public
    constructor Create(const ACaption: string);
    property Caption: string read FCaption;
  end;

  /// <summary>Virtual Tree ohne Text- und Expanded-Eigenschaft: Text aus den Knotendaten, Aufklappen über
  /// FullExpand.</summary>
  TFakeDataTree = class(TCustomControl)
  private
    FRoot: TFakeNode;
    FAll: TList;
    FFocused: PFakeNode;
    FCleared: Integer;
    FFullExpanded: Integer;
    procedure Unfold(ANode: PFakeNode);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Neuer Knoten unter AParent (nil = Wurzel); ALazy: Kinder, die erst beim Aufklappen entstehen.
    /// </summary>
    function Add(AParent: PFakeNode; const ACaption: string; const ALazy: TArray<string>): PFakeNode;
    function GetFirst: PFakeNode;
    function GetNext(ANode: PFakeNode): PFakeNode;
    function GetFirstChild(ANode: PFakeNode): PFakeNode;
    function GetNextSibling(ANode: PFakeNode): PFakeNode;
    function GetNodeData(ANode: PFakeNode): Pointer;
    procedure FullExpand(ANode: PFakeNode);
    procedure ClearSelection;
    property FocusedNode: PFakeNode read FFocused write FFocused;
    property Cleared: Integer read FCleared;
    property FullExpanded: Integer read FFullExpanded;
  end;

  /// <summary>Virtual Tree mit Text[Node, Column] und Expanded[Node] wie TVirtualStringTree.</summary>
  TFakeStringTree = class(TFakeDataTree)
  public
    function GetText(ANode: PFakeNode; AColumn: Integer): string;
    function GetExpanded(ANode: PFakeNode): Boolean;
    procedure SetExpanded(ANode: PFakeNode; AValue: Boolean);
    property Text[ANode: PFakeNode; AColumn: Integer]: string read GetText;
    property Expanded[ANode: PFakeNode]: Boolean read GetExpanded write SetExpanded;
  end;

  [TestFixture]
  TAtlasVirtualTreeTests = class
  private
    FForm: TCustomControl;
  public
    [TearDown]
    procedure TearDown;
    /// <summary>GetFirst/GetNext laufen über alle Knoten, Text kommt aus Text[Node, Column].</summary>
    [Test]
    procedure WalksAndReadsText;
    /// <summary>Ohne Text-Eigenschaft: Caption des Objekts in den Knotendaten.</summary>
    [Test]
    procedure TextFromNodeData;
    /// <summary>Expand über Expanded[Node] legt Lazy-Kinder an; Select setzt FocusedNode und leert die Auswahl.
    /// </summary>
    [Test]
    procedure ExpandAndSelect;
    /// <summary>Ohne Expanded[Node] klappt FullExpand auf; CanExpandOne sagt, dass nur das ganze Unterbaum geht.
    /// </summary>
    [Test]
    procedure FullExpandAsFallback;
    [Test]
    procedure ObjectAtOnlyForObjects;
    [Test]
    procedure CapabilitiesNameMissingParts;
    /// <summary>Sprung im Optionsbaum (#3501): Fremdhersteller › Atlas › Module › Base, Unterknoten erst beim
    /// Aufklappen; gewählt wird Base.</summary>
    [Test]
    procedure OptionsTreeSelectsModuleNode;
    /// <summary>Pfad fehlt: False, Describe nennt Klasse samt Vorfahren, Wurzeln und Kinder von Atlas.</summary>
    [Test]
    procedure OptionsTreeDescribesWhenMissing;
  end;

implementation

uses
  System.SysUtils,
  System.Rtti,
  Vcl.Forms,
  Atlas.Vcl.Controls.VirtualTree,
  Atlas.IDE.Base.Settings.Hosting.OptionsTree;

{ TFakeItem }

constructor TFakeItem.Create(const ACaption: string);
begin
  inherited Create;
  FCaption := ACaption;
end;

{ TFakeDataTree }

constructor TFakeDataTree.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FAll := TList.Create;
  FRoot := Default(TFakeNode);
end;

destructor TFakeDataTree.Destroy;
var
  mIndex: Integer;
  mNode: PFakeNode;
begin
  for mIndex := 0 to FAll.Count - 1 do
  begin
    mNode := FAll[mIndex];
    mNode.Data.Free;
    Dispose(mNode);
  end;
  FAll.Free;
  inherited Destroy;
end;

function TFakeDataTree.Add(AParent: PFakeNode; const ACaption: string; const ALazy: TArray<string>): PFakeNode;
begin
  if AParent = nil then
  begin
    AParent := @FRoot;
  end;
  New(Result);
  Result^ := Default(TFakeNode);
  Result.Caption := ACaption;
  Result.Lazy := Copy(ALazy);
  Result.Data := TFakeItem.Create(ACaption);
  Result.Parent := AParent;
  if AParent.LastChild = nil then
  begin
    AParent.FirstChild := Result;
  end
  else
  begin
    AParent.LastChild.NextSibling := Result;
  end;
  AParent.LastChild := Result;
  FAll.Add(Result);
end;

procedure TFakeDataTree.Unfold(ANode: PFakeNode);
var
  mText: string;
  mLazy: TArray<string>;
begin
  mLazy := ANode.Lazy;
  ANode.Lazy := nil;
  ANode.Expanded := True;
  for mText in mLazy do
  begin
    Add(ANode, mText, nil);
  end;
end;

function TFakeDataTree.GetFirst: PFakeNode;
begin
  Result := FRoot.FirstChild;
end;

function TFakeDataTree.GetNext(ANode: PFakeNode): PFakeNode;
begin
  if ANode.FirstChild <> nil then
  begin
    Exit(ANode.FirstChild);
  end;
  while (ANode <> nil) and (ANode <> @FRoot) do
  begin
    if ANode.NextSibling <> nil then
    begin
      Exit(ANode.NextSibling);
    end;
    ANode := ANode.Parent;
  end;
  Result := nil;
end;

function TFakeDataTree.GetFirstChild(ANode: PFakeNode): PFakeNode;
begin
  if ANode = nil then
  begin
    ANode := @FRoot;
  end;
  Result := ANode.FirstChild;
end;

function TFakeDataTree.GetNextSibling(ANode: PFakeNode): PFakeNode;
begin
  Result := ANode.NextSibling;
end;

function TFakeDataTree.GetNodeData(ANode: PFakeNode): Pointer;
begin
  Result := @ANode.Data;
end;

procedure TFakeDataTree.FullExpand(ANode: PFakeNode);
var
  mChild: PFakeNode;
begin
  Inc(FFullExpanded);
  Unfold(ANode);
  mChild := ANode.FirstChild;
  while mChild <> nil do
  begin
    Unfold(mChild);
    mChild := mChild.NextSibling;
  end;
end;

procedure TFakeDataTree.ClearSelection;
begin
  Inc(FCleared);
end;

{ TFakeStringTree }

function TFakeStringTree.GetText(ANode: PFakeNode; AColumn: Integer): string;
begin
  // Anders als die Knotendaten, damit der Test sieht, welcher Weg gilt; nur NoColumn (-1) liefert den Text.
  Result := '?';
  if AColumn = -1 then
  begin
    Result := ANode.Caption + ' ';
  end;
end;

function TFakeStringTree.GetExpanded(ANode: PFakeNode): Boolean;
begin
  Result := ANode.Expanded;
end;

procedure TFakeStringTree.SetExpanded(ANode: PFakeNode; AValue: Boolean);
begin
  if AValue and not ANode.Expanded then
  begin
    Unfold(ANode);
  end;
end;

/// <summary>Baum wie Tools › Optionen in Delphi 13: Umgebung, Fremdhersteller › Atlas › (Module › Base erst beim
/// Aufklappen).</summary>
procedure FillOptions(ATree: TFakeDataTree);
var
  mThird: PFakeNode;
begin
  ATree.Add(nil, 'Umgebung', nil);
  mThird := ATree.Add(nil, 'Fremdhersteller', nil);
  ATree.Add(mThird, 'Anderes Plugin', nil);
  ATree.Add(mThird, 'Atlas', TArray<string>.Create('Allgemein', 'Module'));
end;

/// <summary>Knoten mit dem Text ACaption (über alle Knoten).</summary>
function NodeNamed(ATree: TFakeDataTree; const ACaption: string): PFakeNode;
begin
  Result := ATree.GetFirst;
  while (Result <> nil) and (Result.Caption <> ACaption) do
  begin
    Result := ATree.GetNext(Result);
  end;
end;

/// <summary>Formular außerhalb des Bildschirms, gezeigt: Showing braucht Fenster.</summary>
function ShownForm: TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.BorderStyle := bsNone;
  Result.Position := poDesigned;
  Result.Left := -10000;
  Result.Top := -10000;
end;

{ TAtlasVirtualTreeTests }

procedure TAtlasVirtualTreeTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
end;

procedure TAtlasVirtualTreeTests.WalksAndReadsText;
var
  mTree: TFakeStringTree;
  mContext: TRttiContext;
  mWalk: TAtlasVirtualTree;
  mNode: Pointer;
  mTexts: string;
begin
  mTree := TFakeStringTree.Create(nil);
  mContext := TRttiContext.Create;
  try
    FillOptions(mTree);
    mWalk := TAtlasVirtualTree.Open(mContext, mTree);
    Assert.IsTrue(mWalk.CanWalk, 'CanWalk');
    Assert.IsTrue(mWalk.CanBrowse, 'CanBrowse');
    Assert.IsTrue(mWalk.CanSelect, 'CanSelect');
    Assert.IsTrue(mWalk.HasNodeData, 'HasNodeData');
    mTexts := '';
    mNode := mWalk.First;
    while mNode <> nil do
    begin
      mTexts := mTexts + '|' + mWalk.TextOf(mContext, mNode);
      mNode := mWalk.Next(mNode);
    end;
    Assert.AreEqual('|Umgebung |Fremdhersteller |Anderes Plugin |Atlas ', mTexts);
    mNode := mWalk.FirstChild(nil);
    Assert.AreEqual('Umgebung ', mWalk.TextOf(mContext, mNode));
    Assert.AreEqual('Fremdhersteller ', mWalk.TextOf(mContext, mWalk.NextSibling(mNode)));
  finally
    mContext.Free;
    mTree.Free;
  end;
end;

procedure TAtlasVirtualTreeTests.TextFromNodeData;
var
  mTree: TFakeDataTree;
  mContext: TRttiContext;
  mWalk: TAtlasVirtualTree;
begin
  mTree := TFakeDataTree.Create(nil);
  mContext := TRttiContext.Create;
  try
    FillOptions(mTree);
    mWalk := TAtlasVirtualTree.Open(mContext, mTree);
    Assert.AreEqual('Umgebung', mWalk.TextOf(mContext, mWalk.First));
    Assert.AreEqual('', mWalk.TextOf(mContext, nil));
  finally
    mContext.Free;
    mTree.Free;
  end;
end;

procedure TAtlasVirtualTreeTests.ExpandAndSelect;
var
  mTree: TFakeStringTree;
  mContext: TRttiContext;
  mWalk: TAtlasVirtualTree;
  mAtlas: PFakeNode;
begin
  mTree := TFakeStringTree.Create(nil);
  mContext := TRttiContext.Create;
  try
    FillOptions(mTree);
    mWalk := TAtlasVirtualTree.Open(mContext, mTree);
    Assert.IsTrue(mWalk.CanExpandOne);
    mAtlas := NodeNamed(mTree, 'Atlas');
    Assert.IsNull(mWalk.FirstChild(mAtlas), 'vor dem Aufklappen');
    mWalk.Expand(mAtlas);
    Assert.AreEqual('Allgemein ', mWalk.TextOf(mContext, mWalk.FirstChild(mAtlas)));
    Assert.AreEqual(0, mTree.FullExpanded, 'nur der eine Knoten');
    mWalk.Select(mAtlas);
    Assert.AreEqual<Pointer>(mAtlas, mTree.FocusedNode, 'FocusedNode');
    Assert.AreEqual(1, mTree.Cleared, 'Auswahl geleert');
  finally
    mContext.Free;
    mTree.Free;
  end;
end;

procedure TAtlasVirtualTreeTests.FullExpandAsFallback;
var
  mTree: TFakeDataTree;
  mContext: TRttiContext;
  mWalk: TAtlasVirtualTree;
  mAtlas: PFakeNode;
begin
  mTree := TFakeDataTree.Create(nil);
  mContext := TRttiContext.Create;
  try
    FillOptions(mTree);
    mWalk := TAtlasVirtualTree.Open(mContext, mTree);
    Assert.IsFalse(mWalk.CanExpandOne);
    mAtlas := NodeNamed(mTree, 'Atlas');
    mWalk.Expand(mAtlas);
    Assert.AreEqual(1, mTree.FullExpanded);
    Assert.AreEqual('Allgemein', mWalk.TextOf(mContext, mWalk.FirstChild(mAtlas)));
  finally
    mContext.Free;
    mTree.Free;
  end;
end;

procedure TAtlasVirtualTreeTests.ObjectAtOnlyForObjects;
var
  mItem: TFakeItem;
  mNumber: NativeInt;
begin
  mItem := TFakeItem.Create('x');
  try
    mNumber := 42;
    Assert.IsNull(TAtlasVirtualTree.ObjectAt(nil));
    Assert.AreSame(TObject(mItem), TAtlasVirtualTree.ObjectAt(Pointer(mItem)));
    Assert.IsNull(TAtlasVirtualTree.ObjectAt(@mNumber));
  finally
    mItem.Free;
  end;
end;

procedure TAtlasVirtualTreeTests.CapabilitiesNameMissingParts;
var
  mControl: TCustomControl;
  mContext: TRttiContext;
  mWalk: TAtlasVirtualTree;
begin
  mControl := TCustomControl.Create(nil);
  mContext := TRttiContext.Create;
  try
    mWalk := TAtlasVirtualTree.Open(mContext, mControl);
    Assert.IsFalse(mWalk.CanWalk);
    Assert.IsFalse(mWalk.CanSelect);
    Assert.IsNull(mWalk.First);
    Assert.IsTrue(Pos('GetFirst-', mWalk.Capabilities) > 0, mWalk.Capabilities);
    Assert.IsTrue(Pos('FocusedNode-', mWalk.Capabilities) > 0, mWalk.Capabilities);
  finally
    mContext.Free;
    mControl.Free;
  end;
end;

procedure TAtlasVirtualTreeTests.OptionsTreeSelectsModuleNode;
var
  mForm: TForm;
  mTree: TFakeStringTree;
  mModules: PFakeNode;
begin
  mForm := ShownForm;
  FForm := mForm;
  mTree := TFakeStringTree.Create(mForm);
  mTree.Parent := mForm;
  FillOptions(mTree);
  mForm.Show;
  Assert.AreEqual(1, Integer(Length(TAtlasOptionsVirtualTree.FindAll(mForm))));
  // Module bekommt Base erst beim Aufklappen.
  mTree.Expanded[NodeNamed(mTree, 'Atlas')] := True;
  mModules := NodeNamed(mTree, 'Module');
  mModules.Lazy := TArray<string>.Create('Base', 'Editor');
  Assert.IsTrue(TAtlasOptionsVirtualTree.Select(mForm, TArray<string>.Create('Module', 'Base')));
  Assert.AreEqual<Pointer>(NodeNamed(mTree, 'Base'), mTree.FocusedNode, 'Base gewählt');
  Assert.IsTrue(TAtlasOptionsVirtualTree.Select(mForm, nil), 'Atlas selbst');
  Assert.AreEqual<Pointer>(NodeNamed(mTree, 'Atlas'), mTree.FocusedNode, 'Atlas gewählt');
end;

procedure TAtlasVirtualTreeTests.OptionsTreeDescribesWhenMissing;
var
  mForm: TForm;
  mTree: TFakeStringTree;
  mText: string;
begin
  mForm := ShownForm;
  FForm := mForm;
  mTree := TFakeStringTree.Create(mForm);
  mTree.Name := 'NavTree';
  mTree.Parent := mForm;
  FillOptions(mTree);
  mForm.Show;
  Assert.IsFalse(TAtlasOptionsVirtualTree.Select(mForm, TArray<string>.Create('Fehlt')));
  Assert.IsNull(mTree.FocusedNode);
  mText := TAtlasOptionsVirtualTree.Describe(mForm);
  Assert.IsTrue(Pos('TFakeStringTree<TFakeDataTree "NavTree"', mText) > 0, mText);
  Assert.IsTrue(Pos('|Fremdhersteller', mText) > 0, mText);
  Assert.IsTrue(Pos('[Atlas:|Allgemein |Module ]', mText) > 0, mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVirtualTreeTests);

end.
