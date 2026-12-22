/// <summary>Testliste für andere Module: Stand benannter Tests, Auswahl, Sprung und Lauf in der IDE.</summary>
/// <remarks>
/// Erfüllt IAtlasTestCatalog (Atlas.IDE.Base.Foundation.Tests, #2644) über die offenen Testprojekte:
/// - Stand: die abgelegten letzten Läufe (tests.lastRun, eine Datei je Testprojekt, nur bei Änderung neu gelesen),
///   darüber die Ergebnisse dieser Sitzung. Ein Lauf einzelner Tests ersetzt die Datei; was sie vorher sagte, bleibt in
///   dieser Sitzung bekannt.
/// - Auswahl: die Testmethoden aller Testunits der Projektgruppe. Gelesen wird beim Öffnen des Fensters, danach nur,
///   was sich geändert hat.
/// - Lauf: über den Läufer des Moduls; mit „Tests ausführen“ aus nennt RunTest den Grund.
/// Rechnen und Zählen stehen in Atlas.IDE.Tests.Testing.TestCatalog. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Adapters.Catalog;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Testing.Runner,
  Atlas.IDE.Tests.Testing.TestCatalog,
  Atlas.IDE.Tests.Testing.UnitScans;

type
  /// <summary>Testliste über die offenen Testprojekte.</summary>
  TAtlasIdeTestCatalog = class(TInterfacedObject, IAtlasTestCatalog)
  private
    FTests: TFunc<TAtlasIdeTests>;
    FStates: TAtlasNamedTestStates;
    FScans: TAtlasTestUnitScans;
    /// <summary>Änderungszeit der schon übernommenen letzten Läufe je Datei.</summary>
    FRead: TDictionary<string, TDateTime>;
    /// <summary>Letzten Lauf aus der Datei AFileName übernehmen, wenn sie neu oder geändert ist.</summary>
    procedure TakeFile(const AFileName: string);
    /// <summary>Stände auffrischen: abgelegte Läufe, danach die Ergebnisse dieser Sitzung.</summary>
    procedure Refresh;
    /// <summary>Testprojekt und Testunit des Tests AFullName; False, wenn er in keinem offenen steht.</summary>
    function Locate(const AFullName: string; out AProject, AFileName: string): Boolean;
    /// <summary>Die Pascal-Units der offenen Testprojekte.</summary>
    class function Units: TArray<string>; static;
    /// <summary>Volle Namen aller Testmethoden in den Units AFiles (AAll) und derer mit [Ignore] (AIgnored).</summary>
    procedure Collect(const AFiles: TArray<string>; out AAll, AIgnored: TArray<string>);
    /// <summary>Läufer, der jetzt Tests starten kann; sonst nil mit Grund.</summary>
    function Ready(out AReason: string): TAtlasIdeTests;
  public
    /// <summary>ATests liefert den Läufer; nil, solange „Tests ausführen“ aus ist.</summary>
    constructor Create(const ATests: TFunc<TAtlasIdeTests>);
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
  Atlas.Text.DUnitX,
  Atlas.Text.Lines,
  Atlas.Text.TestResults,
  Atlas.Text.TestRunFile,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Contract.PickTests,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Tests.Testing.Debugger,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.IDE.Tests.Testing.LastRunStore,
  Atlas.IDE.Tests.Testing.Projects,
  Atlas.IDE.Tests.Testing.TestNavigation,
  Atlas.IDE.Tests.Testing.Texts;

{ TAtlasIdeTestCatalog }

constructor TAtlasIdeTestCatalog.Create(const ATests: TFunc<TAtlasIdeTests>);
begin
  inherited Create;
  FTests := ATests;
  FStates := TAtlasNamedTestStates.Create;
  FScans := TAtlasTestUnitScans.Create(TAtlasIdeFiles.LineReader(), nil);
  FRead := TDictionary<string, TDateTime>.Create;
end;

destructor TAtlasIdeTestCatalog.Destroy;
begin
  FRead.Free;
  FScans.Free;
  FStates.Free;
  FTests := nil;
  inherited Destroy;
