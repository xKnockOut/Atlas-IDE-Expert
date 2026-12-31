/// <summary>Tests der Kachel „Versionen“ der Willkommensseite ohne IDE.</summary>
/// <remarks>
/// Die Seite hängt die Kachel ohne Parent nur an ein Fenster; die Tests tun dasselbe. Aufteilung, Texte und Tasten der
/// Zeilen prüfen die Tests von Atlas.IDE.Tracker.Issues.Hosting.VersionRows.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionsTile.Tests;

interface

uses
  Vcl.Forms,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Tests.TrackerVersions,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Hosting.VersionsTile;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerVersionsTileTests = class
  private
    FLanguage: TAtlasLanguage;
    FHost: TForm;
    FFake: TFakeTrackerVersions;
    FSource: IAtlasTrackerVersionsSource;
    FTile: TAtlasTrackerVersionsTileView;
    FChanges: Integer;
    /// <summary>Hängt die Kachel wie die Willkommensseite an ein Fenster, ohne Parent.</summary>
    procedure Embed;
    /// <summary>Höhe aus ARows breiten Zeilen, ARest Rest- und Statuszeilen und einer Zeile Befehle.</summary>
    function WideHeight(ARows, ARest: Integer): Integer;
  public
    /// <summary>Deutsch, Kachel 600 breit ohne Fenster und Quelle; zählt die Meldungen zur Höhe.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Kachel, Fenster und Quelle frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Fenster nennt die Kachel ihre Höhe, ohne eins anzulegen; mit Fenster gilt dessen Breite.</summary>
    [Test]
    procedure HeightWithoutParent;
    /// <summary>Eine neue Quelle wird gezeigt und erfährt es genau einmal.</summary>
    [Test]
    procedure SourceIsShownOnce;
    /// <summary>Höchstens fünf Versionen, die übrigen in „+ n weitere Versionen“, zusammen mit denen, die der Tracker
    /// noch hat.</summary>
    [Test]
    procedure AtMostFiveVersions;
    /// <summary>Neue Daten mit anderer Höhe meldet die Kachel, gleiche Höhe nicht.</summary>
    [Test]
    procedure ReportsNewHeight;
    /// <summary>Eine schmalere Spalte braucht mehr Höhe.</summary>
    [Test]
    procedure NarrowColumnGrows;
    /// <summary>Ohne Projekt, beim ersten Laden und ohne Versionen steht der Hinweis in der Fläche.</summary>
    [Test]
    procedure NoticesHaveOneHeight;
    /// <summary>Klick in die Kachel erreicht die Quelle über die Nachrichtenschleife.</summary>
    [Test]
    procedure ClickOpensIssues;
    /// <summary>Ohne Quelle bleibt die Kachel leer und ruhig; die alte Quelle ist frei.</summary>
    [Test]
    procedure WithoutSource;
    /// <summary>Titel je Tracker.</summary>
    [Test]
    procedure TitlePerKind;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Hosting.VersionRows;

{ TAtlasTrackerVersionsTileTests }

procedure TAtlasTrackerVersionsTileTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeTrackerVersions.Create;
  FSource := FFake;
  FFake.Shows := TTestVersions.Many(2);
  FTile := TAtlasTrackerVersionsTileView.Create(nil);
  FTile.Width := FTile.ScaleValue(600);
  FChanges := 0;
  FTile.OnHeightChanged :=
    procedure
    begin
      Inc(FChanges);
    end;
end;

procedure TAtlasTrackerVersionsTileTests.TearDown;
begin
  FTile.ParentWindow := 0;
  FreeAndNil(FTile);
  FreeAndNil(FHost);
  FSource := nil;
  FFake := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasTrackerVersionsTileTests.Embed;
begin
  FHost := TForm.CreateNew(nil);
  FTile.ParentWindow := FHost.Handle;
  FTile.HandleNeeded;
end;

function TAtlasTrackerVersionsTileTests.WideHeight(ARows, ARest: Integer): Integer;
begin
  Result := ARows * FTile.ScaleValue(26) + ARest * FTile.ScaleValue(20) + FTile.ScaleValue(24);
end;

procedure TAtlasTrackerVersionsTileTests.HeightWithoutParent;
begin
  FTile.Source := FSource;
  Assert.AreEqual(WideHeight(2, 0), FTile.BodyHeight);
  Assert.IsFalse(FTile.HandleAllocated, 'Messen legt kein Fenster an');
  Embed;
  Assert.AreEqual(FTile.ClientWidth, FTile.ContentWidth);
  Assert.AreEqual(WideHeight(2, 0), FTile.BodyHeight, 'gleiche Höhe mit Fenster');
