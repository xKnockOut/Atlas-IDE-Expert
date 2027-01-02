/// <summary>Tests zur Zeiterfassung am aktuellen Issue (TAtlasIdeTrackerTime): „Zurücksetzen“ im Menü des Statusfelds.
/// </summary>
/// <remarks>Uhr, Datei und Buchungsdialog haben eigene Tests (TimeStore, TimePlan, TimeBooking).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TimeTracking.Tests;

interface

uses
  System.SysUtils,
  System.Types,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.Internals.TimeTracking,
  Atlas.IDE.Tracker.Issues.SyncBench.TestSupport;

type
  /// <summary>Rückfragen und IDE in einem: Der Debugger läuft (die Zeit zählt ohne Eingaben), den Takt löst der Test
  /// aus.</summary>
  TTimeDesk = class(TInterfacedObject, IAtlasTrackerPrompts, IAtlasTrackerHost)
  strict private
    /// <summary>Takt der Zeiterfassung.</summary>
    FOnTick: TProc;
  public
    /// <summary>Läuft, solange die Rückfrage offen ist.</summary>
    WhileAsked: TProc;
    /// <summary>Gestellte Rückfrage.</summary>
    Asked: string;
    /// <summary>Ein Takt.</summary>
    procedure Tick;
    /// <summary>Löst Takt und Ablauf der Rückfrage.</summary>
    procedure Clear;
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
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

  /// <summary>Zeiterfassung an, ATL-7 ist das aktuelle Issue.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeTrackerTimeTests = class(TTrackerSyncBench)
  private
    /// <summary>Ordner mit time.json.</summary>
    FFolder: string;
    /// <summary>Rückfragen und IDE.</summary>
    FDesk: TTimeDesk;
    /// <summary>Hält FDesk.</summary>
    FDeskRef: IAtlasTrackerPrompts;
    /// <summary>Prüfling.</summary>
    FTime: TAtlasIdeTrackerTime;
    /// <summary>Zuletzt gemeldetes Statusfeld.</summary>
    FField: TAtlasIdeTimeField;
  public
    /// <summary>Zeiterfassung starten.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Anhalten, Datei löschen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>#4630: „Zurücksetzen“ zieht die gezeigte Zeit ab; was während der Rückfrage dazukam, bleibt.</summary>
    [Test]
    procedure ResetKeepsTimeWhileAsking;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport,
  Atlas.Tests.FixedSettings,
  Atlas.Tests.TempFolder;

{ TTimeDesk }

procedure TTimeDesk.Tick;
begin
  FOnTick();
end;

procedure TTimeDesk.Clear;
begin
  FOnTick := nil;
  WhileAsked := nil;
end;

function TTimeDesk.Confirm(const AText: string): Boolean;
begin
  Asked := AText;
  WhileAsked();
  Result := True;
end;

function TTimeDesk.ConfirmRisk(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TTimeDesk.Inform(const AText: string);
begin
  // ohne Meldung
end;

procedure TTimeDesk.Warn(const AText: string);
begin
  // ohne Meldung
end;

function TTimeDesk.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Result := False;
end;

function TTimeDesk.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TTimeDesk.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TTimeDesk.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

function TTimeDesk.StartTicker(AIntervalMs: Integer; const AOnTick: TProc): IInterface;
begin
  FOnTick := AOnTick;
  Result := TInterfacedObject.Create;
end;

function TTimeDesk.AppActive: Boolean;
begin
  Result := False;
end;

function TTimeDesk.DebuggerRunning: Boolean;
begin
  Result := True;
end;

procedure TTimeDesk.PopupMenu(const AEntries: TAtlasTrackerMenuEntries; const APoint: TPoint);
begin
  // kein Menü
end;

function TTimeDesk.EditCommitMessage(const AEdit: TFunc<string, string>): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeTrackerTimeTests }

procedure TAtlasIdeTrackerTimeTests.Setup;
var
  mSettings: TAtlasPluginSettings;
  mWindows: TAtlasTrackerWindows;
begin
  Open;
  mSettings := Values('');
  PutSetting(mSettings, 'IssuesTimeTracking', True);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
  TTrackerTestEnvironment.Install(TAtlasTrackerLocalFiles.Create, nil);
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-timetracking-' + TGUID.NewGuid.ToString);
  ForceDirectories(FFolder);
  FDesk := TTimeDesk.Create;
  FDeskRef := FDesk;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Prompts := FDeskRef;
  mWindows.Host := FDesk;
  TTrackerTestEnvironment.Use(mWindows);
  FTime := TAtlasIdeTrackerTime.Create(FSync,
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := FProvider;
    end, nil, nil, TPath.Combine(FFolder, 'time.json'), TTrackerTestEnvironment.Current);
  FTime.OnStatus :=
    procedure(const AField: TAtlasIdeTimeField)
    begin
      FField := AField;
    end;
  FTime.Start;
  FTime.SetIssue(TAtlasTimeIssue.Create(YouTrackTarget.Provider, YouTrackTarget.Url, YouTrackTarget.Project, cKey));
end;

procedure TAtlasIdeTrackerTimeTests.TearDown;
begin
  FTime.Stop;
  FTime.OnStatus := nil;
  FreeAndNil(FTime);
  FField := TAtlasIdeTimeField.None;
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  FDesk.Clear;
  FDesk := nil;
  FDeskRef := nil;
  TTrackerTestEnvironment.Uninstall;
  TTestTempFolder.Remove(FFolder);
  FFolder := '';
  Close;
end;

procedure TAtlasIdeTrackerTimeTests.ResetKeepsTimeWhileAsking;
const
  /// <summary>Gut eine Sekunde: Die Datei kennt nur ganze.</summary>
  cWaitMs = 1100;
  /// <summary>Platz von „Zurücksetzen“ im Menü.</summary>
  cReset = 1;
var
  mEntries: TAtlasTrackerMenuEntries;
  mShown: Int64;
begin
  FDesk.Tick;
  Sleep(2 * cWaitMs);
  FDesk.Tick;
  mShown := FTime.Seconds(cKey);
  Assert.IsTrue(mShown >= 2, 'gezählt');
  FDesk.WhileAsked :=
    procedure
    begin
      Sleep(cWaitMs);
      FDesk.Tick;
    end;
  mEntries := FField.Menu();
  mEntries[cReset].OnClick();
  Assert.AreNotEqual('', FDesk.Asked);
  Assert.IsTrue(FTime.Seconds(cKey) >= 1, 'Zeit während der Rückfrage bleibt');
  Assert.IsTrue(FTime.Seconds(cKey) < mShown, 'gezeigte Zeit ist weg');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeTrackerTimeTests);

end.
