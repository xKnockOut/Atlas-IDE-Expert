unit Atlas.IDE.Designer.Forms.Hosting.PaintUndo.Tests;

// Tests von „Übertragen rückgängig“ des Eigenschaften-Pinsels:
// einfache Werte, Verweise und Handler, auch nach dem Löschen der Zielkomponente und nach neu geöffnetem Formular.

interface

uses
  DUnitX.TestFramework,
  System.Classes,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Hosting.PaintUndo,
  Atlas.Tests.DesignSurfaceFake;

type
  /// <summary>Komponente mit Text, Verweis und Ereignis.</summary>
  TAtlasPaintWidget = class(TComponent)
  private
    FText: string;
    FLines: TStringList;
    FLink: TComponent;
    FOnClick: TNotifyEvent;
    procedure SetLines(AValue: TStringList);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Text: string read FText write FText;
    property Lines: TStringList read FLines write SetLines;
    property Link: TComponent read FLink write FLink;
    property OnClick: TNotifyEvent read FOnClick write FOnClick;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasPaintUndoTests = class
  private
    FFake: TAtlasDesignSurfaceFake;
    FSurface: IAtlasDesignSurface;
    FUndo: TAtlasPaintUndo;
    /// <summary>Formular Form1 mit Ziel, Quelle und den beiden Verweiszielen.</summary>
    procedure OpenForm;
    /// <summary>Formular schließen und neu öffnen; das neue liegt sicher an anderer Stelle im Speicher.</summary>
    procedure Reopen;
    function Widget(const AName: string): TAtlasPaintWidget;
    /// <summary>Merkt APath im Ziel.</summary>
    procedure Keep(const APath: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ValuesComeBack;
    [Test]
    procedure ReferenceComesBack;
    [Test]
    procedure DeletedReferenceBecomesEmpty;
    [Test]
    procedure ReopenedFormGetsItsOwnReference;
    [Test]
    procedure ReopenedFormGetsItsOwnHandler;
    [Test]
    procedure HandlerRemovedFromCodeBecomesEmpty;
    [Test]
    procedure LostForeignReferenceStaysAsPainted;
    [Test]
    procedure EmptyValuesComeBack;
    [Test]
    procedure RestoreForgets;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasPaintWidget }

constructor TAtlasPaintWidget.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLines := TStringList.Create;
end;

destructor TAtlasPaintWidget.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

procedure TAtlasPaintWidget.SetLines(AValue: TStringList);
begin
  FLines.Assign(AValue);
end;

{ TAtlasPaintUndoTests }

procedure TAtlasPaintUndoTests.OpenForm;
var
  mRoot: TComponent;
  mName: string;
  mWidget: TAtlasPaintWidget;
begin
  mRoot := TComponent.Create(nil);
  mRoot.Name := 'Form1';
  for mName in TArray<string>.Create('Target', 'Old', 'New') do
  begin
    mWidget := TAtlasPaintWidget.Create(mRoot);
    mWidget.Name := mName;
  end;
  FFake := TAtlasDesignSurfaceFake.Create(mRoot);
  FSurface := FFake;
  Widget('Target').Link := Widget('Old');
  FFake.AddMethod('NewClick');
  Widget('Target').OnClick := TNotifyEvent(FFake.Handler('OldClick'));
end;

procedure TAtlasPaintUndoTests.Reopen;
var
  mOld: TAtlasDesignSurfaceFake;
  mOldSurface: IAtlasDesignSurface;
begin
  mOld := FFake;
  mOldSurface := FSurface;
  OpenForm;
  mOld.Close;
  mOldSurface := nil;
end;

function TAtlasPaintUndoTests.Widget(const AName: string): TAtlasPaintWidget;
begin
  Result := FSurface.Root.FindComponent(AName) as TAtlasPaintWidget;
end;

procedure TAtlasPaintUndoTests.Keep(const APath: string);
begin
  FUndo.Keep(FSurface, Widget('Target'), APath);
end;

procedure TAtlasPaintUndoTests.Setup;
begin
  FUndo := TAtlasPaintUndo.Create(nil);
  OpenForm;
