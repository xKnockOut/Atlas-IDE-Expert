unit Atlas.IDE.Build.TabMarkers.Hosting.Strip.Tests;

// Zugriff auf das Steuerelement der Reiter (#563), ohne IDE: Ein nachgebautes Steuerelement mit der veröffentlichten
// Eigenschaft „Tabs“ und der Methode ItemRect wird erkannt; fehlt eines von beiden, nennt Probe den Grund. Die
// nachgebauten Steuerelemente nutzen auch die Tests des Hakens und des Dienstes.

interface

uses
  DUnitX.TestFramework,
  System.Classes,
  System.Types,
  Vcl.Controls;

type
  /// <summary>Wie das Steuerelement der IDE: veröffentlichte Eigenschaft „Tabs“, ItemRect(Index) je Reiter 58 Pixel
  /// breit im Abstand von 60.</summary>
  TFakeTabControl = class(TCustomControl)
  private
    FTabs: TStrings;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function ItemRect(AIndex: Integer): TRect;
  published
    property Tabs: TStrings read FTabs;
  end;

  /// <summary>Hat Reiter, aber kein ItemRect.</summary>
  TFakeTabControlWithoutRect = class(TCustomControl)
  private
    FTabs: TStrings;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  published
    property Tabs: TStrings read FTabs;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTabStripTests = class
  public
    [Test]
    procedure ProbeAcceptsTabControl;
    [Test]
    procedure ProbeRejectsNonWindow;
    [Test]
    procedure ProbeRejectsControlWithoutTabs;
    [Test]
    procedure ProbeRejectsControlWithoutItemRect;
    [Test]
    procedure RectOfAnswersWithItemRect;
    [Test]
    procedure IndexAtFindsTheTabUnderThePoint;
    [Test]
    procedure IndexAtOutsideIsMinusOne;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.TabMarkers.Hosting.Strip;

{ TFakeTabControl }

constructor TFakeTabControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTabs := TStringList.Create;
end;

destructor TFakeTabControl.Destroy;
begin
  FreeAndNil(FTabs);
  inherited Destroy;
end;

function TFakeTabControl.ItemRect(AIndex: Integer): TRect;
begin
  Result := TRect.Create(AIndex * 60, 0, AIndex * 60 + 58, 20);
end;

{ TFakeTabControlWithoutRect }

constructor TFakeTabControlWithoutRect.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTabs := TStringList.Create;
end;

destructor TFakeTabControlWithoutRect.Destroy;
begin
  FreeAndNil(FTabs);
  inherited Destroy;
end;

{ TAtlasTabStripTests }

procedure TAtlasTabStripTests.ProbeAcceptsTabControl;
var
  mControl: TFakeTabControl;
  mStrip: TAtlasTabStrip;
  mReason: string;
  mCaptions: TArray<string>;
begin
  mControl := TFakeTabControl.Create(nil);
  try
    mControl.Tabs.Add('A.pas');
    mControl.Tabs.Add('B.pas');
    mStrip := TAtlasTabStrip.Probe(mControl, mReason);
    try
      Assert.IsNotNull(mStrip, mReason);
      Assert.AreEqual('', mReason);
      mCaptions := mStrip.Captions;
      Assert.AreEqual(2, Integer(Length(mCaptions)));
      Assert.AreEqual('B.pas', mCaptions[1]);
    finally
      mStrip.Free;
    end;
  finally
    mControl.Free;
  end;
end;

procedure TAtlasTabStripTests.ProbeRejectsNonWindow;
var
  mComponent: TComponent;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mComponent := TComponent.Create(nil);
  try
    mStrip := TAtlasTabStrip.Probe(mComponent, mReason);
    Assert.IsNull(mStrip);
    Assert.AreNotEqual('', mReason);
  finally
    mComponent.Free;
  end;
end;

procedure TAtlasTabStripTests.ProbeRejectsControlWithoutTabs;
var
  mControl: TCustomControl;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mControl := TCustomControl.Create(nil);
  try
    mStrip := TAtlasTabStrip.Probe(mControl, mReason);
    Assert.IsNull(mStrip);
    Assert.IsTrue(Pos('Tabs', mReason) > 0, 'Grund nennt die fehlende Eigenschaft: ' + mReason);
  finally
    mControl.Free;
  end;
end;

procedure TAtlasTabStripTests.ProbeRejectsControlWithoutItemRect;
var
  mControl: TFakeTabControlWithoutRect;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mControl := TFakeTabControlWithoutRect.Create(nil);
  try
    mStrip := TAtlasTabStrip.Probe(mControl, mReason);
    Assert.IsNull(mStrip);
    Assert.IsTrue(Pos('ItemRect', mReason) > 0, 'Grund nennt die fehlende Methode: ' + mReason);
  finally
    mControl.Free;
  end;
end;

procedure TAtlasTabStripTests.RectOfAnswersWithItemRect;
var
  mControl: TFakeTabControl;
  mStrip: TAtlasTabStrip;
  mReason: string;
  mRect: TRect;
begin
  mControl := TFakeTabControl.Create(nil);
  try
    mStrip := TAtlasTabStrip.Probe(mControl, mReason);
    try
      mRect := mStrip.RectOf(2);
      Assert.AreEqual(120, mRect.Left);
      Assert.AreEqual(178, mRect.Right);
      Assert.AreEqual(20, mRect.Bottom);
      Assert.AreEqual(0, mStrip.Failures);
    finally
      mStrip.Free;
    end;
  finally
    mControl.Free;
  end;
end;

procedure TAtlasTabStripTests.IndexAtFindsTheTabUnderThePoint;
var
  mControl: TFakeTabControl;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mControl := TFakeTabControl.Create(nil);
  try
    mControl.Tabs.Add('A.pas');
    mControl.Tabs.Add('B.pas');
    mControl.Tabs.Add('C.pas');
    mStrip := TAtlasTabStrip.Probe(mControl, mReason);
    try
      Assert.AreEqual(0, mStrip.IndexAt(Point(10, 5)));
      Assert.AreEqual(1, mStrip.IndexAt(Point(70, 5)));
      Assert.AreEqual(2, mStrip.IndexAt(Point(150, 19)));
    finally
      mStrip.Free;
    end;
  finally
    mControl.Free;
  end;
end;

procedure TAtlasTabStripTests.IndexAtOutsideIsMinusOne;
var
  mControl: TFakeTabControl;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mControl := TFakeTabControl.Create(nil);
  try
    mControl.Tabs.Add('A.pas');
    mStrip := TAtlasTabStrip.Probe(mControl, mReason);
    try
      Assert.AreEqual(-1, mStrip.IndexAt(Point(59, 5)), 'Lücke zwischen den Reitern');
      Assert.AreEqual(-1, mStrip.IndexAt(Point(10, 40)), 'unterhalb');
    finally
      mStrip.Free;
    end;
  finally
    mControl.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTabStripTests);

end.
