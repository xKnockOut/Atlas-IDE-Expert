unit Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown.Tests;

// Tests für „Bedingung beim Halt zerlegen“ (#3927) ohne IDE: Antwort lesen, Reihenfolge der Auswertung, Kurzschluss,
// Aufrufe nur nach „auswerten“, Zusätze, Kopfzeile, Grenze der Zeilen, nicht verfügbare Werte.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConditionBreakdownTests = class
  private
    FBreakdown: TAtlasConditionBreakdown;
    FTexts: TAtlasConditionTexts;
    procedure Load(const AJson: string);
    /// <summary>Wertet alles Ausstehende mit AValues („Ausdruck=Wert“, mit „;“ getrennt, „!“ = gescheitert) aus.
    /// Rückgabe: die Ausdrücke in Reihenfolge, mit „!“ hinter Auswertungen mit Nebenwirkung.</summary>
    function EvaluateAll(const AValues: string): string;
    /// <summary>Kopfzeile: Text, Zusatz und anklickbarer Text, mit „|“ getrennt.</summary>
    function Head: string;
    /// <summary>Zeile AIndex: Astzeichen und Text, Ergebnis, Zusatz und anklickbarer Text, mit „|“ getrennt.
    /// </summary>
    function Row(AIndex: Integer): string;
    /// <summary>Alle Zeilen untereinander.</summary>
    function Rows: string;
    /// <summary>Anzahl der Zeilen.</summary>
    function RowCount: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsAnswer;
    [Test]
    procedure MissingSafeIsUnsafe;
    [Test]
    procedure UnusableAnswersAreRejected;
    [Test]
    procedure BrokenParentsAreRejected;
    [Test]
    procedure ArgumentsAsJson;
    [Test]
    procedure AcceptanceShortCircuit;
    [Test]
    procedure RowsBeforeEvaluation;
    [Test]
    procedure TrueInOrSkipsTheRest;
    [Test]
    procedure ChildrenOfSkippedPartHaveNoRow;
    [Test]
    procedure FullEvalSkipsNothing;
    [Test]
    procedure CallIsNeverEvaluatedByItself;
    [Test]
    procedure AllowEvaluatesOnlyThisPart;
    [Test]
    procedure AllowIgnoresSafeAndJoinedParts;
    [Test]
    procedure AllowOfNotEvaluatesItsValue;
    [Test]
    procedure UnsafeCompareKeepsItsSides;
    [Test]
    procedure FailedPartIsUnavailable;
    [Test]
    procedure KnownErrorTextIsNoValue;
    [Test]
    procedure QuotedTextIsNoErrorText;
    [Test]
    procedure SingleCompareHasOnlyHead;
    [Test]
    procedure SingleUnsafeCompareOffersEvaluate;
    [Test]
    procedure SingleUnavailableCompare;
    [Test]
    procedure SingleNotHasOnlyHead;
    [Test]
    procedure SimpleValueShowsNothing;
    [Test]
    procedure CaseShowsSelector;
    [Test]
    procedure CaseWithCallOffersEvaluate;
    [Test]
    procedure CaseOfConstantShowsNothing;
    [Test]
    procedure TypeOfIsHasNoValue;
    [Test]
    procedure LongValuesAreShortened;
    [Test]
    procedure LimitHidesRowsUntilShowAll;
    [Test]
    procedure HiddenPartsAreNotEvaluated;
    [Test]
    procedure LimitNeverHidesASingleRow;
    [Test]
    procedure MoreRowKeepsTheBranch;
    [Test]
    procedure CoversLinesOfTheCondition;
    [Test]
    procedure ClearForgetsEverything;
    [Test]
    procedure StaleReferenceIsIgnored;
    [Test]
    procedure RowKeepsTheWholeExpression;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  cFile = 'C:\Src\Lager.pas';
  // if (mItem.Visible and (mItem.Count > 0))
  //   or not FFiltered then
  cAcceptance =
    '{"format":1,"condition":{"kind":"if","line":22,"endLine":23,"character":7,"fullEval":false,"parts":[' +
    '{"kind":"or","operator":"or","text":"(mItem.Visible and (mItem.Count > 0)) or not FFiltered",' +
      '"expression":"(mItem.Visible and (mItem.Count > 0)) or not FFiltered","parent":-1,"line":22,"character":7,' +
      '"safe":true,"reason":"","constant":false},' +
    '{"kind":"and","operator":"and","text":"mItem.Visible and (mItem.Count > 0)",' +
      '"expression":"mItem.Visible and (mItem.Count > 0)","parent":0,"safe":true},' +
    '{"kind":"value","text":"mItem.Visible","expression":"mItem.Visible","parent":1,"safe":true},' +
    '{"kind":"compare","operator":">","text":"mItem.Count > 0","expression":"mItem.Count > 0","parent":1,' +
      '"safe":true},' +
    '{"kind":"value","text":"mItem.Count","expression":"mItem.Count","parent":3,"safe":true},' +
    '{"kind":"value","text":"0","expression":"0","parent":3,"safe":true,"constant":true},' +
    '{"kind":"not","operator":"not","text":"not FFiltered","expression":"not FFiltered","parent":0,"safe":true},' +
    '{"kind":"value","text":"FFiltered","expression":"FFiltered","parent":6,"safe":true}]}}';

