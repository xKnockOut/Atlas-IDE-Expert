unit Rules.Internals.Builtin.Flow.Paths.Tests;

// Pfad eines Datenflussbefunds (#2574): Schritte je Regel (Zweig, Schleife 0×, mehrere Wege: der kürzeste) und die
// Kosten, die der Pfad den Flussregeln aufbürdet (Benchmark).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFlowPathTests = class
  public
    [Setup]
    procedure Setup;
    /// <summary>Ohne Verzweigung: Freigabe und Zugriff.</summary>
    [Test]
    procedure FreeAndAccessAreTheSteps;
    /// <summary>Der Zweig, der zur Freigabe führt, steht mit seinem Wert am Anfang.</summary>
    [Test]
    procedure BranchLeadingToFreeIsAStep;
    /// <summary>Der Weg am Zweig vorbei (Bedingung falsch) ist der kürzeste zum Zugriff.</summary>
    [Test]
    procedure ConditionFalseOnTheWayIsAStep;
    /// <summary>Eine Schleife, die der Weg übergeht, steht mit 0 Durchläufen.</summary>
    [Test]
    procedure LoopRunningZeroTimesIsAStep;
    /// <summary>Eine Schleife, in deren Rumpf der Zugriff liegt, wird betreten.</summary>
    [Test]
    procedure LoopEnteredToTheAccessIsAStep;
    /// <summary>Führen mehrere Freigaben zum Zugriff, zeigt der Befund den kürzesten Weg vom Anfang der Routine.
    /// </summary>
    [Test]
    procedure ShortestOfSeveralWaysIsTaken;
    /// <summary>Freigabe in einer Schleife: Der Weg führt über die Schleife zur selben Zeile zurück.</summary>
    [Test]
    procedure FreeInLoopReachesItself;
    /// <summary>possibly-uninitialized: Deklaration, der Zweig ohne Zuweisung, der Lesezugriff.</summary>
    [Test]
    procedure UninitializedWayAroundTheAssignment;
    /// <summary>possibly-uninitialized: eine Schleife, die 0× läuft, lässt die Zuweisung aus.</summary>
    [Test]
    procedure UninitializedLoopRunsZeroTimes;
    /// <summary>deref-before-nil-check: Zuweisung, Zugriff, spätere nil-Prüfung (#3670).</summary>
    [Test]
    procedure DerefAssignmentAccessAndLaterCheck;
    /// <summary>deref-before-nil-check: der Zweig, der zum Zugriff führt, steht vor dem Zugriff.</summary>
    [Test]
    procedure DerefBranchBeforeAccess;
    /// <summary>deref-before-nil-check: eine Schleife, die 0× läuft, steht als Schritt.</summary>
    [Test]
    procedure DerefLoopRunsZeroTimes;
    /// <summary>deref-before-nil-check: Bei zwei Zuweisungen zeigt der Weg die auf dem kürzesten Weg.</summary>
    [Test]
    procedure DerefShortestOfSeveralWays;
    /// <summary>deref-before-nil-check: Weist ein Zweig ein neues Objekt zu, führt der Weg über den anderen; nur dessen
    /// Wert kann nil sein.</summary>
    [Test]
    procedure DerefSkipsTheWayThatCreates;
    /// <summary>deref-before-nil-check: Der Weg am Zweig mit dem Konstruktor vorbei braucht keine Zuweisung.</summary>
    [Test]
    procedure DerefWayAroundTheConstructor;
    /// <summary>out-param-read: Parameter, der Zweig ohne Zuweisung, das Lesen (#3670).</summary>
    [Test]
    procedure OutParamWayAroundTheAssignment;
    /// <summary>out-param-read: eine Schleife, die 0× läuft, lässt die Zuweisung aus.</summary>
    [Test]
    procedure OutParamLoopRunsZeroTimes;
    /// <summary>out-param-read: Bei zwei Wegen zum Lesen gewinnt der kürzere.</summary>
    [Test]
    procedure OutParamShortestOfSeveralWays;
    /// <summary>Die Wege beider Regeln stehen in --check als JSON path und SARIF codeFlows.</summary>
    [Test]
    procedure NewRulePathsInJsonAndSarif;
    /// <summary>Der Pfad ändert Meldung, Ort und Schweregrad nicht (Baseline-Schlüssel, Unterdrückung).</summary>
    [Test]
    procedure PathKeepsMessageAndRange;
    /// <summary>Ein sehr langer Weg wird auf die Obergrenze gekürzt und behält Anfang und Zugriff.</summary>
    [Test]
    procedure LongWayIsShortened;
  end;

  [TestFixture]
  TFlowPathBenchmarkTests = class
  public
    /// <summary>Messung vor und nach dem Pfad (#2574): Die Flussregeln laufen über viele Routinen mit Befunden und
    /// tiefen Verzweigungen; der Pfad darf sie nicht merklich verlangsamen.</summary>
    [Test]
    [Category('Benchmark')]
    procedure FlowRulesWithPathStayCheap;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Localization.Texts,
  Rules.Contract,
  Rules.Internals.Related,
  Rules.Internals.Builtin.Flow.UseAfterFree,
  Rules.Internals.Builtin.Flow.Uninitialized,
  Rules.Internals.Builtin.Flow.DerefBeforeNilCheck,
  Rules.Internals.Builtin.Flow.OutParamRead,
  Atlas.Common.Findings.Output,
  Atlas.Tests.Benchmark,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

