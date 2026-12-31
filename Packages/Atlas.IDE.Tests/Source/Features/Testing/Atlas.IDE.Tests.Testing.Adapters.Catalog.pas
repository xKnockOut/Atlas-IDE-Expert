/// <summary>Testliste für andere Module: Stand benannter Tests, Auswahl, Sprung und Lauf in der IDE.</summary>
/// <remarks>
/// Erfüllt IAtlasTestCatalog (Atlas.IDE.Base.Foundation.Tests, #2644) über die offenen Testprojekte:
/// - Stand: die abgelegten letzten Läufe (tests.lastRun, eine Datei je Testprojekt, nur bei Änderung neu gelesen),
///   darüber die Ergebnisse und die hängenden Tests dieser Sitzung. Ein Lauf einzelner Tests ersetzt die Datei; was sie
///   vorher sagte, bleibt in dieser Sitzung bekannt.
/// - Auswahl: die Testmethoden aller Testunits der Projektgruppe, aus dem Stand, den auch das Fenster „Atlas-Tests“
///   nutzt (Testing.Internals.UnitScans). Was fehlt oder sich geändert hat, liest ein Auftrag im Hintergrund von
///   der Platte (Testing.Internals.UnitReading); so lange füllt sich „Tests wählen“ noch, und TryAllMethods sagt
///   False. Units mit ungespeichertem Text kommen jedes Mal aus dem Editor. Mit dem Modul endet der Auftrag.
/// - Lauf: über den Läufer des Moduls; mit „Tests ausführen“ aus nennt RunTest den Grund.
/// Rechnen und Zählen stehen in Atlas.IDE.Tests.Testing.Internals.TestCatalog. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Adapters.Catalog;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Diagnostics.BackgroundJobs,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.TestCatalog,
  Atlas.IDE.Tests.Testing.Internals.UnitReading,
  Atlas.IDE.Tests.Testing.Internals.UnitScans;