end;

procedure TAtlasIdeTestCatalog.TakeFile(const AFileName: string);
var
  mAge, mKnown: TDateTime;
  mText: string;
  mRun: TTestRunFile;
  mCases: TArray<TTestCaseResult>;
  mIndex: Integer;
  mBuiltUtc: TDateTime;
begin
  if not FileAge(AFileName, mAge) or (FRead.TryGetValue(AFileName, mKnown) and (mKnown = mAge)) then
  begin
    Exit;
  end;
  FRead.AddOrSetValue(AFileName, mAge);
  if TAtlasDataFile.TryRead(AFileName, mText) and TTestRunFiles.Parse(mText, mRun) then
  begin
    mCases := nil;
    SetLength(mCases, Length(mRun.Cases));
    for mIndex := 0 to High(mRun.Cases) do
    begin
      mCases[mIndex] := mRun.Cases[mIndex].Test;
    end;
    // Eine Ablage aus älteren Fassungen nennt den Stand nicht (0): Ihre Ergebnisse gelten als veraltet.
    mBuiltUtc := mRun.BuiltAtUtc;
    FStates.Take(mCases,
      function(const ACase: TTestCaseResult): TDateTime
      begin
        Result := mBuiltUtc;
      end);
  end;
end;

procedure TAtlasIdeTestCatalog.Refresh;
var
  mProject: string;
  mTests: TAtlasIdeTests;
begin
  for mProject in TAtlasIdeTestProjects.TestProjects('') do
  begin
    TakeFile(TAtlasIdeTestLastRun.FileOf(mProject));
  end;
  mTests := FTests();
  if mTests <> nil then
  begin
    FStates.Take(mTests.Report.Cases,
      function(const ACase: TTestCaseResult): TDateTime
      begin
        Result := mTests.Report.BuiltUtc(ACase);
      end);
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
  Collect(TAtlasTestCatalogNames.UnitFiles(Units, ANames), mAll, mIgnored);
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
        if SameText(ExtractFileExt(mFileName), '.pas') and mSeen.TryAdd(AnsiLowerCase(mFileName), True) then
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

procedure TAtlasIdeTestCatalog.Collect(const AFiles: TArray<string>; out AAll, AIgnored: TArray<string>);
var
  mFileName: string;
  mUnit: TDUnitXUnit;
  mAll, mIgnored: TList<string>;
begin
  mAll := TList<string>.Create;
  mIgnored := TList<string>.Create;
  try
    for mFileName in AFiles do
    begin
      // Units ohne Fixtures haben keine Namen.
      mUnit := FScans.Scan(mFileName).Found;
      mAll.AddRange(TAtlasTestCatalogNames.NamesOf(mUnit));
      mIgnored.AddRange(TAtlasTestCatalogNames.IgnoredOf(mUnit));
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
  Collect(Units, mAll, mIgnored);
  Result := TAtlasTestCatalogNames.MethodsOf(mAll, mIgnored, mAll);
end;

function TAtlasIdeTestCatalog.Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
var
  mPick: TAtlasTestPickList;
  mNames, mIgnored: TArray<string>;
  mStates: TArray<TAtlasNamedTestState>;
  mIndex: Integer;
begin
  Collect(Units, mNames, mIgnored);
  Result := False;
  if Length(mNames) = 0 then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsNoProject));
    Exit;
  end;
  mStates := StatesOf(mNames);
  mPick := Default(TAtlasTestPickList);
  mPick.Caption := ACaption;
  mPick.Chosen := ANames;
  SetLength(mPick.Rows, Length(mNames));
  for mIndex := 0 to High(mNames) do
  begin
    mPick.Rows[mIndex] := TAtlasTestPickRow.Make(mNames[mIndex], mStates[mIndex]);
  end;
  Result := TAtlasTestsHost.Dialogs.PickTests(mPick);
  if Result then
  begin
    ANames := mPick.Chosen;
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
