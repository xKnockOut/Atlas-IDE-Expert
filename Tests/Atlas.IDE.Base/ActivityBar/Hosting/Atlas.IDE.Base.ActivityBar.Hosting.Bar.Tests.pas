unit Atlas.IDE.Base.ActivityBar.Hosting.Bar.Tests;

// Aktivitätsleiste (#3055), Darstellung: Einträge oben in Reihenfolge, Server und Zahnrad unten nur mit Footer,
// „Weitere …“ bei zu wenig Höhe, Tooltips je Feld, Klicks und Rechtsklick erreichen ihre Ereignisse, gleicher
// Inhalt bleibt gleich.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.IDE.Base.ActivityBar.Hosting.Bar;

type
  [TestFixture]
  TAtlasActivityBarTests = class
  private
    FForm: TForm;
    FBar: TAtlasActivityBar;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ItemsTopFooterBottom;
    [Test]
    procedure NoFooterWithoutFooter;
    [Test]
    procedure LowBarShowsMore;
    [Test]
    procedure HintsPerPart;
    [Test]
    procedure ClicksReachTheirEvents;
    [Test]
    procedure SameViewIsSame;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Atlas.Plugin.Status.Contract;

type
  /// <summary>Zugriff auf die geschützten Teile der Leiste.</summary>
  TActivityBarAccess = class(TAtlasActivityBar);

function Sample(ACount: Integer): TAtlasActivityBarView;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasActivityBarView);
  for mIndex := 0 to ACount - 1 do
  begin
    Result.Items := Result.Items + [TAtlasActivityCell.Create('item' + mIndex.ToString, $E700 + mIndex,
      'Eintrag ' + mIndex.ToString, mIndex = 0, '')];
  end;
  Result.Footer := True;
  Result.ServerState := TAtlasStatusState.Green;
  Result.ServerHint := 'Atlas-Server';
  Result.SettingsHint := 'Einstellungen';
  Result.MoreHint := 'Weitere …';
end;

function Middle(const ARect: TRect): TPoint;
begin
  Result := Point((ARect.Left + ARect.Right) div 2, (ARect.Top + ARect.Bottom) div 2);
end;

{ TAtlasActivityBarTests }

procedure TAtlasActivityBarTests.SetUp;
begin
  FForm := TForm.CreateNew(nil);
  FForm.ClientWidth := 600;
  FForm.ClientHeight := 600;
  FBar := TAtlasActivityBar.Create(FForm);
  FBar.Align := alLeft;
  FBar.Parent := FForm;
  FBar.HandleNeeded;
end;

procedure TAtlasActivityBarTests.TearDown;
begin
  FForm.Free;
  FForm := nil;
  FBar := nil;
end;

procedure TAtlasActivityBarTests.ItemsTopFooterBottom;
var
  mIndex: Integer;
begin
  FBar.SetView(Sample(3));
  Assert.AreEqual(TAtlasActivityBar.BarWidth(FBar.CurrentPPI), FBar.Width, 'Breite nach DPI');
  for mIndex := 0 to 2 do
  begin
    Assert.IsFalse(FBar.PartRect(mIndex).IsEmpty, 'Eintrag ' + mIndex.ToString);
    Assert.AreEqual(FBar.ClientWidth, FBar.PartRect(mIndex).Width, 'volle Breite');
  end;
  Assert.IsTrue(FBar.PartRect(0).Bottom <= FBar.PartRect(1).Top, 'Reihenfolge');
  Assert.IsTrue(FBar.PartRect(1).Bottom <= FBar.PartRect(2).Top, 'Reihenfolge');
  Assert.IsTrue(FBar.PartRect(3).IsEmpty, 'kein vierter Eintrag');
  Assert.IsTrue(FBar.PartRect(TAtlasActivityBar.cPartMore).IsEmpty, 'alles passt');
  Assert.IsTrue(FBar.PartRect(2).Bottom <= FBar.PartRect(TAtlasActivityBar.cPartServer).Top, 'Server unten');
  Assert.IsTrue(FBar.PartRect(TAtlasActivityBar.cPartServer).Bottom <=
    FBar.PartRect(TAtlasActivityBar.cPartSettings).Top, 'Zahnrad zuunterst');
  Assert.IsTrue(FBar.PartRect(TAtlasActivityBar.cPartSettings).Bottom <= FBar.ClientHeight, 'in der Leiste');
  Assert.AreEqual(0, Integer(Length(FBar.OverflowIds)));
end;

procedure TAtlasActivityBarTests.NoFooterWithoutFooter;
var
  mView: TAtlasActivityBarView;
begin
  mView := Sample(2);
  mView.Footer := False;
  FBar.SetView(mView);
  Assert.IsTrue(FBar.PartRect(TAtlasActivityBar.cPartServer).IsEmpty, 'Server nur in einer Leiste');
  Assert.IsTrue(FBar.PartRect(TAtlasActivityBar.cPartSettings).IsEmpty);
  Assert.IsFalse(FBar.PartRect(1).IsEmpty);
end;

procedure TAtlasActivityBarTests.LowBarShowsMore;
var
  mSlots, mShown: Integer;
