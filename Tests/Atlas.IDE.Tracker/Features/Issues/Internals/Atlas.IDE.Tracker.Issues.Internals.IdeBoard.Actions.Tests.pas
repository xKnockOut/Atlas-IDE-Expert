/// <summary>Tests der Steuerung des Fensters „Atlas-Board“ ohne VCL: Aktionen an einer Karte, Fenster zeigen und
/// verstecken, geänderte Einstellungen.</summary>
/// <remarks>Rechte und den echten Inhalt prüft Atlas.IDE.Tracker.Issues.Internals.IdeBoard.Tests.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeBoard.Actions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.BoardBench.TestSupport;

type
  /// <summary>Aktionen und Lebenslauf der Steuerung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeBoardActionTests = class
  private
    FBench: TBoardBench;
    /// <summary>Alle Aktionen an der Karte ACard.</summary>
    procedure RunAll(ACard: Integer);
  public
    /// <summary>Prüfbank mit geladenem Board.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfbank freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Öffnen, Beginnen, Prüfen, Browser und Zuweisen gehen mit der Kennung der Karte hinaus.</summary>
    [Test]
    procedure ActionsNameTheCard;
    /// <summary>Eine Karte aus einem anderen Repository öffnet nur ihre Seite im Browser.</summary>
    [Test]
    procedure ForeignCardOpensTheBrowser;
    /// <summary>Ohne Karte, ohne Fenster oder ohne Zugang geschieht nichts.</summary>
    [Test]
    procedure WithoutCardNothingHappens;
    /// <summary>Läuft schon ein Beginnen, startet keins dazu.</summary>
    [Test]
    procedure BusyStartIsRefused;
    /// <summary>Zuweisen: Meldung und neu laden, bei einem Fehler der Grund in der Statuszeile.</summary>
    [Test]
    procedure AssignReportsTheResult;
    /// <summary>Befehl „Board“ zeigt das Fenster und lädt; mit issues.board aus nicht.</summary>
    [Test]
    procedure ShowLoadsTheBoard;
    /// <summary>Refresh lädt nur ein offenes Fenster neu.</summary>
    [Test]
    procedure RefreshNeedsAnOpenWindow;
    /// <summary>issues.board aus schließt das Fenster, sonst ordnet eine Änderung neu an.</summary>
    [Test]
    procedure SettingsRearrangeOrHide;
    /// <summary>„Nur meine“ bleibt über einen neuen Inhalt des Fensters erhalten.</summary>
    [Test]
    procedure OnlyMineIsKept;
    /// <summary>Das Schließen des Fensters bricht das Laden ab und stört nicht, wenn keins läuft.</summary>
    [Test]
    procedure ClosingTheWindowIsHarmless;
    /// <summary>Den Abschnitt „Versionen“ gibt es nur mit einer Quelle.</summary>
    [Test]
    procedure VersionsNeedASource;
    /// <summary>Ohne Fenster in der IDE läuft die Steuerung ohne Anzeige weiter.</summary>
    [Test]
    procedure StartsWithoutAWindow;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView;

{ TAtlasIdeBoardActionTests }

procedure TAtlasIdeBoardActionTests.Setup;
begin
  FBench := TBoardBench.Create;
  FBench.Load;
  FBench.Tracker.TakeLog;
end;

procedure TAtlasIdeBoardActionTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TAtlasIdeBoardActionTests.RunAll(ACard: Integer);
begin
  FBench.View.Events.Open(ACard);
  FBench.View.Events.Start(ACard);
  FBench.View.Events.Review(ACard);
  FBench.View.Events.Browse(ACard);
  FBench.View.Events.Assign(ACard);
end;

