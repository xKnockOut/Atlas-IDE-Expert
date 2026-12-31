unit Rules.Internals.Builtin.Flow.UseAfterFree.Tests;

// Tests der Teilunit use-after-free: Lesen nach Free, Neuzuweisung, Abfrage mit Assigned, Übergabe als Argument.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFlowUseAfterFreeTests = class
  public
    [Test]
    procedure ReadAfterFreeIsReported;
    [Test]
    procedure ReassignedIsSilent;
    [Test]
    procedure AssignedAfterFreeAndNilIsSilent;
    [Test]
    procedure PassedAsArgumentIsSilent;
    [Test]
    procedure AssignedAfterFreeIsReported;
    [Test]
    procedure OwnMethodMayReassignField;
    /// <summary>Im Rumpf eines with kann der Name ein Mitglied des with-Objekts sein (ACBr: NFSe.Free; … with
    /// Liste.New do NFSe.Numero := …): still; der with-Ausdruck selbst bleibt ein Zugriff.</summary>
    [Test]
    procedure WithMemberOfSameNameIsSilent;
    [Test]
    procedure NestedRoutineOrAbsoluteMayReassign;
    /// <summary>while Assigned(FErster) do FErster.Free: Der Destruktor hängt das Objekt aus der Liste und setzt
    /// FErster neu (PasVulkan.Framework, PasVulkan.TextEditor); bei einer lokalen Variablen bleibt der Befund.
    /// </summary>
    [Test]
    procedure LoopUntilFieldChangesIsSilent;
    /// <summary>Die Freigabe ist die weitere Stelle des Befunds (#2569).</summary>
    [Test]
    procedure FreeIsRelatedPlace;
    /// <summary>Führen mehrere Wege zum Zugriff, trägt der Befund jede Freigabe, in Quelltextreihenfolge.</summary>
    [Test]
    procedure EveryFreeOnTheWayIsRelated;
    /// <summary>Höchstens fünf weitere Stellen; der Befund bleibt einer.</summary>
    [Test]
    procedure RelatedPlacesAreCapped;
    /// <summary>Die weiteren Stellen ändern Meldung und Schweregrad nicht (Baseline-Schlüssel).</summary>
    [Test]
    procedure RelatedPlacesKeepMessageAndConfidence;
    /// <summary>Nach der Freigabe löst eine Hilfsroutine der Datei immer aus: Der Zugriff dahinter läuft nur ohne
    /// Freigabe.</summary>
    [Test]
    procedure RaisingHelperEndsThePath;
  end;


implementation

uses
  System.SysUtils,
  Rules.Internals.Builtin.Flow.UseAfterFree,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

