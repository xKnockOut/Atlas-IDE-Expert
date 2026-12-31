/// <summary>„Zuletzt rote Tests zuerst“: erst die zuletzt roten Tests, dann der Rest, beide Läufe zu einem Stand
/// vereint.</summary>
/// <remarks>
/// „Zuletzt rote Tests zuerst“ (#2401, tests.failedFirst), ohne VCL und Open Tools API, auch unter FPC prüfbar.
/// Bei „Alle Tests“ läuft erst ein kurzer Lauf nur mit den zuletzt roten Tests, danach der Rest ohne sie; Atlas führt
/// die Ergebnisse beider Läufe zu einem Stand zusammen.
/// - Wanted fragt billig, ob der Umweg überhaupt lohnt (Funktion an, rote Tests, gemessene Dauer).
/// - Plan bildet die Namen für --run beider Läufe: Der Rest trifft jeden anderen Test und keinen der ersten
///   (Atlas.IDE.Tests.Testing.Internals.RestRun). Es bleibt bei einem einzigen Lauf, wenn Wanted nein sagt, keiner der
/// roten
///   Tests mehr existiert, alle Tests rot waren (für den Rest bliebe nichts) oder die Namen der roten Tests nicht in
///   die Befehlszeile passen (DUnitX liefe sonst ohne --run alle Tests).
/// - Combine macht aus beiden Läufen einen Bericht für die Zusammenfassung des Testprojekts (Zahlen, Dauer).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.FailedFirst;

interface

uses
  Atlas.Text.DUnitX,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Run;

