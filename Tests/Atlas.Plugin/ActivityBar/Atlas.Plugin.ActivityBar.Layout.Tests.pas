unit Atlas.Plugin.ActivityBar.Layout.Tests;

// Aktivitätsleisten (#3055), Belegung: Einstellung lesen und schreiben, gelistete Einträge vor den übrigen
// bekannten, Verschieben zwischen und in den Leisten, Aus- und Einblenden, Klick in den Modi Toggle und Switch,
// Text der Plakette; Ziehen an eine Stelle, Andocken beim Klick und Bereinigen beim Wechsel nach Switch; Belegung je
// Kontext (Designer, Editor, Debugger) samt Übernahme der alten Einstellung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasActivityLayoutTests = class
  public
    [Test]
    procedure ParseKeepsValidEntriesOnce;
    [Test]
    procedure FormatRoundTrips;
    [Test]
    procedure ResolvePutsListedFirstAndKeepsUnknown;
    [Test]
    procedure MissingFollowOrderThenId;
    [Test]
    procedure VisibleAndHiddenPerSide;
    [Test]
    procedure MoveToSideAppendsAndShows;
    [Test]
    procedure MoveBySwapsWithVisibleNeighbour;
    [Test]
    procedure SetHiddenKeepsPlace;
    [Test]
    procedure FindOnlyKnown;
    [Test]
    procedure ClickToggleAndSwitch;
    [Test]
    procedure ModeAndBadgeTexts;
    [Test]
    procedure MoveToPlacesWithinAndAcrossBars;
    [Test]
    procedure ClickDocksOncePerSideInToggle;
    [Test]
    procedure SwitchExtrasKeepFirst;
    [Test]
    procedure DockMemoryRemembersKeys;
    [Test]
    procedure ContextDebuggerBeforeDesigner;
    [Test]
    procedure ResolveUsesContextDefaultHidden;
    [Test]
    procedure LegacyTextAppliesToAllContexts;
    [Test]
    procedure WithContextWritesAllSections;
    [Test]
    procedure WithContextResetKeepsOthers;
    [Test]
    procedure NormalizeSections;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.ActivityBar.Contract,
  Atlas.Plugin.ActivityBar.Layout;

const
  cLeft = TAtlasActivitySide.Left;
  cRight = TAtlasActivitySide.Right;

/// <summary>Vier bekannte Einträge: links a (10) und b (20), rechts c (10) und d (20).</summary>
function Known: TAtlasActivityEntries;
begin
  Result := TAtlasActivityEntries.Create(
    TAtlasActivityEntry.Create('b', cLeft, 20),
    TAtlasActivityEntry.Create('a', cLeft, 10),
    TAtlasActivityEntry.Create('d', cRight, 20),
    TAtlasActivityEntry.Create('c', cRight, 10));
end;

function Joined(const AIds: TArray<string>): string;
begin
  Result := string.Join(',', AIds);
end;

{ TAtlasActivityLayoutTests }

procedure TAtlasActivityLayoutTests.ParseKeepsValidEntriesOnce;
var
  mPlacements: TAtlasActivityPlacements;
begin
  mPlacements := TAtlasActivityLayout.Parse(' a:left , b:RIGHT:hidden,c,d:top,e:left:x,:left,A:right,f:left:hidden:x');
  Assert.AreEqual(2, Integer(Length(mPlacements)), 'nur a und b gültig, A doppelt');
  Assert.AreEqual('a', mPlacements[0].Id);
  Assert.IsTrue(mPlacements[0].Side = cLeft, 'a links');
  Assert.IsFalse(mPlacements[0].Hidden);
  Assert.AreEqual('b', mPlacements[1].Id);
  Assert.IsTrue(mPlacements[1].Side = cRight, 'b rechts');
  Assert.IsTrue(mPlacements[1].Hidden, 'b ausgeblendet');
  Assert.AreEqual(0, Integer(Length(TAtlasActivityLayout.Parse(''))), 'leer');
end;

procedure TAtlasActivityLayoutTests.FormatRoundTrips;
const
  cText = 'a:left,b:right:hidden';
begin
  Assert.AreEqual(cText, TAtlasActivityLayout.Format(TAtlasActivityLayout.Parse(cText)));
  Assert.AreEqual(cText, TAtlasActivityLayout.Normalize(' a : left ,b:Right:HIDDEN,x,a:right'));
  Assert.AreEqual('', TAtlasActivityLayout.Normalize('kaputt'));
