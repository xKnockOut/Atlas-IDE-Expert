unit Atlas.IDE.Tests.Testing.ResultBook;

// Das Ergebnisbuch der Testläufe einer Sitzung (#69, #2397), ohne VCL und Open Tools API, auch unter FPC prüfbar:
// - Die Ergebnisse je Test (voller Name) aller Läufe, für Code Lens, Fenster „Atlas-Tests“ und Probleme: Ein Lauf
//   einzelner Tests lässt die übrigen stehen, ein neues Ergebnis ersetzt das alte.
// - Die hängenden Tests je Testprojekt (Atlas.IDE.Tests.Testing.Hang): Ein Test hängt, bis er ein Ergebnis hat; ein
//   Lauf ohne ihn (Rest-Lauf) lässt die Marke stehen.
// - Die zuletzt fehlgeschlagenen Tests je Testprojekt für „Fehlgeschlagene erneut ausführen“.
// Der Läufer (Atlas.IDE.Tests.Testing.Runner) und der Bericht (Atlas.IDE.Tests.Testing.Report) schreiben hinein, die
// Fenster lesen. Testprojekte unterscheiden sich im Pfad ohne Beachtung der Schreibweise.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Hang,
  Atlas.IDE.Tests.Testing.Run;

type
  TAtlasTestResultBook = class
  private
    FCases: TArray<TTestCaseResult>;
    /// <summary>Fehlgeschlagene Tests des letzten Laufs je Testprojekt (Schlüssel klein).</summary>
    FFailed: TDictionary<string, TArray<string>>;
    /// <summary>Hängende Tests je Testprojekt (Schlüssel klein) in dieser Sitzung (#2397).</summary>
    FHungs: TDictionary<string, TArray<TAtlasTestHung>>;
    /// <summary>Tests aus ACases haben ein Ergebnis: Sie hängen nicht mehr.</summary>
    procedure ForgetAnswered(const AKey: string; const ACases: TArray<TTestCaseResult>);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Ergebnisse ACases eines Laufs im Testprojekt AProject übernehmen; ein Test mit Ergebnis hängt nicht
    /// mehr.</summary>
    procedure Merge(const AProject: string; const ACases: TArray<TTestCaseResult>);
    /// <summary>Ein Lauf im Testprojekt AProject endete mit dem Hänger AHung, die Ergebnisse vor ihm sind ACases (noch
    /// nicht übernommen): Hänger, die ACases beantworten, fallen weg, AHung kommt dazu.</summary>
    procedure NoteHung(const AProject: string; const ACases: TArray<TTestCaseResult>; const AHung: TAtlasTestHung);
    /// <summary>Die hängenden Tests des Testprojekts AProject, die noch kein Ergebnis haben; leer ohne.</summary>
    function HungOf(const AProject: string): TArray<TAtlasTestHung>;
    /// <summary>Die fehlgeschlagenen Tests (volle Namen) des letzten Laufs in AProject merken; leer = grüner Lauf.
    /// </summary>
    procedure NoteFailed(const AProject: string; const ANames: TArray<string>);
    /// <summary>Die fehlgeschlagenen Tests des letzten Laufs in AProject; False (ANames leer), wenn die Sitzung noch
    /// keinen Lauf dieses Testprojekts kennt.</summary>
    function FailedOf(const AProject: string; out ANames: TArray<string>): Boolean;
    /// <summary>Stand der Tests AKeys (Marke der Code Lens: Fixture, Test oder Fall, #585) nach den Läufen dieser
    /// Sitzung; AStale nennt Tests mit veraltetem Ergebnis (#1770), nil = keine.</summary>
    function TallyOf(const AUnitName, AFixture: string; const AKeys: TArray<TAtlasTestKey>;
      const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
    /// <summary>Ergebnisse je Test (voller Name) aller Läufe dieser Sitzung.</summary>
    property Cases: TArray<TTestCaseResult> read FCases;
  end;

implementation

function KeyOf(const AProject: string): string;
begin
  Result := AnsiLowerCase(AProject);
end;

constructor TAtlasTestResultBook.Create;
begin
  inherited Create;
  FFailed := TDictionary<string, TArray<string>>.Create;
  FHungs := TDictionary<string, TArray<TAtlasTestHung>>.Create;
end;

destructor TAtlasTestResultBook.Destroy;
begin
  FFailed.Free;
  FHungs.Free;
  inherited Destroy;
end;

procedure TAtlasTestResultBook.ForgetAnswered(const AKey: string; const ACases: TArray<TTestCaseResult>);
var
  mKnown: TArray<TAtlasTestHung>;
begin
  // Ein Test mit Ergebnis hängt nicht mehr; ein Lauf ohne ihn (Rest-Lauf) lässt die Marke stehen.
  if FHungs.TryGetValue(AKey, mKnown) then
  begin
    FHungs.AddOrSetValue(AKey, TAtlasTestHangs.StillHung(mKnown, ACases));
  end;
end;

procedure TAtlasTestResultBook.Merge(const AProject: string; const ACases: TArray<TTestCaseResult>);
begin
  FCases := TAtlasTestRun.Merged(FCases, ACases);
  ForgetAnswered(KeyOf(AProject), ACases);
end;

procedure TAtlasTestResultBook.NoteHung(const AProject: string; const ACases: TArray<TTestCaseResult>;
  const AHung: TAtlasTestHung);
var
  mKey: string;
  mKnown: TArray<TAtlasTestHung>;
begin
  mKey := KeyOf(AProject);
  // TryGetValue setzt den Wert ohne Schlüssel in Delphi auf nil, unter FPC lässt es ihn stehen: Eigene Variable.
  mKnown := nil;
  FHungs.TryGetValue(mKey, mKnown);
  FHungs.AddOrSetValue(mKey, TAtlasTestHangs.Added(TAtlasTestHangs.StillHung(mKnown, ACases), AHung));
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

function TAtlasTestResultBook.TallyOf(const AUnitName, AFixture: string; const AKeys: TArray<TAtlasTestKey>;
  const AStale: TAtlasTestStaleFunc): TAtlasTestTally;
begin
  Result := TAtlasTestRun.TallyOf(FCases, AUnitName, AFixture, AKeys, AStale);
end;

end.