end;

procedure TAtlasPaintUndoTests.TearDown;
begin
  FSurface := nil;
  FFake := nil;
  FreeAndNil(FUndo);
end;

procedure TAtlasPaintUndoTests.ValuesComeBack;
begin
  Widget('Target').Text := 'alt';
  Widget('Target').Lines.Add('Zeile');
  Keep('Text');
  Keep('Lines');
  Keep('Fehlt');
  Assert.AreEqual(2, FUndo.Count);
  Widget('Target').Text := 'neu';
  Widget('Target').Lines.Clear;
  FUndo.Restore(FSurface);
  Assert.AreEqual('alt', Widget('Target').Text);
  Assert.AreEqual('Zeile', Widget('Target').Lines[0]);
end;

procedure TAtlasPaintUndoTests.ReferenceComesBack;
begin
  Keep('Link');
  Widget('Target').Link := Widget('New');
  Widget('Old').Name := 'Renamed';
  FUndo.Restore(FSurface);
  Assert.IsTrue(Widget('Target').Link = Widget('Renamed'), 'auch nach dem Umbenennen');
end;

procedure TAtlasPaintUndoTests.DeletedReferenceBecomesEmpty;
begin
  Keep('Link');
  Widget('Target').Link := Widget('New');
  FFake.Delete(Widget('Old'));
  FUndo.Restore(FSurface);
  Assert.IsTrue(Widget('Target').Link = nil, 'kein Zeiger auf die gelöschte Komponente');
end;

procedure TAtlasPaintUndoTests.ReopenedFormGetsItsOwnReference;
begin
  Keep('Link');
  Reopen;
  Widget('Target').Link := Widget('New');
  FUndo.Restore(FSurface);
  Assert.IsTrue(Widget('Target').Link = Widget('Old'));
end;

procedure TAtlasPaintUndoTests.ReopenedFormGetsItsOwnHandler;
begin
  Keep('OnClick');
  Reopen;
  Widget('Target').OnClick := TNotifyEvent(FFake.Handler('NewClick'));
  FUndo.Restore(FSurface);
  Assert.AreEqual('OldClick', FFake.MethodName(TMethod(Widget('Target').OnClick)));
end;

procedure TAtlasPaintUndoTests.HandlerRemovedFromCodeBecomesEmpty;
begin
  Keep('OnClick');
  Widget('Target').OnClick := TNotifyEvent(FFake.Handler('NewClick'));
  FFake.RemoveMethod('OldClick');
  FUndo.Restore(FSurface);
  Assert.IsFalse(Assigned(Widget('Target').OnClick));
end;

procedure TAtlasPaintUndoTests.LostForeignReferenceStaysAsPainted;
var
  mOther: TComponent;
begin
  mOther := TComponent.Create(nil);
  try
    mOther.Name := 'Old';
    Widget('Target').Link := mOther;
    Keep('Link');
    Widget('Target').Link := Widget('New');
  finally
    mOther.Free;
  end;
  FUndo.Restore(FSurface);
  // Das andere Formular ist zu: Der alte Verweis ist unbekannt, die gleichnamige Komponente hier ist es nicht.
  Assert.IsTrue(Widget('Target').Link = Widget('New'));
end;

procedure TAtlasPaintUndoTests.EmptyValuesComeBack;
begin
  Widget('Target').Link := nil;
  Widget('Target').OnClick := nil;
  Keep('Link');
  Keep('OnClick');
  Widget('Target').Link := Widget('New');
  Widget('Target').OnClick := TNotifyEvent(FFake.Handler('NewClick'));
  FUndo.Restore(FSurface);
  Assert.IsTrue(Widget('Target').Link = nil);
  Assert.IsFalse(Assigned(Widget('Target').OnClick));
end;

procedure TAtlasPaintUndoTests.RestoreForgets;
begin
  Keep('Text');
  Assert.AreEqual(1, FUndo.Count);
  FUndo.Restore(FSurface);
  Assert.AreEqual(0, FUndo.Count);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPaintUndoTests);

end.