end;

procedure TAtlasActivityLayoutTests.ResolvePutsListedFirstAndKeepsUnknown;
var
  mResolved: TAtlasActivityPlacements;
begin
  // „gone“ gehört zu einem Modul, das gerade fehlt: Es bleibt in der Liste, damit es beim Zurückschreiben nicht
  // verloren geht.
  mResolved := TAtlasActivityLayout.Resolve(Known, TAtlasActivityLayout.Parse('d:left,gone:right,b:left:hidden'));
  Assert.AreEqual('d:left,gone:right,b:left:hidden,a:left,c:right', TAtlasActivityLayout.Format(mResolved));
end;

procedure TAtlasActivityLayoutTests.MissingFollowOrderThenId;
var
  mEntries: TAtlasActivityEntries;
begin
  mEntries := TAtlasActivityEntries.Create(
    TAtlasActivityEntry.Create('zeta', cLeft, 10),
    TAtlasActivityEntry.Create('Alpha', cLeft, 10),
    TAtlasActivityEntry.Create('first', cLeft, 5),
    TAtlasActivityEntry.Create('', cLeft, 1));
  Assert.AreEqual('first:left,Alpha:left,zeta:left',
    TAtlasActivityLayout.Format(TAtlasActivityLayout.Resolve(mEntries, nil)), 'leere Kennung fällt weg');
end;

procedure TAtlasActivityLayoutTests.VisibleAndHiddenPerSide;
var
  mPlacements: TAtlasActivityPlacements;
begin
  mPlacements := TAtlasActivityLayout.Parse('gone:left,c:left,a:left:hidden');
  Assert.AreEqual('c,b', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)), 'ohne gone, ohne a');
  Assert.AreEqual('d', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cRight)));
  Assert.AreEqual('a', Joined(TAtlasActivityLayout.Hidden(Known, mPlacements)));
  Assert.AreEqual('a,b', Joined(TAtlasActivityLayout.Visible(Known, nil, cLeft)), 'Vorgabe');
  Assert.AreEqual('c,d', Joined(TAtlasActivityLayout.Visible(Known, nil, cRight)), 'Vorgabe');
end;

procedure TAtlasActivityLayoutTests.MoveToSideAppendsAndShows;
var
  mPlacements: TAtlasActivityPlacements;
begin
  mPlacements := TAtlasActivityLayout.Parse('a:left:hidden');
  mPlacements := TAtlasActivityLayout.MoveToSide(Known, mPlacements, 'A', cRight);
  Assert.AreEqual('c,d,a', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cRight)), 'hinten, sichtbar');
  Assert.AreEqual('b', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)));
  Assert.AreEqual(0, Integer(Length(TAtlasActivityLayout.Hidden(Known, mPlacements))));
  // Unbekanntes bleibt unverändert.
  Assert.AreEqual(TAtlasActivityLayout.Format(mPlacements),
    TAtlasActivityLayout.Format(TAtlasActivityLayout.MoveToSide(Known, mPlacements, 'x', cLeft)));
end;

procedure TAtlasActivityLayoutTests.MoveBySwapsWithVisibleNeighbour;
var
  mPlacements: TAtlasActivityPlacements;
begin
  // b ist ausgeblendet und wird übersprungen: a tauscht mit c, das links liegt.
  mPlacements := TAtlasActivityLayout.Parse('a:left,b:left:hidden,c:left');
  Assert.IsFalse(TAtlasActivityLayout.CanMove(Known, mPlacements, 'a', -1), 'oben');
  Assert.IsTrue(TAtlasActivityLayout.CanMove(Known, mPlacements, 'a', 1));
  Assert.IsFalse(TAtlasActivityLayout.CanMove(Known, mPlacements, 'c', 1), 'unten');
  Assert.IsFalse(TAtlasActivityLayout.CanMove(Known, mPlacements, 'b', 1), 'ausgeblendet');
  Assert.IsFalse(TAtlasActivityLayout.CanMove(Known, mPlacements, 'a', 0), 'ohne Schritt');
  Assert.IsFalse(TAtlasActivityLayout.CanMove(Known, mPlacements, 'x', 1), 'unbekannt');
  mPlacements := TAtlasActivityLayout.MoveBy(Known, mPlacements, 'a', 1);
  Assert.AreEqual('c:left,b:left:hidden,a:left,d:right', TAtlasActivityLayout.Format(mPlacements));
  mPlacements := TAtlasActivityLayout.MoveBy(Known, mPlacements, 'c', -1);
  Assert.AreEqual('c:left,b:left:hidden,a:left,d:right', TAtlasActivityLayout.Format(mPlacements), 'unverändert');
