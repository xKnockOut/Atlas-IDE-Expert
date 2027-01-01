/// <summary>Tests der Ansichten der Testmarken (TAtlasTestsLensViews): Sie halten die Modelle nur, solange sie gezeigt
/// werden.</summary>
unit Atlas.IDE.Tests.Shell.Lenses.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tests.Shell.Lenses;

type
  /// <summary>Besitz der drei Ansichten und ihrer Modelle.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasTestsLensViewsTests = class
  private
    /// <summary>Prüfling.</summary>
    FViews: IAtlasTestsLensViews;
    /// <summary>Lebende Modelle.</summary>
    FAlive: Integer;
    /// <summary>Zeigt drei neue Modelle, die danach nur noch FViews hält.</summary>
    procedure ShowNew;
  public
    /// <summary>Neue Ansichten ohne Modelle.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Ansichten loslassen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Hide lässt alle Modelle los, auch beim zweiten Mal ohne Fehler.</summary>
    [Test]
    procedure HideDropsModels;
    /// <summary>Erneutes Show ersetzt die bisherigen Ansichten.</summary>
    [Test]
    procedure ShowReplacesViews;
    /// <summary>Der letzte Verweis gibt Ansichten und Modelle auch ohne Hide frei.</summary>
    [Test]
    procedure LastReferenceFreesViews;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Contract.Lens;

type
  /// <summary>Modell ohne Marken; zählt seine Lebensdauer.</summary>
  TEmptyModel = class(TInterfacedObject, IAtlasTestsLensModel)
  private
    FAlive: PInteger;
  public
    /// <summary>Zählt AAlive^ hoch und beim Freigeben herunter.</summary>
    constructor Create(AAlive: PInteger);
    destructor Destroy; override;
    procedure Tick(const AFileName, AText: string);
    function Wanted: Boolean;
    function Showing: Boolean;
    function FileName: string;
    function Count: Integer;
    function ItemAt(ALine: Integer; const ALineText: string): Integer;
    function Item(AIndex: Integer): TAtlasTestLensItem;
    procedure Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean; const AAt: TPoint);
  end;

constructor TEmptyModel.Create(AAlive: PInteger);
begin
  inherited Create;
  FAlive := AAlive;
  Inc(FAlive^);
end;

destructor TEmptyModel.Destroy;
begin
  Dec(FAlive^);
  inherited Destroy;
end;

procedure TEmptyModel.Tick(const AFileName, AText: string);
begin
  // Ohne Marken folgt nichts dem Editor.
end;

function TEmptyModel.Wanted: Boolean;
begin
  Result := False;
end;

function TEmptyModel.Showing: Boolean;
begin
  Result := False;
end;

function TEmptyModel.FileName: string;
begin
  Result := '';
end;

function TEmptyModel.Count: Integer;
begin
  Result := 0;
end;

function TEmptyModel.ItemAt(ALine: Integer; const ALineText: string): Integer;
begin
  Result := -1;
end;

function TEmptyModel.Item(AIndex: Integer): TAtlasTestLensItem;
begin
  Result := Default(TAtlasTestLensItem);
end;

procedure TEmptyModel.Click(AIndex: Integer; AButton: TAtlasTestLensButton; AList: Boolean; const AAt: TPoint);
begin
  // Ohne Marken kein Klick.
end;

procedure TAtlasTestsLensViewsTests.Setup;
begin
  FAlive := 0;
  FViews := TAtlasTestsLensViews.Create;
end;

procedure TAtlasTestsLensViewsTests.TearDown;
begin
  FViews := nil;
end;

procedure TAtlasTestsLensViewsTests.ShowNew;
var
  mModels: TAtlasTestsLensModels;
begin
  mModels := Default(TAtlasTestsLensModels);
  mModels.Tests := TEmptyModel.Create(@FAlive);
  mModels.CoveredBy := TEmptyModel.Create(@FAlive);
  mModels.Untested := TEmptyModel.Create(@FAlive);
  FViews.Show(mModels);
end;

procedure TAtlasTestsLensViewsTests.HideDropsModels;
begin
  ShowNew;
  Assert.AreEqual(3, FAlive, 'gezeigt');
  FViews.Hide;
  Assert.AreEqual(0, FAlive, 'ausgeblendet');
  FViews.Hide;
  Assert.AreEqual(0, FAlive, 'zweites Hide');
end;

procedure TAtlasTestsLensViewsTests.ShowReplacesViews;
begin
  ShowNew;
  ShowNew;
  Assert.AreEqual(3, FAlive);
end;

procedure TAtlasTestsLensViewsTests.LastReferenceFreesViews;
begin
  ShowNew;
  FViews := nil;
  Assert.AreEqual(0, FAlive);
end;

end.
