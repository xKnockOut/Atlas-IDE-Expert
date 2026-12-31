/// <summary>Welche Tests ein Mutant braucht: nur die, die die mutierte Routine erreichen, ohne VCL.</summary>
/// <remarks>
/// Welche Tests ein Mutant braucht (#2399), ohne VCL und Open Tools API:
/// - Der Mutationslauf startet je Mutant die Test-EXE. Statt aller Tests bekommt sie nur die, die die mutierte
///   Routine erreichen („getestet von“, #1778: Antwort von atlas/coveredBy, Tiefe mindestens cMinDepth, auch private
///   Methoden); erreicht sie keiner, wird der Mutant gar nicht gebaut und gilt als „ohne Abdeckung“.
/// - Im Zweifel laufen alle Tests (lieber zu viele als zu wenige): Routine nicht in der Antwort (lokale Routinen
///   zählen zur äußeren, Destruktoren und Testunits stehen nicht darin), Antwort mit Grenze (Zeit, Zahl der
///   Stellen), zu viele Namen für --run (TDUnitXCommandLine.cMaxRunLength). Findet die Zuordnung keinen Test, der
///   Abdeckungsbericht (#275) aber Durchläufe in der Routine, laufen ebenfalls alle: Der Aufrufweg war dann nur
///   nicht zu sehen (virtuelle Aufrufe, Ereignisse, RTTI).
/// - Eine Entscheidung gilt je Routine, nicht je Mutant: Alle Mutanten einer Routine brauchen dieselben
/// Tests.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutationReach;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.CoveredBy,
  Atlas.IDE.Tests.Testing.Internals.Mutants,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan;