/// <summary>Unit mit "procedure P(L: TStringList)" und dem Rumpf ABody; dessen erste Zeile ist Zeile 8.</summary>
function Routine(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure Merke(A: TObject);'#10'begin'#10'end;'#10 +
    'procedure P(L: TStringList);'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

/// <summary>Unit mit "procedure P(B: Boolean)", der Variablen N (Zeile 8) und dem Rumpf ABody ab Zeile 10.</summary>
function WithVariable(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure Merke(A: Integer);'#10'begin'#10'end;'#10 +
    'procedure P(B: Boolean);'#10'var'#10'  N: Integer;'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

/// <summary>Unit mit "procedure P(B: Boolean; out N: Integer)" (Zeile 6) und dem Rumpf ABody ab Zeile 8.</summary>
function WithOutParam(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure Merke(A: Integer);'#10'begin'#10'end;'#10 +
    'procedure P(B: Boolean; out N: Integer);'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

/// <summary>Der einzige Befund von ARule in AText.</summary>
function OnlyFinding(const ARule: IRule; const AText: string): TRuleFinding;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(ARule, AText);
  Assert.AreEqual(1, Integer(Length(mFindings)), 'ein Befund');
  Result := mFindings[0];
end;

/// <summary>Prüft Art und Zeile (ab 0) von Schritt AIndex.</summary>
procedure CheckStep(const APath: TArray<TRuleStep>; AIndex: Integer; AKind: TRuleStepKind; ALine: Integer;
  const AText: string = '');
begin
  Assert.IsTrue(AIndex <= High(APath), Format('Schritt %d fehlt (%d Schritte)', [AIndex + 1, Length(APath)]));
  Assert.AreEqual(Ord(AKind), Ord(APath[AIndex].Kind), Format('Art von Schritt %d', [AIndex + 1]));
  Assert.AreEqual(ALine, APath[AIndex].Range.StartPos.Line, Format('Zeile von Schritt %d', [AIndex + 1]));
  if AText <> '' then
  begin
    Assert.IsTrue(Pos(AText, APath[AIndex].Message) > 0, Format('Schritt %d: "%s" enthält "%s"', [AIndex + 1,
      APath[AIndex].Message, AText]));
  end;
end;

{ TFlowPathTests }

procedure TFlowPathTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TFlowPathTests.FreeAndAccessAreTheSteps;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  L.Clear;'));
  Assert.AreEqual(2, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Freeing, 8, 'freigegeben');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Access, 9, 'Zugriff');
  mFinding.Path := nil;
end;

procedure TFlowPathTests.BranchLeadingToFreeIsAStep;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  if Assigned(Merke2) then'#10'    L.Free;'#10 +
    '  L.Clear;'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Condition, 8, 'wahr');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Freeing, 9);
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 10);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.ConditionFalseOnTheWayIsAStep;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  if Assigned(Merke2) then'#10 +
    '    Merke(nil);'#10'  L.Clear;'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Freeing, 8);
  CheckStep(mFinding.Path, 1, TRuleStepKind.Condition, 9, 'falsch');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 11);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.LoopRunningZeroTimesIsAStep;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  while Assigned(Merke2) do'#10 +
    '    Merke(nil);'#10'  L.Clear;'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Freeing, 8);
  CheckStep(mFinding.Path, 1, TRuleStepKind.Loop, 9, '0×');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 11);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.LoopEnteredToTheAccessIsAStep;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  while Assigned(Merke2) do'#10 +
    '    L.Clear;'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Freeing, 8);
  CheckStep(mFinding.Path, 1, TRuleStepKind.Loop, 9, 'durchlaufen');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 10);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.ShortestOfSeveralWaysIsTaken;
