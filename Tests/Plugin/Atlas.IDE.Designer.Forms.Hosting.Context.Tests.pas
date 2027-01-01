unit Atlas.IDE.Designer.Forms.Hosting.Context.Tests;

// Kontext der Werkzeuge: Ohne Dienste von Base und ohne Fabrik geschieht nichts, statt dass ein Werkzeug abstürzt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Designer.Forms.Hosting.Context;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerContextTests = class
  private
    FContext: TAtlasDesignerContext;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MissingServicesAnswerEmpty;
    [Test]
    procedure IdleGateRunsAtOnceWithoutBase;
    [Test]
    procedure NoSurfaceWithoutDesigner;
    [Test]
    procedure ReachesLogic;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Composition,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Hosting.Services;

{ TAtlasDesignerContextTests }

procedure TAtlasDesignerContextTests.Setup;
begin
  FContext := TAtlasDesignerContext.Create(NewDesignerLogic, Default(TAtlasDesignerServices), nil);
end;

procedure TAtlasDesignerContextTests.TearDown;
begin
  FreeAndNil(FContext);
end;

procedure TAtlasDesignerContextTests.MissingServicesAnswerEmpty;
begin
  Assert.AreEqual('', FContext.Services.CurrentText('Unit1.pas'), 'Text');
  Assert.IsTrue(FContext.Services.Session = nil, 'Sitzung');
  Assert.IsFalse(FContext.Services.RunRequestAsync(nil, 'x', '{}', 1, nil, nil), 'Anfrage');
end;

procedure TAtlasDesignerContextTests.IdleGateRunsAtOnceWithoutBase;
var
  mRuns: Integer;
begin
  mRuns := 0;
  FContext.Services.NewIdleGate.Run(
    procedure
    begin
      Inc(mRuns);
    end);
  Assert.AreEqual(1, mRuns);
end;

procedure TAtlasDesignerContextTests.NoSurfaceWithoutDesigner;
begin
  Assert.IsTrue(FContext.Surfaces.Wrap(nil) = nil);
end;

procedure TAtlasDesignerContextTests.ReachesLogic;
var
  mLogic: TAtlasDesignerLogic;
begin
  // Dialoge bekommen denselben Kontext, aber nur als Logik.
  mLogic := FContext;
  Assert.IsTrue(mLogic.Model.DesignerNames <> nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerContextTests);

end.