type
{$SCOPEDENUMS ON}
  /// <summary>Wo ein Lauf aller Tests mit „Zuletzt rote zuerst“ steht: ohne Aufteilung, im ersten Teil (die zuletzt
  /// roten Tests) oder im Rest.</summary>
  TAtlasTestSplitStage = (Off, First, Rest);
{$SCOPEDENUMS OFF}

  TAtlasTestFailedFirstPlan = record
    /// <summary>Der Lauf teilt sich in First und Rest; sonst läuft alles in einem.</summary>
    Split: Boolean;
    /// <summary>Namen für --run des ersten Laufs: die zuletzt roten Tests, die es noch gibt.</summary>
    First: TArray<string>;
    /// <summary>Namen für --run des zweiten Laufs: alle übrigen Tests.</summary>
    Rest: TArray<string>;
  end;

  TAtlasTestFailedFirst = class
  public const
    /// <summary>So lange muss der letzte Lauf aller Tests mindestens gedauert haben, damit sich der Umweg lohnt
    /// (Millisekunden).</summary>
    cMinTotalMs = 20000;
  public
    /// <summary>Lohnt sich der Umweg überhaupt: Funktion an, es gab rote Tests, und der letzte Lauf aller Tests
    /// dauerte mindestens cMinTotalMs? Billiger als Plan: Es braucht noch keine Testunits.</summary>
    class function Wanted(AEnabled: Boolean; const ALastFailed: TArray<string>; ALastTotalMs: Int64): Boolean; static;
    /// <summary>Plan für „Alle Tests“: AEnabled (tests.failedFirst), ALastFailed (Namen der zuletzt roten Tests),
    /// ALastTotalMs (Dauer des letzten Laufs aller Tests, 0 = unbekannt) und AUnits (die Testunits des
    /// Testprojekts).</summary>
    class function Plan(AEnabled: Boolean; const ALastFailed: TArray<string>; ALastTotalMs: Int64;
      const AUnits: TArray<TDUnitXUnit>): TAtlasTestFailedFirstPlan; static;
    /// <summary>Die Läufe AFirst und ASecond als ein Lauf: Ergebnisse beider (ein späteres ersetzt ein früheres
    /// desselben Tests), Dauer als Summe; ungültig, wenn einer von beiden es ist.</summary>
    class function Combine(const AFirst, ASecond: TTestRunResult): TTestRunResult; static;
  end;

  /// <summary>Der Stand eines geteilten Laufs (#2401): Welcher Teil läuft, welche Namen der Rest bekommt, was der erste
  /// Teil ergab und ob der Rest abgebrochen werden soll. Der Bericht fragt ihn bei jedem Teil; zwischen zwei Läufen
  /// aller Tests hält er nichts.</summary>
  TAtlasTestSplit = class
  private
    FStage: TAtlasTestSplitStage;
    FRestNames: TArray<string>;
    FFirstRun: TTestRunResult;
    FFirstFailures: TArray<TAtlasTestFailure>;
    FCancelled: Boolean;
  public
    /// <summary>Ein Lauf aller Tests beginnt mit dem ersten Teil; der Rest bekommt ARestNames.</summary>
    procedure Start(const ARestNames: TArray<string>);
    /// <summary>Der erste Teil ist gemeldet (Bericht AFirstRun, Fehlschläge AFailures): als Nächstes läuft der Rest.
    /// </summary>
    procedure FirstDone(const AFirstRun: TTestRunResult; const AFailures: TArray<TAtlasTestFailure>);
    /// <summary>Die Aufteilung endet (Ende des Rests, Abbruch, Hänger, kein Bericht): alles vergessen.</summary>
    procedure Finish;
    /// <summary>Den Rest abbrechen; nur im Rest wirksam: Der erste Teil ist kurz und läuft zu Ende.</summary>
    procedure Cancel;
    /// <summary>Der Stand des ganzen Laufs nach dem Teil ARun: im Rest beide Teile, sonst ARun selbst.</summary>
    function Whole(const ARun: TTestRunResult): TTestRunResult;
    /// <summary>Die Fehlschläge des ganzen Laufs nach einem Teil mit den Fehlschlägen AFailures: im Rest die des
    /// ersten Teils zuerst, sonst AFailures.</summary>
    function WholeFailures(const AFailures: TArray<TAtlasTestFailure>): TArray<TAtlasTestFailure>;
    /// <summary>Ist ein Lauf mit den Namen ATests (leer = alle) und Ende mit Bericht (AReported) ein ganzer Lauf aller
    /// Tests, dessen Dauer sich für den nächsten Plan lohnt zu merken? Nicht: der erste Teil, ein Lauf einzelner Tests,
    /// ein Lauf ohne Bericht. Der Rest ist einer, auch mit Namen.</summary>
    function IsWholeRun(const ATests: TArray<string>; AReported: Boolean): Boolean;
    /// <summary>Teil des geteilten Laufs, der gerade läuft.</summary>
    property Stage: TAtlasTestSplitStage read FStage;
    /// <summary>Namen für den Rest nach dem ersten Teil.</summary>
    property RestNames: TArray<string> read FRestNames;
    /// <summary>Wurde der Rest abgebrochen?</summary>
    property Cancelled: Boolean read FCancelled;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.IDE.Tests.Testing.Internals.Hang,
  Atlas.IDE.Tests.Testing.Internals.RestRun;

/// <summary>Namen aller einzeln laufenden Tests von AUnits (bei [TestCase] je Fall), wie --run sie kennt.</summary>
function KnownNames(const AUnits: TArray<TDUnitXUnit>): TArray<string>;
var
  mUnit, mFixture, mTest: Integer;
begin
  Result := nil;
  for mUnit := 0 to High(AUnits) do
  begin
    for mFixture := 0 to High(AUnits[mUnit].Fixtures) do
    begin
      for mTest := 0 to High(AUnits[mUnit].Fixtures[mFixture].Tests) do
      begin
        Result := Result + TDUnitXCommandLine.RunNames(AUnits[mUnit], mFixture, mTest, -1);
      end;
    end;
  end;
end;

/// <summary>Die Namen aus AWanted, die es in AKnown gibt, in der Reihenfolge von AWanted.</summary>
function Existing(const AWanted, AKnown: TArray<string>): TArray<string>;
var
  mName: string;
begin
  Result := nil;
  for mName in AWanted do
  begin
    if MatchText(mName, AKnown) and not MatchText(mName, Result) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

