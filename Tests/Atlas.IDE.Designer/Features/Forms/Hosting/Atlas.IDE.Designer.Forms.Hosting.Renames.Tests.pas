unit Atlas.IDE.Designer.Forms.Hosting.Renames.Tests;

// Tests der Erkennung umbenannter Komponenten:
// umbenannt, unverändert, neu, gelöscht und anderes Formular.

interface

uses
  DUnitX.TestFramework,
  System.Classes,
  Atlas.IDE.Designer.Forms.Hosting.Renames;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasKnownNamesTests = class
  private
    FRoot: TComponent;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RenamedComponentIsReported;
    [Test]
    procedure NewAndDeletedAreNotRenames;
    [Test]
    procedure OtherFormHasNoRenames;
  end;

implementation

uses
  System.SysUtils;

function Named(AOwner: TComponent; const AName: string): TComponent;
begin
  Result := TComponent.Create(AOwner);
  Result.Name := AName;
end;

procedure TAtlasKnownNamesTests.Setup;
begin
  FRoot := Named(nil, 'Form1');
  Named(FRoot, 'Label1');
  Named(FRoot, 'Edit1');
end;

procedure TAtlasKnownNamesTests.TearDown;
begin
  FreeAndNil(FRoot);
end;

procedure TAtlasKnownNamesTests.RenamedComponentIsReported;
var
  mKnown: TAtlasKnownNames;
  mRenames: TArray<TAtlasRename>;
begin
  mKnown := TAtlasKnownNames.Take(FRoot);
  Assert.AreEqual(0, Integer(Length(mKnown.Renamed(FRoot))));
  FRoot.FindComponent('Label1').Name := 'lblName';
  mRenames := mKnown.Renamed(FRoot);
  Assert.AreEqual(1, Integer(Length(mRenames)));
  Assert.AreEqual('Label1', mRenames[0].OldName);
  Assert.AreEqual('lblName', mRenames[0].NewName);
end;

procedure TAtlasKnownNamesTests.NewAndDeletedAreNotRenames;
var
  mKnown: TAtlasKnownNames;
begin
  mKnown := TAtlasKnownNames.Take(FRoot);
  Named(FRoot, 'Button1');
  FRoot.FindComponent('Edit1').Free;
  Assert.AreEqual(0, Integer(Length(mKnown.Renamed(FRoot))));
end;

procedure TAtlasKnownNamesTests.OtherFormHasNoRenames;
var
  mKnown: TAtlasKnownNames;
begin
  mKnown := TAtlasKnownNames.Take(FRoot.FindComponent('Label1'));
  FRoot.FindComponent('Label1').Name := 'lblName';
  Assert.AreEqual(0, Integer(Length(mKnown.Renamed(FRoot))));
  Assert.AreEqual(0, Integer(Length(mKnown.Renamed(nil))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasKnownNamesTests);

end.