/// <summary>Teil der Antwort: ASafe und AConstant als „s“ und „c“ in AFlags.</summary>
function Part(const AKind, AOperator, AText: string; AParent: Integer; const AFlags: string): string;
begin
  Result := Format('{"kind":"%s","operator":"%s","text":"%s","expression":"%s","parent":%d,"safe":%s,"constant":%s}',
    [AKind, AOperator, AText, AText, AParent, IfThen(Pos('s', AFlags) > 0, 'true', 'false'),
    IfThen(Pos('c', AFlags) > 0, 'true', 'false')]);
end;

/// <summary>Antwort des Servers für AKind in den Zeilen 4 bis 6 mit AParts.</summary>
function Answer(const AKind: string; const AParts: TArray<string>): string;
begin
  Result := '{"format":1,"condition":{"kind":"' + AKind + '","line":4,"endLine":6,"character":3,"fullEval":false,' +
    '"parts":[' + string.Join(',', AParts) + ']}}';
end;

/// <summary>Verknüpfung mit AOperator über ACount Werte A1, A2 …</summary>
function Chain(const AOperator: string; ACount: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, ACount + 1);
  Result[0] := Part(AOperator, AOperator, 'Alles', -1, 's');
  for mIndex := 1 to ACount do
  begin
    Result[mIndex] := Part('value', '', 'A' + IntToStr(mIndex), 0, 's');
  end;
end;

{ TAtlasConditionBreakdownTests }

procedure TAtlasConditionBreakdownTests.Setup;
begin
  FBreakdown := TAtlasConditionBreakdown.Create;
  FTexts.ResultCaption := 'Ergebnis: %s';
  FTexts.SelectorCaption := 'Auswahl: %s';
  FTexts.Open := 'offen';
  FTexts.NotNeeded := 'nicht nötig';
  FTexts.NotEvaluated := 'Aufruf, nicht ausgewertet';
  FTexts.Evaluate := 'auswerten';
  FTexts.Unavailable := 'nicht verfügbar';
  FTexts.More := '%d weitere Teile zeigen';
end;

procedure TAtlasConditionBreakdownTests.TearDown;
begin
  FreeAndNil(FBreakdown);
  FTexts := Default(TAtlasConditionTexts);
end;

procedure TAtlasConditionBreakdownTests.Load(const AJson: string);
var
  mCondition: TAtlasCondition;
begin
  Assert.IsTrue(TAtlasConditionBreakdown.ReadAnswer(AJson, mCondition), 'Antwort lesbar');
  FBreakdown.Start(cFile, mCondition, nil);
end;

function TAtlasConditionBreakdownTests.EvaluateAll(const AValues: string): string;
var
  mRef: TAtlasConditionRef;
  mPair, mValue: string;
  mCount: Integer;