/// <summary>Die Tests ANames als „hängende“ Tests im Sinne von Atlas.IDE.Tests.Testing.Internals.RestRun: Der Rest
/// lässt sie aus.</summary>
function AsExcluded(const ANames: TArray<string>): TArray<TAtlasTestRunning>;
var
  mName: string;
  mRunning: TAtlasTestRunning;
begin
  Result := nil;
  for mName in ANames do
  begin
    mRunning := Default(TAtlasTestRunning);
    mRunning.Kind := TAtlasTestRunningKind.Test;
    mRunning.Name := mName;
    Result := Result + [mRunning];
  end;
end;

{ TAtlasTestFailedFirst }

class function TAtlasTestFailedFirst.Wanted(AEnabled: Boolean; const ALastFailed: TArray<string>;
  ALastTotalMs: Int64): Boolean;
begin
  Result := AEnabled and (Length(ALastFailed) > 0) and (ALastTotalMs >= cMinTotalMs);
end;

class function TAtlasTestFailedFirst.Plan(AEnabled: Boolean; const ALastFailed: TArray<string>;
  ALastTotalMs: Int64; const AUnits: TArray<TDUnitXUnit>): TAtlasTestFailedFirstPlan;
var
  mFirst: TArray<string>;
begin
  Result := Default(TAtlasTestFailedFirstPlan);
  if not Wanted(AEnabled, ALastFailed, ALastTotalMs) then
  begin
    Exit;
  end;
  mFirst := Existing(ALastFailed, KnownNames(AUnits));
  if (Length(mFirst) = 0) or (Length(string.Join(',', mFirst)) > TDUnitXCommandLine.cMaxRunLength) then
  begin
    Exit;
  end;
  Result.Rest := TAtlasTestRest.Names(AUnits, AsExcluded(mFirst));
  Result.Split := Length(Result.Rest) > 0;
  if Result.Split then
  begin
    Result.First := mFirst;
  end;
end;

class function TAtlasTestFailedFirst.Combine(const AFirst, ASecond: TTestRunResult): TTestRunResult;
begin
  Result := Default(TTestRunResult);
  Result.Valid := AFirst.Valid and ASecond.Valid;
  Result.Format := AFirst.Format;
  Result.DurationMs := AFirst.DurationMs + ASecond.DurationMs;
  Result.Cases := TAtlasTestRun.Merged(AFirst.Cases, ASecond.Cases);
end;

{ TAtlasTestSplit }

procedure TAtlasTestSplit.Start(const ARestNames: TArray<string>);
begin
  Finish;
  FStage := TAtlasTestSplitStage.First;
  FRestNames := ARestNames;
end;

procedure TAtlasTestSplit.FirstDone(const AFirstRun: TTestRunResult; const AFailures: TArray<TAtlasTestFailure>);
begin
  FStage := TAtlasTestSplitStage.Rest;
  FFirstRun := AFirstRun;
  FFirstFailures := AFailures;
end;

procedure TAtlasTestSplit.Finish;
begin
  FStage := TAtlasTestSplitStage.Off;
  FRestNames := nil;
  FFirstRun := Default(TTestRunResult);
  FFirstFailures := nil;
  FCancelled := False;
end;

procedure TAtlasTestSplit.Cancel;
begin
  FCancelled := FStage = TAtlasTestSplitStage.Rest;
end;

function TAtlasTestSplit.Whole(const ARun: TTestRunResult): TTestRunResult;
begin
  Result := ARun;
  if FStage = TAtlasTestSplitStage.Rest then
  begin
    Result := TAtlasTestFailedFirst.Combine(FFirstRun, ARun);
  end;
end;

function TAtlasTestSplit.WholeFailures(const AFailures: TArray<TAtlasTestFailure>): TArray<TAtlasTestFailure>;
begin
  Result := AFailures;
  if FStage = TAtlasTestSplitStage.Rest then
  begin
    Result := FFirstFailures + AFailures;
  end;
end;

function TAtlasTestSplit.IsWholeRun(const ATests: TArray<string>; AReported: Boolean): Boolean;
begin
  Result := AReported and (FStage <> TAtlasTestSplitStage.First) and
    ((Length(ATests) = 0) or (FStage = TAtlasTestSplitStage.Rest));
end;

end.