var
  mFinding: TRuleFinding;
begin
  // Zeile 11 gibt nach zwei Aufrufen frei, Zeile 13 gleich nach der Bedingung: Das Ergebnis nennt Zeile 13.
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  if Assigned(Merke2) then'#10'  begin'#10 +
    '    Merke(nil);'#10'    Merke(nil);'#10'    L.Free;'#10'  end'#10'  else'#10'    L.Destroy;'#10'  L.Clear;'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Freeing, 15);
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 16);
  Assert.AreEqual(2, Integer(Length(mFinding.Related)), 'beide Freigaben bleiben weitere Stellen');
  mFinding.Path := nil;
end;

procedure TFlowPathTests.FreeInLoopReachesItself;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  while Assigned(Merke2) do'#10'    L.Free;'));
  Assert.IsTrue(Length(mFinding.Path) >= 3, 'Bedingung, Freigabe, Schleife, Zugriff');
  CheckStep(mFinding.Path, Length(mFinding.Path) - 1, TRuleStepKind.Access, 9);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.UninitializedWayAroundTheAssignment;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TPossiblyUninitializedRule.Create, WithVariable('  if B then'#10'    N := 1;'#10 +
    '  Merke(N + 1);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Assignment, 8, 'ohne Wert');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Condition, 10, 'falsch');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 12, 'gelesen');
  mFinding.Path := nil;
end;

procedure TFlowPathTests.UninitializedLoopRunsZeroTimes;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TPossiblyUninitializedRule.Create, WithVariable('  while B do'#10'    N := 1;'#10 +
    '  Merke(N + 1);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Assignment, 8);
  CheckStep(mFinding.Path, 1, TRuleStepKind.Loop, 10, '0×');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 12);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.DerefAssignmentAccessAndLaterCheck;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  L := Liste;'#10'  L.Clear;'#10 +
    '  if L <> nil then'#10'    Merke(L);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Assignment, 8, 'nil');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Access, 9, 'ohne Prüfung');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Condition, 10, 'nil-Prüfung');
  Assert.AreEqual(1, Integer(Length(mFinding.Related)), 'die spätere Prüfung bleibt weitere Stelle');
  mFinding.Path := nil;
end;

procedure TFlowPathTests.DerefBranchBeforeAccess;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  if Assigned(Merke2) then'#10 +
    '    Merke(nil);'#10'  L.Clear;'#10'  if L <> nil then'#10'    Merke(L);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Access, 10);
  CheckStep(mFinding.Path, 2, TRuleStepKind.Condition, 11, 'nil-Prüfung');
  mFinding.Path := nil;
end;

procedure TFlowPathTests.DerefLoopRunsZeroTimes;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  while Assigned(Merke2) do'#10 +
    '    Merke(nil);'#10'  L.Clear;'#10'  if Assigned(L) then'#10'    Merke(L);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Loop, 8, '0×');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Access, 10);
  CheckStep(mFinding.Path, 2, TRuleStepKind.Condition, 11);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.DerefShortestOfSeveralWays;
var
  mFinding: TRuleFinding;
begin
  // Zeile 10 weist nach der Bedingung zu und ruft danach noch auf, Zeile 14 nur zu: Der Weg nennt Zeile 14.
  mFinding := OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  if Assigned(Merke2) then'#10'  begin'#10 +
    '    L := Liste;'#10'    Merke(nil);'#10'  end'#10'  else'#10'    L := Liste;'#10'  L.Clear;'#10 +
    '  if L <> nil then'#10'    Merke(L);'));
  Assert.AreEqual(4, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Assignment, 14);
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 15);
  CheckStep(mFinding.Path, 3, TRuleStepKind.Condition, 16);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.DerefSkipsTheWayThatCreates;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  if Assigned(Merke2) then'#10 +
    '    L := TStringList.Create'#10'  else'#10'    L := Finde;'#10'  L.Clear;'#10'  if L <> nil then'#10 +
    '    Merke(L);'));
  Assert.AreEqual(4, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Assignment, 11, 'nil');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 12);
  CheckStep(mFinding.Path, 3, TRuleStepKind.Condition, 13);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.DerefWayAroundTheConstructor;
