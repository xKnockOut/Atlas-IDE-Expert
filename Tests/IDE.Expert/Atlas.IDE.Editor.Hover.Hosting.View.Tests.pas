unit Atlas.IDE.Editor.Hover.Hosting.View.Tests;

// Inhalt des Hover-Tooltips (Atlas.IDE.Editor.Hover.Hosting.View): Vorgaben und Schalter der published-Mitglieder (#110).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  THoverViewTests = class
  public
    [Test]
    procedure CreateKeepsDataAndUnknownUsages;
    [Test]
    procedure ToggleFlipsOnlyItsSwitch;
    /// <summary>Jeder Schalter kippt genau seinen Wert hin und zurück.</summary>
    [Test]
    procedure ToggleFlipsEverySwitch;
    /// <summary>„Fehlalarm melden …“ nur mit Quelle, und nur wenn die Quelle zustimmt.</summary>
    [Test]
    procedure FalseAlarmOfferedOnlyWhenSourceAgrees;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Hosting.View;

{ THoverViewTests }

procedure THoverViewTests.CreateKeepsDataAndUnknownUsages;
var
  mData: TAtlasHoverData;
  mView: TAtlasHoverView;
begin
  mData := Default(TAtlasHoverData);
  mData.UnitName := 'Vcl.Forms';
  mView := TAtlasHoverView.Create(mData);
  Assert.AreEqual('Vcl.Forms', mView.Data.UnitName);
  Assert.AreEqual(-1, mView.UsagesCount);
  Assert.AreEqual(0, Integer(Length(mView.Problems)));
  Assert.AreEqual(0, Integer(Length(mView.Explanations)));
end;

procedure THoverViewTests.ToggleFlipsOnlyItsSwitch;
var
  mView: TAtlasHoverView;
begin
  mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
  mView.Toggle(TAtlasHoverPublishedToggle.ShowInherited);
  Assert.IsTrue(mView.HideInherited);
  Assert.IsFalse(mView.OnlyDefaults);
  mView.Toggle(TAtlasHoverPublishedToggle.MoreEvents);
  Assert.IsTrue(mView.AllEvents);
  Assert.IsFalse(mView.AllProperties);
  mView.Toggle(TAtlasHoverPublishedToggle.ShowInherited);
  Assert.IsFalse(mView.HideInherited);
end;

function Switches(const AView: TAtlasHoverView): string;
const
  cMark: array[Boolean] of Char = ('0', '1');
begin
  Result := cMark[AView.HideInherited] + cMark[AView.OnlyDefaults] + cMark[AView.PropertiesCollapsed] +
    cMark[AView.EventsCollapsed] + cMark[AView.AllProperties] + cMark[AView.AllEvents] +
    cMark[AView.AllMembersView] + cMark[AView.TypeMethodsOpen] + cMark[AView.AllTypeMembers];
end;

procedure THoverViewTests.ToggleFlipsEverySwitch;
const
  cAfter: array[TAtlasHoverPublishedToggle] of string = ('100000000', '010000000', '001000000', '000100000',
    '000010000', '000001000', '000000100', '000000010', '000000001');
var
  mToggle: TAtlasHoverPublishedToggle;
  mView: TAtlasHoverView;
begin
  for mToggle := Low(TAtlasHoverPublishedToggle) to High(TAtlasHoverPublishedToggle) do
  begin
    mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
    Assert.AreEqual('000000000', Switches(mView), 'Vorgabe');
    mView.Toggle(mToggle);
    Assert.AreEqual(cAfter[mToggle], Switches(mView), 'Schalter ' + IntToStr(Ord(mToggle)));
    mView.Toggle(mToggle);
    Assert.AreEqual('000000000', Switches(mView), 'zurück, Schalter ' + IntToStr(Ord(mToggle)));
  end;
end;

procedure THoverViewTests.FalseAlarmOfferedOnlyWhenSourceAgrees;
var
  mSaved: TFunc<Boolean>;
begin
  mSaved := TAtlasHoverFalseAlarm.Source;
  try
    TAtlasHoverFalseAlarm.Source := nil;
    Assert.IsFalse(TAtlasHoverFalseAlarm.Offered, 'ohne Quelle');
    TAtlasHoverFalseAlarm.Source :=
      function: Boolean
      begin
        Result := False;
      end;
    Assert.IsFalse(TAtlasHoverFalseAlarm.Offered, 'Quelle lehnt ab');
    TAtlasHoverFalseAlarm.Source :=
      function: Boolean
      begin
        Result := True;
      end;
    Assert.IsTrue(TAtlasHoverFalseAlarm.Offered, 'Quelle stimmt zu');
  finally
    TAtlasHoverFalseAlarm.Source := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(THoverViewTests);

end.