end;

procedure TAtlasActivityLayoutTests.SetHiddenKeepsPlace;
var
  mPlacements: TAtlasActivityPlacements;
begin
  mPlacements := TAtlasActivityLayout.SetHidden(Known, nil, 'a', True);
  Assert.AreEqual('a:left:hidden,c:right,b:left,d:right', TAtlasActivityLayout.Format(mPlacements));
  mPlacements := TAtlasActivityLayout.SetHidden(Known, mPlacements, 'a', False);
  Assert.AreEqual('a,b', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)), 'an alter Stelle');
end;

procedure TAtlasActivityLayoutTests.FindOnlyKnown;
var
  mPlacement: TAtlasActivityPlacement;
begin
  Assert.IsTrue(TAtlasActivityLayout.Find(Known, TAtlasActivityLayout.Parse('c:left:hidden'), 'c', mPlacement));
  Assert.IsTrue(mPlacement.Side = cLeft, 'Lage aus der Einstellung');
  Assert.IsTrue(mPlacement.Hidden);
  Assert.IsFalse(TAtlasActivityLayout.Find(Known, TAtlasActivityLayout.Parse('gone:left'), 'gone', mPlacement),
    'fehlendes Modul');
end;

procedure TAtlasActivityLayoutTests.ClickToggleAndSwitch;
var
  mClick: TAtlasActivityClick;
  mShown: TArray<string>;
begin
  mShown := TArray<string>.Create('a', 'b');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Toggle, 'c', False, True, mShown);
  Assert.IsTrue(mClick.Show, 'zeigen');
  Assert.AreEqual(0, Integer(Length(mClick.HideOthers)), 'Toggle lässt die anderen');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Toggle, 'a', True, True, mShown);
  Assert.IsFalse(mClick.Show, 'ausblenden');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Switch, 'A', False, True, mShown);
  Assert.IsTrue(mClick.Show);
  Assert.AreEqual('b', Joined(mClick.HideOthers), 'Switch blendet die anderen derselben Leiste aus');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Switch, 'a', True, True, mShown);
  Assert.IsFalse(mClick.Show);
  Assert.AreEqual(0, Integer(Length(mClick.HideOthers)), 'Ausblenden lässt die anderen');
end;

procedure TAtlasActivityLayoutTests.ModeAndBadgeTexts;
begin
  Assert.IsTrue(TAtlasActivityLayout.ModeOf(' Switch ') = TAtlasActivityMode.Switch);
  Assert.IsTrue(TAtlasActivityLayout.ModeOf('irgendwas') = TAtlasActivityMode.Toggle, 'Unbekanntes');
  Assert.AreEqual('switch', TAtlasActivityLayout.ModeText(TAtlasActivityMode.Switch));
  Assert.AreEqual('toggle', TAtlasActivityLayout.ModeText(TAtlasActivityMode.Toggle));
  Assert.AreEqual('left', TAtlasActivityLayout.SideText(cLeft));
  Assert.AreEqual('right', TAtlasActivityLayout.SideText(cRight));
  Assert.AreEqual('', TAtlasActivityLayout.BadgeText(0));
  Assert.AreEqual('', TAtlasActivityLayout.BadgeText(-3));
  Assert.AreEqual('7', TAtlasActivityLayout.BadgeText(7));
  Assert.AreEqual('99', TAtlasActivityLayout.BadgeText(99));
  Assert.AreEqual('99+', TAtlasActivityLayout.BadgeText(100));
end;

procedure TAtlasActivityLayoutTests.MoveToPlacesWithinAndAcrossBars;
var
  mPlacements: TAtlasActivityPlacements;
