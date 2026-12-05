unit Atlas.IDE.Base.Core.Modules.ActivityItem.Tests;

// Eintrag einer Aktivitätsleiste aus Methodenreferenzen (#3055): Teile werden gerufen, fehlende tun nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasActivityItemTests = class
  public
    [Test]
    procedure CallsParts;
    [Test]
    procedure MissingPartsDoNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.ActivityItem;

type
  /// <summary>Was die Teile gesehen haben.</summary>
  TCalls = class
  public
    FShown: Boolean;
    FHidden: Boolean;
    FDocked: string;
  end;

function PartsOf(ACalls: TCalls): TAtlasActivityItemParts;
begin
  Result := Default(TAtlasActivityItemParts);
  Result.Info := TAtlasActivityItem.NewInfo('atlas.test', 'Test', $E721, TAtlasActivitySide.Right, 30);
  Result.IsShown :=
    function: Boolean
    begin
      Result := ACalls.FShown;
    end;
  Result.Show :=
    procedure
    begin
      ACalls.FShown := True;
    end;
  Result.Hide :=
    procedure
    begin
      ACalls.FHidden := True;
    end;
  Result.DockTo :=
    procedure(ASide: TAtlasActivitySide)
    begin
      if ASide = TAtlasActivitySide.Left then
      begin
        ACalls.FDocked := 'left';
      end
      else
      begin
        ACalls.FDocked := 'right';
      end;
    end;
  Result.Badge :=
    function: Integer
    begin
      Result := 7;
    end;
end;

{ TAtlasActivityItemTests }

procedure TAtlasActivityItemTests.CallsParts;
var
  mCalls: TCalls;
  mItem: IAtlasActivityItem;
begin
  mCalls := TCalls.Create;
  try
    mItem := TAtlasActivityItem.Create(PartsOf(mCalls));
    Assert.AreEqual('atlas.test', mItem.Info.Id);
    Assert.AreEqual('Test', mItem.Info.Caption);
    Assert.AreEqual($E721, mItem.Info.Glyph);
    Assert.IsTrue(mItem.Info.DefaultSide = TAtlasActivitySide.Right);
    Assert.AreEqual(30, mItem.Info.Order);
    Assert.AreEqual('', mItem.Info.Shortcut);
    Assert.IsFalse(mItem.IsShown);
    mItem.Show;
    Assert.IsTrue(mItem.IsShown);
    mItem.Hide;
    Assert.IsTrue(mCalls.FHidden);
    mItem.DockTo(TAtlasActivitySide.Left);
    Assert.AreEqual('left', mCalls.FDocked);
    Assert.AreEqual(7, mItem.Badge);
    mItem := nil;
  finally
    mCalls.FDocked := '';
    mCalls.Free;
  end;
end;

procedure TAtlasActivityItemTests.MissingPartsDoNothing;
var
  mParts: TAtlasActivityItemParts;
  mItem: IAtlasActivityItem;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info.Id := 'atlas.empty';
  mItem := TAtlasActivityItem.Create(mParts);
  mItem.Show;
  mItem.Hide;
  mItem.DockTo(TAtlasActivitySide.Right);
  Assert.IsFalse(mItem.IsShown);
  Assert.AreEqual(0, mItem.Badge);
  Assert.AreEqual('atlas.empty', mItem.Info.Id);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityItemTests);

end.
