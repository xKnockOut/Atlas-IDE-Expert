/// <summary>Abschnitt „Tests“ des Reiters „Atlas“ als IAtlasUnitProfileSection: Stand je Methode und Lauf der
/// Unit.</summary>
/// <remarks>
/// Abschnitt „Tests“ des Reiters „Atlas“ (#2654) als IAtlasUnitProfileSection: fragt atlas/coveredBy über Ask
/// (OverRuns: mit dem Text des Editors aus IAtlasCodeEdits, sonst liest der Server die Datei; Antwort im Hauptthread),
/// zählt den Stand je Methode über TallyOf und führt mit dem Knopf alle Tests der zuletzt gezeigten Unit über Run aus.
/// Ohne Server antwortet der Abschnitt sofort mit Hinweis.</remarks>
unit Atlas.IDE.Tests.Testing.Adapters.Profile;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Tests.Testing.Internals.CoveredBy;

type
  /// <summary>atlas/coveredBy für AFileName; ADone mit der Antwort ('' ohne). False, wenn die Anfrage nicht abging.
  /// </summary>
  TAtlasTestsProfileAsk = reference to function(const AFileName: string; const ADone: TProc<string>): Boolean;
  /// <summary>Tests ANames (Namen für --run) aus der Testunit AFileName ausführen.</summary>
  TAtlasTestsProfileRun = reference to procedure(const AFileName: string; const ANames: TArray<string>);

  TAtlasTestsProfileParts = record
    Ask: TAtlasTestsProfileAsk;
    /// <summary>URI des Servers → Pfad.</summary>
    UriToPath: TFunc<string, string>;
    TallyOf: TAtlasCoveredTallyFunc;
    Run: TAtlasTestsProfileRun;
  end;

  TAtlasTestsProfileSection = class(TInterfacedObject, IAtlasUnitProfileSection)
  private
    FParts: TAtlasTestsProfileParts;
    FShownFile: string;
    FShown: TAtlasCoveredUnit;
    /// <summary>Antwort AJson von atlas/coveredBy für AFileName lesen und den Block an ADone geben; ohne Antwort ein
    /// leerer.</summary>
    procedure Answered(const AFileName, AJson: string; const ADone: TAtlasUnitProfileDone);
  public
    /// <summary>Abschnitt mit den Teilen AParts anlegen.</summary>
    constructor Create(const AParts: TAtlasTestsProfileParts);
    /// <summary>Abschnitt über Server und Testlauf des Moduls; Anfragen laufen mit AScope (nach dem Abmelden keine
    /// Antwort mehr, Regel 3).</summary>
    class function OverRuns(const AScope: IAtlasModuleScope): IAtlasUnitProfileSection; static;
    /// <inheritdoc/>
    function Info: TAtlasUnitProfileSectionInfo;
    /// <inheritdoc/>
    procedure Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
    /// <inheritdoc/>
    procedure Act(const AFileName: string);
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Profile,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Session,
  Atlas.IDE.Tests.Testing.Internals.Settings;

const
  /// <summary>Zeitgrenze von atlas/coveredBy.</summary>
  cTimeoutMs = 8000;

/// <summary>URI AUri des Servers als Pfad.</summary>
function UriToPath(AUri: string): string;
begin
  Result := TLspSessionJson.UriToPath(AUri);
end;

/// <summary>Text der Datei im Editor; '' ohne Änderungen von Base (der Server liest dann die Datei).</summary>
function EditorText(const AFileName: string): string;
var
  mEdits: IAtlasCodeEdits;
begin
  Result := '';
  if TAtlasTestsHost.FirstContribution(IAtlasCodeEdits, mEdits) then
  begin
    Result := mEdits.CurrentText(AFileName);
  end;
end;

/// <summary>Die Anfrage bricht niemand ab.</summary>
function NotCancelled: Boolean;
begin
  Result := False;
end;

/// <summary>atlas/coveredBy mit dem Text des Editors; nur mit tests.run und Läufer.</summary>
function AskOf(const AScope: IAtlasModuleScope): TAtlasTestsProfileAsk;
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
      Result := mSettings.TestRun and (CurrentTests <> nil) and TAtlasTestsHost.RunRequestAsync(AScope,
        TAtlasFeature.UnitProfile, TAtlasTestsServerRequest.Create(TAtlasCoveredBy.cMethod,
        TAtlasCoveredBy.Params(TLspSessionJson.PathToUri(AFileName), EditorText(AFileName),
        mTesting.TestsCoveredByDepth, mTesting.TestsCoveredByPrivate), cTimeoutMs, NotCancelled), ADone);
    end;
