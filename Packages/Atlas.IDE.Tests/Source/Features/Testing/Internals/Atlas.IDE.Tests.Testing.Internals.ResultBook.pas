/// <summary>Das Ergebnisbuch der Testläufe einer Sitzung: Ergebnisse je Test und hängende Tests je
/// Testprojekt.</summary>
/// <remarks>
/// Das Ergebnisbuch der Testläufe einer Sitzung (#69, #2397), ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// - Die Ergebnisse je Test (Unit, Fixture, Methode, Fall) aller Läufe, für Code Lens, Fenster „Atlas-Tests“ und
///   Probleme: Ein Lauf einzelner Tests lässt die übrigen stehen, ein neues Ergebnis ersetzt das alte. Lief eine
///   Methode ganz, fallen ihre übrigen alten Fälle weg (umbenannte [TestCase]).
/// - Der Stand des Codes im Testprogramm, aus dem ein Ergebnis stammt (#2053): Spätere Änderungen kennt es nicht.
/// - Die hängenden Tests je Testprojekt (Atlas.IDE.Tests.Testing.Internals.Hang): Ein Test hängt, bis er ein Ergebnis
/// hat; ein
///   Lauf ohne ihn (Rest-Lauf) lässt die Marke stehen.
/// - Die zuletzt fehlgeschlagenen Tests je Testprojekt für „Fehlgeschlagene erneut ausführen“.
/// - Die Dauer des letzten Laufs aller Tests je Testprojekt: Daran misst „Zuletzt rote zuerst“ (#2401), ob sich ein
///   kurzer Lauf vorab lohnt.
/// Der Läufer (Testing.Internals.Runner) und der Bericht (Testing.Internals.Report) schreiben hinein, die
/// Fenster lesen. Testprojekte unterscheiden sich im Pfad ohne Beachtung der Schreibweise.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ResultBook;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.Run;