type
{$SCOPEDENUMS ON}
  /// <summary>All = alle Tests, Tests = nur die erreichenden (Names), None = keiner erreicht die Routine.</summary>
  TAtlasMutationReachKind = (All, Tests, None);
{$SCOPEDENUMS OFF}

  /// <summary>Welche Tests ein Mutant braucht.</summary>
  TAtlasMutationReach = record
    Kind: TAtlasMutationReachKind;
    /// <summary>Namen für --run; nur bei Tests.</summary>
    Names: TArray<string>;
    /// <summary>Zahl der erreichenden Tests (ohne Doppelte); nur bei Tests.</summary>
    Tests: Integer;
    /// <summary>Zahl ihrer Fixtures; nur bei Tests.</summary>
    Fixtures: Integer;
  end;

  /// <summary>Durchläufe der Zeile ALine (ab 0) laut Abdeckungsbericht; -1 ohne gültigen Bericht oder ohne Code.
  /// </summary>
  TAtlasMutationHits = reference to function(ALine: Integer): Integer;

  /// <summary>Was ein Lauf an Zeit und Tests gebraucht hat und was er gegenüber „alle Tests“ sparte (#2399); der
  /// Ablauf füllt es, die Meldungen am Ende lesen es. Zeiten in Millisekunden, -1 = unbekannt bzw. lief nicht.
  /// </summary>
  TAtlasMutationSavings = record
    /// <summary>Beginn des Laufs und der letzten Test-EXE (Takt von TAtlasTicks).</summary>
    BeganAt: UInt64;
    RunStartedAt: UInt64;
    /// <summary>Dauer und Umfang (Zahl der Tests laut Bericht) der letzten Test-EXE.</summary>
    RunMs: Integer;
    TestsRun: Integer;
    /// <summary>Lauf ohne Mutation: Bau und Tests zusammen und nur die Tests.</summary>
    BaselineTotalMs: Integer;
    BaselineRunMs: Integer;
    /// <summary>Summe der geschätzten gesparten Zeit.</summary>
    SavedMs: Integer;
    /// <summary>Alles auf Anfang; ANow ist der Beginn des Laufs.</summary>
    procedure Restart(ANow: UInt64);
    /// <summary>Ein neuer Schritt: noch keine Test-EXE gelaufen.</summary>
    procedure NextStep;
    /// <summary>Schritt APosition (-1 = Lauf ohne Mutation) mit Auswahl AKind abgeschlossen; ATotalMs: Dauer von
    /// Bau und Test-EXE dieses Schritts.</summary>
    procedure Account(APosition: Integer; AKind: TAtlasMutationReachKind; ATotalMs: Integer);
  end;

  TAtlasMutationReaches = class
  public const
    /// <summary>Tiefe der Zuordnung mindestens: Ein Test erreicht eine Routine meist über andere Routinen.</summary>
    cMinDepth = 3;
  public
    /// <summary>Alle Tests.</summary>
    class function AllTests: TAtlasMutationReach; static;
    /// <summary>Jeder der ACount Mutanten mit allen Tests.</summary>
    class function EveryTest(ACount: Integer): TArray<TAtlasMutationReach>; static;
    /// <summary>Tiefe für die Anfrage: die der Einstellung, mindestens cMinDepth.</summary>
    class function DepthOf(ASetting: Integer): Integer; static;
    /// <summary>Nur die erreichenden Tests (Einstellung reaching) statt aller (all)? Unbekannte Werte: reaching.
    /// </summary>
    class function Filtering(const ASetting: string): Boolean; static;
    /// <summary>Die Tests, die ARoutine erreichen, nach der Antwort ACovered; AHits kann nil sein.</summary>
    class function ReachOf(const ACovered: TAtlasCoveredUnit; const ARoutine: TAtlasMutantRoutine;
      const AHits: TAtlasMutationHits): TAtlasMutationReach; static;
    /// <summary>Entscheidung je Job von AJobs, in derselben Reihenfolge.</summary>
    class function ForJobs(const AJobs: TArray<TAtlasMutationJob>; const ACovered: TAtlasCoveredUnit;
      const AHits: TAtlasMutationHits): TArray<TAtlasMutationReach>; static;
    /// <summary>Wie viele der Entscheidungen AReaches Tests auswählen (Art Tests) bzw. keinen finden (None).</summary>
    class function CountOf(const AReaches: TArray<TAtlasMutationReach>; AKind: TAtlasMutationReachKind): Integer;
      static;
    /// <summary>Namen für --run des Jobs AIndex; nil = alle Tests (auch jenseits der Entscheidungen).</summary>
    class function NamesOf(const AReaches: TArray<TAtlasMutationReach>; AIndex: Integer): TArray<string>; static;
    /// <summary>Braucht keiner der ACount Mutanten einen Test (alle ohne Abdeckung)? Dann ist nichts zu bauen.
    /// </summary>
    class function NeedsNoTest(const AReaches: TArray<TAtlasMutationReach>; ACount: Integer): Boolean; static;
    /// <summary>Entscheidung für Job AIndex; AllTests jenseits von AReaches.</summary>
    class function At(const AReaches: TArray<TAtlasMutationReach>; AIndex: Integer): TAtlasMutationReach; static;
    /// <summary>Geschätzte gesparte Zeit eines Mutanten in ms: ohne Abdeckung ein ganzer Durchgang der Ausgangslage
    /// (Bau und alle Tests, ABaselineTotalMs), mit ausgewählten Tests der Abstand der Testzeit ARunMs zu der aller
    /// Tests (ABaselineRunMs); ARunMs &lt; 0: Die Tests liefen nicht (Bau scheiterte). Mit allen Tests 0.</summary>
    class function SavedMs(AKind: TAtlasMutationReachKind; ABaselineTotalMs, ABaselineRunMs, ARunMs: Integer):
      Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.DUnitX.CommandLine;

/// <summary>Name der äußeren Routine („Außen“ aus „Außen.Innen“); '' ohne.</summary>
function OuterName(const AName: string): string;
var
  mDot: Integer;
begin
  mDot := LastDelimiter('.', AName);
  Result := '';
  if mDot > 1 then
  begin
    Result := Copy(AName, 1, mDot - 1);
  end;
end;

/// <summary>Methoden der Antwort mit dem Namen AName; bei Überladungen die an der Zeile ALine, sonst alle.</summary>
function MethodsNamed(const ACovered: TAtlasCoveredUnit; const AName: string; ALine: Integer):
  TArray<TAtlasCoveredMethod>;
var
  mMethod: TAtlasCoveredMethod;
  mSameLine: TArray<TAtlasCoveredMethod>;
begin
  Result := nil;
  mSameLine := nil;
  for mMethod in ACovered.Methods do
  begin
    if SameText(mMethod.Name, AName) then
    begin
      Result := Result + [mMethod];
    end;
    if SameText(mMethod.Name, AName) and (mMethod.Line = ALine) then
    begin
      mSameLine := mSameLine + [mMethod];
    end;
  end;
  if (Length(Result) > 1) and (Length(mSameLine) > 0) then
  begin
    Result := mSameLine;
  end;
end;