begin
  FBar.SetView(Sample(30));
  Assert.IsFalse(FBar.PartRect(TAtlasActivityBar.cPartMore).IsEmpty, '„Weitere …“');
  Assert.IsFalse(FBar.PartRect(TAtlasActivityBar.cPartSettings).IsEmpty, 'Zahnrad bleibt');
  mShown := 0;
  while not FBar.PartRect(mShown).IsEmpty do
  begin
    Inc(mShown);
  end;
  Assert.IsTrue(mShown > 0, 'Einträge oben');
  Assert.AreEqual(30 - mShown, Integer(Length(FBar.OverflowIds)), 'der Rest im Menü');
  Assert.AreEqual('item' + mShown.ToString, FBar.OverflowIds[0], 'in Reihenfolge');
  Assert.IsTrue(FBar.PartRect(mShown - 1).Bottom <= FBar.PartRect(TAtlasActivityBar.cPartMore).Top);
  mSlots := FBar.ClientHeight div FBar.PartRect(0).Height;
  Assert.IsTrue(mShown + 3 <= mSlots, 'Einträge, Weitere, Server, Zahnrad passen');
end;

procedure TAtlasActivityBarTests.HintsPerPart;
var
  mBar: TActivityBarAccess;
  P: TPoint;
begin
  mBar := TActivityBarAccess(FBar);
  FBar.SetView(Sample(2));
  P := Middle(FBar.PartRect(1));
  Assert.AreEqual(1, mBar.PartAt(P.X, P.Y));
  Assert.AreEqual('Eintrag 1', mBar.PartHint(1));
  P := Middle(FBar.PartRect(TAtlasActivityBar.cPartServer));
  Assert.AreEqual(TAtlasActivityBar.cPartServer, mBar.PartAt(P.X, P.Y));
  Assert.AreEqual('Atlas-Server', mBar.PartHint(TAtlasActivityBar.cPartServer));
  Assert.AreEqual('Einstellungen', mBar.PartHint(TAtlasActivityBar.cPartSettings));
  Assert.AreEqual('Weitere …', mBar.PartHint(TAtlasActivityBar.cPartMore));
  Assert.AreEqual('', mBar.PartHint(7), 'kein Eintrag');
  Assert.IsFalse(mBar.PartEnabled(mBar.PartAt(-5, -5)), 'außerhalb');
end;

type
  /// <summary>Hält fest, welche Ereignisse der Leiste ankamen.</summary>
  TActivityBarProbe = class
  public
    FItem: string;
    FMenuId: string;
    FMenus: Integer;
    FMore: Integer;
    FServer: Integer;
    FSettings: Integer;
  end;

procedure WireActivityBar(const ABar: TAtlasActivityBar; const AProbe: TActivityBarProbe);
begin
  ABar.OnItem :=
    procedure(const AId: string)
    begin
      AProbe.FItem := AId;
    end;
  ABar.OnItemMenu :=
    procedure(const AId: string; const APoint: TPoint)
    begin
      AProbe.FMenuId := AId;
      Inc(AProbe.FMenus);
    end;
  ABar.OnMore :=
    procedure(APoint: TPoint)
    begin
      Inc(AProbe.FMore);
    end;
  ABar.OnServer :=
    procedure
    begin
      Inc(AProbe.FServer);
    end;
  ABar.OnSettings :=
    procedure(APoint: TPoint)
    begin
      Inc(AProbe.FSettings);
    end;
end;

procedure TAtlasActivityBarTests.ClicksReachTheirEvents;
var
  mBar: TActivityBarAccess;
  mProbe: TActivityBarProbe;
begin
  mBar := TActivityBarAccess(FBar);
  mProbe := TActivityBarProbe.Create;
  try
    WireActivityBar(FBar, mProbe);
    FBar.SetView(Sample(2));
    mBar.PartClicked(1, [], 0, 0);
    Assert.AreEqual('item1', mProbe.FItem);
    mBar.PartClicked(TAtlasActivityBar.cPartServer, [], 0, 0);
    Assert.AreEqual(1, mProbe.FServer);
    mBar.PartClicked(TAtlasActivityBar.cPartSettings, [], 0, 0);
    Assert.AreEqual(1, mProbe.FSettings);
    mBar.PartClicked(TAtlasActivityBar.cPartMore, [], 0, 0);
    Assert.AreEqual(1, mProbe.FMore);
    mProbe.FItem := '';
    mBar.PartClicked(5, [], 0, 0);
    Assert.AreEqual('', mProbe.FItem, 'kein Eintrag');
    mBar.ContextMenu(Point(1, 1), 0);
    Assert.AreEqual('item0', mProbe.FMenuId);
    mBar.ContextMenu(Point(1, 1), TAtlasActivityBar.cPartSettings);
    Assert.AreEqual('', mProbe.FMenuId, 'Leiste statt Eintrag');
    Assert.AreEqual(2, mProbe.FMenus);
  finally
    FBar.OnItem := nil;
    FBar.OnItemMenu := nil;
    FBar.OnMore := nil;
    FBar.OnServer := nil;
    FBar.OnSettings := nil;
    mProbe.Free;
  end;
end;

procedure TAtlasActivityBarTests.SameViewIsSame;
var
  mView, mOther: TAtlasActivityBarView;
begin
  mView := Sample(2);
  mOther := Sample(2);
  Assert.IsTrue(mView.SameAs(mOther));
  mOther.Items[1].Badge := '3';
  Assert.IsFalse(mView.SameAs(mOther), 'Plakette');
  mOther := Sample(2);
  mOther.ServerState := TAtlasStatusState.Red;
  Assert.IsFalse(mView.SameAs(mOther), 'Serverstand');
  Assert.IsFalse(mView.SameAs(Sample(3)), 'Anzahl');
  FBar.SetView(mView);
  Assert.AreEqual(2, Integer(Length(FBar.View.Items)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityBarTests);

end.