type
  /// <summary>Testliste über die offenen Testprojekte.</summary>
  TAtlasIdeTestCatalog = class(TInterfacedObject, IAtlasTestCatalog)
  private
    FTests: TFunc<TAtlasIdeTests>;
    FStates: TAtlasNamedTestStates;
    /// <summary>Abgelegte letzte Läufe.</summary>
    FStored: TAtlasStoredTestRuns;
    FScans: IAtlasTestUnitScans;
    /// <summary>Aufträge von FReading.</summary>
    FJobs: TAtlasBackgroundJobs;
    FReading: TAtlasTestUnitReading;
    /// <summary>Stände auffrischen: abgelegte Läufe, danach die Ergebnisse und die hängenden Tests dieser Sitzung.
    /// </summary>
    procedure Refresh;
    /// <summary>Testprojekt und Testunit des Tests AFullName; False, wenn er in keinem offenen steht.</summary>
    function Locate(const AFullName: string; out AProject, AFileName: string): Boolean;
    /// <summary>Die Pascal-Units der offenen Testprojekte.</summary>
    class function Units: TArray<string>; static;
    /// <summary>Volle Namen aller Testmethoden in den Units AFiles (AAll) und derer mit [Ignore] (AIgnored); AChecked:
    /// Ihre Änderungszeiten sind gerade geprüft, der gemerkte Stand gilt.</summary>
    procedure Collect(const AFiles: TArray<string>; AChecked: Boolean; out AAll, AIgnored: TArray<string>);
    /// <summary>Zeilen für „Tests wählen“ (TAtlasTestPickLoad); False, solange der Hintergrund noch liest.</summary>
    function LoadRows(out ARows: TArray<TAtlasTestPickRow>): Boolean;
    /// <summary>Namen wie Collect aus allen Testprojekten; False, solange der Hintergrund ihre Units noch liest.
    /// </summary>
    function TryRead(out AAll, AIgnored: TArray<string>): Boolean;
    /// <summary>Läufer, der jetzt Tests starten kann; sonst nil mit Grund.</summary>
    function Ready(out AReason: string): TAtlasIdeTests;
  public
    /// <summary>ATests liefert den Läufer; nil, solange „Tests ausführen“ aus ist. AScans: gelesene Units, mit dem
    /// Läufer und dem Fenster „Atlas-Tests“ geteilt.</summary>
    constructor Create(const ATests: TFunc<TAtlasIdeTests>; const AScans: IAtlasTestUnitScans);
    destructor Destroy; override;
    /// <inheritdoc/>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <inheritdoc/>
    function RanLast(const ANames: TArray<string>): TArray<Boolean>;
    /// <inheritdoc/>
    function BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
    /// <inheritdoc/>
    function MethodsOf(const ANames: TArray<string>): TArray<string>;
    /// <inheritdoc/>
    function AllMethods: TArray<string>;
    /// <inheritdoc/>
    function TryAllMethods(out ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AtCursor(out AFullName: string): Boolean;
    /// <inheritdoc/>
    function Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function GoToTest(const AFullName: string): Boolean;
    /// <inheritdoc/>
    function RunTest(const AFullName: string; out AReason: string): Boolean;
    /// <inheritdoc/>
    function RunTests(const AFileName: string; const ANames: TArray<string>; out AReason: string): Boolean;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.DUnitX,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Text.TestResults,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.LastRunStore,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.TestNavigation,
  Atlas.IDE.Tests.Testing.Internals.Texts;

/// <summary>Zeilen der Datei AFileName von der Platte, ohne die IDE zu fragen; False, wenn sie sich nicht lesen lässt.
/// </summary>
function DiskLines(const AFileName: string; out ALines: TArray<string>): Boolean;
begin
  ALines := nil;
  Result := True;
  try
    ALines := TTextLines.SplitLines(TAtlasTextFile.LoadText(AFileName));
  except
    on E: Exception do
    begin
      if not TAtlasTextFile.IsReadError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

/// <summary>Aufträge von AJobs als Haken; AJobs lebt länger als das Lesen.</summary>
function BackgroundOf(AJobs: TAtlasBackgroundJobs): TAtlasTestBackground;
begin
  Result :=
    function(const AWork, ADone: TProc): Boolean
    begin
      // Hat die Sicherung das Feature abgeschaltet, käme das Ergebnis nie an: Dann liest der Hauptthread.
      Result := not TAtlasGuard.Disabled(TAtlasFeature.Build) and AJobs.Run(AWork, ADone);
    end;
end;

/// <summary>Lesen im Hintergrund über die Aufträge AJobs: Platte, Uhr, Abbruch mit dem Thread.</summary>
function ReadingHooks(AJobs: TAtlasBackgroundJobs): TAtlasTestReadingHooks;
begin
  Result := Default(TAtlasTestReadingHooks);
  Result.Background := BackgroundOf(AJobs);
  Result.DiskLines :=
    function(const AFileName: string; out ALines: TArray<string>): Boolean
    begin
      Result := DiskLines(AFileName, ALines);
    end;
  Result.AgeOf :=
    function(const AFileName: string): TDateTime
    begin
      Result := TAtlasDataFile.ChangedOn(AFileName);
    end;
  Result.Cancelled :=
    function: Boolean
    begin
      Result := TThread.CheckTerminated;
    end;
  Result.Ticks :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
end;

{ TAtlasIdeTestCatalog }

constructor TAtlasIdeTestCatalog.Create(const ATests: TFunc<TAtlasIdeTests>; const AScans: IAtlasTestUnitScans);
begin
  inherited Create;
  FTests := ATests;
  FStates := TAtlasNamedTestStates.Create;
  FScans := AScans;
  FJobs := TAtlasBackgroundJobs.Create(HInstance, TAtlasFeature.Build);
  FReading := TAtlasTestUnitReading.Create(AScans, ReadingHooks(FJobs));
  FStored := TAtlasStoredTestRuns.Create(FStates,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TAtlasDataFile.TryRead(AFileName, AText);
    end,
    function(const AFileName: string): TDateTime
    begin
      Result := TAtlasDataFile.ChangedOn(AFileName);
    end);
end;

destructor TAtlasIdeTestCatalog.Destroy;
begin
  // Zuerst die Aufträge: Danach erreicht kein Ergebnis mehr das Lesen.
  FJobs.Free;
  FReading.Free;
  FStored.Free;
  FStates.Free;
  FTests := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTestCatalog.Refresh;
var
  mProject: string;
  mProjects: TArray<string>;
  mTests: TAtlasIdeTests;
  mHangs: TArray<TAtlasTestHung>;
begin
  mProjects := TAtlasIdeTestProjects.TestProjects('');
  for mProject in mProjects do
  begin
    FStored.Take(TAtlasIdeTestLastRun.FileOf(mProject));
  end;
  mTests := FTests();
  if mTests <> nil then
  begin
    FStates.Take(mTests.Report.Cases,
      function(const ACase: TTestCaseResult): TDateTime
      begin
        Result := mTests.Report.BuiltUtc(ACase);
      end);
    mHangs := nil;
    for mProject in mProjects do
    begin
      mHangs := mHangs + mTests.Report.HungOf(mProject);
    end;
    FStates.NoteHangs(mHangs);
  end;
end;

function TAtlasIdeTestCatalog.StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
begin
  if Length(ANames) > 0 then
  begin
    Refresh;
  end;
  Result := FStates.StatesOf(ANames);
end;

function TAtlasIdeTestCatalog.RanLast(const ANames: TArray<string>): TArray<Boolean>;
var
  mTests: TAtlasIdeTests;
  mCases: TArray<TTestCaseResult>;
begin
  mCases := nil;
  mTests := FTests();
  if mTests <> nil then
  begin
    mCases := mTests.Report.LastRun;
  end;
  Result := TAtlasTestCatalogNames.RanIn(mCases, ANames);
end;

function TAtlasIdeTestCatalog.BuiltSince(const ANames: TArray<string>; ASinceUtc: TDateTime): TArray<Boolean>;
begin
  if Length(ANames) > 0 then
  begin
    Refresh;
  end;
  Result := FStates.BuiltSince(ANames, ASinceUtc);
end;

function TAtlasIdeTestCatalog.MethodsOf(const ANames: TArray<string>): TArray<string>;
var
  mAll, mIgnored: TArray<string>;
begin
  // Nur die Units der gefragten Tests lesen: Beim ersten Mal kosten alle spürbar Zeit.
  Collect(TAtlasTestCatalogNames.UnitFiles(Units, ANames), False, mAll, mIgnored);
  Result := TAtlasTestCatalogNames.MethodsOf(mAll, mIgnored, ANames);
end;

function TAtlasIdeTestCatalog.AtCursor(out AFullName: string): Boolean;
var
  mFileName: string;
  mLine: Integer;
  mSelection: TAtlasTestSelection;
begin
  AFullName := '';
  Result := TAtlasTestsHost.Ide.TopEditor(mFileName, mLine) and SameText(ExtractFileExt(mFileName), '.pas') and
    TAtlasTestDebug.SelectAt(TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(mFileName))),
    mLine, mSelection) and (mSelection.Method <> '');
  if Result then
  begin
    AFullName := string.Join('.', TArray<string>.Create(mSelection.UnitName, mSelection.Fixture, mSelection.Method));
  end;