begin
  Result := '';
  mCount := 0;
  while FBreakdown.NextPending(mRef) do
  begin
    Inc(mCount);
    Assert.IsTrue(mCount < 100, 'NextPending kommt nicht voran: ' + mRef.Expression);
    Result := Result + IfThen(Result <> '', ';') + mRef.Expression + IfThen(mRef.SideEffects, '!');
    mValue := '!';
    for mPair in AValues.Split([';']) do
    begin
      if mPair.StartsWith(mRef.Expression + '=') then
      begin
        mValue := mPair.Substring(Length(mRef.Expression) + 1);
      end;
    end;
    FBreakdown.Put(mRef, mValue, mValue <> '!');
  end;
end;

function TAtlasConditionBreakdownTests.Head: string;
var
  mHead: TAtlasConditionRow;
begin
  mHead := FBreakdown.Tree(FTexts).Head;
  Result := mHead.Text + '|' + mHead.Extra + '|' + mHead.Link;
end;

function TAtlasConditionBreakdownTests.Row(AIndex: Integer): string;
var
  mRow: TAtlasConditionRow;
begin
  mRow := FBreakdown.Tree(FTexts).Rows[AIndex];
  Result := mRow.Branch + mRow.Text + '|' + mRow.Outcome + '|' + mRow.Extra + '|' + mRow.Link;
end;

function TAtlasConditionBreakdownTests.Rows: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to RowCount - 1 do
  begin
    Result := Result + IfThen(mIndex > 0, #10) + Row(mIndex);
  end;
end;

function TAtlasConditionBreakdownTests.RowCount: Integer;
begin
  Result := Length(FBreakdown.Tree(FTexts).Rows);
end;

procedure TAtlasConditionBreakdownTests.ReadsAnswer;
var
  mCondition: TAtlasCondition;
begin
  Assert.IsTrue(TAtlasConditionBreakdown.ReadAnswer(cAcceptance, mCondition));
  Assert.AreEqual('if', mCondition.Kind);
  Assert.AreEqual(22, mCondition.Line);
  Assert.AreEqual(23, mCondition.EndLine);
  Assert.AreEqual(7, mCondition.Character);
  Assert.IsFalse(mCondition.FullEval);
  Assert.AreEqual(8, Integer(Length(mCondition.Parts)));
  Assert.AreEqual('compare', mCondition.Parts[3].Kind);
  Assert.AreEqual('>', mCondition.Parts[3].Operator_);
  Assert.AreEqual('mItem.Count > 0', mCondition.Parts[3].Text);
  Assert.AreEqual('mItem.Count > 0', mCondition.Parts[3].Expression);
  Assert.AreEqual(1, mCondition.Parts[3].Parent);
  Assert.IsTrue(mCondition.Parts[3].Safe);
  Assert.IsTrue(mCondition.Parts[5].Constant);
end;

procedure TAtlasConditionBreakdownTests.MissingSafeIsUnsafe;
var
  mCondition: TAtlasCondition;
begin
  Assert.IsTrue(TAtlasConditionBreakdown.ReadAnswer('{"format":1,"condition":{"kind":"if","line":1,"endLine":1,' +
    '"parts":[{"kind":"value","text":"A","parent":-1}]}}', mCondition));
  Assert.IsFalse(mCondition.Parts[0].Safe);
end;

procedure TAtlasConditionBreakdownTests.UnusableAnswersAreRejected;
var
  mCondition: TAtlasCondition;
begin
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer('', mCondition), 'leer');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer('{"format":1', mCondition), 'kaputt');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer('null', mCondition), 'null');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer('{"format":1}', mCondition), 'keine Bedingung');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer(cAcceptance.Replace('"format":1', '"format":2'), mCondition),
    'anderes Format');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer(Answer('if', nil), mCondition), 'keine Teile');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer(
    '{"format":1,"condition":{"kind":"if","parts":[{"kind":"value","text":"A","parent":-1}]}}', mCondition),
    'ohne Zeile');
end;

procedure TAtlasConditionBreakdownTests.BrokenParentsAreRejected;
var
  mCondition: TAtlasCondition;
begin
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer(Answer('if', [Part('and', 'and', 'A', -1, 's'),
    Part('value', '', 'B', 1, 's')]), mCondition), 'eigenes Elternteil');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer(Answer('if', [Part('and', 'and', 'A', 0, 's')]), mCondition),
    'Wurzel mit Elternteil');
  Assert.IsFalse(TAtlasConditionBreakdown.ReadAnswer(Answer('if', [Part('and', 'and', 'A', -1, 's'),
    Part('value', '', 'B', -1, 's')]), mCondition), 'zweite Wurzel');
