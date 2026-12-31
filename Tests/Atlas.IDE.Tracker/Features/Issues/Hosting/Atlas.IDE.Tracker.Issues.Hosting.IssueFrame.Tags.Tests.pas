/// <summary>Tests der Tag-Zeile im Fenster „Atlas-Issue“ (#3803).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tags.Tests;

interface

uses
  System.Classes,
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Tags,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame;

type
  /// <summary>Anordnen, treffen, melden und die Zeile im Kopf des Fensters.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTagBarTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Besitzer der Steuerelemente.</summary>
    FHost: TForm;
    /// <summary>Geprüfte Zeile, ohne Fenster „Atlas-Issue“.</summary>
    FBar: TAtlasIssueTagBar;
    /// <summary>Gemeldete Wünsche, je mit Semikolon.</summary>
    FSeen: string;
    /// <summary>Klick der Zeile in FSeen festhalten.</summary>
    procedure BarClick(Sender: TObject);
    /// <summary>Mitte des Treffers AKind zum Tag AIndex anklicken.</summary>
    procedure Click(AKind: TAtlasIssueTagHitKind; AIndex: Integer);
    /// <summary>Fenster „Atlas-Issue“ mit den Schaltern AFlags und dem Issue ADetails.</summary>
    function NewIssue(AFlags: TAtlasIssueFlags; const ADetails: TAtlasTrackerDetails): TAtlasIssueFrame;
  public
    /// <summary>Deutsche Texte, Zeile von 200 Pixeln auf einem Formular.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt auf.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„×“ entfernt, der Rest des Chips filtert, „+“ sucht ein Tag aus.</summary>
    [Test]
    procedure ReportsFilterRemoveAndChoose;
    /// <summary>Den Klick meldet nur MouseUp: Die VCL selbst löst OnClick nicht noch einmal aus.</summary>
    [Test]
    procedure ReportsEachClickOnce;
    /// <summary>Nur lesend: Der ganze Chip filtert, „+“ gibt es nicht.</summary>
    [Test]
    procedure ReadOnlyOnlyFilters;
    /// <summary>Beim Speichern ruhen „×“ und „+“; ein Klick auf „×“ filtert dann auch nicht.</summary>
    [Test]
    procedure BusyKeepsWritesQuiet;
    /// <summary>Was nicht in die Zeile passt, bricht um; ein sehr langer Name bleibt in der Breite.</summary>
    [Test]
    procedure WrapsAndCutsLongNames;
    /// <summary>Ein schmaleres Fenster ordnet neu an und wird höher.</summary>
    [Test]
    procedure NarrowerNeedsMoreRows;
    /// <summary>Der Hinweis nennt den ganzen Namen und was der Klick tut.</summary>
    [Test]
    procedure HintsNameTheAction;
    /// <summary>Im Fenster stehen die Tags in ihrer Zeile und nicht noch einmal als Abzeichen.</summary>
    [Test]
    procedure FrameShowsTagsOnce;
    /// <summary>Ohne Tags gibt es nur lesend keine Zeile, sonst das „+“.</summary>
    [Test]
    procedure FrameWithoutTags;
    /// <summary>issues.tags aus: Abzeichen wie bisher.</summary>
    [Test]
    procedure FrameSwitchedOff;
    /// <summary>Der Klick meldet sich erst nach der Nachricht des Fensters und nur einmal.</summary>
    [Test]
    procedure FrameReportsAfterTheClick;
    /// <summary>„Wird gespeichert“ ändert die Zeile, ohne den Inhalt neu zu bauen.</summary>
    [Test]
    procedure FrameShowsBusyInPlace;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  Winapi.Windows,
  Vcl.Controls,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Zugriff auf die Maus der Zeile.</summary>
  TBarAccess = class(TAtlasIssueTagBar)
  end;

const
  /// <summary>Breite der Zeile im Test.</summary>
  cWidth = 200;
  /// <summary>Zeit der Ansicht.</summary>
  cNow = 46000.5;

/// <summary>Zwei Tags mit Farben.</summary>
function TwoTags: TArray<TAtlasIssueTag>;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := TAtlasIssueTag.Create('6-1', 'Star', '#ffee00', '#000');
  Result[1] := TAtlasIssueTag.Create('6-2', 'Warten', '#0b3d91', '#fff');
end;

/// <summary>Issue mit zwei Tags, wie es die Vorschau zeigt.</summary>
function TaggedIssue: TAtlasTrackerDetails;
begin
  Result := TAtlasTrackerDetails.Empty;
  Result.Key := 'ATL-812';
  Result.Title := 'Tags zeigen';
  Result.State := 'Open';
  Result.Tags := TwoTags;
  Result.Labels := TAtlasIssueTag.Names(Result.Tags);
end;

{ TAtlasIssueTagBarTests }