end;

class function TAtlasIdeTestCatalog.Units: TArray<string>;
var
  mProject, mFileName: string;
  mFiles: TList<string>;
  mSeen: TDictionary<string, Boolean>;
begin
  mFiles := TList<string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mProject in TAtlasIdeTestProjects.TestProjects('') do
    begin
      for mFileName in TAtlasTestsHost.Ide.ModuleFiles(mProject) do
      begin
        // Eine Testunit kann zu mehreren Testprojekten gehören.
        if SameText(ExtractFileExt(mFileName), '.pas') and mSeen.TryAdd(TPathKeys.KeyOf(mFileName), True) then
        begin
          mFiles.Add(mFileName);
        end;
      end;
    end;
    Result := mFiles.ToArray;
  finally
    mSeen.Free;
    mFiles.Free;
  end;
end;

procedure TAtlasIdeTestCatalog.Collect(const AFiles: TArray<string>; AChecked: Boolean;
  out AAll, AIgnored: TArray<string>);
var
  mFileName: string;
  mScan: TAtlasTestUnitScan;
  mAll, mIgnored: TList<string>;
begin
  mAll := TList<string>.Create;
  mIgnored := TList<string>.Create;
  try
    FScans.NoteUnsaved(TAtlasTestsHost.Ide.UnsavedFiles);
    for mFileName in AFiles do
    begin
      if AChecked then
      begin
        mScan := FScans.Latest(mFileName);
      end
      else
      begin
        mScan := FScans.Scan(mFileName);
      end;
      // Units ohne Fixtures haben keine Namen.
      mAll.AddRange(TAtlasTestCatalogNames.NamesOf(mScan.Found));
      mIgnored.AddRange(TAtlasTestCatalogNames.IgnoredOf(mScan.Found));
    end;
    AAll := mAll.ToArray;
    AIgnored := mIgnored.ToArray;
  finally
    mIgnored.Free;
    mAll.Free;
  end;
end;

function TAtlasIdeTestCatalog.AllMethods: TArray<string>;
var
  mAll, mIgnored: TArray<string>;
begin
  Collect(Units, False, mAll, mIgnored);
  Result := TAtlasTestCatalogNames.MethodsOf(mAll, mIgnored, mAll);
end;

function TAtlasIdeTestCatalog.TryRead(out AAll, AIgnored: TArray<string>): Boolean;
var
  mFiles: TArray<string>;