end;

/// <summary>Stand eines Tests aus dem laufenden Testlauf; leer ohne.</summary>
function TallyOfTests: TAtlasCoveredTallyFunc;
begin
  Result :=
    function(const AUnitName, AFixture, AMethod: string): TAtlasTestTally
    var
      mTests: TAtlasIdeTests;
      mKey: TAtlasTestKey;
    begin
      Result := Default(TAtlasTestTally);
      mTests := CurrentTests;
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

/// <summary>Tests über den Läufer ausführen; nichts ohne.</summary>
function RunOfTests: TAtlasTestsProfileRun;
begin
  Result :=
    procedure(const AFileName: string; const ANames: TArray<string>)
    var
      mTests: TAtlasIdeTests;
    begin
      mTests := CurrentTests;
      if mTests <> nil then
      begin
        mTests.RunTests(AFileName, ANames, False);
      end;
    end;
end;

{ TAtlasTestsProfileSection }

constructor TAtlasTestsProfileSection.Create(const AParts: TAtlasTestsProfileParts);
begin
  inherited Create;
  FParts := AParts;
end;

class function TAtlasTestsProfileSection.OverRuns(const AScope: IAtlasModuleScope): IAtlasUnitProfileSection;
var
  mParts: TAtlasTestsProfileParts;
begin
  mParts := Default(TAtlasTestsProfileParts);
  mParts.Ask := AskOf(AScope);
  mParts.UriToPath := UriToPath;
  mParts.TallyOf := TallyOfTests();
  mParts.Run := RunOfTests();
  Result := TAtlasTestsProfileSection.Create(mParts);
end;

function TAtlasTestsProfileSection.Info: TAtlasUnitProfileSectionInfo;
begin
  Result := TAtlasUnitProfileSectionInfo.Create(TAtlasTestsProfile.cSectionId, TAtlasTestsProfile.cOrder);
end;

procedure TAtlasTestsProfileSection.Answered(const AFileName, AJson: string; const ADone: TAtlasUnitProfileDone);
var
  mUnit: TAtlasCoveredUnit;
  mTallies: TArray<TAtlasTestTally>;
  mIndex: Integer;
begin
  if (AJson = '') or not Assigned(FParts.UriToPath) or
    not TAtlasCoveredBy.FromJson(AJson, FParts.UriToPath, mUnit) then
  begin
    ADone(TAtlasTestsProfile.Block(Default(TAtlasCoveredUnit), nil, False));
    Exit;
  end;
  FShownFile := AFileName;
  FShown := mUnit;
  mTallies := nil;
  SetLength(mTallies, Length(mUnit.Methods));
  for mIndex := 0 to High(mUnit.Methods) do
  begin
    mTallies[mIndex] := Default(TAtlasTestTally);
    if Assigned(FParts.TallyOf) then
    begin
      mTallies[mIndex] := TAtlasCoveredBy.TallyOf(mUnit.Methods[mIndex].Tests, FParts.TallyOf);
    end;
  end;
  ADone(TAtlasTestsProfile.Block(mUnit, mTallies, True));
end;

procedure TAtlasTestsProfileSection.Load(const AFileName: string; const ADone: TAtlasUnitProfileDone);
var
  mSelf: TAtlasTestsProfileSection;
  mRef: IAtlasUnitProfileSection;
  mFileName: string;
begin
  mSelf := Self;
  // Die Antwort hält den Abschnitt fest, bis sie kam.
  mRef := Self;
  mFileName := AFileName;
  if not Assigned(FParts.Ask) or not FParts.Ask(AFileName,
    procedure(AJson: string)
    begin
      if mRef <> nil then
      begin
        mSelf.Answered(mFileName, AJson, ADone);
      end;
    end) then
  begin
    ADone(TAtlasTestsProfile.Block(Default(TAtlasCoveredUnit), nil, False));
  end;
end;

procedure TAtlasTestsProfileSection.Act(const AFileName: string);
var
  mTests: TArray<TAtlasCoveredTest>;
begin
  if not TPathKeys.Same(AFileName, FShownFile) or not Assigned(FParts.Run) then
  begin
    Exit;
  end;
  mTests := FShown.AllTests;
  if mTests <> nil then
  begin
    FParts.Run(mTests[0].FileName, TAtlasCoveredBy.RunNames(mTests));
  end;
end;

end.