end;

procedure TAtlasTrackerVersionsTileTests.SourceIsShownOnce;
begin
  FTile.Source := FSource;
  Assert.AreEqual('shown', FFake.TakeCalls);
  Assert.AreEqual(Integer(2), Integer(Length(FTile.Rows.Shown.Rows)));
  Embed;
  FTile.UpdateContent;
  Assert.AreEqual('', FFake.TakeCalls, 'neu gezeichnet ist nicht neu gezeigt');
end;

procedure TAtlasTrackerVersionsTileTests.AtMostFiveVersions;
var
  mShows: TAtlasTrackerVersionsView;
begin
  mShows := TTestVersions.Many(8);
  mShows.More := 2;
  FFake.Shows := mShows;
  FTile.Source := FSource;
  Assert.AreEqual(Integer(5), Integer(Length(FTile.Rows.Shown.Rows)));
  Assert.AreEqual(5, FTile.Rows.Shown.More);
  Assert.AreEqual(WideHeight(5, 1), FTile.BodyHeight);
end;

procedure TAtlasTrackerVersionsTileTests.ReportsNewHeight;
var
  mShows: TAtlasTrackerVersionsView;
begin
  FTile.Source := FSource;
  Embed;
  Assert.AreEqual(WideHeight(2, 0), FTile.BodyHeight);
  FChanges := 0;
  FTile.UpdateContent;
  Assert.AreEqual(0, FChanges, 'gleiche Höhe');
  mShows := TTestVersions.Many(3);
  mShows.CountsText := 'Zahlen fehlen: nicht erreichbar';
  FFake.Shows := mShows;
  FTile.UpdateContent;
  Assert.AreEqual(1, FChanges);
  Assert.AreEqual(WideHeight(3, 1), FTile.BodyHeight);
end;

procedure TAtlasTrackerVersionsTileTests.NarrowColumnGrows;
begin
  FTile.Source := FSource;
  Embed;
  FChanges := 0;
  FTile.Width := FTile.ScaleValue(250);
  Assert.AreEqual(1, FChanges);
  Assert.AreEqual(2 * FTile.ScaleValue(42) + 2 * FTile.ScaleValue(24), FTile.BodyHeight, 'Befehle untereinander');
end;

procedure TAtlasTrackerVersionsTileTests.NoticesHaveOneHeight;
var
  mShows: TAtlasTrackerVersionsView;
  mStatus: TAtlasTrackerVersionsStatus;
begin
  FTile.Source := FSource;
  for mStatus := TAtlasTrackerVersionsStatus.NoProject to TAtlasTrackerVersionsStatus.Loading do
  begin
    mShows := Default(TAtlasTrackerVersionsView);
    mShows.Status := mStatus;
    FFake.Shows := mShows;
    FTile.UpdateContent;
    Assert.AreEqual(FTile.ScaleValue(40), FTile.BodyHeight);
  end;
end;

procedure TAtlasTrackerVersionsTileTests.ClickOpensIssues;
begin
  FTile.Source := FSource;
  Embed;
  FFake.TakeCalls;
  FTile.Rows.ClickAt(FTile.Rows.HitTest(20, FTile.ScaleValue(30), FTile.ContentWidth));
  Assert.AreEqual('open id-v2', FFake.TakeCalls);
  Assert.AreEqual<TAlign>(alClient, FTile.Rows.Align);
end;

procedure TAtlasTrackerVersionsTileTests.WithoutSource;
begin
  FTile.UpdateContent;
  Assert.AreEqual(FTile.ScaleValue(40), FTile.BodyHeight);
  FTile.Source := FSource;
  FFake.TakeCalls;
  FTile.Source := nil;
  Assert.AreEqual(Integer(0), Integer(Length(FTile.Rows.Shown.Rows)));
  FFake.TakeCalls;
  FTile.Rows.ClickAt(TAtlasTrackerVersionHit.Create(TAtlasTrackerVersionHitKind.Row, 0));
  Assert.AreEqual('', FFake.TakeCalls);
  Assert.AreEqual(1, Integer(FFake.RefCount), 'nur der Test hält die Quelle');
end;

procedure TAtlasTrackerVersionsTileTests.TitlePerKind;
begin
  Assert.AreEqual('Versionen', TAtlasTrackerVersionsTileView.TitleText(TAtlasTrackerVersionKind.Version));
  Assert.AreEqual('Meilensteine', TAtlasTrackerVersionsTileView.TitleText(TAtlasTrackerVersionKind.Milestone));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerVersionsTileTests);

end.
