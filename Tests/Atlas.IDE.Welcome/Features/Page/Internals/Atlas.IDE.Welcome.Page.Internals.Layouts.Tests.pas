unit Atlas.IDE.Welcome.Page.Internals.Layouts.Tests;

// Tests der benannten Layouts der Willkommensseite ohne VCL (#767): Vorgabe, Anlegen, Umbenennen, Löschen und JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeLayoutsTests = class
  public
    [Test]
    procedure DefaultIsStoredEmpty;
    [Test]
    procedure AddRenameDeleteAndActivate;
    [Test]
    procedure TwoLayoutsRoundTrip;
    [Test]
    procedure InvalidEntriesAreDropped;
    [Test]
    procedure UniqueNameCounts;
  end;

implementation

uses
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Page.Internals.Layouts,
  Atlas.IDE.Welcome.Page.Internals.Layout,
  System.SysUtils;

function Joined(const AIds: TArray<string>): string;
begin
  Result := string.Join(',', AIds);
end;

/// <summary>Übernimmt ANext nach ATarget, wenn AOk. Die Bearbeitungen liefern ihr Ergebnis als out-Parameter;
/// der darf nicht die Variable sein, auf der sie aufgerufen werden (er wird beim Aufruf geleert).</summary>
function Step(AOk: Boolean; var ATarget: TAtlasWelcomeLayouts; const ANext: TAtlasWelcomeLayouts): Boolean;
begin
  Result := AOk;
  if AOk then
  begin
    ATarget := ANext;
  end;
end;

{ TAtlasWelcomeLayoutsTests }

procedure TAtlasWelcomeLayoutsTests.DefaultIsStoredEmpty;
var
  mLayouts: TAtlasWelcomeLayouts;
begin
  mLayouts := TAtlasWelcomeLayouts.Defaults;
  Assert.IsTrue(mLayouts.IsDefault);
  Assert.AreEqual('', mLayouts.ToJson);
  Assert.AreEqual(TAtlasWelcomeLayout.cDefaultName, mLayouts.ActiveName);
  mLayouts := TAtlasWelcomeLayouts.FromJson('', 'gibt es nicht');
  Assert.AreEqual(1, Integer(Length(mLayouts.Items)));
  Assert.AreEqual(0, mLayouts.Active);
  // Sichtbarkeit steht in den Einstellungen und zählt nicht als Änderung.
  mLayouts := mLayouts.WithCurrent(mLayouts.Current.WithVisible(TAtlasWelcomeIds.cTests, False));
  Assert.IsTrue(mLayouts.IsDefault);
  mLayouts := mLayouts.WithCurrent(mLayouts.Current.WithColumns(3));
  Assert.IsFalse(mLayouts.IsDefault);
end;

procedure TAtlasWelcomeLayoutsTests.AddRenameDeleteAndActivate;
var
  mLayouts, mChanged, mNext: TAtlasWelcomeLayouts;
begin
  Assert.IsTrue(TAtlasWelcomeLayouts.Defaults.Added('Arbeit', mLayouts));
  Assert.AreEqual('Standard,Arbeit', Joined(mLayouts.Names));
  Assert.AreEqual('Arbeit', mLayouts.ActiveName, 'das neue Layout ist aktiv');
  Assert.IsFalse(mLayouts.Added('arbeit', mChanged), 'Namen ohne Rücksicht auf Groß- und Kleinschreibung');
  Assert.IsFalse(mLayouts.Added('  ', mChanged));
  Assert.IsTrue(Step(mLayouts.Added(' Präsentation ', mNext), mLayouts, mNext));
  Assert.AreEqual('Präsentation', mLayouts.ActiveName);
  Assert.IsTrue(Step(mLayouts.Renamed('Vortrag', mNext), mLayouts, mNext));
  Assert.AreEqual('Standard,Arbeit,Vortrag', Joined(mLayouts.Names));
  Assert.IsFalse(mLayouts.Renamed('Standard', mChanged));
  Assert.IsTrue(mLayouts.Renamed('VORTRAG', mChanged), 'nur die Schreibung ändern');
  Assert.IsTrue(mLayouts.Activated('arbeit', mChanged));
  Assert.AreEqual(1, mChanged.Active);
  Assert.IsFalse(mLayouts.Activated('Fehlt', mChanged));
  Assert.IsTrue(Step(mLayouts.Deleted(mNext), mLayouts, mNext));
  Assert.AreEqual('Standard,Arbeit', Joined(mLayouts.Names));
  Assert.AreEqual('Arbeit', mLayouts.ActiveName, 'danach das vorige');
  Assert.IsTrue(Step(mLayouts.Activated('Standard', mNext), mLayouts, mNext));
  Assert.IsTrue(Step(mLayouts.Deleted(mNext), mLayouts, mNext));
  Assert.AreEqual('Arbeit', mLayouts.ActiveName);
  Assert.IsFalse(mLayouts.Deleted(mChanged), 'das letzte Layout bleibt');
