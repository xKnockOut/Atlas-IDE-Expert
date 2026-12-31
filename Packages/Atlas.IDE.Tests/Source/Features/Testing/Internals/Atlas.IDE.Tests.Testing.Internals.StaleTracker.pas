/// <summary>Veraltete Testergebnisse in der IDE: Stände nach jedem Lauf merken und für die Code Lens prüfen.</summary>
/// <remarks>
/// Veraltete Testergebnisse in der IDE (#1770, tests.stale):
/// - Nach jedem gemeldeten Lauf (Haken OnReported des Läufers) merkt sich das
///   Modul je Test den Stand des Rumpfs aus dem Text der Testunit (Puffer der
///   IDE, sonst Platte), mit tests.stale.units auch die Prüfsummen der Units,
///   die die Testunit verwendet und die das Testprojekt kennt
///   (Atlas.IDE.Tests.Testing.Internals.Stale).
/// - Die Code Lens fragt nach jedem Lesen ihrer Unit, welche Tests veraltet
///   sind (StaleIn).
/// - „Veraltete Tests ausführen“ (Run) führt die Tests aus, deren Stand
///   abweicht; haben mehrere Testprojekte veraltete Tests, zuerst das aktive.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.StaleTracker;

interface

uses
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Stale,
  Atlas.IDE.Tests.Testing.Internals.Runner;

type
  TAtlasIdeStaleTests = class
  private
    FTests: TAtlasIdeTests;
    FStamps: TAtlasTestStamps;
  public
    /// <summary>ATests gehört dem Aufrufer und lebt länger.</summary>
    constructor Create(ATests: TAtlasIdeTests);
    destructor Destroy; override;
    /// <summary>Stand der Tests des Laufs ARun merken (Haken OnReported); nichts mit tests.stale aus.</summary>
    procedure Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
    /// <summary>Schlüssel der Tests von AUnit (Text ALines) mit veraltetem Ergebnis; leer mit tests.stale aus.
    /// </summary>
    function StaleIn(const AUnit: TDUnitXUnit; const ALines: TArray<string>): TArray<string>;
    /// <summary>Befehl „Veraltete Tests ausführen“.</summary>
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Projects;

{ TAtlasIdeStaleTests }

constructor TAtlasIdeStaleTests.Create(ATests: TAtlasIdeTests);
begin
  inherited Create;
  FTests := ATests;
  FStamps := TAtlasTestStamps.Create;
end;

destructor TAtlasIdeStaleTests.Destroy;
begin
  FStamps.Free;
  inherited Destroy;
end;

procedure TAtlasIdeStaleTests.Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
var
  mDone: TArray<string>;
  mItem: TTestCaseResult;
  mFileName: string;
  mLines: TArray<string>;
  mUnits: TArray<TAtlasUnitStamp>;
begin
  if not TAtlasTestingSettings.Current.TestsStale then
  begin
    Exit;
  end;
  // Jede Testunit des Laufs einmal, mit dem Text von jetzt.
  mDone := nil;
  for mItem in ARun.Cases do
  begin
    mFileName := '';
    if (mItem.UnitName <> '') and (IndexText(mItem.UnitName, mDone) < 0) then
    begin
      mDone := mDone + [mItem.UnitName];
      mFileName := TAtlasIdeTestProjects.UnitFileOf(ATarget.Project, mItem.UnitName);
    end;
    if (mFileName = '') or not TAtlasIdeFiles.ReadLines(mFileName, mLines) then
    begin
      Continue;
    end;
    mUnits := nil;
    if TAtlasTestingSettings.Current.TestsStaleUnits then
    begin
      mUnits := TAtlasTestStamps.UnitStamps(mLines, TAtlasIdeTestProjects.UnitFiles(ATarget.Project),
        TAtlasIdeFiles.LineReader());
    end;
    FStamps.Remember(ATarget.Project, mFileName, TDUnitXSource.Scan(mLines), mLines, ARun.Cases, mUnits);
  end;
end;

function TAtlasIdeStaleTests.StaleIn(const AUnit: TDUnitXUnit; const ALines: TArray<string>): TArray<string>;
begin
  Result := nil;
  if TAtlasTestingSettings.Current.TestsStale and (FStamps.Count > 0) then
  begin
    Result := FStamps.StaleIn(AUnit, ALines, TAtlasTestingSettings.Current.TestsStaleUnits,
      TAtlasIdeFiles.LineReader());
  end;
end;

procedure TAtlasIdeStaleTests.Run;
var
  mRuns: TArray<TAtlasStaleRun>;
  mActive: string;
  mIndex, mChosen: Integer;
begin
  if not TAtlasSettings.Current.TestRun or not TAtlasTestingSettings.Current.TestsStale then
  begin
    Exit;
  end;
  mRuns := FStamps.StaleRuns(TAtlasTestingSettings.Current.TestsStaleUnits, TAtlasIdeFiles.LineReader());
  if Length(mRuns) = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoStale));
    Exit;
  end;
  // Ein Lauf auf einmal: das aktive Testprojekt, sonst das erste mit veralteten Tests.
  mChosen := 0;
  mActive := TAtlasIdeFiles.ActiveProjectFile;
  for mIndex := 0 to High(mRuns) do
  begin
    if (mActive <> '') and SameText(mRuns[mIndex].Project, mActive) then
    begin
      mChosen := mIndex;
      Break;
    end;
  end;
  FTests.RunTests(mRuns[mChosen].FileName, mRuns[mChosen].Names, False);
end;

end.