/// <summary>Die Methoden, deren Tests die Routine erreichen: nach ihrem Namen, lokale Routinen über die äußere; nil
/// ohne.</summary>
function MethodsOf(const ACovered: TAtlasCoveredUnit; const ARoutine: TAtlasMutantRoutine):
  TArray<TAtlasCoveredMethod>;
var
  mName: string;
begin
  mName := ARoutine.Name;
  Result := nil;
  while (mName <> '') and (Result = nil) do
  begin
    Result := MethodsNamed(ACovered, mName, ARoutine.Line);
    mName := OuterName(mName);
  end;
end;

/// <summary>Tests der Methoden AMethods, jeder einmal (nach dem Namen), in der Reihenfolge der Antwort.</summary>
function TestsOf(const AMethods: TArray<TAtlasCoveredMethod>): TArray<TAtlasCoveredTest>;
var
  mMethod: TAtlasCoveredMethod;
  mTest: TAtlasCoveredTest;
  mSeen: TDictionary<string, Boolean>;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mMethod in AMethods do
    begin
      for mTest in mMethod.Tests do
      begin
        if not mSeen.ContainsKey(mTest.Name) then
        begin
          mSeen.Add(mTest.Name, True);
          Result := Result + [mTest];
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Zahl der Fixtures (Unit und Fixture) der Tests ATests.</summary>
function FixturesOf(const ATests: TArray<TAtlasCoveredTest>): Integer;
var
  mTest: TAtlasCoveredTest;
  mUnitName, mFixture, mMethod: string;
  mSeen: TDictionary<string, Boolean>;
begin
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mTest in ATests do
    begin
      if TAtlasCoveredBy.SplitName(mTest.Name, mUnitName, mFixture, mMethod) then
      begin
        mSeen.AddOrSetValue(mUnitName + '.' + mFixture, True);
      end;
    end;
    Result := mSeen.Count;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Zu viele Zeichen für --run? Dann bekäme die Test-EXE alle Tests (TDUnitXCommandLine.Arguments).</summary>
function TooLong(const ANames: TArray<string>): Boolean;
begin
  Result := Length(string.Join(',', ANames)) > TDUnitXCommandLine.cMaxRunLength;
end;

/// <summary>Auswahl der Tests ATests; alle, wenn die Namen für --run zu lang wären.</summary>
function Selected(const ATests: TArray<TAtlasCoveredTest>): TAtlasMutationReach;
var
  mNames: TArray<string>;
begin
  mNames := TAtlasCoveredBy.RunNames(ATests);
  Result := TAtlasMutationReaches.AllTests;
  if TooLong(mNames) then
  begin
    Exit;
  end;
  Result.Kind := TAtlasMutationReachKind.Tests;
  Result.Names := mNames;
  Result.Tests := Length(ATests);
  Result.Fixtures := FixturesOf(ATests);
end;

/// <summary>Zeigt der Abdeckungsbericht Durchläufe in den Zeilen der Routine?</summary>
function HitInside(const ARoutine: TAtlasMutantRoutine; const AHits: TAtlasMutationHits): Boolean;
var
  mLine: Integer;
begin
  Result := False;
  if not Assigned(AHits) then
  begin
    Exit;
  end;
  for mLine := ARoutine.Line to ARoutine.EndLine do
  begin
    if AHits(mLine) > 0 then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasMutationSavings }

procedure TAtlasMutationSavings.Restart(ANow: UInt64);
begin
  BeganAt := ANow;
  RunStartedAt := ANow;
  BaselineTotalMs := 0;
  BaselineRunMs := 0;
  SavedMs := 0;
  NextStep;
end;

procedure TAtlasMutationSavings.NextStep;
begin
  RunMs := -1;
  TestsRun := -1;
end;

procedure TAtlasMutationSavings.Account(APosition: Integer; AKind: TAtlasMutationReachKind; ATotalMs: Integer);
begin
  if APosition >= 0 then
  begin
    Inc(SavedMs, TAtlasMutationReaches.SavedMs(AKind, BaselineTotalMs, BaselineRunMs, RunMs));
    Exit;
  end;
  BaselineTotalMs := ATotalMs;
  BaselineRunMs := RunMs;
  if BaselineRunMs < 0 then
  begin
    BaselineRunMs := 0;
  end;
end;

{ TAtlasMutationReaches }

class function TAtlasMutationReaches.AllTests: TAtlasMutationReach;
begin
  Result := Default(TAtlasMutationReach);
  Result.Kind := TAtlasMutationReachKind.All;
end;

