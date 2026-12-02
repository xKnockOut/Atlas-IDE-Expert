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
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Atlas.IDE.Designer.Forms.Contract.Structure,
  Atlas.IDE.Designer.Forms.Hosting.StructureFrame;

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

end.