end;

procedure TAtlasConditionBreakdownTests.ArgumentsAsJson;
begin
  Assert.AreEqual('["file:///c%3A/A.pas",22]', TAtlasConditionBreakdown.Arguments('file:///c%3A/A.pas', 22));
end;

procedure TAtlasConditionBreakdownTests.AcceptanceShortCircuit;
begin
  Load(cAcceptance);
  Assert.IsTrue(FBreakdown.Active);
  Assert.AreEqual('mItem.Visible;mItem.Count > 0;FFiltered;mItem.Count',
    EvaluateAll('mItem.Visible=True;mItem.Count > 0=False;mItem.Count=0;FFiltered=False'));
  Assert.AreEqual('Ergebnis: True||', Head);
  Assert.AreEqual(
    '├ mItem.Visible and (mItem.Count > 0)|False||'#10 +
    '│ ├ mItem.Visible|True||'#10 +
    '│ └ mItem.Count > 0|False|mItem.Count = 0|'#10 +
    '└ not FFiltered|True|FFiltered = False|', Rows);
end;

procedure TAtlasConditionBreakdownTests.RowsBeforeEvaluation;
begin
  Load(cAcceptance);
  Assert.AreEqual('Ergebnis: …||', Head);
  Assert.AreEqual('├ mItem.Visible and (mItem.Count > 0)|||', Row(0));
  Assert.AreEqual('│ ├ mItem.Visible|…||', Row(1));
  Assert.AreEqual<TAtlasConditionRowState>(TAtlasConditionRowState.Pending, FBreakdown.Tree(FTexts).Rows[1].State);
end;

procedure TAtlasConditionBreakdownTests.TrueInOrSkipsTheRest;
begin
  Load(cAcceptance);
  Assert.AreEqual('mItem.Visible;mItem.Count > 0;mItem.Count',
    EvaluateAll('mItem.Visible=True;mItem.Count > 0=True;mItem.Count=2'));
  Assert.AreEqual('Ergebnis: True||', Head);
  Assert.AreEqual('└ not FFiltered||nicht nötig|', Row(3));
  Assert.AreEqual<TAtlasConditionRowState>(TAtlasConditionRowState.NotNeeded, FBreakdown.Tree(FTexts).Rows[3].State);
end;

