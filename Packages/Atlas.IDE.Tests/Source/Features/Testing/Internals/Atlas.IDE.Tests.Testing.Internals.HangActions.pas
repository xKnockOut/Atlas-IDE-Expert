/// <summary>Aktionen zum hängenden Test im Fenster „Atlas-Tests“: Rest ohne ihn ausführen oder ihn debuggen.</summary>
/// <remarks>
/// Aktionen zum hängenden Test (#2397) im Fenster „Atlas-Tests“, aus dem Controller gelöst
/// (Atlas.IDE.Tests.Testing.Internals.ExplorerController):
/// - RunRest führt alle Tests ohne den bzw. die hängenden aus (Atlas.IDE.Tests.Testing.Internals.RestRun), über den
/// Läufer.
/// - DebugHung startet den gewählten hängenden Test (sonst den ersten) erneut im Debugger; er hält nach der Zeitgrenze
///   an.
/// - HasHung sagt, ob im gewählten Testprojekt ein Test hängt (Kontextmenü des Baums).
/// Das Fenster gibt ihnen bei jedem Aufruf seinen Stand (gewähltes Testprojekt, Testunits, Baum). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.HangActions;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger;

type
  /// <summary>Stand des Fensters für die Aktionen: gewähltes Testprojekt (.dproj), seine Testunits und die Knoten
  /// des Baums.</summary>
  TAtlasTestHangView = record
    Project: string;
    Units: TArray<TAtlasTestUnitInput>;
    Nodes: TArray<TAtlasTestNode>;
  end;

  /// <summary>Liefert den Stand des Fensters.</summary>
  TAtlasTestHangSource = reference to function: TAtlasTestHangView;

  TAtlasIdeTestHangActions = class
  private
    FTests: TAtlasIdeTests;
    FDebugger: TAtlasIdeTestDebugger;
    FSource: TAtlasTestHangSource;
  public
    /// <summary>ATests und ADebugger gehören dem Aufrufer und leben länger.</summary>
    constructor Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const ASource: TAtlasTestHangSource);
    /// <summary>Alle Tests außer dem hängenden ausführen; ohne Hänger bzw. wenn er in keiner Testunit steht, eine
    /// Meldung statt dessen.</summary>
    procedure RunRest;
    /// <summary>Den hängenden Test im Debugger erneut ausführen; er hält nach der Zeitgrenze an.</summary>
    procedure DebugHung;
    /// <summary>Hängt ein Test des gewählten Testprojekts?</summary>
    function HasHung: Boolean;
    /// <summary>Der Stand des Fensters, den die Aktionen abfragen; auch für „Debuggen bis zum Fehlschlag“ (#2403).
    /// </summary>
    property Source: TAtlasTestHangSource read FSource;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.RestRun,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

function ProjectName(const AFileName: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AFileName), '');
end;

{ TAtlasIdeTestHangActions }

constructor TAtlasIdeTestHangActions.Create(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  const ASource: TAtlasTestHangSource);
begin
  inherited Create;
  FTests := ATests;
  FDebugger := ADebugger;
  FSource := ASource;
end;

procedure TAtlasIdeTestHangActions.RunRest;
var
  mView: TAtlasTestHangView;
  mHung: TArray<TAtlasTestHung>;
  mFound: TArray<TDUnitXUnit>;
  mRunning: TArray<TAtlasTestRunning>;
  mInput: TAtlasTestUnitInput;
  mEach: TAtlasTestHung;
begin
  mView := FSource();
  mHung := FTests.Report.HungOf(mView.Project);
  if Length(mHung) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.HangRestNone));
    Exit;
  end;
  mFound := nil;
  for mInput in mView.Units do
  begin
    mFound := mFound + [mInput.Found];
  end;
  mRunning := nil;
  for mEach in mHung do
  begin
    mRunning := mRunning + [mEach.Running];
  end;
  // Steht ein Hänger in keiner Testunit, träfe jede Liste ihn mit: dann lieber nicht starten.
  if not TAtlasTestRest.Excludes(mFound, mRunning) then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.HangRestUnknown, [ProjectName(mView.Project)]));
    Exit;
  end;
  FTests.RunRest(mView.Project, TAtlasTestRest.Names(mFound, mRunning));
end;

procedure TAtlasIdeTestHangActions.DebugHung;
var
  mView: TAtlasTestHangView;
  mHung: TArray<TAtlasTestHung>;
  mChosen: TArray<Integer>;
  mTarget: TAtlasTestHung;
  mReason, mSelected: string;
  mEach: TAtlasTestHung;
begin
  mView := FSource();
  mHung := FTests.Report.HungOf(mView.Project);
  if Length(mHung) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.HangRestNone));
    Exit;
  end;
  // Der gewählte Hänger, sonst der erste.
  mTarget := mHung[0];
  mSelected := '';
  if TAtlasTestsHost.ExplorerWindow.View <> nil then
  begin
    mChosen := TAtlasTestsHost.ExplorerWindow.View.SelectedNodes;
    if (Length(mChosen) > 0) and (mChosen[0] >= 0) and (mChosen[0] <= High(mView.Nodes)) then
    begin
      mSelected := mView.Nodes[mChosen[0]].FullName;
    end;
  end;
  for mEach in mHung do
  begin
    if (mSelected <> '') and SameText(mEach.Running.Name, mSelected) then
    begin
      mTarget := mEach;
    end;
  end;
  if not FDebugger.DebugHungTest(mView.Project, mTarget.Running.Name, TAtlasTestingSettings.Current.TestsTestTimeoutSec,
    mReason) then
  begin
    FTests.Say(mReason);
  end;
end;

function TAtlasIdeTestHangActions.HasHung: Boolean;
begin
  Result := Length(FTests.Report.HungOf(FSource().Project)) > 0;
end;

end.
