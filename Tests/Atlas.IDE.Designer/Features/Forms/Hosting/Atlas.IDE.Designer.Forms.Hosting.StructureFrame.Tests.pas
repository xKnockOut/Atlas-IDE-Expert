unit Atlas.IDE.Designer.Forms.Hosting.StructureFrame.Tests;

// Fenster „Atlas-Struktur“ (#609): Die IDE legt den Frame über die Klasse aus GetFrameClass an
// (TCustomFrame.Create). Ohne DFM-Ressource bricht das mit EResNotFound ab und
// das Fenster öffnet nicht; zwei Frames am selben Besitzer dürfen sich nicht
// über den Namen aus der DFM stören.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasStructureFrameTests = class
  public
    /// <summary>Anlegen wie die IDE: über die Frame-Klasse, mit Formular als Besitzer.</summary>
    [Test]
    procedure CreatesLikeTheIde;
    /// <summary>Zwei Frames am selben Besitzer: kein doppelter Name.</summary>
    [Test]
    procedure TwoFramesShareAnOwner;
    /// <summary>OnPainted erst, wenn das Fenster zu sehen ist: Daran wacht der ruhende Takt wieder auf, wenn
    /// ein Reiter, eine Leiste oder der Desktop das Fenster wieder zeigt.</summary>
    [Test]
    procedure PaintedOnlyWhenVisible;
    /// <summary>Symbole erst beim Zeichnen: Beim Füllen kostete das Setzen je Knoten Nachrichten an den Baum
    /// (Hänger von Sekunden bei vielen Komponenten).</summary>
    [Test]
    procedure ImagesOnlyForDrawnRows;
    /// <summary>Neufüllen klappt auf, ohne TVM_EXPAND je Knoten: Das brachte je Knoten Meldungen an den Frame, und
    /// jede Nachricht läuft durch die Hooks aller Module (5,4 s „Atlas-Struktur: Aufklappen“). Gruppen offen,
    /// Verknüpfungen einer Komponente zu.</summary>
    [Test]
    procedure FillExpandsWithoutTreeNotifications;
    /// <summary>Komponente markieren ohne Gang durch den Baum (GetNext kostet je Knoten mehrere Nachrichten);
    /// nach dem Neuanlegen des Fensters (neue Knoten) einmal durch den Baum, danach wieder ohne.</summary>
    [Test]
    procedure MarkNameWithoutWalkingTheTree;
    /// <summary>Gedrückte Pfeiltaste: Auswahl zurückgehalten, beim Loslassen einmal die letzte Zeile (#3466).
    /// </summary>
    [Test]
    procedure WalkSelectsOnRelease;
    /// <summary>Ohne gedrückte Taste (Mausklick) sofort; andere Tasten halten nichts zurück.</summary>
    [Test]
    procedure WalkWithoutKeySelectsNow;
    /// <summary>Fokus verloren mit gedrückter Taste: zurückgehaltene Auswahl wird gemeldet.</summary>
    [Test]
    procedure WalkFlushesOnExit;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Winapi.Windows,
  Winapi.CommCtrl,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.ComCtrls,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Hosting.StructureFrame,
  Atlas.IDE.Designer.Forms.Hosting.TestLogic;

var
  CountedMessage: UINT;
  MessageCount: Integer;
  MessageHook: HHOOK;

