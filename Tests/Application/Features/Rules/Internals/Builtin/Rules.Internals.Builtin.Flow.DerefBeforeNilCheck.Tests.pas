unit Rules.Internals.Builtin.Flow.DerefBeforeNilCheck.Tests;

// Tests der Teilunit deref-before-nil-check: Zugriff vor der Abfrage, Korrektur, Abfrage davor, Neuzuweisung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFlowDerefBeforeNilCheckTests = class
  public
    [Test]
    procedure AccessBeforeCheckIsReported;
    [Test]
    procedure FixMovesCheckBeforeAccess;
    [Test]
    procedure CheckBeforeAccessIsSilent;
    [Test]
    procedure ReassignedBeforeCheckIsSilent;
    /// <summary>L := nil; Exit; im try: Die Prüfung im finally gilt auch diesem Weg (Indy). Ohne die Zuweisung
    /// bleibt der Befund.</summary>
    [Test]
    procedure ReassignedBeforeExitThroughFinallyIsSilent;
    [Test]
    procedure IsCheckCountsAsNilCheck;
    /// <summary>Nach New(X) bzw. X := T.Create auf jedem Weg ist X nie nil; die Abfrage im finally ist Vorsicht
    /// (PasVulkan.FileFormats.FBX). Fehlt das Anlegen auf einem Weg, bleibt der Befund.</summary>
    [Test]
    procedure CreatedBeforeAccessIsSilent;
    /// <summary>Die spätere nil-Prüfung ist die weitere Stelle des Befunds (#2569): vom if bis zur Bedingung.
    /// </summary>
    [Test]
    procedure LaterCheckIsRelatedPlace;
  end;

implementation

uses
  Rules.Internals.Builtin.Flow.DerefBeforeNilCheck,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Unit mit "procedure P(L: TStringList)" und dem Rumpf ABody.</summary>
function Routine(const ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'function Neu: TStringList;'#10'begin'#10 +
    '  Result := nil;'#10'end;'#10'procedure P(L: TStringList);'#10'begin'#10 + ABody + #10'end;'#10'end.';
end;

{ TFlowDerefBeforeNilCheckTests }

procedure TFlowDerefBeforeNilCheckTests.LaterCheckIsRelatedPlace;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Zeile 9: L.Clear; Zeile 10: if L <> nil then
  mFindings := TRuleAssert.Findings(TDerefBeforeNilCheckRule.Create, Routine('  L.Clear;'#10 +
    '  if L <> nil then'#10'    L.Sort;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Related)));
  Assert.AreEqual(10, mFindings[0].Related[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Related[0].Range.StartPos.Character);
  // Nur der Kopf des if, nicht der Rumpf.
  Assert.AreEqual(10, mFindings[0].Related[0].Range.EndPos.Line);
  mFindings := nil;
end;

procedure TFlowDerefBeforeNilCheckTests.AccessBeforeCheckIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDerefBeforeNilCheckRule.Create, Routine('  L.Clear;'#10 +
    '  if L <> nil then'#10'    L.Sort;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cDerefBeforeNilCheckRuleId, mFindings[0].RuleId);
end;

procedure TFlowDerefBeforeNilCheckTests.FixMovesCheckBeforeAccess;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TDerefBeforeNilCheckRule.Create, Routine('  L.Clear;'#10 +
    '  if Assigned(L) then'#10'    L.Sort;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('if Assigned(L) then'#10'  begin'#10'    L.Clear;'#10'    L.Sort;'#10'  end',
    mFindings[0].Fixes[0].Edits[0].NewText);
end;

procedure TFlowDerefBeforeNilCheckTests.CheckBeforeAccessIsSilent;
begin
  TRuleAssert.Silent(TDerefBeforeNilCheckRule.Create, Routine('  if L = nil then'#10'    Exit;'#10 +
    '  L.Clear;'#10'  if L <> nil then'#10'    L.Sort;'));
end;

procedure TFlowDerefBeforeNilCheckTests.ReassignedBeforeCheckIsSilent;
begin
  TRuleAssert.Silent(TDerefBeforeNilCheckRule.Create, Routine('  L.Clear;'#10'  L := Neu;'#10 +
    '  if L <> nil then'#10'    L.Sort;'));
end;

procedure TFlowDerefBeforeNilCheckTests.ReassignedBeforeExitThroughFinallyIsSilent;
begin
  TRuleAssert.Silent(TDerefBeforeNilCheckRule.Create, Routine('  L := Neu;'#10'  try'#10 +
    '    if L.Count = 0 then'#10'    begin'#10'      L := nil;'#10'      Exit;'#10'    end;'#10'  finally'#10 +
    '    if L <> nil then'#10'      L.Free;'#10'  end;'));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDerefBeforeNilCheckRule.Create, Routine('  L := Neu;'#10 +
    '  try'#10'    if L.Count = 0 then'#10'      Exit;'#10'  finally'#10'    if L <> nil then'#10'      L.Free;'#10 +
    '  end;')))));
end;

procedure TFlowDerefBeforeNilCheckTests.IsCheckCountsAsNilCheck;
begin
  TRuleAssert.Silent(TDerefBeforeNilCheckRule.Create, Routine('  if L is TStringList then'#10'    L.Clear;'#10 +
    '  if L <> nil then'#10'    L.Sort;'));
end;

procedure TFlowDerefBeforeNilCheckTests.CreatedBeforeAccessIsSilent;
begin
  TRuleAssert.Silent(TDerefBeforeNilCheckRule.Create, Routine('  L := TStringList.Create;'#10'  try'#10 +
    '    L.Clear;'#10'  finally'#10'    if L <> nil then'#10'      L.Free;'#10'  end;'#10'  New(L);'#10 +
    '  try'#10'    FillChar(L^, 1, 0);'#10'  finally'#10'    if Assigned(L) then'#10'      Dispose(L);'#10'  end;'));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TDerefBeforeNilCheckRule.Create, Routine(
    '  if Pos(''a'', ''b'') > 0 then'#10'    L := TStringList.Create'#10'  else'#10'    L := Neu;'#10'  L.Clear;'#10 +
    '  if L <> nil then'#10'    L.Sort;')))));
end;

initialization
  TDUnitX.RegisterTestFixture(TFlowDerefBeforeNilCheckTests);

end.
