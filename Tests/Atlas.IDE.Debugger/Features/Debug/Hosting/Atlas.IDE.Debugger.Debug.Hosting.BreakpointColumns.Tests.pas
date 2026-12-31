unit Atlas.IDE.Debugger.Debug.Hosting.BreakpointColumns.Tests;

// Spalten des Haltepunktfensters (#863): Anordnung speichern, lesen, reparieren und verschieben.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointColumns;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBreakpointColumnsTests = class
  public
    [Test]
    procedure ColumnsRoundTrip;
    [Test]
    procedure ColumnsParseRepairsText;
    [Test]
    procedure ColumnsMoveTo;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasBreakpointColumnsTests }

procedure TAtlasBreakpointColumnsTests.ColumnsRoundTrip;
var
  mColumns, mLoaded: TAtlasBreakpointColumns;
begin
  mColumns := TAtlasBreakpointColumns.Default;
  Assert.AreEqual(Integer(Ord(High(TAtlasBreakpointColumn))) + 1, Integer(Length(mColumns.Items)));
  Assert.IsTrue(mColumns.IsVisible(TAtlasBreakpointColumn.SetName));
  mColumns.SetVisible(TAtlasBreakpointColumn.Group, False);
  mColumns.SetWidth(TAtlasBreakpointColumn.Location, 300);
  mColumns.SetWidth(TAtlasBreakpointColumn.Hits, 1);
  mLoaded := TAtlasBreakpointColumns.Parse(mColumns.ToText);
  Assert.AreEqual(mColumns.ToText, mLoaded.ToText);
  Assert.IsFalse(mLoaded.IsVisible(TAtlasBreakpointColumn.Group));
  Assert.AreEqual(300, mLoaded.Items[mLoaded.IndexOf(TAtlasBreakpointColumn.Location)].Width);
  Assert.AreEqual(TAtlasBreakpointColumns.cMinWidth,
    mLoaded.Items[mLoaded.IndexOf(TAtlasBreakpointColumn.Hits)].Width, 'Mindestbreite');
  Assert.IsTrue(mColumns.ToText.Contains('-group:'));
end;

procedure TAtlasBreakpointColumnsTests.ColumnsParseRepairsText;
var
  mColumns: TAtlasBreakpointColumns;
begin
  mColumns := TAtlasBreakpointColumns.Parse('hits:50, unbekannt:20,-LOCATION,hits:80,tags:abc');
  Assert.AreEqual(Integer(Ord(High(TAtlasBreakpointColumn))) + 1, Integer(Length(mColumns.Items)));
  Assert.AreEqual(Ord(TAtlasBreakpointColumn.Hits), Ord(mColumns.Items[0].Column));
  Assert.AreEqual(50, mColumns.Items[0].Width, 'erste Angabe gilt');
  Assert.AreEqual(Ord(TAtlasBreakpointColumn.Location), Ord(mColumns.Items[1].Column));
  Assert.IsFalse(mColumns.Items[1].Visible);
  Assert.AreEqual(TAtlasBreakpointColumns.DefaultWidth(TAtlasBreakpointColumn.Location), mColumns.Items[1].Width);
  Assert.AreEqual(Ord(TAtlasBreakpointColumn.Tags), Ord(mColumns.Items[2].Column));
  Assert.AreEqual(TAtlasBreakpointColumns.DefaultWidth(TAtlasBreakpointColumn.Tags), mColumns.Items[2].Width);
  Assert.AreEqual(Ord(TAtlasBreakpointColumn.Enabled), Ord(mColumns.Items[3].Column), 'fehlende hinten');
  Assert.AreEqual(TAtlasBreakpointColumns.Default.ToText, TAtlasBreakpointColumns.Parse('').ToText);
end;

procedure TAtlasBreakpointColumnsTests.ColumnsMoveTo;
var
  mColumns: TAtlasBreakpointColumns;
begin
  mColumns := TAtlasBreakpointColumns.Default;
  mColumns.MoveTo(TAtlasBreakpointColumn.Hits, 0);
  Assert.AreEqual(0, mColumns.IndexOf(TAtlasBreakpointColumn.Hits));
  Assert.AreEqual(1, mColumns.IndexOf(TAtlasBreakpointColumn.Enabled));
  mColumns.MoveTo(TAtlasBreakpointColumn.Hits, 99);
  Assert.AreEqual(Integer(High(mColumns.Items)), mColumns.IndexOf(TAtlasBreakpointColumn.Hits));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakpointColumnsTests);

end.