type
  TAtlasTestResultBook = class
  private
    FCases: TArray<TTestCaseResult>;
    /// <summary>Fehlgeschlagene Tests des letzten Laufs je Testprojekt (Schlüssel klein).</summary>
    FFailed: TDictionary<string, TArray<string>>;
    /// <summary>Hängende Tests je Testprojekt (Schlüssel klein) in dieser Sitzung (#2397).</summary>
    FHungs: TDictionary<string, TArray<TAtlasTestHung>>;
    /// <summary>Dauer des letzten Laufs aller Tests je Testprojekt (Schlüssel klein) in dieser Sitzung, in
    /// Millisekunden (#2401).</summary>
    FTotals: TDictionary<string, Int64>;
    /// <summary>Stand des Codes (UTC) je Test (TAtlasTestCaseMatch.TestKey), aus dem sein Ergebnis stammt (#2053).
    /// </summary>
    FBuilt: TDictionary<string, TDateTime>;
    /// <summary>Tests aus ACases haben ein Ergebnis, die Methoden AWhole liefen ganz: Sie hängen nicht mehr.</summary>
    procedure ForgetAnswered(const AKey: string; const ACases: TArray<TTestCaseResult>;
      const AWhole: TArray<string>);
  public
    /// <summary>Leeres Ergebnisbuch anlegen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ergebnisse ACases eines Laufs im Testprojekt AProject übernehmen, dessen Testprogramm den Code
    /// von ABuiltUtc enthält; ein Test mit Ergebnis hängt nicht mehr. AWhole nennt die Methoden, deren Fälle alle
    /// liefen (TAtlasTestCaseMatch.WholeMethods).</summary>
    procedure Merge(const AProject: string; const ACases: TArray<TTestCaseResult>; ABuiltUtc: TDateTime;
      const AWhole: TArray<string>); overload;
    /// <summary>Wie oben ohne ganz gelaufene Methoden.</summary>
    procedure Merge(const AProject: string; const ACases: TArray<TTestCaseResult>; ABuiltUtc: TDateTime); overload;
    /// <summary>Stand des Codes (UTC), aus dem das Ergebnis des Tests von ACase stammt; 0 ohne Ergebnis.</summary>
    function BuiltUtc(const ACase: TTestCaseResult): TDateTime;
    /// <summary>Ein Lauf im Testprojekt AProject endete mit dem Hänger AHung: Die Ergebnisse vor ihm, ACases, wie mit
    /// Merge übernehmen, danach kommt AHung dazu. Hängt eine Fixture (TearDown), haben ihre Tests schon ein Ergebnis;
    /// ein Merge danach nähme ihr die Marke wieder.</summary>
    procedure NoteHung(const AProject: string; const ACases: TArray<TTestCaseResult>; const AHung: TAtlasTestHung);
    /// <summary>Die hängenden Tests des Testprojekts AProject, die noch kein Ergebnis haben; leer ohne.</summary>
    function HungOf(const AProject: string): TArray<TAtlasTestHung>;
    /// <summary>Die fehlgeschlagenen Tests (volle Namen) des letzten Laufs in AProject merken; leer = grüner Lauf.
    /// </summary>
    procedure NoteFailed(const AProject: string; const ANames: TArray<string>);
    /// <summary>Die fehlgeschlagenen Tests des letzten Laufs in AProject; False (ANames leer), wenn die Sitzung noch
    /// keinen Lauf dieses Testprojekts kennt.</summary>
    function FailedOf(const AProject: string; out ANames: TArray<string>): Boolean;
    /// <summary>Die Dauer AMs des Laufs aller Tests im Testprojekt AProject merken (#2401).</summary>
    procedure NoteTotal(const AProject: string; AMs: Int64);
    /// <summary>Dauer des letzten Laufs aller Tests im Testprojekt AProject in dieser Sitzung; 0, wenn es keinen
    /// gab.</summary>
    function TotalOf(const AProject: string): Int64;
    /// <summary>Stand der Tests AKeys (Marke der Code Lens: Fixture, Test oder Fall, #585) nach den Läufen dieser
    /// Sitzung; AStale nennt Tests mit veraltetem Ergebnis (#1770), nil = keine.</summary>
    function TallyOf(const AUnitName, AFixture: string; const AKeys: TArray<TAtlasTestKey>;
      const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
    /// <summary>Ergebnisse je Test aller Läufe dieser Sitzung.</summary>
    property Cases: TArray<TTestCaseResult> read FCases;
  end;

implementation

uses
  Atlas.IDE.Tests.Testing.Internals.CaseMatch;

/// <summary>Schlüssel des Testprojekts AName: Die Schreibweise zählt nicht.</summary>
function KeyOf(const AName: string): string;
begin
  Result := AnsiLowerCase(AName);
end;

constructor TAtlasTestResultBook.Create;
begin
  inherited Create;
  FFailed := TDictionary<string, TArray<string>>.Create;
  FHungs := TDictionary<string, TArray<TAtlasTestHung>>.Create;
  FTotals := TDictionary<string, Int64>.Create;
  FBuilt := TDictionary<string, TDateTime>.Create;
end;

destructor TAtlasTestResultBook.Destroy;
begin
  FFailed.Free;
  FHungs.Free;
  FTotals.Free;
  FBuilt.Free;
  inherited Destroy;
end;

procedure TAtlasTestResultBook.ForgetAnswered(const AKey: string; const ACases: TArray<TTestCaseResult>;
  const AWhole: TArray<string>);
var
  mKnown: TArray<TAtlasTestHung>;
begin
  // Ein Test mit Ergebnis hängt nicht mehr; ein Lauf ohne ihn (Rest-Lauf) lässt die Marke stehen.
  if FHungs.TryGetValue(AKey, mKnown) then
  begin
    FHungs.AddOrSetValue(AKey, TAtlasTestHangs.StillHung(mKnown, ACases, AWhole));
  end;
end;

procedure TAtlasTestResultBook.Merge(const AProject: string; const ACases: TArray<TTestCaseResult>;
  ABuiltUtc: TDateTime);
begin
  Merge(AProject, ACases, ABuiltUtc, nil);
end;

procedure TAtlasTestResultBook.Merge(const AProject: string; const ACases: TArray<TTestCaseResult>;
  ABuiltUtc: TDateTime; const AWhole: TArray<string>);
var
  mCase: TTestCaseResult;
begin
  FCases := TAtlasTestCaseMatch.Merged(FCases, ACases, AWhole);
  for mCase in ACases do
  begin
    FBuilt.AddOrSetValue(TAtlasTestCaseMatch.TestKey(mCase), ABuiltUtc);
  end;
  ForgetAnswered(KeyOf(AProject), ACases, AWhole);
end;

function TAtlasTestResultBook.BuiltUtc(const ACase: TTestCaseResult): TDateTime;
begin
  // TryGetValue setzt den Wert ohne Schlüssel in Delphi auf 0, unter FPC lässt es ihn stehen.
  Result := 0;
  FBuilt.TryGetValue(TAtlasTestCaseMatch.TestKey(ACase), Result);
end;

procedure TAtlasTestResultBook.NoteHung(const AProject: string; const ACases: TArray<TTestCaseResult>;
  const AHung: TAtlasTestHung);
var
  mKey: string;
  mKnown: TArray<TAtlasTestHung>;
begin
  Merge(AProject, ACases, AHung.BuiltUtc);
  mKey := KeyOf(AProject);
  // TryGetValue setzt den Wert ohne Schlüssel in Delphi auf nil, unter FPC lässt es ihn stehen: Eigene Variable.
  mKnown := nil;
  FHungs.TryGetValue(mKey, mKnown);
  FHungs.AddOrSetValue(mKey, TAtlasTestHangs.Added(mKnown, AHung));
end;

function TAtlasTestResultBook.HungOf(const AProject: string): TArray<TAtlasTestHung>;
begin
  Result := nil;
  FHungs.TryGetValue(KeyOf(AProject), Result);
end;

procedure TAtlasTestResultBook.NoteFailed(const AProject: string; const ANames: TArray<string>);
begin
  FFailed.AddOrSetValue(KeyOf(AProject), ANames);
end;

function TAtlasTestResultBook.FailedOf(const AProject: string; out ANames: TArray<string>): Boolean;
begin
  ANames := nil;
  Result := FFailed.TryGetValue(KeyOf(AProject), ANames);
end;

procedure TAtlasTestResultBook.NoteTotal(const AProject: string; AMs: Int64);
begin
  FTotals.AddOrSetValue(KeyOf(AProject), AMs);
end;

function TAtlasTestResultBook.TotalOf(const AProject: string): Int64;
begin
  Result := 0;
  FTotals.TryGetValue(KeyOf(AProject), Result);
end;

function TAtlasTestResultBook.TallyOf(const AUnitName, AFixture: string; const AKeys: TArray<TAtlasTestKey>;
  const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
begin
  Result := TAtlasTestRun.TallyOf(FCases, AUnitName, AFixture, AKeys, AStale);
end;

end.