var
  mFinding: TRuleFinding;
begin
  // Der kürzeste Weg führte über die Zeile 9 mit dem Konstruktor; der andere behält den Parameter.
  mFinding := OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  if Assigned(Merke2) then'#10 +
    '    L := TStringList.Create'#10'  else'#10'  begin'#10'    Merke(nil);'#10'    Merke(nil);'#10'  end;'#10 +
    '  L.Clear;'#10'  if L <> nil then'#10'    Merke(L);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Access, 15);
  CheckStep(mFinding.Path, 2, TRuleStepKind.Condition, 16);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.OutParamWayAroundTheAssignment;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TOutParamReadRule.Create, WithOutParam('  if B then'#10'    N := 1;'#10'  Merke(N + 1);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Assignment, 6, 'nicht belegt');
  CheckStep(mFinding.Path, 1, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 10, 'gelesen');
  mFinding.Path := nil;
end;

procedure TFlowPathTests.OutParamLoopRunsZeroTimes;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TOutParamReadRule.Create, WithOutParam('  while B do'#10'    N := 1;'#10'  Merke(N + 1);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Assignment, 6);
  CheckStep(mFinding.Path, 1, TRuleStepKind.Loop, 8, '0×');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 10);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.OutParamShortestOfSeveralWays;
var
  mFinding: TRuleFinding;
begin
  // Beide Zweige lassen N aus; der Weg über den else-Zweig ist kürzer.
  mFinding := OnlyFinding(TOutParamReadRule.Create, WithOutParam('  if B then'#10'  begin'#10'    Merke(1);'#10 +
    '    Merke(2);'#10'  end'#10'  else'#10'    Merke(3);'#10'  Merke(N + 1);'));
  Assert.AreEqual(3, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 1, TRuleStepKind.Condition, 8, 'falsch');
  CheckStep(mFinding.Path, 2, TRuleStepKind.Access, 15);
  mFinding.Path := nil;
end;

procedure TFlowPathTests.NewRulePathsInJsonAndSarif;
var
  mFile: TCheckedFile;
  mJson, mSarif: string;
begin
  mFile := Default(TCheckedFile);
  mFile.Path := 'U.pas';
  mFile.Findings := [OnlyFinding(TDerefBeforeNilCheckRule.Create, Routine('  L := Liste;'#10'  L.Clear;'#10 +
    '  if L <> nil then'#10'    Merke(L);')), OnlyFinding(TOutParamReadRule.Create, WithOutParam('  Merke(N + 1);'))];
  mJson := TFindingsOutput.Render([mFile], TFindingsFormat.Json, nil);
  mSarif := TFindingsOutput.Render([mFile], TFindingsFormat.Sarif, nil);
  Assert.AreEqual(2, Integer(Length(mFile.Findings[1].Path)), 'out-param-read: Parameter und Lesen');
  Assert.IsTrue(Pos('"path":[{"step":1,"kind":"assignment"', mJson) > 0, mJson);
  Assert.IsTrue(Pos('"kind":"access"', mJson) > 0, mJson);
  Assert.AreEqual(2, Integer(Length(mSarif.Split(['"codeFlows"']))) - 1, mSarif);
  mFile.Findings := nil;
end;

procedure TFlowPathTests.PathKeepsMessageAndRange;
var
  mFinding: TRuleFinding;
begin
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  L.Clear;'));
  Assert.AreEqual(9, mFinding.Range.StartPos.Line);
  Assert.IsTrue(Pos('wurde in Zeile 9 freigegeben', mFinding.Message) > 0, mFinding.Message);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFinding.Confidence));
  mFinding.Path := nil;
end;

procedure TFlowPathTests.LongWayIsShortened;
var
  mBody: string;
  mFinding: TRuleFinding;
  mStep: Integer;
begin
  mBody := '  L.Free;'#10;
  for mStep := 1 to 40 do
  begin
    mBody := mBody + '  if Assigned(Merke2) then'#10'    Merke(nil);'#10;
  end;
  mFinding := OnlyFinding(TUseAfterFreeRule.Create, Routine(mBody + '  L.Clear;'));
  Assert.AreEqual(TRuleRelatedPlaces.cMaxSteps, Integer(Length(mFinding.Path)));
  CheckStep(mFinding.Path, 0, TRuleStepKind.Freeing, 8);
  CheckStep(mFinding.Path, High(mFinding.Path), TRuleStepKind.Access, 8 + 1 + 80);
  mFinding.Path := nil;
end;

/// <summary>Unit mit ARoutines Routinen; jede gibt L frei, verzweigt ADepth-mal hintereinander, läuft eine
/// Schleife, benutzt L danach (use-after-free) und liest N, das nur in einem Zweig gesetzt wurde
/// (possibly-uninitialized).</summary>
function BigUnit(ARoutines, ADepth: Integer): string;
var
  mBuilder: TStringBuilder;
  mRoutine, mStep: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append('unit U;'#10'interface'#10'implementation'#10);
    mBuilder.Append('procedure Merke(A: Integer);'#10'begin'#10'end;'#10);
    for mRoutine := 1 to ARoutines do
    begin
      mBuilder.Append('procedure P').Append(mRoutine).Append('(L: TStringList; B: Integer);'#10'var'#10);
      mBuilder.Append('  N, I: Integer;'#10'begin'#10);
      mBuilder.Append('  if B = 0 then'#10'    N := 1;'#10);
      mBuilder.Append('  if B = 1 then'#10'    L.Free;'#10);
      for mStep := 1 to ADepth do
      begin
        mBuilder.Append('  if B > ').Append(mStep).Append(' then'#10'    Merke(').Append(mStep).Append(');'#10);
      end;
      mBuilder.Append('  for I := 0 to B do'#10'    Merke(I);'#10);
      mBuilder.Append('  L.Clear;'#10'  Merke(N + 1);'#10'end;'#10);
    end;
    mBuilder.Append('end.');
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

{ TFlowPathBenchmarkTests }

procedure TFlowPathBenchmarkTests.FlowRulesWithPathStayCheap;
const
  cBudgetMs = 1000;
var
  mText: string;
  mBench: TTestBenchmark;
  mCount: Integer;
begin
  mText := BigUnit(150, 40);
  mCount := 0;
  mBench := TTestBenchmark.Measure(cBudgetMs, 3,
    procedure
    begin
      mCount := Length(TRuleAssert.Findings(TUseAfterFreeRule.Create, mText)) +
        Length(TRuleAssert.Findings(TPossiblyUninitializedRule.Create, mText));
    end);
  Assert.IsTrue(mBench.Within(cBudgetMs), mBench.Describe(Format('Flussregeln, %d Befunde', [mCount]), cBudgetMs));
end;

end.