procedure TAtlasIssueTagBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FSeen := '';
  FHost := TForm.CreateNew(nil);
  FHost.SetBounds(0, 0, 700, 500);
  FBar := TAtlasIssueTagBar.Create(FHost);
  FBar.Width := cWidth;
  FBar.Parent := FHost;
  FBar.HandleNeeded;
  FBar.OnClick := BarClick;
end;

procedure TAtlasIssueTagBarTests.TearDown;
begin
  FreeAndNil(FHost);
  FSeen := '';
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasIssueTagBarTests.BarClick(Sender: TObject);
const
  cWishes: array[TAtlasIssueTagWish] of string = ('filter', 'remove', 'choose');
var
  mRequest: TAtlasIssueTagRequest;
begin
  mRequest := (Sender as TAtlasIssueTagBar).Request;
  FSeen := FSeen + cWishes[mRequest.Wish] + ' ' + mRequest.Tag.Id + ';';
end;

procedure TAtlasIssueTagBarTests.Click(AKind: TAtlasIssueTagHitKind; AIndex: Integer);
var
  mPlace: TPoint;
begin
  mPlace := FBar.PlaceOf(AKind, AIndex).CenterPoint;
  TBarAccess(FBar).MouseUp(mbLeft, [], mPlace.X, mPlace.Y);
end;

function TAtlasIssueTagBarTests.NewIssue(AFlags: TAtlasIssueFlags;
  const ADetails: TAtlasTrackerDetails): TAtlasIssueFrame;
var
  mFlag: TAtlasIssueFlag;
begin
  Result := NewFrame(FHost, TAtlasIssueViewRules.Create);
  Result.Parent := FHost;
  for mFlag in AFlags do
  begin
    Result.SetFlag(mFlag, True);
  end;
  Result.ShowDetails(ADetails, cNow, '', False);
end;

procedure TAtlasIssueTagBarTests.ReportsFilterRemoveAndChoose;
begin
  FBar.ShowTags(TwoTags, False, TAtlasColors.Light);
  Click(TAtlasIssueTagHitKind.Chip, 1);
  Click(TAtlasIssueTagHitKind.Remove, 0);
  Click(TAtlasIssueTagHitKind.Add, 0);
  Assert.AreEqual('filter 6-2;remove 6-1;choose ;', FSeen);
end;

procedure TAtlasIssueTagBarTests.ReportsEachClickOnce;
begin
  Assert.IsFalse(csClickEvents in FBar.ControlStyle);
  Assert.IsFalse(csDoubleClicks in FBar.ControlStyle, 'auch der zweite Klick ist einer');
end;

procedure TAtlasIssueTagBarTests.ReadOnlyOnlyFilters;
begin
  FBar.ShowTags(TwoTags, True, TAtlasColors.Light);
  Assert.IsTrue(FBar.PlaceOf(TAtlasIssueTagHitKind.Remove, 0).IsEmpty, 'kein ×');
  Assert.IsTrue(FBar.PlaceOf(TAtlasIssueTagHitKind.Add, 0).IsEmpty, 'kein +');
  Click(TAtlasIssueTagHitKind.Chip, 0);
  Assert.AreEqual('filter 6-1;', FSeen);
end;

procedure TAtlasIssueTagBarTests.BusyKeepsWritesQuiet;
begin
  FBar.ShowTags(TwoTags, False, TAtlasColors.Light);
  FBar.Busy := True;
  Click(TAtlasIssueTagHitKind.Remove, 0);
  Click(TAtlasIssueTagHitKind.Add, 0);
  Assert.AreEqual('', FSeen, 'ruht');
  Click(TAtlasIssueTagHitKind.Chip, 0);
  Assert.AreEqual('filter 6-1;', FSeen, 'Filtern geht');
end;

procedure TAtlasIssueTagBarTests.WrapsAndCutsLongNames;
var
  mTags: TArray<TAtlasIssueTag>;
  mFirst, mLong: TRect;
begin
  mTags := TwoTags;
  mTags[1].Name := StringOfChar(Char('w'), 200);
  FBar.ShowTags(mTags, False, TAtlasColors.Light);
  mFirst := FBar.PlaceOf(TAtlasIssueTagHitKind.Chip, 0);
  mLong := FBar.PlaceOf(TAtlasIssueTagHitKind.Chip, 1);
  Assert.IsTrue(mLong.Top >= mFirst.Bottom, 'nächste Zeile');
  Assert.IsTrue(FBar.PlaceOf(TAtlasIssueTagHitKind.Remove, 1).Right <= cWidth, '× bleibt erreichbar');
  Assert.IsTrue(FBar.Height >= FBar.PlaceOf(TAtlasIssueTagHitKind.Add, 0).Bottom, 'hoch genug');
end;

procedure TAtlasIssueTagBarTests.NarrowerNeedsMoreRows;
var
  mWide: Integer;
begin
  FBar.Width := 600;
  FBar.ShowTags(TwoTags, False, TAtlasColors.Light);
  mWide := FBar.Height;
  FBar.Width := 60;
  Assert.IsTrue(FBar.Height > mWide);
end;

