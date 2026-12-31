/// <summary>Tests der Issue-Suche in der Befehlspalette mit Vorschlägen (#1270, #2438): GitHub ohne Token, Takt und
/// Uhr von Hand.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch.Tests;

interface

uses
  System.SysUtils,
  System.Types,
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch;

type
  /// <summary>IDE, deren Takt der Test auslöst.</summary>
  TTickingHost = class(TInterfacedObject, IAtlasTrackerHost)
  public
    /// <summary>Aufruf des laufenden Takts.</summary>
    OnTick: TProc;
    /// <inheritdoc/>
    function StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
    /// <inheritdoc/>
    function AppActive: Boolean;
    /// <inheritdoc/>
    function DebuggerRunning: Boolean;
    /// <inheritdoc/>
    procedure PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
    /// <inheritdoc/>
    function EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
  end;

  /// <summary>Zusammenspiel von Suche und Vorschlägen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueSearchTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Stand der Uhr in Millisekunden.</summary>
    FNow: UInt64;
    /// <summary>IDE des Tests.</summary>
    FHost: TTickingHost;
    /// <summary>Hält die IDE.</summary>
    FHostRef: IAtlasTrackerHost;
    /// <summary>Prüfling.</summary>
    FSearch: TAtlasIdeIssueSearch;
    /// <summary>Hält den Prüfling.</summary>
    FSearchRef: IInterface;
    /// <summary>Zuletzt gezeigte Gruppe.</summary>
    FGroup: TAtlasPaletteGroup;
    /// <summary>Anzahl der gezeigten Gruppen.</summary>
    FShown: Integer;
    /// <summary>Haken: GitHub ohne Token.</summary>
    function Hooks: TAtlasIssueSearchHooks;
    /// <summary>Öffnet die Palette.</summary>
    procedure Open;
    /// <summary>Tippt APattern und lässt die Wartezeit verstreichen.</summary>
    procedure Enter(const APattern: string);
    /// <summary>Wartet, bis die Gruppe ACount Einträge hat, höchstens fünf Sekunden.</summary>
    procedure WaitForItems(ACount: Integer);
  public
    /// <summary>Uhr, Einstellungen, IDE und Prüfling anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Alles zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vorschläge kommen zur Gruppe dazu; der Stand der Suche bleibt.</summary>
    [Test]
    procedure SuggestionsJoinTheGroup;
    /// <summary>Die nächste Eingabe zeigt die alten Vorschläge nicht mehr.</summary>
    [Test]
    procedure NextInputStartsWithoutSuggestions;
    /// <summary>Text ohne Doppelpunkt sucht nur.</summary>
    [Test]
    procedure PlainTextOnlySearches;
    /// <summary>Nach dem Schließen und dem Anhalten kommt nichts mehr an.</summary>
    [Test]
    procedure NothingArrivesAfterClosing;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Mehr als die Wartezeit nach einer Eingabe.</summary>
  cAfterDelayMs = 400;
  /// <summary>So lange wartet ein Test höchstens auf den Hintergrund.</summary>
  cPatienceMs = 5000;
  /// <summary>So lange zeigt ein Test, dass nichts kommt.</summary>
  cQuietMs = 100;

{ TTickingHost }

function TTickingHost.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  OnTick := AOnTick;
  Result := TInterfacedObject.Create;
end;

function TTickingHost.AppActive: Boolean;
begin
  Result := True;
end;

function TTickingHost.DebuggerRunning: Boolean;
begin
  Result := False;
end;

procedure TTickingHost.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  // Kein Menü im Test.
end;

function TTickingHost.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeIssueSearchTests }

procedure TAtlasIdeIssueSearchTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FPrevious := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FNow := cPatienceMs;
  TAtlasTicks.SetClock(
    function: UInt64
    begin
      Result := FNow;
    end);
  FHost := TTickingHost.Create;
  FHostRef := FHost;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Host := FHostRef;
  TTrackerTestEnvironment.Use(mWindows);
  FShown := 0;
  FGroup := TAtlasPaletteGroup.None;
  FSearch := TAtlasIdeIssueSearch.Create(Hooks, TTrackerTestEnvironment.Current);
  FSearchRef := FSearch;
end;

procedure TAtlasIdeIssueSearchTests.TearDown;
begin
  FSearch.Stop;
  FHost.OnTick := nil;
  FSearch := nil;
  FSearchRef := nil;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FHost := nil;
  FHostRef := nil;
  FGroup := TAtlasPaletteGroup.None;
  TAtlasTicks.SetClock(nil);
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

function TAtlasIdeIssueSearchTests.Hooks: TAtlasIssueSearchHooks;
begin
  Result := Default(TAtlasIssueSearchHooks);
  Result.Target :=
    function(out ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider
    begin
      ATarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'a/b', '');
      Result := TAtlasGitHubTracker.Create;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := nil;
    end;
end;

procedure TAtlasIdeIssueSearchTests.Open;
begin
  FSearch.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      FGroup := AGroup;
      Inc(FShown);
    end);
end;

procedure TAtlasIdeIssueSearchTests.Enter(const APattern: string);
begin
  FSearch.Changed(APattern);
  Inc(FNow, cAfterDelayMs);
  if Assigned(FHost.OnTick) then
  begin
    FHost.OnTick();
  end;
end;

procedure TAtlasIdeIssueSearchTests.WaitForItems(ACount: Integer);
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  while (Length(FGroup.Items) <> ACount) and (mWatch.ElapsedMilliseconds < cPatienceMs) do
  begin
    CheckSynchronize(1);
  end;
end;

procedure TAtlasIdeIssueSearchTests.SuggestionsJoinTheGroup;
var
  mStatus: string;
begin
  Open;
  Enter('#is:op');
  mStatus := FGroup.Status;
  Assert.AreNotEqual('', mStatus, 'die Suche ohne Token antwortet sofort');
  WaitForItems(1);
  Assert.AreEqual(1, Integer(Length(FGroup.Items)));
  Assert.AreEqual('#is:open', Trim(FGroup.Items[0].Rewrite));
  Assert.AreEqual(mStatus, FGroup.Status);
end;

procedure TAtlasIdeIssueSearchTests.NextInputStartsWithoutSuggestions;
begin
  Open;
  Enter('#is:op');
  WaitForItems(1);
  FSearch.Changed('#is:ope');
  Assert.AreEqual(0, Integer(Length(FGroup.Items)));
  Enter('#is:ope');
  WaitForItems(1);
  Assert.AreEqual(1, Integer(Length(FGroup.Items)));
end;

procedure TAtlasIdeIssueSearchTests.PlainTextOnlySearches;
begin
  Open;
  Enter('#Speicherleck');
  Assert.AreEqual(2, FShown, '„Suche …“ und die Antwort');
  WaitForItems(0);
  CheckSynchronize(cQuietMs);
  Assert.AreEqual(2, FShown);
end;

procedure TAtlasIdeIssueSearchTests.NothingArrivesAfterClosing;
var
  mShown: Integer;
begin
  Open;
  Enter('#is:op');
  mShown := FShown;
  FSearch.Closed;
  CheckSynchronize(cQuietMs);
  Assert.AreEqual(mShown, FShown, 'Palette zu');
  Open;
  Enter('#is:clo');
  mShown := FShown;
  FSearch.Stop;
  CheckSynchronize(cQuietMs);
  Assert.AreEqual(mShown, FShown, 'Modul abgemeldet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueSearchTests);

end.
