unit Rules.Internals.Builtin.Conditions.Tests;

// Tests der Regel constant-condition (#1041): Beispiel aus dem Issue mit
// Korrektur, Konstante der Datei mit Entfernen der Anweisung, else-Zweig,
// gewollte Endlosschleifen, stille Fälle (Variablen, typisierte Konstanten,
// {$IFDEF}, verdeckte Namen), Option switchConstants samt Typprüfung in atlas.json, Abschalten und Ausnahmen.
// infinite-loop (#1042): Beispiel aus dem Issue, repeat mit Sprung zum Kopf,
// Ausgänge (Break, Exit, raise, Halt, Routine der Datei mit raise, Terminated),
// try-Teil eines try … except, Break nur in innerer Schleife bzw. Exit nur in
// anonymer Methode, Abschalten.
// loop-condition-unchanged (#1043): Beispiel aus dem Issue, eine Variable,
// repeat, Änderungen (Inc, Zuweisung, Argument, Methode, X[…]), stille Fälle
// (Aufruf, Feld, var-Parameter, Ausgang, Warteschleife, anonyme Methode,
// lokale Routine, nur X.Eigenschaft), Abschalten.
// redundant-jump (#1141): Beispiel aus dem Issue mit Korrektur, Continue am
// Ende (auch im letzten if-Zweig, repeat, anonyme Methode), stille Fälle
// (Exit(Wert), innere Blöcke, try, Marke, Direktiven), Abschalten.
// loop-runs-at-most-once (#1131): Beispiel aus dem Issue, Schleifenarten und
// Sprünge, alle Wege (if/else, case/else, try), stille Fälle (Weg ohne Sprung,
// Continue, innere Schleife, anonyme Methode, Behandler ohne Sprung, case ohne
// else, TMonitor.Exit), bedingte Direktiven, Option allowFirstElement,
// Abschalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConstantConditionTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure FileConstantRemovesStatement;
    [Test]
    procedure FalseWithElseKeepsElse;
    [Test]
    procedure LoopsAndComparisons;
    [Test]
    procedure SilentCases;
    [Test]
    procedure SwitchConstantsOption;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TInfiniteLoopTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure RepeatJumpsToHead;
    [Test]
    procedure ExitsAreSilent;
    [Test]
    procedure InnerBreakDoesNotCount;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TLoopConditionUnchangedTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure SingleVariableAndRepeat;
    [Test]
    procedure ChangesAreSilent;
    [Test]
    procedure UnknownConditionsAreSilent;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TRedundantJumpTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure ContinueAtEndOfLoop;
    [Test]
    procedure SilentCases;
    [Test]
    procedure OffAndExclude;
  end;

  [TestFixture]
  TLoopRunsAtMostOnceTests = class
  public
    [Test]
    procedure IssueExample;
    [Test]
    procedure LoopKindsAndJumps;
    [Test]
    procedure AllPathsLeave;
    [Test]
    procedure SomePathContinuesIsSilent;
    [Test]
    procedure ConditionalDirectivesAreSilent;
    [Test]
    procedure AllowFirstElementOption;
    [Test]
    procedure OffAndExclude;
    [Test]
    procedure RaisingRoutinesNeedClearTarget;
    [Test]
    procedure RaisingMethodOfOtherObjectIsSilent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Rules.Internals.Builtin.Conditions,
  Rules.Internals.Builtin.Conditions.RedundantJump,
  Rules.Internals.Builtin.Conditions.LoopRunsAtMostOnce,
  Rules.Internals.Builtin.Conditions.LoopConditionUnchanged,
  Rules.Internals.Builtin.Conditions.InfiniteLoop,
  Rules.Internals.Builtin.Conditions.ConstantCondition,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin.Conditions.Shared,
  Atlas.Common.Severity.Contract;

function Body(const AStatements: string): string;
begin
  Result := 'unit Daten;'#10'interface'#10'implementation'#10'const'#10'  DEBUG_MODUS = False;'#10 +
    '  MAX_ANZAHL = 10;'#10'  Typisiert: Boolean = False;'#10'procedure Laden(Anzahl: Integer);'#10 +
    'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string; const AConfig: string; const APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TConstantConditionRule.Create, ASource, AConfig, APath);
end;

function Findings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := Findings(ASource, '', '');
end;

function Findings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := Findings(ASource, AConfig, '');
end;

{ TConstantConditionTests }