begin
  AAll := nil;
  AIgnored := nil;
  // Solange eine Portion läuft, nicht erst die Projekte der IDE durchgehen: Gefragt wird im Takt.
  Result := not FReading.Running;
  if not Result then
  begin
    Exit;
  end;
  mFiles := Units;
  FScans.NoteUnsaved(TAtlasTestsHost.Ide.UnsavedFiles);
  Result := FReading.Ready(mFiles);
  if Result then
  begin
    Collect(mFiles, True, AAll, AIgnored);
  end;
end;

function TAtlasIdeTestCatalog.TryAllMethods(out ANames: TArray<string>): Boolean;
var
  mAll, mIgnored: TArray<string>;
begin
  Result := TryRead(mAll, mIgnored);
  ANames := TAtlasTestCatalogNames.MethodsOf(mAll, mIgnored, mAll);
end;

function TAtlasIdeTestCatalog.LoadRows(out ARows: TArray<TAtlasTestPickRow>): Boolean;
var
  mNames, mIgnored: TArray<string>;
  mStates: TArray<TAtlasNamedTestState>;
  mIndex: Integer;
begin
  ARows := nil;
  Result := TryRead(mNames, mIgnored);
  mStates := StatesOf(mNames);
  SetLength(ARows, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    ARows[mIndex] := TAtlasTestPickRow.Make(mNames[mIndex], mStates[mIndex]);
  end;
end;

function TAtlasIdeTestCatalog.Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
var
  mPick: TAtlasTestPickList;
begin
  mPick := Default(TAtlasTestPickList);
  mPick.Caption := ACaption;
  mPick.Chosen := ANames;
  if not LoadRows(mPick.Rows) then
  begin
    mPick.Load := LoadRows;
  end;
  // Ohne Tests gar nicht erst öffnen; stellt es sich erst beim Lesen heraus, schließt sich das Fenster.
  Result := (Assigned(mPick.Load) or (mPick.Rows <> nil)) and TAtlasTestsHost.Dialogs.PickTests(mPick);
  if Result then
  begin
    ANames := mPick.Chosen;
  end
  else if not Assigned(mPick.Load) and (mPick.Rows = nil) then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoProject));
  end;
end;

function TAtlasIdeTestCatalog.Locate(const AFullName: string; out AProject, AFileName: string): Boolean;
var
  mProject: string;
  mLine: Integer;
begin
  AProject := '';
  AFileName := '';
  Result := False;
  for mProject in TAtlasIdeTestProjects.TestProjects('') do
  begin
    if TAtlasIdeTestDebugger.LocateByName(mProject, AFullName, AFileName, mLine) then
    begin
      AProject := mProject;
      Exit(True);
    end;
  end;
end;

function TAtlasIdeTestCatalog.GoToTest(const AFullName: string): Boolean;
var
  mProject, mFileName: string;
begin
  Result := Locate(AFullName, mProject, mFileName) and TAtlasIdeTestNavigation.GoToTest(mProject, AFullName);
end;

function TAtlasIdeTestCatalog.Ready(out AReason: string): TAtlasIdeTests;
begin
  AReason := '';
  Result := FTests();
  if Result = nil then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.WelcomeQuickReasonTestsOff);
  end
  else if Result.Busy then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy);
    Result := nil;
  end;
end;

function TAtlasIdeTestCatalog.RunTest(const AFullName: string; out AReason: string): Boolean;
var
  mTests: TAtlasIdeTests;
  mProject, mFileName: string;
  mSelection: TAtlasTestSelection;
begin
  mTests := Ready(AReason);
  Result := mTests <> nil;
  if not Result then
  begin
    Exit;
  end;
  FScans.NoteUnsaved(TAtlasTestsHost.Ide.UnsavedFiles);
  Result := Locate(AFullName, mProject, mFileName) and
    TAtlasTestDebug.SelectByName(FScans.Scan(mFileName).Found, AFullName, mSelection);
  if Result then
  begin
    // Die Testunit kann zu mehreren Testprojekten gehören: Der Läufer fragt dann einmal, wie an der Testmarke.
    mTests.RunTests(mFileName, mSelection.Names, False);
  end
  else
  begin
    AReason := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsSlowestNotFound, [AFullName]);
  end;
end;

function TAtlasIdeTestCatalog.RunTests(const AFileName: string; const ANames: TArray<string>;
  out AReason: string): Boolean;
var
  mTests: TAtlasIdeTests;
begin
  mTests := Ready(AReason);
  Result := mTests <> nil;
  if not Result then
  begin
    Exit;
  end;
  if ANames = nil then
  begin
    mTests.RunAll;
  end
  else
  begin
    mTests.RunTests(AFileName, ANames, False);
  end;
end;

end.
