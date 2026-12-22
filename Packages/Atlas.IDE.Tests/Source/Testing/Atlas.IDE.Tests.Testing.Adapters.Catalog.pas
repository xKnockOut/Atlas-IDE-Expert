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
    /// <summary>Volle Namen aller Testmethoden der offenen Testprojekte.</summary>
    function AllNames: TArray<string>;
    /// <summary>Testprojekt und Testunit des Tests AFullName; False, wenn er in keinem offenen steht.</summary>
    function Locate(const AFullName: string; out AProject, AFileName: string): Boolean;
  public
    /// <summary>ATests liefert den Läufer; nil, solange „Tests ausführen“ aus ist.</summary>
    constructor Create(const ATests: TFunc<TAtlasIdeTests>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function StatesOf(const ANames: TArray<string>): TArray<TAtlasNamedTestState>;
    /// <inheritdoc/>
    function RanLast(const ANames: TArray<string>): TArray<Boolean>;
    /// <inheritdoc/>
    function AtCursor(out AFullName: string): Boolean;
    /// <inheritdoc/>
    function Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
    /// <inheritdoc/>
    function GoToTest(const AFullName: string): Boolean;
    /// <inheritdoc/>
    function RunTest(const AFullName: string; out AReason: string): Boolean;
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
    FStates.Take(mCases);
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
    FStates.Take(mTests.Report.Cases);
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

function TAtlasIdeTestCatalog.AllNames: TArray<string>;
var
  mProject, mFileName: string;
  mNames: TList<string>;
begin
  mNames := TList<string>.Create;
  try
    for mProject in TAtlasIdeTestProjects.TestProjects('') do
    begin
      for mFileName in TAtlasTestsHost.Ide.ModuleFiles(mProject) do
      begin
        if SameText(ExtractFileExt(mFileName), '.pas') then
        begin
          // Andere Units haben keine Fixtures und damit keine Namen.
          mNames.AddRange(TAtlasTestCatalogNames.NamesOf(FScans.Scan(mFileName).Found));
        end;
      end;
    end;
    Result := mNames.ToArray;
  finally
    mNames.Free;
  end;
end;

function TAtlasIdeTestCatalog.Pick(const ACaption: string; var ANames: TArray<string>): Boolean;
var
  mPick: TAtlasTestPickList;
  mNames: TArray<string>;
  mStates: TArray<TAtlasNamedTestState>;
  mIndex: Integer;
begin
  mNames := AllNames;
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

function TAtlasIdeTestCatalog.RunTest(const AFullName: string; out AReason: string): Boolean;
var
  mTests: TAtlasIdeTests;
  mProject, mFileName: string;
  mSelection: TAtlasTestSelection;
begin
  AReason := '';
  mTests := FTests();
  if mTests = nil then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.WelcomeQuickReasonTestsOff);
  end
  else if mTests.Busy then
  begin
    AReason := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy);
  end
  else if not Locate(AFullName, mProject, mFileName) or
    not TAtlasTestDebug.SelectByName(FScans.Scan(mFileName).Found, AFullName, mSelection) then
  begin
    AReason := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsSlowestNotFound, [AFullName]);
  end
  else
  begin
    // Die Testunit kann zu mehreren Testprojekten gehören: Der Läufer fragt dann einmal, wie an der Testmarke.
    mTests.RunTests(mFileName, mSelection.Names, False);
  end;
  Result := AReason = '';
end;

end.
