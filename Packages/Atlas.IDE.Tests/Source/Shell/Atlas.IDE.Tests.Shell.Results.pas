unit Atlas.IDE.Tests.Shell.Results;

// Auswertungen nach einem Testlauf, aus Atlas.IDE.Tests.Shell.Composition gelöst. Jeder Lauf geht durch eine Kette:
// langsamste Tests (#1772) → Erwartet und erhalten (#1779) → letzter Testlauf für KI-Assistenten (#2409) →
// Stände der veralteten Ergebnisse (#1770). Dazu die Befehle „Veraltete Tests ausführen“, „Erwartet und erhalten
// vergleichen“, „Langsamste Tests zeigen“ und „Liegengebliebene .received-Dateien löschen“ (#1881) sowie die
// Werte für „Vergleichen“ im Befund-Hover und an der Testmarke (ValuesHooks für Atlas.IDE.Tests.Adapters.Values).

interface

uses
  Atlas.IDE.Tests.Testing.Run,
  Atlas.IDE.Tests.Testing.Debug,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tests.Testing.Runner;

/// <summary>Kette der Auswertungen für ATests anlegen (ATests lebt länger); nach den wackelnden Tests, deren
/// Verlauf der letzte Testlauf abfragt.</summary>
procedure StartResults(ATests: TAtlasIdeTests);
/// <summary>Kette freigeben; nach Fenster und Lens, die sie abfragen, vor dem Läufer.</summary>
procedure StopResults;
/// <summary>Erstes Glied der Kette: nimmt jeden gemeldeten Lauf.</summary>
function ResultsReported: TAtlasTestsReportedProc;
/// <summary>Veraltete Tests einer Unit (#1770).</summary>
function StaleKeys: TAtlasTestStaleKeys;
/// <summary>„Vergleichen“ an der Testmarke (#1779, #1881); ohne Serie.</summary>
function ResultCompareHooks: TAtlasTestCompareHooks;
function StaleTestsVisible: Boolean;
procedure RunStale;
function CompareVisible: Boolean;
procedure CompareValues;
function SlowestVisible: Boolean;
procedure ShowSlowest;
function ApprovalFilesVisible: Boolean;
procedure CleanApprovalFiles;
/// <summary>Erwartet und erhalten der Fehlschläge (#1779) als IAtlasTestValues in AScope; ohne Kette keine Werte.
/// </summary>
procedure ProvideValues(const AScope: IAtlasModuleScope);

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.StaleTracker,
  Atlas.IDE.Tests.Testing.LastRunStore,
  Atlas.IDE.Tests.Testing.Slowest,
  Atlas.IDE.Tests.Shell.Explorer,
  Atlas.IDE.Tests.Testing.CompareCommand,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tests.Adapters.Values;

var
  GStale: TAtlasIdeStaleTests;
  GCompare: TAtlasIdeTestCompare;
  GLastRun: TAtlasIdeTestLastRun;
  GSlowest: TAtlasIdeTestSlowest;

procedure StartResults(ATests: TAtlasIdeTests);
begin
  // Veraltete Ergebnisse (#1770): Stand je Test nach jedem Lauf.
  GStale := TAtlasIdeStaleTests.Create(ATests);
  // Letzter Testlauf für KI-Assistenten (#2409): fragt den Verlauf der wackelnden Tests (#1773) ab; reicht den
  // Lauf an die Stände weiter.
  GLastRun := TAtlasIdeTestLastRun.Create(GStale.Remember, FlakyCountFor);
  // Erwartet und erhalten vergleichen (#1779): Fehlschläge mit Werten; reicht den Lauf an den letzten Testlauf weiter.
  GCompare := TAtlasIdeTestCompare.Create(ATests, GLastRun.Remember);
  // Langsamste Tests (#1772): Ergebnisse des Testprojekts, mit dem Vergleich zu den Läufen davor (#2398); reicht den
  // Lauf an den Vergleich weiter.
  GSlowest := TAtlasIdeTestSlowest.Create(ATests, GCompare.Remember, SlowdownTrendOf());
end;

procedure StopResults;
begin
  FreeAndNil(GSlowest);
  FreeAndNil(GCompare);
  FreeAndNil(GLastRun);
  FreeAndNil(GStale);
end;

function ResultsReported: TAtlasTestsReportedProc;
begin
  Result := GSlowest.Remember;
end;

function StaleKeys: TAtlasTestStaleKeys;
begin
  Result := GStale.StaleIn;
end;

function ResultCompareHooks: TAtlasTestCompareHooks;
begin
  Result := Default(TAtlasTestCompareHooks);
  Result.CanCompare := GCompare.CanCompare;
  Result.Show := GCompare.Show;
  // Vergleichsdateien (#1881): „Abweichung · Vergleich“ statt „Vergleichen“.
  Result.Caption := GCompare.CaptionOf;
end;

/// <summary>Läufer gestartet (die Kette lebt mit ihm) und Einstellung tests.run an.</summary>
function ResultsVisible: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and (GStale <> nil);
end;

function StaleTestsVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasSettings.Current.TestsStale;
end;

procedure RunStale;
begin
  if GStale <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GStale.Run);
  end;
end;

function CompareVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasSettings.Current.TestsCompare;
end;

procedure CompareValues;
begin
  if GCompare <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GCompare.Run);
  end;
end;

function SlowestVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasSettings.Current.TestsShowDuration;
end;

procedure ShowSlowest;
begin
  if GSlowest <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.Build, GSlowest.Run);
  end;
end;

function ApprovalFilesVisible: Boolean;
begin
  Result := ResultsVisible and TAtlasSettings.Current.TestsApprovalFiles;
end;

procedure CleanApprovalFiles;
begin
  if GCompare <> nil then
  begin
    GCompare.CleanApprovalFiles;
  end;
end;

function ValuesHooks: TAtlasTestsValuesHooks;
begin
  // GCompare erst beim Aufruf lesen: Die Kette entsteht und vergeht mit dem Teil Tests.
  Result := Default(TAtlasTestsValuesHooks);
  Result.HasValuesAt :=
    function(ALine: Integer): Boolean
    begin
      Result := (GCompare <> nil) and GCompare.HasValuesAt(ALine);
    end;
  Result.CompareAt :=
    procedure(ALine: Integer)
    begin
      if GCompare <> nil then
      begin
        GCompare.CompareAt(ALine);
      end;
    end;
  Result.HasValues :=
    function(const AFullName: string): Boolean
    begin
      Result := (GCompare <> nil) and GCompare.HasValues(AFullName);
    end;
  Result.Compare :=
    procedure(const AFullName: string)
    begin
      if GCompare <> nil then
      begin
        GCompare.CompareTest(AFullName);
      end;
    end;
end;

procedure ProvideValues(const AScope: IAtlasModuleScope);
begin
  AScope.Provide(IAtlasTestValues, TAtlasTestsValues.Create(ValuesHooks) as IAtlasTestValues);
end;

end.