begin
  // Links a, b; rechts c, d (Vorgabe). a hinter b ziehen: Stelle 2 zählt a selbst noch mit.
  mPlacements := TAtlasActivityLayout.MoveTo(Known, nil, 'a', cLeft, 2);
  Assert.AreEqual('b,a', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)), 'nach unten');
  mPlacements := TAtlasActivityLayout.MoveTo(Known, mPlacements, 'a', cLeft, 0);
  Assert.AreEqual('a,b', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)), 'nach oben');
  mPlacements := TAtlasActivityLayout.MoveTo(Known, mPlacements, 'b', cRight, 1);
  Assert.AreEqual('c,b,d', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cRight)), 'in die andere Leiste');
  Assert.AreEqual('a', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)));
  mPlacements := TAtlasActivityLayout.MoveTo(Known, mPlacements, 'a', cRight, 99);
  Assert.AreEqual('c,b,d,a', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cRight)), 'ans Ende');
  Assert.AreEqual('', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)), 'links leer');
  mPlacements := TAtlasActivityLayout.MoveTo(Known, mPlacements, 'd', cLeft, 5);
  Assert.AreEqual('d', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)), 'in leere Leiste');
  // Ausgeblendetes wird beim Ziehen sichtbar; Unbekanntes bleibt unverändert.
  mPlacements := TAtlasActivityLayout.SetHidden(Known, mPlacements, 'c', True);
  mPlacements := TAtlasActivityLayout.MoveTo(Known, mPlacements, 'c', cLeft, 0);
  Assert.AreEqual('c,d', Joined(TAtlasActivityLayout.Visible(Known, mPlacements, cLeft)));
  Assert.AreEqual(TAtlasActivityLayout.Format(mPlacements),
    TAtlasActivityLayout.Format(TAtlasActivityLayout.MoveTo(Known, mPlacements, 'x', cLeft, 0)), 'unbekannt');
end;

procedure TAtlasActivityLayoutTests.ClickDocksOncePerSideInToggle;
var
  mClick: TAtlasActivityClick;
begin
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Toggle, 'a', False, False, nil);
  Assert.IsTrue(mClick.Dock, 'erstes Zeigen dockt an');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Toggle, 'a', False, True, nil);
  Assert.IsFalse(mClick.Dock, 'danach bleibt es, wo der Nutzer es hinzieht');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Switch, 'a', False, True, nil);
  Assert.IsTrue(mClick.Dock, 'Switch: immer in den Bereich der Seite');
  mClick := TAtlasActivityLayout.Click(TAtlasActivityMode.Switch, 'a', True, False, nil);
  Assert.IsFalse(mClick.Dock, 'Ausblenden dockt nicht');
  Assert.AreEqual('ide.projects:right', TAtlasActivityLayout.DockKey('IDE.Projects', cRight));
  Assert.AreNotEqual(TAtlasActivityLayout.DockKey('a', cLeft), TAtlasActivityLayout.DockKey('a', cRight),
    'neue Seite, neuer Merkname');
end;

procedure TAtlasActivityLayoutTests.SwitchExtrasKeepFirst;
begin
  Assert.AreEqual('b,c', Joined(TAtlasActivityLayout.SwitchExtras(TArray<string>.Create('a', 'b', 'c'))));
  Assert.AreEqual('', Joined(TAtlasActivityLayout.SwitchExtras(TArray<string>.Create('a'))));
  Assert.AreEqual('', Joined(TAtlasActivityLayout.SwitchExtras(nil)));
end;

procedure TAtlasActivityLayoutTests.DockMemoryRemembersKeys;
var
  mMemory: TAtlasActivityDockMemory;
begin
  mMemory := Default(TAtlasActivityDockMemory);
  Assert.IsFalse(mMemory.Has('a:left'), 'leer');
  mMemory.Add('a:left');
  mMemory.Add('a:left');
  Assert.IsTrue(mMemory.Has('a:left'));
  Assert.IsFalse(mMemory.Has('a:right'), 'andere Seite');
end;


procedure TAtlasActivityLayoutTests.ContextDebuggerBeforeDesigner;
begin
  Assert.IsTrue(TAtlasActivityLayout.ContextOf(True, True) = TAtlasActivityContext.Debugger, 'Debugger hat Vorrang');
  Assert.IsTrue(TAtlasActivityLayout.ContextOf(True, False) = TAtlasActivityContext.Debugger);
  Assert.IsTrue(TAtlasActivityLayout.ContextOf(False, True) = TAtlasActivityContext.Designer);
  Assert.IsTrue(TAtlasActivityLayout.ContextOf(False, False) = TAtlasActivityContext.Editor);
  Assert.AreEqual('debugger', TAtlasActivityLayout.ContextText(TAtlasActivityContext.Debugger));