/// <summary>Zählt CountedMessage im Hauptthread (Hook wie bei Fremdmodulen in der IDE).</summary>
function CountMessage(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
begin
  if (ACode = HC_ACTION) and (PCWPStruct(ALParam).message = CountedMessage) then
  begin
    Inc(MessageCount);
  end;
  Result := CallNextHookEx(MessageHook, ACode, AWParam, ALParam);
end;

procedure StartCounting(AMessage: UINT);
begin
  CountedMessage := AMessage;
  MessageCount := 0;
  MessageHook := SetWindowsHookEx(WH_CALLWNDPROC, @CountMessage, 0, GetCurrentThreadId);
end;

procedure StopCounting;
begin
  UnhookWindowsHookEx(MessageHook);
  MessageHook := 0;
end;

/// <summary>Frame mit Fenster auf AHost.</summary>
function NewFrame(AHost: TForm): TAtlasStructureFrame;
begin
  AHost.SetBounds(0, 0, 300, 300);
  Result := TAtlasStructureFrame.Create(AHost);
  Result.Logic := TestDesignerLogic;
  Result.Parent := AHost;
  Result.Align := alClient;
  AHost.HandleNeeded;
end;

function TreeOf(AFrame: TAtlasStructureFrame): TTreeView;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AFrame.ControlCount - 1 do
  begin
    if AFrame.Controls[mIndex] is TTreeView then
    begin
      Result := TTreeView(AFrame.Controls[mIndex]);
    end;
  end;
end;

/// <summary>ACount Gruppen, je mit einer Komponente und deren Verknüpfung.</summary>
function GroupRows(ACount: Integer): TArray<TAtlasStructureNode>;
const
  cKinds: array[0..2] of TAtlasStructureNodeKind = (TAtlasStructureNodeKind.Group,
    TAtlasStructureNodeKind.Component, TAtlasStructureNodeKind.Link);
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, 3 * ACount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := Default(TAtlasStructureNode);
    Result[mIndex].Kind := cKinds[mIndex mod 3];
    Result[mIndex].Level := mIndex mod 3;
    Result[mIndex].Name := 'Row' + IntToStr(mIndex);
    Result[mIndex].ClassName := 'TButton';
    Result[mIndex].Key := Result[mIndex].Name;
  end;
end;

{ TAtlasStructureFrameTests }

procedure TAtlasStructureFrameTests.CreatesLikeTheIde;
var
  mHost: TForm;
  mClass: TCustomFrameClass;
  mFrame: TCustomFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mClass := TAtlasStructureFrame;
    mFrame := mClass.Create(mHost);
    mFrame.Parent := mHost;
    Assert.IsTrue(mFrame is TAtlasStructureFrame);
    Assert.AreEqual('', mFrame.Name, 'Name aus der DFM zurückgesetzt');
    Assert.IsTrue(mFrame.ControlCount > 0, 'Steuerelemente im Code angelegt');
    TAtlasStructureFrame(mFrame).Logic := TestDesignerLogic;
    TAtlasStructureFrame(mFrame).ShowNodes(nil, nil);
    TAtlasStructureFrame(mFrame).MarkName('');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasStructureFrameTests.TwoFramesShareAnOwner;
var
  mHost: TForm;
  mFirst, mSecond: TCustomFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFirst := TAtlasStructureFrame.Create(mHost);
    mSecond := TAtlasStructureFrame.Create(mHost);
    Assert.AreNotSame(mFirst, mSecond);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasStructureFrameTests.PaintedOnlyWhenVisible;
var
  mHost: TForm;
  mFrame: TAtlasStructureFrame;
  mCount: Integer;
  mBitmap: TBitmap;
begin
  mCount := 0;
  mHost := TForm.CreateNew(nil);
  try
    mHost.SetBounds(0, 0, 300, 300);
    mFrame := TAtlasStructureFrame.Create(mHost);
    mFrame.Parent := mHost;
    mFrame.Align := alClient;
    mFrame.OnPainted :=
      procedure
      begin
        Inc(mCount);
      end;
    mHost.HandleNeeded;
    Application.ProcessMessages;
    Assert.AreEqual(0, mCount, 'versteckt: nichts gezeichnet');
    // Zeichnen ohne Bildschirm: Der Testlauf startet versteckt, ein gezeigtes Formular bekäme dort kein WM_PAINT.
    mBitmap := TBitmap.Create;
    try
      mBitmap.SetSize(mHost.ClientWidth, mHost.ClientHeight);
      mFrame.PaintTo(mBitmap.Canvas, 0, 0);
    finally
      mBitmap.Free;
    end;
    Assert.IsTrue(mCount > 0, 'Baum gezeichnet, also zu sehen');
    mFrame.OnPainted := nil;
  finally
    mHost.Free;
  end;
end;

procedure TAtlasStructureFrameTests.ImagesOnlyForDrawnRows;
const
  cRows = 2000;
var
  mHost: TForm;
  mFrame: TAtlasStructureFrame;
  mImages: TImageList;
  mNodes: TArray<TAtlasStructureNode>;
  mIndex, mCount: Integer;
  mBitmap: TBitmap;
begin
  mCount := 0;
  SetLength(mNodes, cRows);
  for mIndex := 0 to High(mNodes) do
  begin
    mNodes[mIndex] := Default(TAtlasStructureNode);
    mNodes[mIndex].Kind := TAtlasStructureNodeKind.Component;
    mNodes[mIndex].Name := 'Button' + IntToStr(mIndex);
    mNodes[mIndex].ClassName := 'TButton';
    mNodes[mIndex].Key := mNodes[mIndex].Name;
  end;
  mHost := TForm.CreateNew(nil);
  try
    mHost.SetBounds(0, 0, 300, 300);
    mImages := TImageList.Create(mHost);
    mFrame := TAtlasStructureFrame.Create(mHost);
    mFrame.Logic := TestDesignerLogic;
    mFrame.Parent := mHost;
    mFrame.Align := alClient;
    mFrame.Images := mImages;
    mHost.HandleNeeded;
    mFrame.ShowNodes(mNodes,
      function(ANode: TAtlasStructureNode): Integer
      begin
        Inc(mCount);
        Result := -1;
      end);
    Assert.IsTrue(mCount < cRows div 4, Format('Symbole beim Füllen: %d', [mCount]));
    mCount := 0;
    mBitmap := TBitmap.Create;
    try
      mBitmap.SetSize(mHost.ClientWidth, mHost.ClientHeight);
      mFrame.PaintTo(mBitmap.Canvas, 0, 0);
    finally
      mBitmap.Free;
    end;
    Assert.IsTrue(mCount > 0, 'sichtbare Zeilen fragen ihr Symbol');
    Assert.IsTrue(mCount < cRows div 4, Format('Symbole beim Zeichnen: %d', [mCount]));
    mFrame.ShowNodes(nil, nil);
  finally
    mHost.Free;
  end;
  mNodes := nil;
end;

procedure TAtlasStructureFrameTests.FillExpandsWithoutTreeNotifications;
const
  cGroups = 500;
var
  mHost: TForm;
  mFrame: TAtlasStructureFrame;
  mTree: TTreeView;
  mNodes: TArray<TAtlasStructureNode>;
  mGroup, mComponent: TTreeNode;
begin
  mNodes := GroupRows(cGroups);
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    StartCounting(TVM_EXPAND);
    try
      mFrame.ShowNodes(mNodes, nil);
    finally
      StopCounting;
    end;
    Assert.AreEqual(0, MessageCount, 'TVM_EXPAND beim Füllen');
    mTree := TreeOf(mFrame);
    Assert.IsNotNull(mTree);
    Assert.AreEqual(Integer(3 * cGroups), Integer(mTree.Items.Count));
    mGroup := mTree.Items.GetFirstNode;
    mComponent := mGroup.getFirstChild;
    Assert.IsTrue(mGroup.Expanded, 'Gruppe offen');
    Assert.IsFalse(mComponent.Expanded, 'Verknüpfungen der Komponente zu');
    Assert.IsTrue(mComponent.HasChildren, 'Komponente hat ihre Verknüpfung');
    Assert.IsTrue(mGroup.getNextSibling.Expanded, 'zweite Gruppe offen');
    mFrame.ShowNodes(nil, nil);
  finally
    mHost.Free;
  end;
  mNodes := nil;
end;

procedure TAtlasStructureFrameTests.MarkNameWithoutWalkingTheTree;
const
  cGroups = 500;
var
  mHost: TForm;
  mFrame: TAtlasStructureFrame;
  mTree: TTreeView;
  mNodes: TArray<TAtlasStructureNode>;
begin
  mNodes := GroupRows(cGroups);
  mHost := TForm.CreateNew(nil);
  try
    mFrame := NewFrame(mHost);
    mFrame.ShowNodes(mNodes, nil);
    mTree := TreeOf(mFrame);
    StartCounting(TVM_GETNEXTITEM);
    try
      mFrame.MarkName('Row1498');
    finally
      StopCounting;
    end;
    Assert.IsNotNull(mTree.Selected);
    Assert.AreEqual(1498, Integer(NativeInt(mTree.Selected.Data)));
    Assert.IsTrue(MessageCount < 10, Format('TVM_GETNEXTITEM: %d', [MessageCount]));
    // Neues Fenster: Die VCL legt alle Knoten neu an; die gemerkten dürfen nicht mehr gelten.
    mTree.BorderStyle := bsNone;
    mTree.HandleNeeded;
    mFrame.MarkName('Row4');
    Assert.IsNotNull(mTree.Selected);
    Assert.AreEqual(4, Integer(NativeInt(mTree.Selected.Data)));
    StartCounting(TVM_GETNEXTITEM);
    try
      mFrame.MarkName('Row1498');
    finally
      StopCounting;
    end;
    Assert.IsNotNull(mTree.Selected);
    Assert.AreEqual(1498, Integer(NativeInt(mTree.Selected.Data)));
    Assert.IsTrue(MessageCount < 10, Format('TVM_GETNEXTITEM nach neuem Fenster: %d', [MessageCount]));
    mFrame.ShowNodes(nil, nil);
  finally
    mHost.Free;
  end;
  mNodes := nil;
end;

function NewWalk(ASelected: TStrings): TAtlasStructureWalk;
begin
  Result := TAtlasStructureWalk.Create(nil, nil);
  Result.OnSelect :=
    procedure(AName: string)
    begin
      ASelected.Add(AName);
    end;
end;

procedure TAtlasStructureFrameTests.WalkSelectsOnRelease;
var
  mSelected: TStringList;
  mWalk: TAtlasStructureWalk;
begin
  mSelected := TStringList.Create;
  mWalk := NewWalk(mSelected);
  try
    mWalk.KeyDown(VK_DOWN);
    Assert.IsTrue(mWalk.Changed('btnOk'));
    mWalk.KeyDown(VK_DOWN);
    Assert.IsTrue(mWalk.Changed('btnAbbrechen'));
    Assert.AreEqual(0, Integer(mSelected.Count), 'nichts beim Wandern');
    mWalk.KeyUp(VK_DOWN);
    Assert.AreEqual(1, Integer(mSelected.Count));
    Assert.AreEqual('btnAbbrechen', mSelected[0]);
    Assert.IsFalse(mWalk.Changed('btnHilfe'), 'nach dem Loslassen wieder sofort');
  finally
    mWalk.Free;
    mSelected.Free;
  end;
end;

procedure TAtlasStructureFrameTests.WalkWithoutKeySelectsNow;
var
  mSelected: TStringList;
  mWalk: TAtlasStructureWalk;
begin
  mSelected := TStringList.Create;
  mWalk := NewWalk(mSelected);
  try
    Assert.IsFalse(mWalk.Changed('btnOk'));
    mWalk.KeyDown(VK_F2);
    Assert.IsFalse(mWalk.Changed('btnOk'), 'F2 wandert nicht');
    mWalk.KeyUp(VK_DOWN);
    Assert.AreEqual(0, Integer(mSelected.Count), 'Loslassen ohne Zurückgehaltenes meldet nichts');
  finally
    mWalk.Free;
    mSelected.Free;
  end;
end;

procedure TAtlasStructureFrameTests.WalkFlushesOnExit;
var
  mSelected: TStringList;
  mWalk: TAtlasStructureWalk;
begin
  mSelected := TStringList.Create;
  mWalk := NewWalk(mSelected);
  try
    mWalk.KeyDown(VK_NEXT);
    mWalk.Changed('pnlFuss');
    mWalk.Flush;
    Assert.AreEqual(1, Integer(mSelected.Count));
    Assert.AreEqual('pnlFuss', mSelected[0]);
    Assert.IsFalse(mWalk.Changed('btnOk'));
  finally
    mWalk.Free;
    mSelected.Free;
  end;
end;

end.