procedure TConstantConditionTests.IssueExampleWithFix;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Body('  if (Anzahl > 0) or True then'#10'    Verarbeiten;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cConstantConditionRuleId, mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  Assert.AreEqual('Die Bedingung ist immer wahr (… or True).', mFound[0].Message);
  Assert.AreEqual(9, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(5, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Bedingung entfernen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(Body('  Verarbeiten;'#10), TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
end;

procedure TConstantConditionTests.FileConstantRemovesStatement;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Body('  Start;'#10'  if DEBUG_MODUS then'#10'    Protokoll(''Laden'');'#10'  Ende;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist immer falsch (DEBUG_MODUS = False).', mFound[0].Message);
  Assert.AreEqual('Toten Zweig entfernen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(Body('  Start;'#10'  Ende;'#10), TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
  // Vergleich mit einer Zahlkonstanten und not.
  mFound := Findings(Body('  if MAX_ANZAHL > 20 then'#10'    Exit;'#10'  if not DEBUG_MODUS and (Anzahl > 0) then'#10 +
    '    Exit;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist immer falsch (MAX_ANZAHL > 20).', mFound[0].Message);
end;

procedure TConstantConditionTests.FalseWithElseKeepsElse;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Body('  if False then'#10'    Alt'#10'  else'#10'  begin'#10'    Neu;'#10'    Fertig;'#10'  end;'#10);
  mFound := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist immer falsch (False).', mFound[0].Message);
  Assert.AreEqual(Body('  begin'#10'    Neu;'#10'    Fertig;'#10'  end;'#10),
    TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
  // Teil mit and: False and X ist immer falsch.
  mFound := Findings(Body('  if False and (Anzahl > 0) then'#10'    Exit;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist immer falsch (False and …).', mFound[0].Message);
end;

procedure TConstantConditionTests.LoopsAndComparisons;
var
  mFound: TArray<TRuleFinding>;
begin
  // Gewollte Endlosschleifen bleiben still.
  Assert.AreEqual(0, Integer(Length(Findings(Body('  while True do'#10'    Break;'#10 +
    '  repeat'#10'    Break;'#10'  until False;'#10)))));
  mFound := Findings(Body('  while DEBUG_MODUS do'#10'    Inc(Anzahl);'#10'  repeat'#10'    Inc(Anzahl);'#10 +
    '  until 1 = 1;'#10));
  Assert.AreEqual(2, Integer(Length(mFound)));
  Assert.AreEqual('Die Bedingung ist immer falsch (DEBUG_MODUS = False).', mFound[0].Message);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)), 'Schleifen ohne Korrektur');
  Assert.AreEqual('Die Bedingung ist immer wahr (1 = 1).', mFound[1].Message);
end;

procedure TConstantConditionTests.SilentCases;
begin
  Assert.AreEqual(0, Integer(Length(Findings(Body('  if Anzahl > 0 then'#10'    Exit;'#10 +
    '  if Typisiert then'#10'    Exit;'#10'  if Anzahl > MAX_ANZAHL then'#10'    Exit;'#10 +
    '  if Unbekannt or DEBUG_MODUS then'#10'    Exit;'#10)))), 'Variablen');
  // Konstante in einem Zweig von {$IFDEF}.
  Assert.AreEqual(0, Integer(Length(Findings('unit Daten;'#10'interface'#10'implementation'#10'const'#10 +
    '{$IFDEF DEBUG}'#10'  Ausgabe = True;'#10'{$ELSE}'#10'  Ausgabe = False;'#10'{$ENDIF}'#10 +
    'procedure Laden;'#10'begin'#10'  if Ausgabe then'#10'    Protokoll;'#10'end;'#10'end.'))), 'IFDEF');
  // Bedingung mit Direktive darin.
  Assert.AreEqual(0, Integer(Length(Findings(Body('  if {$IFDEF DEBUG} True {$ELSE} False {$ENDIF} then'#10 +
    '    Exit;'#10)))), 'Direktive');
  // Lokale Variable verdeckt die Konstante.
  Assert.AreEqual(0, Integer(Length(Findings(Body('  if DEBUG_MODUS then'#10'    Exit;'#10).Replace(
    'begin'#10, 'var'#10'  DEBUG_MODUS: Boolean;'#10'begin'#10)))), 'verdeckt');
end;

procedure TConstantConditionTests.SwitchConstantsOption;
var
  mSource: string;
  mIssues: TArray<TConfigurationIssue>;
begin
  mSource := Body('  if DEBUG_MODUS then'#10'    Protokoll;'#10);
  Assert.AreEqual(1, Integer(Length(Findings(mSource))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource,
    '{"rules": {"constant-condition": {"switchConstants": ["debug_modus"]}}}'))));
  // Literale bleiben gemeldet.
  Assert.AreEqual(1, Integer(Length(Findings(Body('  if False then'#10'    Protokoll;'#10),
    '{"rules": {"constant-condition": {"switchConstants": ["DEBUG_MODUS"]}}}'))));
  TConfigurationParser.Parse('{"rules": {"constant-condition": {"switchConstants": "DEBUG_MODUS"}}}', mIssues);
  Assert.AreEqual(1, Integer(Length(mIssues)));
  Assert.AreEqual('"switchConstants" muss eine Liste von Texten sein', mIssues[0].Message);
  TConfigurationParser.Parse('{"rules": {"constant-condition": {"switchConstants": ["DEBUG_MODUS"]}}}', mIssues);
  Assert.AreEqual(0, Integer(Length(mIssues)));
end;

procedure TConstantConditionTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Body('  if False then'#10'    Protokoll;'#10);
  Assert.AreEqual(1, Integer(Length(Findings(mSource, '', 'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"constant-condition": "off"}}',
    'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource, '{"rules": {"group:find-bugs": "off"}}',
    'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(Findings(mSource,
    '{"rules": {"constant-condition": {"exclude": ["Source/*.pas"]}}}', 'Source/Daten.pas'))));
end;

{ TInfiniteLoopTests }

function LoopFindings(const ASource: string; const AConfig: string; const APath: string):
  TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TInfiniteLoopRule.Create, ASource, AConfig, APath);
end;

function LoopFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := LoopFindings(ASource, '', '');
end;

function LoopFindings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := LoopFindings(ASource, AConfig, '');
end;

function Lesen(const AStatements: string): string;
begin
  Result := 'unit Daten;'#10'interface'#10'implementation'#10'procedure Pruefen(const S: string);'#10'begin'#10 +
    '  if S = '''' then'#10'    raise EArgumentException.Create(''leer'');'#10'end;'#10 +
    'procedure Lesen(Leser: TStreamReader);'#10'var'#10'  Zeile: string;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

{ TInfiniteLoopTests }

procedure TInfiniteLoopTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := LoopFindings(Lesen('  while True do'#10'  begin'#10'    Zeile := Leser.ReadLine;'#10 +
    '    Verarbeiten(Zeile);'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cInfiniteLoopRuleId, mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFound[0].Severity));
  Assert.AreEqual('Die Schleife hat keinen Ausgang (kein Break, Exit oder raise).', mFound[0].Message);
  Assert.AreEqual(12, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(12, mFound[0].Range.EndPos.Line);
  Assert.AreEqual(12, mFound[0].Range.EndPos.Character);
end;

procedure TInfiniteLoopTests.RepeatJumpsToHead;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := LoopFindings(Lesen('  repeat'#10'    Zeile := Leser.ReadLine;'#10'  until False;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(14, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].HasJump);
  Assert.AreEqual(12, mFound[0].Fixes[0].JumpTo.Line);
  Assert.AreEqual(2, mFound[0].Fixes[0].JumpTo.Character);
end;

procedure TInfiniteLoopTests.ExitsAreSilent;
const
  cExits: array[0..7] of string = ('if Zeile = '''' then Break;', 'if Zeile = '''' then Exit;',
    'if Zeile = '''' then raise EAbort.Create(''Ende'');', 'if Zeile = '''' then Halt(1);', 'Pruefen(Zeile);',
    'if Zeile = '''' then Abort;', 'if TThread.CurrentThread.CheckTerminated then Exit;',
    'if Zeile = '''' then goto Ende;');
var
  mStatement: string;
begin
  for mStatement in cExits do
  begin
    Assert.AreEqual(0, Integer(Length(LoopFindings(Lesen('  while True do'#10'  begin'#10 +
      '    Zeile := Leser.ReadLine;'#10'    ' + mStatement + #10'  end;'#10)))), mStatement);
  end;
  // Normale Schleifen und Terminated im Thread.
  Assert.AreEqual(0, Integer(Length(LoopFindings(Lesen('  while not Leser.EndOfStream do'#10 +
    '    Zeile := Leser.ReadLine;'#10'  while True do'#10'    if Terminated then'#10'      Zeile := '''';'#10)))));
  // Lesen bis zur Ausnahme im try-Teil eines try … except; im except-Teil zählt das nicht.
  Assert.AreEqual(0, Integer(Length(LoopFindings(Lesen('  try'#10'    while True do'#10 +
    '      Verarbeiten(Leser.ReadLine);'#10'  except'#10'    on EEndOfStream do'#10'      ;'#10'  end;'#10)))));
  Assert.AreEqual(1, Integer(Length(LoopFindings(Lesen('  try'#10'    Zeile := '''';'#10'  except'#10 +
    '    while True do'#10'      Verarbeiten(Leser.ReadLine);'#10'  end;'#10)))));
end;

procedure TInfiniteLoopTests.InnerBreakDoesNotCount;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := LoopFindings(Lesen('  while True do'#10'  begin'#10'    for Zeile in Leser.Zeilen do'#10 +
    '      if Zeile = '''' then'#10'        Break;'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), 'Break der inneren Schleife');
  mFound := LoopFindings(Lesen('  while True do'#10'  begin'#10'    TThread.Queue(nil,'#10 +
    '      procedure'#10'      begin'#10'        Exit;'#10'      end);'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)), 'Exit der anonymen Methode');
end;

procedure TInfiniteLoopTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Lesen('  while True do'#10'    Zeile := Leser.ReadLine;'#10);
  Assert.AreEqual(1, Integer(Length(LoopFindings(mSource, '', 'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(LoopFindings(mSource, '{"rules": {"infinite-loop": "off"}}', 'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(LoopFindings(mSource, '{"rules": {"group:find-bugs": "off"}}',
    'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(LoopFindings(mSource, '{"rules": {"infinite-loop": {"exclude": ["Source/*.pas"]}}}',
    'Source/Daten.pas'))));
end;

{ TLoopConditionUnchangedTests }

function UnchangedFindings(const ASource: string; const AConfig: string; const APath: string):
  TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TLoopConditionUnchangedRule.Create, ASource, AConfig, APath);
end;

function UnchangedFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := UnchangedFindings(ASource, '', '');
end;

function UnchangedFindings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := UnchangedFindings(ASource, AConfig, '');
end;

function Schleife(const AStatements: string): string;
begin
  Result := 'unit Daten;'#10'interface'#10'type'#10'  TPruefer = class'#10'    FFertig: Boolean;'#10 +
    '    procedure Pruefen(Liste: TStringList; var Fertig: Boolean);'#10'  end;'#10'implementation'#10 +
    'procedure TPruefer.Pruefen(Liste: TStringList; var Fertig: Boolean);'#10'var'#10'  I: Integer;'#10 +
    '  Werte: TArray<Integer>;'#10'begin'#10 + AStatements + 'end;'#10'end.';
end;

{ TLoopConditionUnchangedTests }

procedure TLoopConditionUnchangedTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := UnchangedFindings(Schleife('  I := 0;'#10'  while I < Liste.Count do'#10'  begin'#10 +
    '    Pruefe(Liste[I]);'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cLoopConditionUnchangedRuleId, mFound[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFound[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFound[0].Confidence));
  Assert.AreEqual('I und Liste werden im Rumpf nie verändert; die Schleife endet nicht.', mFound[0].Message);
  Assert.AreEqual(14, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(8, mFound[0].Range.StartPos.Character);
end;

procedure TLoopConditionUnchangedTests.SingleVariableAndRepeat;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := UnchangedFindings(Schleife('  repeat'#10'    Pruefe(Liste[0]);'#10'  until I > 10;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('I wird im Rumpf nie verändert; die Schleife endet nicht.', mFound[0].Message);
  Assert.AreEqual(15, mFound[0].Range.StartPos.Line);
end;

procedure TLoopConditionUnchangedTests.ChangesAreSilent;
const
  cBodies: array[0..7] of string = ('Inc(I);', 'I := I + 1;', 'Lesen(I);', 'Liste.Delete(0);',
    'Pruefe(Liste.Count);', 'for I := 0 to 3 do Pruefe(I);', 'Werte[0] := 0;', 'Dec(Werte[0]);');
var
  mBody: string;
begin
  for mBody in cBodies do
  begin
    Assert.AreEqual(0, Integer(Length(UnchangedFindings(Schleife('  while (I < Liste.Count) and (Werte[0] > 0) do'#10 +
      '    ' + mBody + #10)))), mBody);
  end;
end;

procedure TLoopConditionUnchangedTests.UnknownConditionsAreSilent;
const
  cLoops: array[0..9] of string = (
    '  while I < Anzahl(Liste) do'#10'    Pruefe(Liste[I]);'#10,
    '  while not FFertig do'#10'    Pruefe(Liste[I]);'#10,
    '  while not Fertig do'#10'    Pruefe(Liste[I]);'#10,
    '  while I < 10 do'#10'    if Liste[I] = '''' then'#10'      Break;'#10,
    '  while I < 10 do'#10'    Sleep(10);'#10,
    '  while I < 10 do'#10'    TThread.Queue(nil, procedure begin Inc(I); end);'#10,
    '  while Liste.Count > 0 do'#10'    Pruefe(Liste[0]);'#10,
    '  while I < 10 do'#10'    with Liste do'#10'      Pruefe(Text);'#10,
    '  while not Terminated do'#10'    Pruefe(Liste[0]);'#10,
    '  while True do'#10'    Pruefe(Liste[0]);'#10);
var
  mLoop: string;
begin
  for mLoop in cLoops do
  begin
    Assert.AreEqual(0, Integer(Length(UnchangedFindings(Schleife(mLoop)))), mLoop);
  end;
  // Lokale Routine kann I ändern.
  Assert.AreEqual(0, Integer(Length(UnchangedFindings(Schleife('  while I < 10 do'#10'    Weiter;'#10).Replace(
    '  Werte: TArray<Integer>;'#10, '  Werte: TArray<Integer>;'#10'  procedure Weiter;'#10'  begin'#10'    Inc(I);'#10 +
    '  end;'#10)))));
end;

procedure TLoopConditionUnchangedTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Schleife('  while I < Liste.Count do'#10'    Pruefe(Liste[I]);'#10);
  Assert.AreEqual(1, Integer(Length(UnchangedFindings(mSource, '', 'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(UnchangedFindings(mSource, '{"rules": {"loop-condition-unchanged": "off"}}',
    'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(UnchangedFindings(mSource, '{"rules": {"group:find-bugs": "off"}}',
    'Source/Daten.pas'))));
  Assert.AreEqual(0, Integer(Length(UnchangedFindings(mSource,
    '{"rules": {"loop-condition-unchanged": {"exclude": ["Source/*.pas"]}}}', 'Source/Daten.pas'))));
end;

{ TRedundantJumpTests }

/// <summary>Das Beispiel aus #1141: TImport.Schreiben mit ABody als Rumpf.</summary>
function Schreiben(const ABody: string): string;
begin
  Result := 'unit Import;'#10'interface'#10'type'#10'  TImport = class'#10'  private'#10'    FLaenge: Integer;'#10 +
    '    FListe: TArray<Integer>;'#10'    procedure Schreiben;'#10'  end;'#10'implementation'#10 +
    'procedure TImport.Schreiben;'#10'var'#10'  mWert: Integer;'#10'begin'#10 + ABody + 'end;'#10'end.';
end;

function JumpFindings(const ASource: string; const AConfig: string; const APath: string):
  TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TRedundantJumpRule.Create, ASource, AConfig, APath);
end;

function JumpFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := JumpFindings(ASource, '', '');
end;

function JumpFindings(const ASource: string; const AConfig: string): TArray<TRuleFinding>; overload;
begin
  Result := JumpFindings(ASource, AConfig, '');
end;

{ TRedundantJumpTests }

procedure TRedundantJumpTests.IssueExampleWithFix;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Schreiben('  Inc(FLaenge);'#10'  Exit;'#10);
  mFound := JumpFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Exit am Ende der Routine ist überflüssig.', mFound[0].Message);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFound[0].Severity));
  Assert.AreEqual(Ord(TRuleConfidence.High), Ord(mFound[0].Confidence));
  Assert.AreEqual(15, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.AreEqual('Anweisung entfernen', mFound[0].Fixes[0].Title);
  Assert.AreEqual(Schreiben('  Inc(FLaenge);'#10), TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
  // Auch am Ende einer anonymen Methode und einer lokalen Routine.
  Assert.AreEqual(2, Integer(Length(JumpFindings(Schreiben('  TThread.Queue(nil,'#10'    procedure'#10 +
    '    begin'#10'      Inc(FLaenge);'#10'      Exit;'#10'    end);'#10'  exit;'#10)))));
end;

procedure TRedundantJumpTests.ContinueAtEndOfLoop;
var
  mSource: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Schreiben('  for mWert in FListe do'#10'  begin'#10'    Inc(FLaenge, mWert);'#10'    Continue;'#10 +
    '  end;'#10);
  mFound := JumpFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('Continue am Ende des Schleifenrumpfs ist überflüssig.', mFound[0].Message);
  Assert.AreEqual(Schreiben('  for mWert in FListe do'#10'  begin'#10'    Inc(FLaenge, mWert);'#10'  end;'#10),
    TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits));
  // Im letzten Zweig eines if am Rumpfende: in begin … end mit Korrektur, als bloßer Zweig ohne.
  mFound := JumpFindings(Schreiben('  while FLaenge > 0 do'#10'  begin'#10'    Dec(FLaenge);'#10 +
    '    if FLaenge = 5 then'#10'    begin'#10'      Inc(FLaenge, 0);'#10'      Continue;'#10'    end;'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  mFound := JumpFindings(Schreiben('  while FLaenge > 0 do'#10'    if FLaenge = 5 then'#10'      Dec(FLaenge, 2)'#10 +
    '    else if FLaenge = 4 then'#10'      Dec(FLaenge)'#10'    else'#10'      Continue;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
  // repeat und for … to.
  Assert.AreEqual(1, Integer(Length(JumpFindings(Schreiben('  repeat'#10'    Dec(FLaenge);'#10'    Continue;'#10 +
    '  until FLaenge = 0;'#10)))));
  Assert.AreEqual(1, Integer(Length(JumpFindings(Schreiben('  for mWert := 1 to 3 do'#10'    if mWert > 1 then'#10 +
    '      Continue;'#10)))));
end;

procedure TRedundantJumpTests.SilentCases;
const
  cBodies: array[0..10] of string = (
    // Exit mit Wert, Exit in einem inneren Block, nicht am Ende.
    '  Exit(FLaenge);'#10,
    '  if FLaenge > 0 then'#10'    Exit;'#10,
    '  Exit;'#10'  Inc(FLaenge);'#10,
    // try … finally und try … except: Der Sprung löst den finally-Teil bewusst aus.
    '  try'#10'    Inc(FLaenge);'#10'    Exit;'#10'  finally'#10'    Dec(FLaenge);'#10'  end;'#10,
    '  for mWert in FListe do'#10'    try'#10'      Inc(FLaenge);'#10'      Continue;'#10'    except'#10 +
      '      Dec(FLaenge);'#10'    end;'#10,
    // Continue nicht am Ende, in case, mit Qualifizierer bzw. als eigene Methode.
    '  for mWert in FListe do'#10'  begin'#10'    if mWert = 0 then'#10'      Continue;'#10 +
      '    Inc(FLaenge);'#10'  end;'#10,
    '  for mWert in FListe do'#10'    case mWert of'#10'      0: Continue;'#10'    end;'#10,
    '  for mWert in FListe do'#10'    System.Continue;'#10,
    // then-Zweig mit folgendem else: Wächter einer else-if-Kette.
    '  for mWert in FListe do'#10'    if mWert = 0 then'#10'      Continue'#10'    else if mWert = 1 then'#10 +
      '      Inc(FLaenge)'#10'    else'#10'      Dec(FLaenge);'#10,
    // Bedingte Direktiven im Rumpf.
    '  Inc(FLaenge);'#10'  {$IFDEF DEBUG}'#10'  Exit;'#10'  {$ENDIF}'#10,
    '  for mWert in FListe do'#10'  begin'#10'    Inc(FLaenge);'#10'    {$IFDEF X} Continue; {$ENDIF}'#10'  end;'#10);
var
  mBody: string;
begin
  for mBody in cBodies do
  begin
    Assert.AreEqual(0, Integer(Length(JumpFindings(Schreiben(mBody)))), mBody);
  end;
  // Mit Marke: Ziel eines goto.
  Assert.AreEqual(0, Integer(Length(JumpFindings(Schreiben('  goto Ende;'#10'  Inc(FLaenge);'#10'Ende:'#10 +
    '  Exit;'#10).Replace('var'#10, 'label'#10'  Ende;'#10'var'#10)))));
end;

procedure TRedundantJumpTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Schreiben('  Inc(FLaenge);'#10'  Exit;'#10);
  Assert.AreEqual(1, Integer(Length(JumpFindings(mSource, '', 'Source/Import.pas'))));
  Assert.AreEqual(0, Integer(Length(JumpFindings(mSource, '{"rules": {"redundant-jump": "off"}}',
    'Source/Import.pas'))));
  Assert.AreEqual(0, Integer(Length(JumpFindings(mSource, '{"rules": {"group:style": "off"}}',
    'Source/Import.pas'))));
  Assert.AreEqual(0, Integer(Length(JumpFindings(mSource,
    '{"rules": {"redundant-jump": {"exclude": ["Source/*.pas"]}}}', 'Source/Import.pas'))));
end;

{ TLoopRunsAtMostOnceTests }

function OnceFindings(const ASource, AConfig, APath: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TLoopRunsAtMostOnceRule.Create, ASource, AConfig, APath);
end;

function OnceFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := OnceFindings(ASource, '', '');
end;

/// <summary>Methode TSuche.Finden mit den Anweisungen AStatements.</summary>
function Suche(const AStatements: string): string;
begin
  Result := 'unit Suche;'#10'interface'#10'type'#10'  TKunde = class'#10'    Id: Integer;'#10'  end;'#10 +
    '  TSuche = class'#10'    FKunden: TArray<TKunde>;'#10'    function Finden(AId: Integer): TKunde;'#10 +
    '  end;'#10'implementation'#10'procedure Fehler;'#10'begin'#10'  raise Exception.Create(''x'');'#10'end;'#10 +
    'function TSuche.Finden(AId: Integer): TKunde;'#10'var'#10'  mKunde: TKunde;'#10'  I: Integer;'#10 +
    'begin'#10'  Result := nil;'#10 + AStatements + 'end;'#10'end.';
end;

{ TLoopRunsAtMostOnceTests }

procedure TLoopRunsAtMostOnceTests.IssueExample;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := OnceFindings(Suche('  for mKunde in FKunden do'#10'  begin'#10'    if mKunde.Id = AId then'#10 +
    '      Result := mKunde;'#10'    Exit;'#10'  end;'#10));
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(cLoopRunsAtMostOnceRuleId, mFound[0].RuleId);
  Assert.AreEqual('Jeder Durchlauf endet mit Exit: Die Schleife prüft nur das erste Element von FKunden. ' +
    'Gehört Exit in den if-Zweig?', mFound[0].Message);
  Assert.AreEqual(21, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFound[0].Range.StartPos.Character);
  Assert.AreEqual(5, mFound[0].Range.EndPos.Character);
  Assert.AreEqual(0, Integer(Length(mFound[0].Fixes)));
end;

procedure TLoopRunsAtMostOnceTests.LoopKindsAndJumps;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := OnceFindings(Suche('  for I := 0 to 9 do'#10'  begin'#10'    Inc(AId);'#10'    Break;'#10'  end;'#10 +
    '  while AId > 0 do'#10'    raise Exception.Create(''x'');'#10 +
    '  repeat'#10'    Dec(AId);'#10'    Fehler;'#10'  until AId = 0;'#10 +
    '  while AId > 0 do'#10'    Halt;'#10));
  Assert.AreEqual(4, Integer(Length(mFound)));
  Assert.AreEqual('Jeder Durchlauf endet mit Break: Die Schleife läuft höchstens einmal.', mFound[0].Message);
  Assert.AreEqual('Jeder Durchlauf endet mit raise: Die Schleife läuft höchstens einmal.', mFound[1].Message);
  Assert.AreEqual('Jeder Durchlauf endet mit Fehler: Die Schleife läuft genau einmal.', mFound[2].Message);
  Assert.AreEqual('Jeder Durchlauf endet mit Halt: Die Schleife läuft höchstens einmal.', mFound[3].Message);
end;

procedure TLoopRunsAtMostOnceTests.AllPathsLeave;
var
  mFound: TArray<TRuleFinding>;
begin
  // if mit else, case mit else, try … finally, try … except mit Sprung im Behandler.
  mFound := OnceFindings(Suche('  for mKunde in FKunden do'#10'    if mKunde.Id = AId then'#10 +
    '      Exit(mKunde)'#10'    else'#10'      Break;'#10 +
    '  for I := 0 to 9 do'#10'    case I of'#10'      0: Exit;'#10'    else'#10'      Exit;'#10'    end;'#10 +
    '  for I := 0 to 9 do'#10'    try'#10'      Inc(AId);'#10'    finally'#10'      Exit;'#10'    end;'#10 +
    '  for I := 0 to 9 do'#10'    try'#10'      Exit;'#10'    except'#10'      Exit;'#10'    end;'#10));
  Assert.AreEqual(4, Integer(Length(mFound)));
  Assert.AreEqual('Jeder Durchlauf endet mit einem Sprung: Die Schleife prüft nur das erste Element von ' +
    'FKunden.', mFound[0].Message);
  Assert.AreEqual('Jeder Durchlauf endet mit Exit: Die Schleife läuft höchstens einmal.', mFound[1].Message);
end;

procedure TLoopRunsAtMostOnceTests.RaisingMethodOfOtherObjectIsSilent;
const
  cUnit = 'unit Pfade;'#10'interface'#10'type'#10'  TPfad = class'#10'    procedure Assign(A: TPfad);'#10 +
    '    procedure Pruefen(A: TPfad);'#10'  end;'#10'  TZiel = class'#10'    procedure Write(A: Integer);'#10 +
    '    procedure Kopieren(AQuelle: TPfad);'#10'  end;'#10'  TListe = class'#10'    procedure Assign(A: TListe);'#10 +
    '  end;'#10'implementation'#10'procedure TPfad.Assign(A: TPfad);'#10'begin'#10 +
    '  raise Exception.Create(''offen'');'#10'end;'#10'procedure TPfad.Pruefen(A: TPfad);'#10'var'#10 +
    '  I: Integer;'#10'begin'#10'  for I := 0 to 9 do'#10'    Assign(A);'#10'end;'#10 +
    'procedure TListe.Assign(A: TListe);'#10'begin'#10'end;'#10'procedure TZiel.Write(A: Integer);'#10'begin'#10 +
    '  raise Exception.Create(''offen'');'#10'end;'#10'procedure TZiel.Kopieren(AQuelle: TPfad);'#10'var'#10 +
    '  I: Integer;'#10'  mStrom: TZiel;'#10'begin'#10'  mStrom := nil;'#10'  for I := 0 to 9 do'#10 +
    '    mStrom.Write(I);'#10'  for I := 0 to 9 do'#10'    Self.Write(I);'#10'end;'#10'end.';
var
  mFound: TArray<TRuleFinding>;
begin
  // TPfad.Assign löst immer aus, TListe.Assign nicht: Assign ist kein Sprung. Write gibt es nur als immer
  // auslösende Methode; mStrom.Write gehört einem anderen Objekt, Self.Write bleibt ein Treffer.
  mFound := OnceFindings(cUnit);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(41, mFound[0].Range.StartPos.Line);
end;

procedure TLoopRunsAtMostOnceTests.SomePathContinuesIsSilent;
begin
  // if ohne else, Sprung nur in einem Zweig, Continue, Break nur in innerer Schleife, Exit in anonymer Methode,
  // Behandler ohne Sprung, case ohne else, goto.
  TRuleAssert.Silent(TLoopRunsAtMostOnceRule.Create, Suche(
    '  for mKunde in FKunden do'#10'    if mKunde.Id = AId then'#10'      Exit(mKunde);'#10 +
    '  for mKunde in FKunden do'#10'    if mKunde.Id = AId then'#10'      Exit(mKunde)'#10'    else'#10 +
    '      Inc(I);'#10 +
    '  for I := 0 to 9 do'#10'  begin'#10'    if I = AId then'#10'      Continue;'#10'    Exit;'#10'  end;'#10 +
    '  for I := 0 to 9 do'#10'    while AId > 0 do'#10'    begin'#10'      Dec(AId);'#10'      if AId = 3 then'#10 +
    '        Break;'#10'    end;'#10 +
    '  for I := 0 to 9 do'#10'    TThread.Queue(nil, procedure begin Exit; end);'#10 +
    '  for I := 0 to 9 do'#10'    try'#10'      Exit;'#10'    except'#10'      Inc(AId);'#10'    end;'#10 +
    '  for I := 0 to 9 do'#10'    case I of'#10'      0: Exit;'#10'    end;'#10 +
    '  for I := 0 to 9 do'#10'  begin'#10'    TMonitor.Enter(Self);'#10'    try'#10'      Inc(AId);'#10 +
    '    finally'#10'      TMonitor.Exit(Self);'#10'    end;'#10'  end;'#10));
end;

procedure TLoopRunsAtMostOnceTests.ConditionalDirectivesAreSilent;
begin
  TRuleAssert.Silent(TLoopRunsAtMostOnceRule.Create, Suche('  for mKunde in FKunden do'#10'  begin'#10 +
    '    {$IFDEF ERSTER}'#10'    Exit(mKunde);'#10'    {$ELSE}'#10'    Inc(AId);'#10'    {$ENDIF}'#10'  end;'#10));
end;

procedure TLoopRunsAtMostOnceTests.AllowFirstElementOption;
var
  mSource: string;
begin
  mSource := Suche('  for mKunde in FKunden do'#10'  begin'#10'    Result := mKunde;'#10'    Exit;'#10'  end;'#10 +
    '  for mKunde in FKunden do'#10'    Exit(mKunde);'#10 +
    '  for mKunde in FKunden do'#10'  begin'#10'    if mKunde.Id = AId then'#10'      Result := mKunde;'#10 +
    '    Exit;'#10'  end;'#10'  for I := 0 to 9 do'#10'    Exit;'#10 +
    '  for mKunde in FKunden do'#10'  begin'#10'    if AId > 0 then'#10'      Exit(mKunde);'#10'    Exit(nil);'#10 +
    '  end;'#10);
  Assert.AreEqual(5, Integer(Length(OnceFindings(mSource, '', 'Suche.pas'))));
  // Frei sind die for-in, deren Bedingungen mKunde nicht lesen; mit "if mKunde.Id = AId" bzw. bei for bleibt
  // die Meldung.
  Assert.AreEqual(2, Integer(Length(OnceFindings(mSource,
    '{"rules": {"loop-runs-at-most-once": {"allowFirstElement": true}}}', 'Suche.pas'))));
end;

procedure TLoopRunsAtMostOnceTests.RaisingRoutinesNeedClearTarget;
const
  cHead = 'unit Strom;'#10'interface'#10'uses Classes;'#10'type'#10'  TNurLesen = class'#10 +
    '    procedure Write(N: Integer);'#10'    procedure Pruefe;'#10'  end;'#10'  TZiel = class'#10 +
    '    procedure Pruefe;'#10'    procedure Lauf(AStrom: TStream; N: Integer);'#10'  end;'#10'implementation'#10 +
    'procedure TNurLesen.Write(N: Integer);'#10'begin'#10'  raise Exception.Create(''nur lesen'');'#10'end;'#10 +
    'procedure TNurLesen.Pruefe;'#10'begin'#10'  raise Exception.Create(''nein'');'#10'end;'#10 +
    'procedure TZiel.Pruefe;'#10'begin'#10'end;'#10 +
    'procedure Warte(N: Integer);'#10'begin'#10'  repeat'#10'    if N > 0 then'#10'      Exit;'#10 +
    '    Dec(N);'#10'  until N < -10;'#10'  raise Exception.Create(''Zeit'');'#10'end;'#10 +
    'procedure TZiel.Lauf(AStrom: TStream; N: Integer);'#10'begin'#10;
begin
  // Write auf einem TStream ist nicht die gleichnamige, immer auslösende Methode der Datei (cryptolib4pascal).
  TRuleAssert.Silent(TLoopRunsAtMostOnceRule.Create, cHead + '  while N > 0 do'#10'  begin'#10 +
    '    AStrom.Write(N, 1);'#10'    Dec(N);'#10'  end;'#10'end;'#10'end.');
  // Pruefe gibt es auslösend (TNurLesen) und still (TZiel): unklar, welche gemeint ist.
  TRuleAssert.Silent(TLoopRunsAtMostOnceRule.Create, cHead + '  while N > 0 do'#10'  begin'#10 +
    '    Pruefe;'#10'    Dec(N);'#10'  end;'#10'end;'#10'end.');
  // Warte kehrt über Exit normal zurück, obwohl der Rumpf mit raise endet (PascalCoin-Tests: Settle).
  TRuleAssert.Silent(TLoopRunsAtMostOnceRule.Create, cHead + '  while N > 0 do'#10'  begin'#10 +
    '    Warte(N);'#10'    Dec(N);'#10'  end;'#10'end;'#10'end.');
  // Self.Write und TNurLesen.Write meinen die Methode der Datei.
  TRuleAssert.Reports(TLoopRunsAtMostOnceRule.Create, cHead.Replace('procedure TZiel.Lauf',
    'procedure TNurLesen.Lauf') + '  while N > 0 do'#10'  begin'#10'    Self.Write(N);'#10'    Dec(N);'#10 +
    '  end;'#10'end;'#10'end.');
end;

procedure TLoopRunsAtMostOnceTests.OffAndExclude;
var
  mSource: string;
begin
  mSource := Suche('  for I := 0 to 9 do'#10'    Exit;'#10);
  Assert.AreEqual(1, Integer(Length(OnceFindings(mSource, '', 'Source/Suche.pas'))));
  Assert.AreEqual(0, Integer(Length(OnceFindings(mSource, '{"rules": {"loop-runs-at-most-once": "off"}}',
    'Source/Suche.pas'))));
  Assert.AreEqual(0, Integer(Length(OnceFindings(mSource, '{"rules": {"group:find-bugs": "off"}}',
    'Source/Suche.pas'))));
  Assert.AreEqual(0, Integer(Length(OnceFindings(mSource,
    '{"rules": {"loop-runs-at-most-once": {"exclude": ["Source/*.pas"]}}}', 'Source/Suche.pas'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TConstantConditionTests);
  TDUnitX.RegisterTestFixture(TInfiniteLoopTests);
  TDUnitX.RegisterTestFixture(TLoopConditionUnchangedTests);
  TDUnitX.RegisterTestFixture(TRedundantJumpTests);
  TDUnitX.RegisterTestFixture(TLoopRunsAtMostOnceTests);

end.