end;

procedure TAtlasActivityLayoutTests.ResolveUsesContextDefaultHidden;
var
  mEntries: TAtlasActivityEntries;
begin
  mEntries := TAtlasActivityEntries.Create(
    TAtlasActivityEntry.Create('a', cLeft, 10),
    TAtlasActivityEntry.CreateHidden('b', cLeft, 20, True));
  Assert.AreEqual('a:left,b:left:hidden', TAtlasActivityLayout.Format(TAtlasActivityLayout.Resolve(mEntries, nil)),
    'b ist in diesem Kontext ohne Einstellung ausgeblendet');
  Assert.AreEqual('b:left,a:left', TAtlasActivityLayout.Format(TAtlasActivityLayout.Resolve(mEntries,
    TAtlasActivityLayout.Parse('b:left'))), 'gelistet gilt die Wahl des Nutzers');
  Assert.AreEqual('a', Joined(TAtlasActivityLayout.Visible(mEntries, nil, cLeft)));
  Assert.AreEqual('b', Joined(TAtlasActivityLayout.Hidden(mEntries, nil)));
end;

procedure TAtlasActivityLayoutTests.LegacyTextAppliesToAllContexts;
const
  cLegacy = 'a:right,b:left:hidden';
var
  mContext: TAtlasActivityContext;
begin
  for mContext := Low(TAtlasActivityContext) to High(TAtlasActivityContext) do
  begin
    Assert.AreEqual(cLegacy, TAtlasActivityLayout.Format(TAtlasActivityLayout.ContextPlacements(cLegacy, mContext)),
      TAtlasActivityLayout.ContextText(mContext));
  end;
  Assert.AreEqual(0, Integer(Length(TAtlasActivityLayout.ContextPlacements('', TAtlasActivityContext.Editor))),
    'leer = Vorgabe');
  Assert.AreEqual('c:left', TAtlasActivityLayout.Format(TAtlasActivityLayout.ContextPlacements(
    'designer=a:right;editor=c:left', TAtlasActivityContext.Editor)));
  Assert.AreEqual(0, Integer(Length(TAtlasActivityLayout.ContextPlacements('designer=a:right;editor=c:left',
    TAtlasActivityContext.Debugger))), 'Abschnitt fehlt, keine alte Liste: Vorgabe');
end;

procedure TAtlasActivityLayoutTests.WithContextWritesAllSections;
begin
  // Erstes Schreiben aus der alten Form: Die übrigen Kontexte behalten die alte Liste.
  Assert.AreEqual('designer=a:right;editor=c:left;debugger=a:right',
    TAtlasActivityLayout.WithContext('a:right', TAtlasActivityContext.Editor, TAtlasActivityLayout.Parse('c:left')));
  Assert.AreEqual('designer=a:right;editor=x:left;debugger=d:left:hidden',
    TAtlasActivityLayout.WithContext('designer=a:right;editor=x:left', TAtlasActivityContext.Debugger,
    TAtlasActivityLayout.Parse('d:left:hidden')), 'fehlender Abschnitt ohne alte Liste wird gesetzt');
end;

procedure TAtlasActivityLayoutTests.WithContextResetKeepsOthers;
begin
  Assert.AreEqual('designer=a:right;editor=;debugger=a:right',
    TAtlasActivityLayout.WithContext('a:right', TAtlasActivityContext.Editor, nil));
  Assert.AreEqual('', TAtlasActivityLayout.WithContext('editor=a:right', TAtlasActivityContext.Editor, nil),
    'alle Kontexte auf Vorgabe: leer');
end;

procedure TAtlasActivityLayoutTests.NormalizeSections;
begin
  Assert.AreEqual('designer=a:left;editor=;debugger=b:right:hidden',
    TAtlasActivityLayout.Normalize(' debugger = b:Right:HIDDEN ; Designer=a:left,a:right ; foo=c:left'));
  Assert.AreEqual('designer=z:left;editor=a:left;debugger=z:left',
    TAtlasActivityLayout.Normalize('editor=a:left;z:left'), 'alte Liste füllt fehlende Abschnitte');
  Assert.AreEqual('a:left', TAtlasActivityLayout.Normalize('a:left'), 'alte Form bleibt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityLayoutTests);

end.