/// <summary>Unit mit "procedure P(L: TStringList)" und dem Rumpf ABody.</summary>
function Routine(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure Merke(A: TObject);'#10'begin'#10'end;'#10 +
    'procedure P(L: TStringList);'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

{ TFlowUseAfterFreeTests }

procedure TFlowUseAfterFreeTests.ReadAfterFreeIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  L.Clear;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cUseAfterFreeRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
end;

procedure TFlowUseAfterFreeTests.ReassignedIsSilent;
begin
  TRuleAssert.Silent(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  L := TStringList.Create;'#10'  L.Clear;'));
end;

procedure TFlowUseAfterFreeTests.AssignedAfterFreeAndNilIsSilent;
begin
  TRuleAssert.Silent(TUseAfterFreeRule.Create, Routine('  FreeAndNil(L);'#10'  if Assigned(L) then'#10 +
    '    L.Clear;'));
end;

procedure TFlowUseAfterFreeTests.PassedAsArgumentIsSilent;
begin
  TRuleAssert.Silent(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  Merke(L);'#10'  L.Clear;'));
end;

procedure TFlowUseAfterFreeTests.AssignedAfterFreeIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  if Assigned(L) then'#10 +
    '    Merke(nil);'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
end;

procedure TFlowUseAfterFreeTests.LoopUntilFieldChangesIsSilent;
const
  cHead = 'unit U;'#10'interface'#10'type'#10'  TListe = class'#10'  private'#10'    FErster: TKnoten;'#10 +
    '  public'#10'    destructor Destroy; override;'#10'  end;'#10'implementation'#10 +
    'destructor TListe.Destroy;'#10'begin'#10;
begin
  TRuleAssert.Silent(TUseAfterFreeRule.Create, cHead + '  while Assigned(FErster) do'#10'    FErster.Free;'#10 +
    '  repeat'#10'    try'#10'      FErster.Leeren;'#10'    finally'#10'      FErster.Free;'#10'    end;'#10 +
    '  until FErster = nil;'#10'  inherited;'#10'end;'#10'end.');
  // Weist die Schleife selbst zu, gilt der Weg wie sonst.
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TUseAfterFreeRule.Create, cHead +
    '  while Assigned(FErster) do'#10'  begin'#10'    FErster.Free;'#10'    FErster.Leeren;'#10 +
    '    FErster := nil;'#10'  end;'#10'end;'#10'end.'))));
  Assert.AreEqual(2, Integer(Length(TRuleAssert.Findings(TUseAfterFreeRule.Create,
    Routine('  while Assigned(L) do'#10'    L.Free;')))));
end;

procedure TFlowUseAfterFreeTests.OwnMethodMayReassignField;
const
  cHead = 'unit U;'#10'interface'#10'type'#10'  TLader = class'#10'  private'#10'    FListe: TList;'#10 +
    '    procedure Neu;'#10'    procedure Laden;'#10'  end;'#10'implementation'#10 +
    'procedure TLader.Neu;'#10'begin'#10'  FListe := TList.Create;'#10'end;'#10 +
    'procedure TLader.Laden;'#10'begin'#10;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Eine eigene Methode zwischen Free und Zugriff kann das Feld neu belegen.
  TRuleAssert.Silent(TUseAfterFreeRule.Create, cHead + '  FListe.Free;'#10'  Neu;'#10'  FListe.Add(nil);'#10 +
    '  FListe.Free;'#10'  Self.Neu;'#10'  FListe.Add(nil);'#10'end;'#10'end.');
  // inherited ruft eine Methode für Self auf (ACBr TACBrECFVirtualClass: FreeAndNil(fpAliquotas);
  // inherited CarregaAliquotas; fpAliquotas.Add(…)).
  TRuleAssert.Silent(TUseAfterFreeRule.Create, cHead + '  FreeAndNil(FListe);'#10'  inherited Laden;'#10 +
    '  FListe.Add(nil);'#10'end;'#10'end.');
  // Eine fremde Routine belegt das Feld nicht neu.
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, cHead + '  FListe.Free;'#10'  Melden;'#10 +
    '  FListe.Add(nil);'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  // inherited belegt nur Felder neu, keine lokale Variable.
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Copy(cHead, 1, Length(cHead) - Length('begin'#10)) +
    'var'#10'  L: TList;'#10'begin'#10'  L := TList.Create;'#10'  L.Free;'#10'  inherited Laden;'#10'  L.Add(nil);'#10 +
    'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)), 'lokal nach inherited');
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.WithMemberOfSameNameIsSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  TRuleAssert.Silent(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  with Merke2 do'#10'  begin'#10 +
    '    L.Add(''x'');'#10'  end;'));
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  with L do'#10'    Clear;'));
  Assert.AreEqual(1, Integer(Length(mFindings)), 'with L');
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.NestedRoutineOrAbsoluteMayReassign;
var
  mFindings: TArray<TRuleFinding>;
begin
  // FP mORMot: Eine lokale Routine setzt die Variable der umgebenden Routine neu (CreateMaster).
  TRuleAssert.Silent(TUseAfterFreeRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure P;'#10'var'#10'  L: TStringList;'#10'  procedure Neu;'#10'  begin'#10 +
    '    L := TStringList.Create;'#10'  end;'#10'begin'#10'  Neu;'#10'  L.Free;'#10'  Neu;'#10'  L.Clear;'#10 +
    'end;'#10'end.');
  // FP mORMot (SynBigTable): Neu gesetzt über eine Variable, die mit absolute auf L liegt.
  TRuleAssert.Silent(TUseAfterFreeRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure P(L: TStrings);'#10'var'#10'  S: TStringList absolute L;'#10'begin'#10'  L.Free;'#10 +
    '  S := TStringList.Create;'#10'  L.Clear;'#10'end;'#10'end.');
  // Ein anderer Name ohne absolute beendet den Weg nicht.
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'procedure P(L: TStrings);'#10'var'#10'  S: TStringList;'#10'begin'#10'  L.Free;'#10 +
    '  S := TStringList.Create;'#10'  L.Clear;'#10'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.FreeIsRelatedPlace;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Zeile 8: L.Free; Zeile 9: L.Clear;
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  L.Clear;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Related)));
  Assert.AreEqual(8, mFindings[0].Related[0].Range.StartPos.Line);
  Assert.AreEqual(9, mFindings[0].Range.StartPos.Line);
  Assert.IsTrue(Pos('P', mFindings[0].Related[0].Message) > 0, 'nennt die Routine: ' + mFindings[0].Related[0].Message);
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.EveryFreeOnTheWayIsRelated;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Zeile 9 und 11: zwei Freigaben, Zeile 12: der Zugriff, den beide Wege erreichen.
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine('  if Assigned(Merke2) then'#10 +
    '    L.Free'#10'  else'#10'    L.Destroy;'#10'  L.Clear;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(2, Integer(Length(mFindings[0].Related)));
  Assert.AreEqual(9, mFindings[0].Related[0].Range.StartPos.Line);
  Assert.AreEqual(11, mFindings[0].Related[1].Range.StartPos.Line);
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.RelatedPlacesAreCapped;
var
  mFindings: TArray<TRuleFinding>;
  mBody: string;
  mIndex: Integer;
begin
  mBody := '  case N of'#10;
  for mIndex := 1 to 7 do
  begin
    mBody := mBody + '    ' + IntToStr(mIndex) + ': L.Free;'#10;
  end;
  mBody := mBody + '  end;'#10'  L.Clear;';
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine(mBody));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(5, Integer(Length(mFindings[0].Related)));
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.RelatedPlacesKeepMessageAndConfidence;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TUseAfterFreeRule.Create, Routine('  L.Free;'#10'  L.Clear;'));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFindings[0].Confidence));
  Assert.AreEqual(0, Pos('8', mFindings[0].Message), 'Meldung nennt die Zeile 9 (ab 1): ' + mFindings[0].Message);
  Assert.IsTrue(Pos('9', mFindings[0].Message) > 0, mFindings[0].Message);
  mFindings := nil;
end;

procedure TFlowUseAfterFreeTests.RaisingHelperEndsThePath;
const
  cSource = 'unit U;'#10'interface'#10'implementation'#10'procedure Fehler(const AText: string);'#10'begin'#10 +
    '  %s'#10'end;'#10'procedure Lies(B: Boolean);'#10'var'#10'  L: TStringList;'#10'begin'#10 +
    '  L := TStringList.Create;'#10'  if B then'#10'  begin'#10'    L.Free;'#10'    Fehler(''x'');'#10'  end;'#10 +
    '  L.Clear;'#10'end;'#10'end.';
begin
  TRuleAssert.Silent(TUseAfterFreeRule.Create, Format(cSource, ['raise Exception.Create(AText);']));
  TRuleAssert.Reports(TUseAfterFreeRule.Create, Format(cSource, ['Protokoll(AText);']));
end;

initialization
  TDUnitX.RegisterTestFixture(TFlowUseAfterFreeTests);

end.
