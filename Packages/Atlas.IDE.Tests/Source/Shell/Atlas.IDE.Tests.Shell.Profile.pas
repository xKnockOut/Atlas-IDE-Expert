/// <summary>Abschnitt „Tests“ des Reiters „Atlas“ unter dem Editor zusammensetzen und über den Scope des Moduls
/// anmelden.</summary>
/// <remarks>
/// Abschnitt „Tests“ des Reiters „Atlas“ unter dem Editor (#2654) zusammensetzen und über den Scope des Moduls
/// anmelden: atlas/coveredBy mit dem Text des Editors (IAtlasCodeEdits von Base, sonst leer) über
/// TAtlasTestsHost.RunRequestAsync (Antwort im Hauptthread, nach dem Abmelden keine mehr, Regel 3); Stand und
/// Ausführen über den Testlauf des Moduls, solange „Tests ausführen“ läuft. Den Abschnitt löst der Scope beim
/// Abmelden.</remarks>
unit Atlas.IDE.Tests.Shell.Profile;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Runner;

/// <summary>Abschnitt „Tests“ über AScope anmelden; ATests: laufender Testlauf, nil ohne.</summary>
procedure ProvideUnitProfileSection(const AScope: IAtlasModuleScope; const ATests: TFunc<TAtlasIdeTests>);

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.CoveredBy,
  Atlas.IDE.Tests.Testing.Adapters.Profile,
  Atlas.IDE.Tests.Testing.Settings;

const
  cTimeoutMs = 8000;

function UriToPath(AUri: string): string;
begin
  Result := TLspSessionJson.UriToPath(AUri);
end;

/// <summary>Text der Datei im Editor; '' ohne Änderungen von Base (der Server liest dann die Datei).</summary>
function EditorText(const AFileName: string): string;
var
  mItem: IInterface;
  mEdits: IAtlasCodeEdits;
begin
  Result := '';
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasCodeEdits, mItem) and
    Supports(mItem, IAtlasCodeEdits, mEdits) then
  begin
    Result := mEdits.CurrentText(AFileName);
  end;
end;

function NotCancelled: Boolean;
begin
  Result := False;
end;

function AskOf(const AScope: IAtlasModuleScope; const ATests: TFunc<TAtlasIdeTests>): TAtlasTestsProfileAsk;
var
  mTesting: TAtlasTestingValues;
begin
  Result :=
    function(const AFileName: string; const ADone: TProc<string>): Boolean
    var
      mSettings: TAtlasPluginSettings;
    begin
      mSettings := TAtlasSettings.Current;
      mTesting := TAtlasTestingSettings.From(mSettings);
      Result := mSettings.TestRun and (ATests() <> nil) and TAtlasTestsHost.RunRequestAsync(AScope,
        TAtlasFeature.UnitProfile, TAtlasTestsServerRequest.Create(TAtlasCoveredBy.cMethod,
        TAtlasCoveredBy.Params(TLspSessionJson.PathToUri(AFileName), EditorText(AFileName),
        mTesting.TestsCoveredByDepth, mTesting.TestsCoveredByPrivate), cTimeoutMs, NotCancelled), ADone);
    end;
end;

function TallyOfTests(const ATests: TFunc<TAtlasIdeTests>): TAtlasCoveredTallyFunc;
begin
  Result :=
    function(const AUnitName, AFixture, AMethod: string): TAtlasTestTally
    var
      mTests: TAtlasIdeTests;
      mKey: TAtlasTestKey;
    begin
      Result := Default(TAtlasTestTally);
      mTests := ATests();
      if mTests = nil then
      begin
        Exit;
      end;
      mKey := Default(TAtlasTestKey);
      mKey.Method := AMethod;
      Result := mTests.Report.TallyOf(AUnitName, AFixture, TArray<TAtlasTestKey>.Create(mKey),
        TAtlasTestRun.StaleOf(nil, AUnitName, AFixture));
    end;
end;

function RunOf(const ATests: TFunc<TAtlasIdeTests>): TAtlasTestsProfileRun;
begin
  Result :=
    procedure(const AFileName: string; const ANames: TArray<string>)
    var
      mTests: TAtlasIdeTests;
    begin
      mTests := ATests();
      if mTests <> nil then
      begin
        mTests.RunTests(AFileName, ANames, False);
      end;
    end;
end;

procedure ProvideUnitProfileSection(const AScope: IAtlasModuleScope; const ATests: TFunc<TAtlasIdeTests>);
var
  mParts: TAtlasTestsProfileParts;
  mSection: IAtlasUnitProfileSection;
begin
  mParts := Default(TAtlasTestsProfileParts);
  mParts.Ask := AskOf(AScope, ATests);
  mParts.UriToPath := UriToPath;
  mParts.TallyOf := TallyOfTests(ATests);
  mParts.Run := RunOf(ATests);
  mSection := TAtlasTestsProfileSection.Create(mParts);
  AScope.Provide(IAtlasUnitProfileSection, mSection);
end;

end.
