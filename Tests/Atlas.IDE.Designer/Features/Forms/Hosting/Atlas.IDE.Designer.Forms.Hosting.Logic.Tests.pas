unit Atlas.IDE.Designer.Forms.Hosting.Logic.Tests;

// Zugang der Dialoge und Werkzeuge zur Logik des Features: Er reicht die vier Gruppen weiter, die er bekommen hat.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerLogicTests = class
  public
    [Test]
    procedure EachGroupComesFromTheConstructor;
    [Test]
    procedure TwoObjectsDoNotShareGroups;
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.Composition,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Hosting.TestLogic;

{ TAtlasDesignerLogicTests }

procedure TAtlasDesignerLogicTests.EachGroupComesFromTheConstructor;
var
  mGroups: TAtlasDesignerLogicGroups;
  mLogic: TAtlasDesignerLogic;
begin
  mGroups := NewDesignerLogic;
  mLogic := TAtlasDesignerLogic.Create(mGroups);
  try
    Assert.IsTrue(mLogic.Layout.DefaultSizes = mGroups.Layout.DefaultSizes, 'Anordnung');
    Assert.IsTrue(mLogic.Tool.Magnifier = mGroups.Tool.Magnifier, 'Werkzeuge');
    Assert.IsTrue(mLogic.Model.DesignerNames = mGroups.Model.DesignerNames, 'Modell');
    Assert.IsTrue(mLogic.State.StoredButtons = mGroups.State.StoredButtons, 'Zustände');
  finally
    mLogic.Free;
  end;
end;

procedure TAtlasDesignerLogicTests.TwoObjectsDoNotShareGroups;
var
  mEmpty: TAtlasDesignerLogic;
begin
  // Ein Objekt ohne Logik (Modul abgemeldet) ändert ein anderes nicht.
  mEmpty := TAtlasDesignerLogic.Create(Default(TAtlasDesignerLogicGroups));
  try
    Assert.IsTrue(mEmpty.Model.DesignerNames = nil, 'leer');
    Assert.IsTrue(TestDesignerLogic.Model.DesignerNames <> nil, 'gefüllt');
  finally
    mEmpty.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerLogicTests);

end.