procedure TAtlasIdeBoardActionTests.ActionsNameTheCard;
begin
  RunAll(1);
  FBench.Settle;
  Assert.AreEqual('Vorschau ATL-2|Beginnen ATL-2|Prüfen ATL-2|Browser ' +
    FBench.Provider.IssuePage(FBench.Target, 'ATL-2') + '|ATL-2 ist dir zugewiesen.|', FBench.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.ForeignCardOpensTheBrowser;
begin
  FBench.Tracker.Board.Cards[0].Key := 'beispiel/anderes#7';
  FBench.Tracker.Board.Cards[0].Page := 'https://tracker.example/7';
  FBench.Load;
  RunAll(0);
  Assert.AreEqual('Browser https://tracker.example/7|Browser https://tracker.example/7|', FBench.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.WithoutCardNothingHappens;
begin
  RunAll(-1);
  FBench.UseWindow(False);
  RunAll(0);
  FBench.UseWindow(True);
  FBench.Hooks.Start := nil;
  FBench.Hooks.Review := nil;
  FBench.Hooks.Assign := nil;
  FBench.Restart;
  FBench.View.Events.Start(0);
  FBench.View.Events.Review(0);
  FBench.View.Events.Assign(0);
  Assert.AreEqual('', FBench.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.BusyStartIsRefused;
begin
  FBench.Hooks.CanStart :=
    function: Boolean
    begin
      Result := False;
    end;
  FBench.Restart;
  FBench.View.Events.Start(0);
  Assert.AreEqual('', FBench.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.AssignReportsTheResult;
begin
  FBench.View.Events.Assign(0);
  FBench.Settle;
  Assert.AreEqual('ATL-1 ist dir zugewiesen.|', FBench.TakeLog);
  Assert.AreEqual('Board /|', FBench.Tracker.TakeLog, 'neu geladen');
  FBench.AssignResult := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '');
  FBench.View.Events.Assign(0);
  Assert.AreEqual('ATL-1 nicht zugewiesen: Keine Schreibrechte für ATL-1 (403).', FBench.View.Status);
  Assert.AreEqual('', FBench.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.ShowLoadsTheBoard;
var
  mValues: TAtlasPluginSettings;
begin
  FBench.Window.Open := False;
  mValues := TAtlasPluginSettings.Defaults;
  PutSetting(mValues, 'IssuesBoard', False);
  FBench.Configure(mValues);
  FBench.Board.Show;
  Assert.IsFalse(FBench.Window.Open, 'ausgeschaltet');
  PutSetting(mValues, 'IssuesBoard', True);
  FBench.Configure(mValues);
  FBench.Board.Show;
  FBench.Settle;
  Assert.IsTrue(FBench.Window.Open);
  Assert.AreEqual('Board /|', FBench.Tracker.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.RefreshNeedsAnOpenWindow;
begin
  FBench.Window.Open := False;
  FBench.Board.Refresh;
  Assert.IsFalse(FBench.View.Loading, 'geschlossen');
  FBench.Window.Open := True;
  FBench.Board.Refresh;
  Assert.IsTrue(FBench.View.Loading);
  FBench.Settle;
  Assert.AreEqual('Board /|', FBench.Tracker.TakeLog);
end;

procedure TAtlasIdeBoardActionTests.SettingsRearrangeOrHide;
var
  mValues: TAtlasPluginSettings;
begin
  FBench.Board.UpdateSettings;
  Assert.AreEqual(1, FBench.View.Rearranged);
  Assert.IsTrue(FBench.Window.Open);
  mValues := TAtlasPluginSettings.Defaults;
  PutSetting(mValues, 'IssuesBoard', False);
  FBench.Configure(mValues);
  FBench.Board.UpdateSettings;
  Assert.IsFalse(FBench.Window.Open);
  Assert.AreEqual(1, FBench.View.Rearranged);
end;

procedure TAtlasIdeBoardActionTests.OnlyMineIsKept;
var
  mWanted: Boolean;
begin
  mWanted := not FBench.View.OnlyMine;
  FBench.View.Events.OnlyMine(mWanted);
  // Die IDE legt den Inhalt beim Laden des Desktops neu an.
  FBench.Board.Stop;
  FBench.Board.Start;
  Assert.AreEqual(mWanted, FBench.View.OnlyMine);
end;

procedure TAtlasIdeBoardActionTests.ClosingTheWindowIsHarmless;
begin
  FBench.View.Events.Hidden();
  FBench.Board.UpdateActive;
  Assert.AreEqual('ATL-3', FBench.View.ActiveKey);
  Assert.IsTrue(FBench.View.GetHasSnapshot);
end;

procedure TAtlasIdeBoardActionTests.VersionsNeedASource;
begin
  Assert.AreEqual(0, FBench.View.VersionsShown);
  FBench.Hooks.Versions :=
    function: IAtlasTrackerVersionsSource
    begin
      Result := nil;
    end;
  FBench.Restart;
  Assert.AreEqual(1, FBench.View.VersionsShown);
end;

procedure TAtlasIdeBoardActionTests.StartsWithoutAWindow;
begin
  FBench.UseWindow(False);
  FBench.Restart;
  FBench.Board.Start;
  FBench.Board.Show;
  FBench.Board.Refresh;
  FBench.Board.UpdateSettings;
  Assert.AreEqual('', FBench.Tracker.TakeLog);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeBoardActionTests);

end.