procedure TAtlasIssueTagBarTests.HintsNameTheAction;
var
  mPlace: TPoint;
begin
  FBar.ShowTags(TwoTags, False, TAtlasColors.Light);
  mPlace := FBar.PlaceOf(TAtlasIssueTagHitKind.Chip, 0).CenterPoint;
  TBarAccess(FBar).MouseMove([], mPlace.X, mPlace.Y);
  Assert.AreEqual('Star'#13#10'Klick: nur Issues mit diesem Tag', FBar.Hint);
  Assert.AreEqual(Integer(crHandPoint), Integer(FBar.Cursor));
  mPlace := FBar.PlaceOf(TAtlasIssueTagHitKind.Remove, 0).CenterPoint;
  TBarAccess(FBar).MouseMove([], mPlace.X, mPlace.Y);
  Assert.AreEqual('Tag „Star“ entfernen', FBar.Hint);
  mPlace := FBar.PlaceOf(TAtlasIssueTagHitKind.Add, 0).CenterPoint;
  TBarAccess(FBar).MouseMove([], mPlace.X, mPlace.Y);
  Assert.AreEqual('Tag setzen', FBar.Hint);
  TBarAccess(FBar).MouseMove([], cWidth - 1, FBar.Height - 1);
  Assert.AreEqual('', FBar.Hint);
  Assert.AreEqual(Integer(crDefault), Integer(FBar.Cursor));
end;

procedure TAtlasIssueTagBarTests.FrameShowsTagsOnce;
var
  mFrame: TAtlasIssueFrame;
  mBadges: TArray<string>;
begin
  mFrame := NewIssue([TAtlasIssueFlag.Tags], TaggedIssue);
  Assert.IsNotNull(mFrame.Content.Tags);
  Assert.AreEqual(2, Integer(Length(mFrame.Content.Tags.Tags)));
  mBadges := mFrame.Content.Badges.Texts;
  Assert.AreEqual(1, Integer(Length(mBadges)), 'nur der Zustand');
  Assert.AreEqual('Open', mBadges[0]);
end;

procedure TAtlasIssueTagBarTests.FrameWithoutTags;
var
  mFrame: TAtlasIssueFrame;
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := TaggedIssue;
  mDetails.Tags := nil;
  mDetails.Labels := nil;
  mFrame := NewIssue([TAtlasIssueFlag.Tags, TAtlasIssueFlag.TagsReadOnly], mDetails);
  Assert.IsNull(mFrame.Content.Tags, 'nichts zu zeigen');
  mFrame.SetFlag(TAtlasIssueFlag.TagsReadOnly, False);
  Assert.IsNotNull(mFrame.Content.Tags, 'mit +');
end;

procedure TAtlasIssueTagBarTests.FrameSwitchedOff;
var
  mFrame: TAtlasIssueFrame;
begin
  mFrame := NewIssue([], TaggedIssue);
  Assert.IsNull(mFrame.Content.Tags);
  Assert.AreEqual(3, Integer(Length(mFrame.Content.Badges.Texts)), 'Zustand und zwei Namen');
end;

procedure TAtlasIssueTagBarTests.FrameReportsAfterTheClick;
var
  mFrame: TAtlasIssueFrame;
  mEvents: TAtlasIssueViewEvents;
begin
  mFrame := NewIssue([TAtlasIssueFlag.Tags], TaggedIssue);
  mEvents := mFrame.GetEvents;
  mEvents.Tag :=
    procedure(ARequest: TAtlasIssueTagRequest)
    begin
      FSeen := FSeen + ARequest.Tag.Id + ';';
    end;
  mFrame.SetEvents(mEvents);
  FBar := mFrame.Content.Tags;
  FBar.HandleNeeded;
  Click(TAtlasIssueTagHitKind.Remove, 1);
  Assert.AreEqual('', FSeen, 'noch im Klick');
  mFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
  mFrame.Perform(cWM_ATLAS_ISSUE_DEFERRED, 0, 0);
  Assert.AreEqual('6-2;', FSeen);
end;

procedure TAtlasIssueTagBarTests.FrameShowsBusyInPlace;
var
  mFrame: TAtlasIssueFrame;
  mBar: TAtlasIssueTagBar;
begin
  mFrame := NewIssue([TAtlasIssueFlag.Tags], TaggedIssue);
  mBar := mFrame.Content.Tags;
  mFrame.SetFlag(TAtlasIssueFlag.TagsBusy, True);
  Assert.IsTrue(mFrame.Content.Tags = mBar, 'dieselbe Zeile');
  Assert.IsTrue(mBar.Busy);
  mFrame.ShowDetails(TaggedIssue, cNow, '', False);
  Assert.IsTrue(mFrame.Content.Tags.Busy, 'auch nach dem Neuaufbau');
  mFrame.SetFlag(TAtlasIssueFlag.TagsBusy, False);
  Assert.IsFalse(mFrame.Content.Tags.Busy);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTagBarTests);

end.