procedure TAtlasConditionBreakdownTests.ChildrenOfSkippedPartHaveNoRow;
begin
  // A or (B and C) mit A = True.
  Load(Answer('while', [Part('or', 'or', 'A or (B and C)', -1, 's'), Part('value', '', 'A', 0, 's'),
    Part('and', 'and', 'B and C', 0, 's'), Part('value', '', 'B', 2, 's'), Part('value', '', 'C', 2, 's')]));
  Assert.AreEqual(4, RowCount, 'vor der Auswertung');
  Assert.AreEqual('A', EvaluateAll('A=True'));
  Assert.AreEqual('├ A|True||'#10'└ B and C||nicht nötig|', Rows);
end;

procedure TAtlasConditionBreakdownTests.FullEvalSkipsNothing;
begin
  Load(Answer('if', [Part('and', 'and', 'A and B', -1, 's'), Part('value', '', 'A', 0, 's'),
    Part('value', '', 'B', 0, 's')]).Replace('"fullEval":false', '"fullEval":true'));
  Assert.AreEqual('A;B', EvaluateAll('A=False;B=True'));
  Assert.AreEqual('Ergebnis: False||', Head);
  Assert.AreEqual('├ A|False||'#10'└ B|True||', Rows);
end;

procedure TAtlasConditionBreakdownTests.CallIsNeverEvaluatedByItself;
begin
  // Assigned(mUser) and mUser.IsAdmin and (Length(AName) > 3): Der Aufruf bleibt offen, der Rest läuft.
  Load(Answer('if', [Part('and', 'and', 'Alles', -1, ''), Part('value', '', 'Assigned(mUser)', 0, 's'),
    Part('value', '', 'mUser.IsAdmin', 0, ''), Part('compare', '>', 'Length(AName) > 3', 0, 's'),
    Part('value', '', 'Length(AName)', 3, 's'), Part('value', '', '3', 3, 'sc')]));
  Assert.AreEqual('Assigned(mUser);Length(AName) > 3;Length(AName)',
    EvaluateAll('Assigned(mUser)=True;mUser.IsAdmin=True;Length(AName) > 3=True;Length(AName)=5'));
  Assert.AreEqual('Ergebnis: offen||', Head);
  Assert.AreEqual(
    '├ Assigned(mUser)|True||'#10 +
    '├ mUser.IsAdmin||Aufruf, nicht ausgewertet|auswerten'#10 +
    '└ Length(AName) > 3|True|Length(AName) = 5|', Rows);
end;

procedure TAtlasConditionBreakdownTests.AllowEvaluatesOnlyThisPart;
begin
  Load(Answer('if', [Part('and', 'and', 'IstA and IstB', -1, ''), Part('value', '', 'IstA', 0, ''),
    Part('value', '', 'IstB', 0, '')]));
  Assert.AreEqual('', EvaluateAll('IstA=True;IstB=True'), 'ohne Klick');
  FBreakdown.Allow(1);
  Assert.AreEqual('IstA!', EvaluateAll('IstA=True;IstB=True'), 'nach dem Klick');
  Assert.AreEqual('├ IstA|True||'#10'└ IstB||Aufruf, nicht ausgewertet|auswerten', Rows);
  Assert.AreEqual('Ergebnis: offen||', Head);
  FBreakdown.Allow(1);
  Assert.AreEqual('', EvaluateAll('IstA=True'), 'schon ausgewertet');
end;

procedure TAtlasConditionBreakdownTests.AllowIgnoresSafeAndJoinedParts;
var
  mRef: TAtlasConditionRef;
begin
  Load(Answer('if', [Part('and', 'and', 'A and IstB', -1, ''), Part('value', '', 'A', 0, 's'),
    Part('value', '', 'IstB', 0, '')]));
  FBreakdown.Allow(0);
  FBreakdown.Allow(1);
  FBreakdown.Allow(-1);
  FBreakdown.Allow(3);
  Assert.IsTrue(FBreakdown.NextPending(mRef));
  Assert.AreEqual('A', mRef.Expression);
  Assert.IsFalse(mRef.SideEffects, 'sicherer Teil nie mit Nebenwirkung');
  Assert.AreEqual('A', EvaluateAll('A=True;IstB=True'), 'Verknüpfung gibt ihre Aufrufe nicht frei');
end;

procedure TAtlasConditionBreakdownTests.AllowOfNotEvaluatesItsValue;
begin
  Load(Answer('if', [Part('or', 'or', 'A or not IstB', -1, ''), Part('value', '', 'A', 0, 's'),
    Part('not', 'not', 'not IstB', 0, ''), Part('value', '', 'IstB', 2, '')]));
  Assert.AreEqual('A', EvaluateAll('A=False'));
  Assert.AreEqual('└ not IstB||Aufruf, nicht ausgewertet|auswerten', Row(1));
  FBreakdown.Allow(2);
  Assert.AreEqual('IstB!', EvaluateAll('IstB=False'));
  Assert.AreEqual('└ not IstB|True|IstB = False|', Row(1));
  Assert.AreEqual('Ergebnis: True||', Head);
end;

procedure TAtlasConditionBreakdownTests.UnsafeCompareKeepsItsSides;
begin
  // Hole(X) > Y: erst nach dem Klick, dann nur die sichere Seite; der Aufruf läuft nicht noch einmal.
  Load(Answer('if', [Part('and', 'and', 'A and (Hole(X) > Y)', -1, ''), Part('value', '', 'A', 0, 's'),
    Part('compare', '>', 'Hole(X) > Y', 0, ''), Part('value', '', 'Hole(X)', 2, ''),
    Part('value', '', 'Y', 2, 's')]));
  Assert.AreEqual('A', EvaluateAll('A=True;Y=2'));
  Assert.AreEqual('└ Hole(X) > Y||Aufruf, nicht ausgewertet|auswerten', Row(1));
  FBreakdown.Allow(2);
  Assert.AreEqual('Hole(X) > Y!;Y', EvaluateAll('Hole(X) > Y=True;Y=2'));
  Assert.AreEqual('└ Hole(X) > Y|True|Y = 2|', Row(1));
end;

procedure TAtlasConditionBreakdownTests.FailedPartIsUnavailable;
begin
  Load(cAcceptance);
  EvaluateAll('FFiltered=False');
  Assert.AreEqual('Ergebnis: True||', Head);
  Assert.AreEqual(
    '├ mItem.Visible and (mItem.Count > 0)|||'#10 +
    '│ ├ mItem.Visible||nicht verfügbar|'#10 +
    '│ └ mItem.Count > 0||nicht verfügbar|'#10 +
    '└ not FFiltered|True|FFiltered = False|', Rows);
  Load(cAcceptance);
  EvaluateAll('FFiltered=True');
  Assert.AreEqual('Ergebnis: offen||', Head);
end;

procedure TAtlasConditionBreakdownTests.KnownErrorTextIsNoValue;
var
  mCondition: TAtlasCondition;
begin
  // Mancher Debugger meldet den Fehler als Wert.
  Load(cAcceptance);
  EvaluateAll('mItem.Visible=Variable ''mItem'' inaccessible here due to optimization;FFiltered=False');
  Assert.AreEqual('│ ├ mItem.Visible||nicht verfügbar|', Row(1));
  Assert.IsTrue(TAtlasConditionBreakdown.ReadAnswer(cAcceptance, mCondition));
  FBreakdown.Start(cFile, mCondition, ['eigener text*']);
  EvaluateAll('mItem.Visible=Eigener Text des Debuggers;FFiltered=False');
  Assert.AreEqual('│ ├ mItem.Visible||nicht verfügbar|', Row(1), 'eigene Ergänzung');
end;

procedure TAtlasConditionBreakdownTests.QuotedTextIsNoErrorText;
begin
  Load(Answer('if', [Part('compare', '=', 'S = T', -1, 's'), Part('value', '', 'S', 0, 's'),
    Part('value', '', 'T', 0, 's')]));
  EvaluateAll('S = T=False;S=''optimized out'';T=''''');
  Assert.AreEqual('Ergebnis: False|S = ''optimized out'', T = ''''|', Head);
end;

procedure TAtlasConditionBreakdownTests.SingleCompareHasOnlyHead;
begin
  Load(Answer('if', [Part('compare', '>', 'mItem.Count > 0', -1, 's'), Part('value', '', 'mItem.Count', 0, 's'),
    Part('value', '', '0', 0, 'sc')]));
  Assert.IsTrue(FBreakdown.Active);
  Assert.AreEqual('Ergebnis: …||', Head);
  Assert.AreEqual('mItem.Count > 0;mItem.Count', EvaluateAll('mItem.Count > 0=False;mItem.Count=0'));
  Assert.AreEqual('Ergebnis: False|mItem.Count = 0|', Head);
  Assert.AreEqual(0, RowCount);
end;

procedure TAtlasConditionBreakdownTests.SingleUnsafeCompareOffersEvaluate;
begin
  Load(Answer('if', [Part('compare', '>', 'Hole(X) > 0', -1, ''), Part('value', '', 'Hole(X)', 0, ''),
    Part('value', '', '0', 0, 'sc')]));
  Assert.AreEqual('', EvaluateAll('Hole(X) > 0=True'));
  Assert.AreEqual('Ergebnis: offen|Aufruf, nicht ausgewertet|auswerten', Head);
  FBreakdown.Allow(FBreakdown.Tree(FTexts).Head.Part);
  Assert.AreEqual('Hole(X) > 0!', EvaluateAll('Hole(X) > 0=True'));
  Assert.AreEqual('Ergebnis: True||', Head);
end;

procedure TAtlasConditionBreakdownTests.SingleUnavailableCompare;
begin
  Load(Answer('if', [Part('compare', '>', 'A > 0', -1, 's'), Part('value', '', 'A', 0, 's'),
    Part('value', '', '0', 0, 'sc')]));
  EvaluateAll('');
  Assert.AreEqual('Ergebnis: nicht verfügbar||', Head);
end;

procedure TAtlasConditionBreakdownTests.SingleNotHasOnlyHead;
begin
  Load(Answer('until', [Part('not', 'not', 'not mDone', -1, 's'), Part('value', '', 'mDone', 0, 's')]));
  Assert.IsTrue(FBreakdown.Active);
  Assert.AreEqual('mDone', EvaluateAll('mDone=True'));
  Assert.AreEqual('Ergebnis: False|mDone = True|', Head);
  Assert.AreEqual(0, RowCount);
end;

procedure TAtlasConditionBreakdownTests.SimpleValueShowsNothing;
var
  mRef: TAtlasConditionRef;
begin
  Load(Answer('if', [Part('value', '', 'mDone', -1, 's')]));
  Assert.IsFalse(FBreakdown.Active);
  Assert.IsFalse(FBreakdown.NextPending(mRef), 'nichts auszuwerten');
  Assert.IsFalse(FBreakdown.Covers(cFile, 4), 'die Vorhersage bleibt');
end;

procedure TAtlasConditionBreakdownTests.CaseShowsSelector;
begin
  Load(Answer('case', [Part('value', '', 'mKind', -1, 's')]));
  Assert.IsTrue(FBreakdown.Active);
  Assert.AreEqual('mKind', EvaluateAll('mKind=Branch'));
  Assert.AreEqual('Auswahl: Branch||', Head);
  Assert.AreEqual(0, RowCount);
end;

procedure TAtlasConditionBreakdownTests.CaseWithCallOffersEvaluate;
begin
  Load(Answer('case', [Part('value', '', 'Art', -1, '')]));
  Assert.AreEqual('', EvaluateAll('Art=paRabatt'));
  Assert.AreEqual('Auswahl: offen|Aufruf, nicht ausgewertet|auswerten', Head);
  FBreakdown.Allow(0);
  Assert.AreEqual('Art!', EvaluateAll('Art=paRabatt'));
  Assert.AreEqual('Auswahl: paRabatt||', Head);
end;

procedure TAtlasConditionBreakdownTests.CaseOfConstantShowsNothing;
begin
  Load(Answer('case', [Part('value', '', 'cArt', -1, 'sc')]));
  Assert.IsFalse(FBreakdown.Active);
end;

procedure TAtlasConditionBreakdownTests.TypeOfIsHasNoValue;
begin
  Load(Answer('if', [Part('compare', 'is', 'Sender is TButton', -1, 's'), Part('value', '', 'Sender', 0, 's'),
    Part('value', '', 'TButton', 0, 's')]));
  Assert.AreEqual('Sender is TButton;Sender', EvaluateAll('Sender is TButton=True;Sender=$1234;TButton=TButton'));
  Assert.AreEqual('Ergebnis: True|Sender = $1234|', Head);
end;

procedure TAtlasConditionBreakdownTests.LongValuesAreShortened;
var
  mHead: string;
begin
  Load(Answer('if', [Part('compare', '=', 'S = T', -1, 's'), Part('value', '', 'S', 0, 's'),
    Part('value', '', 'T', 0, 'sc')]));
  EvaluateAll('S = T=False;S=''' + StringOfChar('x', 100) + '''');
  mHead := FBreakdown.Tree(FTexts).Head.Extra;
  Assert.AreEqual('S = ''' + StringOfChar('x', TAtlasConditionBreakdown.cMaxValueLength - 2) + '…', mHead);
end;

procedure TAtlasConditionBreakdownTests.LimitHidesRowsUntilShowAll;
var
  mRow: TAtlasConditionRow;
begin
  Load(Answer('if', Chain('and', 15)));
  Assert.AreEqual(13, RowCount, '12 Teile und der Rest');
  mRow := FBreakdown.Tree(FTexts).Rows[12];
  Assert.AreEqual<TAtlasConditionRowState>(TAtlasConditionRowState.More, mRow.State);
  Assert.AreEqual(3, mRow.More);
  Assert.AreEqual(-1, mRow.Part);
  Assert.AreEqual('├ A12|…||', Row(11));
  Assert.AreEqual('└ |||3 weitere Teile zeigen', Row(12));
  FBreakdown.ShowAll;
  Assert.AreEqual(15, RowCount);
  Assert.AreEqual('└ A15|…||', Row(14));
end;

procedure TAtlasConditionBreakdownTests.HiddenPartsAreNotEvaluated;
begin
  Load(Answer('if', Chain('and', 14)));
  EvaluateAll('A1=True;A2=True;A3=True;A4=True;A5=True;A6=True;A7=True;A8=True;A9=True;A10=True;A11=True;A12=True');
  Assert.AreEqual('Ergebnis: offen||', Head);
  FBreakdown.ShowAll;
  Assert.AreEqual('A13;A14', EvaluateAll('A13=True;A14=False'));
  Assert.AreEqual('Ergebnis: False||', Head);
end;

procedure TAtlasConditionBreakdownTests.LimitNeverHidesASingleRow;
begin
  Load(Answer('if', Chain('and', 12)));
  Assert.AreEqual(12, RowCount, 'genau die Grenze');
  Load(Answer('if', Chain('and', 13)));
  Assert.AreEqual(12, RowCount, '11 Teile und der Rest');
  Assert.AreEqual('└ |||2 weitere Teile zeigen', Row(11));
end;

procedure TAtlasConditionBreakdownTests.MoreRowKeepsTheBranch;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  // A or (B1 and … and B13): Die Grenze liegt im Unterbaum des letzten Teils.
  mParts := [Part('or', 'or', 'Alles', -1, 's'), Part('value', '', 'A', 0, 's'), Part('and', 'and', 'B', 0, 's')];
  for mIndex := 1 to 13 do
  begin
    mParts := mParts + [Part('value', '', 'B' + IntToStr(mIndex), 2, 's')];
  end;
  Load(Answer('if', mParts));
  Assert.AreEqual('  ├ B10|…||', Row(11));
  Assert.AreEqual('  └ |||3 weitere Teile zeigen', Row(12));
end;

procedure TAtlasConditionBreakdownTests.CoversLinesOfTheCondition;
begin
  Load(cAcceptance);
  Assert.IsFalse(FBreakdown.Covers(cFile, 21));
  Assert.IsTrue(FBreakdown.Covers(cFile, 22));
  Assert.IsTrue(FBreakdown.Covers(LowerCase(cFile), 23));
  Assert.IsFalse(FBreakdown.Covers(cFile, 24));
  Assert.IsFalse(FBreakdown.Covers('C:\Src\Anders.pas', 22));
end;

procedure TAtlasConditionBreakdownTests.ClearForgetsEverything;
var
  mRef: TAtlasConditionRef;
begin
  Load(cAcceptance);
  FBreakdown.Clear;
  Assert.IsFalse(FBreakdown.Active);
  Assert.IsFalse(FBreakdown.NextPending(mRef));
  Assert.IsFalse(FBreakdown.Covers(cFile, 22));
  Assert.AreEqual(0, RowCount);
  Assert.AreEqual('||', Head);
end;

procedure TAtlasConditionBreakdownTests.StaleReferenceIsIgnored;
var
  mRef: TAtlasConditionRef;
begin
  // Antwort zu einem Teil, den es am neuen Halt nicht gibt.
  Load(cAcceptance);
  mRef := Default(TAtlasConditionRef);
  mRef.Part := 7;
  Load(Answer('case', [Part('value', '', 'mKind', -1, 's')]));
  FBreakdown.Put(mRef, 'True', True);
  mRef.Part := -1;
  FBreakdown.Put(mRef, 'True', True);
  Assert.AreEqual('Auswahl: …||', Head);
end;

procedure TAtlasConditionBreakdownTests.RowKeepsTheWholeExpression;
var
  mCondition: TAtlasCondition;
  mTree: TAtlasConditionTree;
begin
  Assert.IsTrue(TAtlasConditionBreakdown.ReadAnswer(cAcceptance.Replace('"text":"not FFiltered"',
    '"text":"not FFil…"'), mCondition));
  FBreakdown.Start(cFile, mCondition, nil);
  mTree := FBreakdown.Tree(FTexts);
  Assert.AreEqual('not FFil…', mTree.Rows[3].Text);
  Assert.AreEqual('not FFiltered', mTree.Rows[3].Expression);
  Assert.AreEqual('(mItem.Visible and (mItem.Count > 0)) or not FFiltered', mTree.Head.Expression);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionBreakdownTests);

end.
