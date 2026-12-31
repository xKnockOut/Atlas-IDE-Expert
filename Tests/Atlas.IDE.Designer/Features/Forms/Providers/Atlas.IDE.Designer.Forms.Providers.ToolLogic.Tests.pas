unit Atlas.IDE.Designer.Forms.Providers.ToolLogic.Tests;

// Tests für die Logik der Gruppe Tool hinter den Contract-Schnittstellen (TAtlasDesignerToolLogics, #3093): Jeder
// Bereich ist belegt, und die Fabriken liefern Instanzen, die an die Klassen in Internals weiterreichen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerToolLogicsTests = class
  public
    [Test]
    procedure NewFillsEveryArea;
    [Test]
    procedure PaintMemoryRemembersPerClass;
    [Test]
    procedure NearExceptionsKeepKeys;
    [Test]
    procedure TabClicksStartInactive;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.Contract.PropertyPainter,
  Atlas.IDE.Designer.Forms.Contract.NearAlign,
  Atlas.IDE.Designer.Forms.Contract.TabOrder,
  Atlas.IDE.Designer.Forms.Providers.ToolLogic;

procedure TAtlasDesignerToolLogicsTests.NewFillsEveryArea;
var
  mLogic: TAtlasDesignerToolLogic;
begin
  mLogic := (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New;
  Assert.IsTrue(mLogic.BarItems <> nil, 'BarItems');
  Assert.IsTrue(mLogic.SelectionBar <> nil, 'SelectionBar');
  Assert.IsTrue(mLogic.CaptionLayout <> nil, 'CaptionLayout');
  Assert.IsTrue(mLogic.InlineCaption <> nil, 'InlineCaption');
  Assert.IsTrue(mLogic.ContainerWrap <> nil, 'ContainerWrap');
  Assert.IsTrue(mLogic.WrapOrder <> nil, 'WrapOrder');
  Assert.IsTrue(mLogic.DuplicateRow <> nil, 'DuplicateRow');
  Assert.IsTrue(mLogic.LabelPairs <> nil, 'LabelPairs');
  Assert.IsTrue(mLogic.NearAlign <> nil, 'NearAlign');
  Assert.IsTrue(mLogic.NearExceptionStores <> nil, 'NearExceptionStores');
  Assert.IsTrue(mLogic.Magnifier <> nil, 'Magnifier');
  Assert.IsTrue(mLogic.Measure <> nil, 'Measure');
  Assert.IsTrue(mLogic.Layers <> nil, 'Layers');
  Assert.IsTrue(mLogic.TabMarks <> nil, 'TabMarks');
  Assert.IsTrue(mLogic.TabOrder <> nil, 'TabOrder');
  Assert.IsTrue(mLogic.TabClickStates <> nil, 'TabClickStates');
  Assert.IsTrue(mLogic.IconAlpha <> nil, 'IconAlpha');
  Assert.IsTrue(mLogic.PropertyPainter <> nil, 'PropertyPainter');
  Assert.IsTrue(mLogic.PaintMemories <> nil, 'PaintMemories');
end;

procedure TAtlasDesignerToolLogicsTests.PaintMemoryRemembersPerClass;
var
  mMemory: IAtlasPaintMemory;
  mPaths: TArray<string>;
begin
  mMemory := (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New.PaintMemories.New;
  Assert.IsFalse(mMemory.TryGet('TButton', mPaths));
  mMemory.Put('TButton', TArray<string>.Create('Font.Name'));
  Assert.IsTrue(mMemory.TryGet('TButton', mPaths));
  Assert.AreEqual('Font.Name', mPaths[0]);
  mPaths := nil;
end;

procedure TAtlasDesignerToolLogicsTests.NearExceptionsKeepKeys;
var
  mExceptions: IAtlasNearExceptions;
begin
  mExceptions := (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New.NearExceptionStores.New;
  mExceptions.Add('Form1.dfm', TArray<string>.Create('Left:edtName|edtOrt'));
  Assert.AreEqual(Integer(1), Integer(Length(mExceptions.Keys('Form1.dfm'))));
  Assert.IsTrue(mExceptions.Changed);
end;

procedure TAtlasDesignerToolLogicsTests.TabClicksStartInactive;
var
  mClicks: IAtlasTabClicks;
begin
  mClicks := (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New.TabClickStates.New;
  Assert.IsFalse(mClicks.Active);
  Assert.AreEqual(0, Integer(mClicks.Count));
end;

end.