class function TAtlasMutationReaches.EveryTest(ACount: Integer): TArray<TAtlasMutationReach>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    Result[mIndex] := AllTests;
  end;
end;

class function TAtlasMutationReaches.DepthOf(ASetting: Integer): Integer;
begin
  Result := ASetting;
  if Result < cMinDepth then
  begin
    Result := cMinDepth;
  end;
end;

class function TAtlasMutationReaches.Filtering(const ASetting: string): Boolean;
begin
  Result := not SameText(Trim(ASetting), 'all');
end;

class function TAtlasMutationReaches.ReachOf(const ACovered: TAtlasCoveredUnit; const ARoutine: TAtlasMutantRoutine;
  const AHits: TAtlasMutationHits): TAtlasMutationReach;
var
  mMethods: TArray<TAtlasCoveredMethod>;
  mTests: TArray<TAtlasCoveredTest>;
begin
  Result := AllTests;
  mMethods := nil;
  if not ACovered.IsTestUnit then
  begin
    mMethods := MethodsOf(ACovered, ARoutine);
  end;
  if mMethods = nil then
  begin
    Exit;
  end;
  mTests := TestsOf(mMethods);
  if Length(mTests) > 0 then
  begin
    Result := Selected(mTests);
  end
  else if not ACovered.Incomplete and not HitInside(ARoutine, AHits) then
  begin
    Result.Kind := TAtlasMutationReachKind.None;
  end;
end;

class function TAtlasMutationReaches.ForJobs(const AJobs: TArray<TAtlasMutationJob>;
  const ACovered: TAtlasCoveredUnit; const AHits: TAtlasMutationHits): TArray<TAtlasMutationReach>;
var
  mIndex: Integer;
  mKnown: TDictionary<string, TAtlasMutationReach>;
  mReach: TAtlasMutationReach;
begin
  Result := nil;
  SetLength(Result, Length(AJobs));
  mKnown := TDictionary<string, TAtlasMutationReach>.Create;
  try
    for mIndex := 0 to High(AJobs) do
    begin
      // Je Routine einmal entscheiden.
      if not mKnown.TryGetValue(AJobs[mIndex].Routine.Name, mReach) then
      begin
        mReach := ReachOf(ACovered, AJobs[mIndex].Routine, AHits);
        mKnown.Add(AJobs[mIndex].Routine.Name, mReach);
      end;
      Result[mIndex] := mReach;
    end;
  finally
    mKnown.Free;
  end;
end;

class function TAtlasMutationReaches.CountOf(const AReaches: TArray<TAtlasMutationReach>;
  AKind: TAtlasMutationReachKind): Integer;
var
  mReach: TAtlasMutationReach;
begin
  Result := 0;
  for mReach in AReaches do
  begin
    if mReach.Kind = AKind then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasMutationReaches.At(const AReaches: TArray<TAtlasMutationReach>;
  AIndex: Integer): TAtlasMutationReach;
begin
  Result := AllTests;
  if (AIndex >= 0) and (AIndex < Length(AReaches)) then
  begin
    Result := AReaches[AIndex];
  end;
end;

class function TAtlasMutationReaches.SavedMs(AKind: TAtlasMutationReachKind; ABaselineTotalMs, ABaselineRunMs,
  ARunMs: Integer): Integer;
begin
  Result := 0;
  case AKind of
    TAtlasMutationReachKind.All:
      Result := 0;
    TAtlasMutationReachKind.None:
      Result := ABaselineTotalMs;
    TAtlasMutationReachKind.Tests:
      if ARunMs >= 0 then
      begin
        Result := ABaselineRunMs - ARunMs;
      end;
  end;
  if Result < 0 then
  begin
    Result := 0;
  end;
end;

class function TAtlasMutationReaches.NeedsNoTest(const AReaches: TArray<TAtlasMutationReach>;
  ACount: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := True;
  for mIndex := 0 to ACount - 1 do
  begin
    if At(AReaches, mIndex).Kind <> TAtlasMutationReachKind.None then
    begin
      Exit(False);
    end;
  end;
end;

class function TAtlasMutationReaches.NamesOf(const AReaches: TArray<TAtlasMutationReach>;
  AIndex: Integer): TArray<string>;
var
  mReach: TAtlasMutationReach;
begin
  mReach := At(AReaches, AIndex);
  Result := nil;
  if mReach.Kind = TAtlasMutationReachKind.Tests then
  begin
    Result := mReach.Names;
  end;
end;

end.