end;

procedure TAtlasWelcomeLayoutsTests.TwoLayoutsRoundTrip;
var
  mLayouts, mLoaded, mNext: TAtlasWelcomeLayouts;
begin
  // Akzeptanz: zwei Layouts „Arbeit“ und „Präsentation“.
  mLayouts := TAtlasWelcomeLayouts.Defaults;
  Assert.IsTrue(Step(mLayouts.Renamed('Arbeit', mNext), mLayouts, mNext));
  mLayouts := mLayouts.WithCurrent(mLayouts.Current.MovedTo(TAtlasWelcomeIds.cState, 0, TAtlasWelcomeIds.cContinue));
  Assert.IsTrue(Step(mLayouts.Added('Präsentation', mNext), mLayouts, mNext));
  mLayouts := mLayouts.WithCurrent(mLayouts.Current.WithColumns(1).WithVisible(TAtlasWelcomeIds.cTests, False));
  Assert.AreEqual('Präsentation', mLayouts.ActiveName, 'WithCurrent behält den Namen');
  mLoaded := TAtlasWelcomeLayouts.FromJson(mLayouts.ToJson, 'präsentation');
  Assert.AreEqual('Arbeit,Präsentation', Joined(mLoaded.Names));
  Assert.AreEqual(1, mLoaded.Active);
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mLayouts.Items[0], mLoaded.Items[0]));
  Assert.IsTrue(TAtlasWelcomeLayout.Same(mLayouts.Items[1], mLoaded.Items[1]));
  Assert.AreEqual(1, mLoaded.Current.Columns);
end;

procedure TAtlasWelcomeLayoutsTests.InvalidEntriesAreDropped;
var
  mLayouts: TAtlasWelcomeLayouts;
begin
  mLayouts := TAtlasWelcomeLayouts.FromJson('[{"name":"A","slots":[{"id":"atlas.state","column":1}]},' +
    '{"name":"a","slots":[{"id":"atlas.news"}]},5,{"name":" ","slots":[]},{"name":"B"}]', 'B');
  Assert.AreEqual('A', Joined(mLayouts.Names));
  Assert.AreEqual(0, mLayouts.Active, 'unbekanntes aktives Layout: das erste');
  mLayouts := TAtlasWelcomeLayouts.FromJson('[]', '');
  Assert.IsTrue(mLayouts.IsDefault);
  mLayouts := TAtlasWelcomeLayouts.FromJson('{"name":"A"}', '');
  Assert.IsTrue(mLayouts.IsDefault);
  mLayouts := TAtlasWelcomeLayouts.FromJson('kein JSON', 'A');
  Assert.IsTrue(mLayouts.IsDefault);
end;

procedure TAtlasWelcomeLayoutsTests.UniqueNameCounts;
var
  mLayouts, mNext: TAtlasWelcomeLayouts;
begin
  mLayouts := TAtlasWelcomeLayouts.Defaults;
  Assert.AreEqual('Arbeit', mLayouts.UniqueName('Arbeit'));
  Assert.AreEqual('Standard 2', mLayouts.UniqueName('Standard'));
  Assert.IsTrue(Step(mLayouts.Added('Standard 2', mNext), mLayouts, mNext));
  Assert.AreEqual('standard 3', mLayouts.UniqueName('standard'));
  Assert.IsFalse(TAtlasWelcomeLayouts.ValidName(' '));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeLayoutsTests);

end.
