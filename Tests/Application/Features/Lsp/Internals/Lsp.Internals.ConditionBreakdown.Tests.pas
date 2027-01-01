/// <summary>Tests zu Lsp.Internals.ConditionBreakdown (#3927): Welche Bedingung steht am Halt, in welche Teile
/// zerfällt sie,
/// und welche darf der Debugger ohne Rückfrage auswerten?</summary>
unit Lsp.Internals.ConditionBreakdown.Tests;

interface

uses
  Atlas.Common.Pascal.Contract,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.TreeCache,
  Lsp.Internals.ConditionBreakdown;

type
  [TestFixture]
  TLspConditionBreakdownTests = class
  private
    FIndex: ISymbolIndex;
    FShared: ISharedSyntaxTree;
    FText: string;
    FSourceOf: TPascalSourceFunc;
    /// <summary>Text und Baum für ASource; die Units stehen im Index.</summary>
    procedure Open(const ASource: string);
    /// <summary>Schalter der offenen Datei mit den Projektschaltern ADefines.</summary>
    function SwitchStates(const ADefines: TArray<string>): TLspSwitchStateAt;
    /// <summary>Bedingung in Zeile ALine mit den Projektschaltern ADefines, verdichtet: "if@16-16:5 or-1:Text | …"
    /// (Art, Zeilen, Spalte, "B" bei vollständiger Auswertung, je Teil Art, Elternteil und Text, dahinter "=" bei einer
    /// Konstanten bzw. "!Grund"); '' ohne.</summary>
    function Describe(ALine: Integer; const ADefines: TArray<string>): string;
    /// <summary>Describe für die Zeile mit "// AMarker".</summary>
    function At(const AMarker: string): string;
    /// <summary>Anfang von At bis zum ersten Teil: Art, Zeilen und Spalte.</summary>
    function Head(const AMarker: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IfWithParts;
    [Test]
    procedure ElseIfAndBranchWithoutBegin;
    [Test]
    procedure UntilAtConditionOrWord;
    [Test]
    procedure CaseIsOneValue;
    [Test]
    procedure AssertStatement;
    [Test]
    procedure OwnAssertIsNoCondition;
    [Test]
    procedure MultilineConditionWithComments;
    [Test]
    procedure FirstOfLineAndNothing;
    [Test]
    procedure AnonymousMethodHidesOuterCondition;
    [Test]
    procedure InactiveBranchAndInclude;
    /// <summary>Auch eine Direktive gleich hinter dem Schlüsselwort: Die Bedingung beginnt erst hinter ihr, was
    /// übersetzt wird, steht trotzdem nicht fest.</summary>
    [Test]
    procedure UncertainStartHasNoAnswer;
    [Test]
    procedure IncludeAtStartHasNoAnswer;
    [Test]
    procedure BitwiseStaysWhole;
    [Test]
    procedure NegatedComparisons;
    [Test]
    procedure SafetyPerPart;
    [Test]
    procedure LongTextIsCutExpressionIsNot;
    [Test]
    procedure FullEvaluationSwitch;
    /// <summary>Ohne $IFDEF hat der gemeinsame Baum keinen Lauf des Präprozessors; die Schalter gelten trotzdem ab
    /// ihrer Stelle.</summary>
    [Test]
    procedure SwitchesWithoutConditionals;
    /// <summary>Eine gekürzte Liste ergäbe falsche Ergebnisse: „or“ ohne sein letztes, wahres Glied.</summary>
    [Test]
    procedure MoreThanMaxPartsHaveNoAnswer;
    [Test]
    procedure JsonFollowsProtocol;
    [Test]
    [Category('Benchmark')]
    procedure LargeUnitIsFast;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.TextDocument,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.CompilerSwitches,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Tests.Benchmark,
  Atlas.Tests.SourceText;

const
  cFile = 'C:\P\Ablauf.pas';

  cSource =
    'unit Ablauf;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TArt = (arA, arB);'#10 +
    '  TProbe = reference to function: Boolean;'#10 +
    '  TBasis = class'#10 +
    '    FFertig: Boolean;'#10 +
    '    function GetFertig: Boolean;'#10 +
    '    property Fertig: Boolean read GetFertig;'#10 +
    '    property Bereit: Boolean read FFertig;'#10 +
    '  end;'#10 +
    'function Bereit(A: Integer): Boolean;'#10 +
    'procedure Laufe(const AProbe: TProbe);'#10 +
    'implementation'#10 +
    'procedure Rechne(A, B, C: Boolean; N: Integer; Basis: TBasis; Art: TArt; S: string);'#10 +
    'begin'#10 +
    '  if (A and (N > 0)) or not C then // Einfach'#10 +
    '    N := 1'#10 +
    '  else if B then // ElseIf'#10 +
    '    N := 2'#10 +
    '  else'#10 +
    '    if C then // OhneBegin'#10 +
    '      while A or B do // While'#10 +
    '        Inc(N);'#10 +
    '  repeat'#10 +
    '    Inc(N);'#10 +
    '  until A xor B; // Until'#10 +
    '  repeat'#10 +
    '    Inc(N); until C; // UntilInZeile'#10 +
    '  repeat'#10 +
    '    Inc(N);'#10 +
    '  until // UntilWort'#10 +
    '    A and'#10 +
    '    B; // UntilEnde'#10 +
    '  case Art of // Case'#10 +
    '    arA: N := 1;'#10 +
    '  end;'#10 +
    '  case N and 3 of // CaseBitweise'#10 +
    '    1: N := 1;'#10 +
    '  end;'#10 +
    '  Assert(A and B, ''x''); // Assert'#10 +
    '  {$C-}'#10 +
    '  Assert(A and B, ''x''); // AssertAus'#10 +
    '  {$C+}'#10 +
    '  Assert(A, ''lang'' + // AssertAnfang'#10 +
    '    S); // AssertEnde'#10 +
    '  if A and // mit Kommentar: nichts verschlucken'#10 +
    '    {$HINTS OFF} B or // MitteMehrzeilig'#10 +
    '    (* noch einer *) C then // EndeMehrzeilig'#10 +
    '    N := 3;'#10 +
    '  if A then if B then N := 4; // ZweiInZeile'#10 +
    '  if A or {$IFDEF FEHLT} Bereit(1) or {$ENDIF} C then // InaktiverZweig'#10 +
    '    N := 5;'#10 +
    '  if A or {$I Teil.inc} B then // MitInclude'#10 +
    '    N := 6;'#10 +
    '  if (N and 4) <> 0 then // BitweiseImVergleich'#10 +
    '    N := 7;'#10 +
    '  if (N not in [1, 2]) and (Basis is not TBasis) then // Verneint'#10 +
    '    N := 8;'#10 +
    '  if Assigned(Basis) and Basis.Bereit then // Zugewiesen'#10 +
    '    N := 9;'#10 +
    '  if Basis.Fertig or Bereit(N) then // Unsicher'#10 +
    '    N := 10;'#10 +
    '  if S = ''ein sehr langer Text, der nicht in achtzig Zeichen passt'' +' +
    ' ''und dahinter noch mehr'' then // Lang'#10 +
    '    N := 11;'#10 +
    '  N := 12; // Nichts'#10 +
    '  {$B+}'#10 +
    '  if A or B then // VollB'#10 +
    '    N := 13;'#10 +
    '  {$PUSHOPT}'#10 +
    '  {$BOOLEVAL OFF}'#10 +
    '  if A or B then // LokalAus'#10 +
    '    N := 14;'#10 +
    '  {$POPOPT}'#10 +
    '  if A or B then // NachPop'#10 +
    '    N := 15;'#10 +
    '  {$B-}'#10 +
    '  if A then'#10 +
    '    Laufe('#10 +
    '      function: Boolean'#10 +
    '      begin'#10 +
    '        N := 16; // ImAnonymen'#10 +
    '        if B then // IfImAnonymen'#10 +
    '          N := 17;'#10 +
    '      end);'#10 +
    '  if A and'#10 +
    '    Laufend(function: Boolean'#10 +
    '      begin'#10 +
    '        Result := C; // InBedingung'#10 +
    '      end) then'#10 +
    '    N := 18;'#10 +
    'end;'#10 +
    'end.'#10;

{ TLspConditionBreakdownTests }

procedure TLspConditionBreakdownTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  Open(cSource);
end;

procedure TLspConditionBreakdownTests.TearDown;
begin
  FShared := nil;
  FIndex := nil;
  FText := '';
end;

procedure TLspConditionBreakdownTests.Open(const ASource: string);
var
  mDocument: ITextDocument;
begin
  FText := ASource;
  mDocument := TTextDocument.Create('file:///c%3A/P/Ablauf.pas', 'pascal', 1, ASource);
  FShared := TSyntaxTreeCache.Get(mDocument, FSourceOf);
  FIndex.AddUnit(TIndexExtractor.ExtractText(ASource, cFile, nil));
end;

function TLspConditionBreakdownTests.Describe(ALine: Integer; const ADefines: TArray<string>): string;
var
  mResolver: TNameResolver;
  mBreakdown: TLspConditionBreakdown;
  mCondition: TLspBrokenCondition;
  mPart: TLspBreakdownPart;
  mTexts: TArray<string>;
  mText: string;
begin
  mTexts := nil;
  mCondition := Default(TLspBrokenCondition);
  mResolver := TNameResolver.Create(FIndex);
  try
    mBreakdown := TLspConditionBreakdown.Create(mResolver, FShared, FText, cFile, SwitchStates(ADefines));
    try
      if not mBreakdown.Find(ALine, mCondition) then
      begin
        Exit('');
      end;
    finally
      mBreakdown.Free;
    end;
  finally
    mResolver.Free;
  end;
  for mPart in mCondition.Parts do
  begin
    mText := Format('%s%d:%s', [mPart.Part.Kind, mPart.Part.Parent, mPart.Part.Text]);
    if mPart.Verdict.Constant then
    begin
      mText := mText + '=';
    end;
    if not mPart.Verdict.Safe then
    begin
      mText := mText + '!' + mPart.Verdict.Reason;
    end;
    mTexts := mTexts + [mText];
  end;
  Result := Format('%s@%d-%d:%d', [mCondition.Kind, mCondition.Range.StartPos.Line, mCondition.Range.EndPos.Line,
    mCondition.Range.StartPos.Character]);
  if mCondition.FullEval then
  begin
    Result := Result + 'B';
  end;
  Result := Result + ' ' + string.Join(' | ', mTexts);
end;

function TLspConditionBreakdownTests.At(const AMarker: string): string;
begin
  Result := Describe(TTestSource.LineOf(FText, '// ' + AMarker), nil);
end;

function TLspConditionBreakdownTests.Head(const AMarker: string): string;
begin
  Result := At(AMarker);
  Result := Copy(Result, 1, Pos(' ', Result + ' ') - 1);
end;

procedure TLspConditionBreakdownTests.IfWithParts;
begin
  Assert.AreEqual('if@16-16:5 or-1:(A and (N > 0)) or not C | and0:A and (N > 0) | value1:A | compare1:N > 0 | ' +
    'value3:N | value3:0= | not0:not C | value6:C', At('Einfach'));
end;

procedure TLspConditionBreakdownTests.ElseIfAndBranchWithoutBegin;
begin
  Assert.AreEqual('if@18-18:10 value-1:B', At('ElseIf'));
  Assert.AreEqual('if@21-21:7 value-1:C', At('OhneBegin'));
  Assert.AreEqual('while@22-22:12 or-1:A or B | value0:A | value0:B', At('While'));
end;

procedure TLspConditionBreakdownTests.UntilAtConditionOrWord;
begin
  Assert.AreEqual('until@26-26:8 xor-1:A xor B | value0:A | value0:B', At('Until'));
  Assert.AreEqual('until@28-28:18 value-1:C', At('UntilInZeile'), 'hinter einer anderen Anweisung');
  Assert.AreEqual('until@32-33:4 and-1:A and B | value0:A | value0:B', At('UntilWort'), 'Zeile des Worts until');
  Assert.AreEqual(At('UntilWort'), At('UntilEnde'));
end;

procedure TLspConditionBreakdownTests.CaseIsOneValue;
begin
  Assert.AreEqual('case@34-34:7 value-1:Art', At('Case'));
  Assert.AreEqual('case@37-37:7 value-1:N and 3', At('CaseBitweise'), 'bitweises and');
end;

procedure TLspConditionBreakdownTests.AssertStatement;
begin
  Assert.AreEqual('assert@40-40:9 and-1:A and B | value0:A | value0:B', At('Assert'));
  Assert.AreEqual('', At('AssertAus'), 'bei {$C-} gibt es keinen Code dafür');
  Assert.AreEqual('assert@44-44:9 value-1:A', At('AssertAnfang'));
  Assert.AreEqual(At('AssertAnfang'), At('AssertEnde'), 'die Anweisung reicht über zwei Zeilen');
end;

procedure TLspConditionBreakdownTests.OwnAssertIsNoCondition;
begin
  Open(cSource.Replace('procedure Laufe(', 'procedure Assert(A: Boolean; S: string);'#10'procedure Laufe('));
  Assert.AreEqual('', At('Assert'));
end;

procedure TLspConditionBreakdownTests.MultilineConditionWithComments;
const
  cExpected = 'if@46-48:5 or-1:A and B or C | and0:A and B | value1:A | value1:B | value0:C';
begin
  // Kommentare und Direktiven fallen weg: Hinter // stünde sonst nichts mehr.
  Assert.AreEqual(cExpected, At('mit Kommentar'));
  Assert.AreEqual(cExpected, At('MitteMehrzeilig'));
  Assert.AreEqual(cExpected, At('EndeMehrzeilig'));
end;

procedure TLspConditionBreakdownTests.FirstOfLineAndNothing;
begin
  Assert.AreEqual('if@50-50:5 value-1:A', At('ZweiInZeile'));
  Assert.AreEqual('', At('Nichts'));
  Assert.AreEqual('', Describe(100000, nil));
  Assert.AreEqual('', Describe(-1, nil));
end;

procedure TLspConditionBreakdownTests.AnonymousMethodHidesOuterCondition;
begin
  Assert.AreEqual('', At('ImAnonymen'));
  Assert.AreEqual('if', Head('IfImAnonymen').Split(['@'])[0]);
  Assert.AreEqual('', At('InBedingung'), 'die Bedingung außen gehört nicht zum Halt in der anonymen Methode');
end;

procedure TLspConditionBreakdownTests.InactiveBranchAndInclude;
begin
  Assert.AreEqual('if@51-51:5 or-1:A or C | value0:A | value0:C', At('InaktiverZweig'));
  // Was in der Include-Datei steht, zeigt der Text nicht.
  Assert.AreEqual('', At('MitInclude'));
end;

procedure TLspConditionBreakdownTests.UncertainStartHasNoAnswer;
const
  cHead = 'unit Ablauf;'#10'interface'#10'implementation'#10'procedure P(FA, FB, FC: Boolean);'#10'begin'#10'  ';
  cTail = #10'end;'#10'end.'#10;
var
  mStatement: string;
begin
  for mStatement in TArray<string>.Create('if {$IF cVersion >= 3} FA {$ELSE} FB {$IFEND} then ;',
    'if {$IF Declared(X)} FA {$ELSE} FB {$IFEND} then ;', 'Assert({$IF cVersion >= 3} FA {$ELSE} FB {$IFEND});',
    'while {$IF cVersion >= 3} FA {$ELSE} FB {$IFEND} do ;',
    'if FC and {$IF cVersion >= 3} FA {$ELSE} FB {$IFEND} then ;',
    'repeat until {$IF cVersion >= 3} FA {$ELSE} FB {$IFEND};') do
  begin
    Open(cHead + mStatement + cTail);
    Assert.AreEqual('', Describe(5, nil), mStatement);
  end;
  // Steht die ganze Anweisung im ungewissen Zweig, ist ihre Bedingung klar: Am Halt läuft sie ja.
  Open(cHead + '{$IF cVersion >= 3} if FA then ; {$IFEND}' + cTail);
  Assert.AreEqual('if@5-5:25 value-1:FA', Describe(5, nil));
  Open(cHead + '{$IF cVersion >= 3} FB := FA; {$IFEND} if FA then {$IF cVersion >= 3} FB := FA {$IFEND} ;' + cTail);
  Assert.AreEqual('if@5-5:44 value-1:FA', Describe(5, nil));
end;

procedure TLspConditionBreakdownTests.IncludeAtStartHasNoAnswer;
const
  cHead = 'unit Ablauf;'#10'interface'#10'implementation'#10'procedure P(FA, FB, FC: Boolean);'#10'begin'#10'  ';
  cTail = #10'end;'#10'end.'#10;
var
  mStatement: string;
begin
  FSourceOf :=
    function(const AFileName: string): TPascalSource
    begin
      Result := TPascalSource.Create(AFileName, nil,
        function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
        begin
          Result := True;
          AFileName := 'C:\P\' + AName;
          AText := 'FA';
          if SameText(AName, 'body.inc') then
          begin
            AText := 'if FB then ;';
          end
          else if SameText(AName, 'kopf.inc') then
          begin
            AText := 'if FB and';
          end;
        end);
    end;
  try
    for mStatement in TArray<string>.Create('if {$I a.inc} and FB then ;', 'if {$I a.inc} then ;',
      'Assert({$I a.inc});', 'if FB and {$I a.inc} then ;', 'repeat {$I body.inc} until FC;',
      '{$I kopf.inc} FC then ;') do
    begin
      Open(cHead + mStatement + cTail);
      Assert.AreEqual('', Describe(5, nil), mStatement);
    end;
    // Hinter der Bedingung stört die Datei nicht.
    Open(cHead + 'if FC then {$I body.inc}' + cTail);
    Assert.AreEqual('if@5-5:5 value-1:FC', Describe(5, nil));
  finally
    FSourceOf := nil;
  end;
end;

procedure TLspConditionBreakdownTests.BitwiseStaysWhole;
begin
  Assert.AreEqual('if@55-55:5 compare-1:(N and 4) <> 0 | value0:N and 4 | value0:0=', At('BitweiseImVergleich'));
end;

procedure TLspConditionBreakdownTests.NegatedComparisons;
begin
  Assert.AreEqual('if@57-57:5 and-1:(N not in [1, 2]) and (Basis is not TBasis) | compare0:N not in [1, 2] | ' +
    'value1:N | value1:[1, 2]= | compare0:Basis is not TBasis | value4:Basis | value4:TBasis=', At('Verneint'));
end;

procedure TLspConditionBreakdownTests.SafetyPerPart;
begin
  Assert.AreEqual('if@59-59:5 and-1:Assigned(Basis) and Basis.Bereit | value0:Assigned(Basis) | value0:Basis.Bereit',
    At('Zugewiesen'));
  Assert.AreEqual('if@61-61:5 or-1:Basis.Fertig or Bereit(N)!getter | value0:Basis.Fertig!getter | ' +
    'value0:Bereit(N)!call', At('Unsicher'));
end;

procedure TLspConditionBreakdownTests.LongTextIsCutExpressionIsNot;
var
  mResolver: TNameResolver;
  mBreakdown: TLspConditionBreakdown;
  mCondition: TLspBrokenCondition;
begin
  mResolver := TNameResolver.Create(FIndex);
  try
    mBreakdown := TLspConditionBreakdown.Create(mResolver, FShared, FText, cFile, SwitchStates(nil));
    try
      Assert.IsTrue(mBreakdown.Find(TTestSource.LineOf(FText, '// Lang'), mCondition));
    finally
      mBreakdown.Free;
    end;
  finally
    mResolver.Free;
  end;
  Assert.AreEqual(80, Integer(Length(mCondition.Parts[0].Part.Text)));
  Assert.IsTrue(mCondition.Parts[0].Part.Text.EndsWith('…'));
  Assert.AreEqual('S = ''ein sehr langer Text, der nicht in achtzig Zeichen passt'' + ''und dahinter noch mehr''',
    mCondition.Parts[0].Expression);
end;

procedure TLspConditionBreakdownTests.FullEvaluationSwitch;
begin
  Assert.AreEqual('if@67-67:5B', Head('VollB'));
  Assert.AreEqual('if@71-71:5', Head('LokalAus'));
  Assert.AreEqual('if@74-74:5B', Head('NachPop'));
  Assert.IsTrue(Describe(TTestSource.LineOf(FText, '// Einfach'), TArray<string>.Create('$B+')).StartsWith(
    'if@16-16:5B'), '$B+ im Projekt');
end;

procedure TLspConditionBreakdownTests.MoreThanMaxPartsHaveNoAnswer;
const
  cHead = 'unit Ablauf;'#10'interface'#10'implementation'#10'procedure P(A: Boolean);'#10'begin'#10'  if A';
  cTail = ' then ;'#10'end;'#10'end.'#10;
var
  mParts: TArray<string>;
begin
  // Die Verknüpfung selbst und ihre Glieder: 199 mal A sind 200 Teile.
  Open(cHead + DupeString(' or A', TLspConditionBreakdown.cMaxParts - 2) + cTail);
  mParts := Describe(5, nil).Split([' | ']);
  Assert.AreEqual(TLspConditionBreakdown.cMaxParts, Integer(Length(mParts)));
  Assert.AreEqual('value0:A', mParts[High(mParts)]);
  Open(cHead + DupeString(' or A', TLspConditionBreakdown.cMaxParts - 1) + cTail);
  Assert.AreEqual('', Describe(5, nil));
end;

procedure TLspConditionBreakdownTests.SwitchesWithoutConditionals;
begin
  Open('unit Ablauf;'#10'interface'#10'implementation'#10'procedure P(A, B: Boolean);'#10'begin'#10 +
    '  if A or B then ; // Vor'#10'  (* zwei'#10'  Zeilen *) {$B+} if A or B then {$B-} ; // Nach'#10 +
    '  if A or B then ; // Danach'#10'end;'#10'end.'#10);
  Assert.IsTrue(FShared.Processed.Files = nil, 'kein Lauf des Präprozessors');
  Assert.AreEqual('if@5-5:5', Head('Vor'));
  Assert.AreEqual('if@7-7:21B', Head('Nach'));
  Assert.AreEqual('if@8-8:5', Head('Danach'));
end;

function TLspConditionBreakdownTests.SwitchStates(const ADefines: TArray<string>): TLspSwitchStateAt;
var
  mInput: TCompilerSwitchInput;
begin
  mInput := Default(TCompilerSwitchInput);
  mInput.Defines := ADefines;
  Result := TLspConditionBreakdown.SwitchStates(FShared, TPascalPreprocessor.EditorOptions(nil), mInput);
end;

procedure TLspConditionBreakdownTests.JsonFollowsProtocol;
const
  cExpected = '{"format":1,"condition":{"kind":"if","line":59,"endLine":59,"character":5,"fullEval":false,"parts":[' +
    '{"kind":"and","operator":"and","text":"Assigned(Basis) and Basis.Bereit","parent":-1,"line":59,"character":5,' +
    '"expression":"Assigned(Basis) and Basis.Bereit","safe":true,"reason":"","constant":false},';
var
  mResolver: TNameResolver;
  mBreakdown: TLspConditionBreakdown;
  mJson: TJSONObject;
begin
  mResolver := TNameResolver.Create(FIndex);
  try
    mBreakdown := TLspConditionBreakdown.Create(mResolver, FShared, FText, cFile, SwitchStates(nil));
    try
      mJson := mBreakdown.Execute(TTestSource.LineOf(FText, '// Zugewiesen'));
      try
        Assert.AreEqual(cExpected, Copy(mJson.ToJSON, 1, Length(cExpected)));
        Assert.AreEqual(3, Integer((mJson.FindValue('condition.parts') as TJSONArray).Count));
      finally
        mJson.Free;
      end;
      mJson := mBreakdown.Execute(TTestSource.LineOf(FText, '// Nichts'));
      try
        Assert.AreEqual('{"format":1}', mJson.ToJSON);
      finally
        mJson.Free;
      end;
    finally
      mBreakdown.Free;
    end;
  finally
    mResolver.Free;
  end;
end;

procedure TLspConditionBreakdownTests.LargeUnitIsFast;
const
  cBudgetMs = 50;
var
  mText: TStringBuilder;
  mIndex: Integer;
  mBenchmark: TTestBenchmark;
begin
  // Rund 20000 Zeilen; gemessen wird ohne das Einlesen, das der Cache schon erledigt hat.
  mText := TStringBuilder.Create;
  try
    mText.Append(cSource.Substring(0, cSource.LastIndexOf('end.')));
    for mIndex := 1 to 2500 do
    begin
      mText.AppendFormat('procedure P%d(A, B: Boolean; N: Integer);'#10'begin'#10'  if A and (N > %d) then'#10 +
        '  begin'#10'    N := N + 1;'#10'  end;'#10'end;'#10, [mIndex, mIndex]);
    end;
    mText.Append('end.'#10);
    Open(mText.ToString);
  finally
    mText.Free;
  end;
  Assert.AreNotEqual('', At('Einfach'));
  mBenchmark := TTestBenchmark.Measure(cBudgetMs, TTestBenchmark.cMaxRuns,
    procedure
    begin
      At('Einfach');
    end);
  Assert.IsTrue(mBenchmark.Within(cBudgetMs), mBenchmark.Describe('Bedingung zerlegen', cBudgetMs));
end;

end.
