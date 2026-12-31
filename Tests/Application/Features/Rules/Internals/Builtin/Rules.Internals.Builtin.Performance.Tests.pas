unit Rules.Internals.Builtin.Performance.Tests;

// Tests für die Performance-Regeln (#278): je Regel ein positiver und ein negativer Fall.
// missing-begin-update: still bei Menüs und wenigen festen Durchläufen, else-Zweig im Schleifenrumpf.
// setlength-in-loop (#974): Beispiel des Issues samt Korrektur, Schleifen ohne bekannte Anzahl,
// Strings und fremde Arrays, Korrektur nur bei frischer lokaler Variable, Abschalten.
// managed-param-without-const (#975): Beispiel des Issues samt Korrektur in Deklaration und Rumpf,
// Veränderungen und unsichere Fälle, vorgegebene Signaturen, Optionen, Namensauflösung über den Index.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPerformanceRulesTests = class
  public
    [Test]
    procedure RulesOffByDefault;
    [Test]
    procedure StringConcatInLoopReported;
    [Test]
    procedure StringConcatOutsideLoopOrNoStringSilent;
    [Test]
    procedure StringConcatResetInEachPassSilent;
    [Test]
    procedure LoopInvariantCallReported;
    [Test]
    procedure ArgumentChangedInLoopSilent;
    /// <summary>Parameter oder Variable mit dem Namen einer Routine (Format: string; Format[J]) ist kein Aufruf.
    /// </summary>
    [Test]
    procedure VariableNamedLikeRoutineSilent;
    [Test]
    procedure ForBoundsAndCheapConditionSilent;
    [Test]
    procedure FieldTextAndDeleteInLoopSilent;
    /// <summary>Empfänger mit Index, den die Schleife ändert, Feld aus einer anderen Unit, Warten auf eine
    /// Datei.</summary>
    [Test]
    procedure ChangingReceiverForeignFieldAndPollingSilent;
    /// <summary>Die Schleife ruft eine Methode am Empfänger der Eigenschaft auf
    /// (Atlas.IDE.Editor.Typing.Providers.IndentUndo):
    /// Text ändert sich mit jedem Schritt.</summary>
    [Test]
    procedure ReceiverMethodCalledInLoopSilent;
    [Test]
    procedure MissingBeginUpdateReported;
    [Test]
    procedure BeginUpdatePresentSilent;
    [Test]
    procedure BeginUpdateMenuSilent;
    [Test]
    procedure BeginUpdateMenuInFieldSilent;
    /// <summary>Menü in einem verschachtelten Record der Klasse und Items als TObjectList&lt;T&gt;
    /// (Atlas.Vcl.Notifications.Window,
    /// Atlas.Common.Query.Language): kein BeginUpdate.</summary>
    [Test]
    procedure BeginUpdateNestedMenuAndPlainListSilent;
    [Test]
    procedure BeginUpdateFewIterationsSilent;
    [Test]
    procedure BeginUpdateElseBranchInLoop;
    [Test]
    procedure SetLengthInLoopReportedWithCount;
    [Test]
    procedure SetLengthInLoopFixSetsLengthBefore;
    [Test]
    procedure SetLengthInLoopFixKeepsOtherStatements;
    [Test]
    procedure SetLengthInLoopWithoutCount;
    [Test]
    procedure SetLengthInLoopSilentCases;
    [Test]
    procedure SetLengthInLoopNoFixWhenArrayInUse;
    [Test]
    procedure SetLengthInLoopSwitchedOff;
    [Test]
    procedure ManagedParamReportedWithFix;
    [Test]
    procedure ManagedParamPartlyChanged;
    [Test]
    procedure ManagedParamChangesSilent;
    [Test]
    procedure ManagedParamKinds;
    [Test]
    procedure ManagedParamFixedSignatureSilent;
    [Test]
    procedure ManagedParamOptions;
    [Test]
    procedure ManagedParamHugeArrayFields;
    [Test]
    procedure ManagedParamCallsFromIndex;
    /// <summary>#1898: Routine aus dem interface-Teil, die eine andere Unit einer Methodenreferenz zuweist.
    /// </summary>
    [Test]
    procedure ManagedParamUsedAsValueElsewhere;
    [Test]
    procedure ManagedParamSwitchedOff;
    /// <summary>Nach der Verkettung verlässt Break, Exit oder raise die Schleife: Der String wächst höchstens
    /// einmal.</summary>
    [Test]
    procedure StringConcatBeforeLeavingLoopSilent;
    /// <summary>Eine Routine kann die Variable als var-Parameter füllen (Reader.Next(mToken)).</summary>
    [Test]
    procedure VariableFilledByCallSilent;
  end;

  /// <summary>Messung zu setlength-in-loop (#4389): Die Regel meldet A := A + [X] nicht, weil das Anhängen nicht
  /// quadratisch wächst. Schlägt eine Messung unter einem Compiler fehl, ist diese Entscheidung dort falsch.</summary>
  [TestFixture]
  TArrayGrowthBenchmarks = class
  public
    [Test]
    [Category('Benchmark')]
    procedure ConcatenationGrowsLinearly;
    [Test]
    [Category('Benchmark')]
    procedure SetLengthGrowsLinearly;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Rules.Contract,
  Atlas.Common.Architecture.Adapters.GroupFiles,
  Rules.Internals.Builtin.Performance,
  Rules.Internals.Builtin.Performance.SetLengthInLoop,
  Rules.Internals.Builtin.Performance.ManagedParams,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.Benchmark,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Profiles,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  // Niedrige Konfidenz wird erst ab minConfidence "low" gemeldet.
  cAllOn = '{ "minConfidence": "low", "rules": { "string-concat-in-loop": "hint", "loop-invariant-call": "hint", ' +
    '"missing-begin-update": "hint" } }';

function InRoutine(const AVars, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'var'#10 + AVars + #10'begin'#10 +
    ABody + #10'end;'#10'end.';
end;

function Count(const ARule: IRule; const ASource: string): Integer;
begin
  Result := Length(TRuleAssert.Findings(ARule, ASource, cAllOn));
end;

{ TPerformanceRulesTests }

procedure TPerformanceRulesTests.RulesOffByDefault;
var
  mRule: IRule;
begin
  for mRule in TArray<IRule>.Create(TStringConcatInLoopRule.Create, TLoopInvariantCallRule.Create,
    TMissingBeginUpdateRule.Create) do
  begin
    Assert.IsTrue(TRuleProfiles.IsExperimental(mRule.Descriptor.Id), mRule.Descriptor.Id);
  end;
end;

procedure TPerformanceRulesTests.StringConcatInLoopReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'    S := S + IntToStr(I);'), cAllOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Low), Ord(mFindings[0].Confidence));
  Assert.AreEqual(1, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;',
    '  repeat'#10'    S := S + ''x'';'#10'  until Length(S) > 5;')));
end;

procedure TPerformanceRulesTests.StringConcatOutsideLoopOrNoStringSilent;
begin
  Assert.AreEqual(0, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  N, I: Integer;',
    '  S := S + ''x'';'#10'  for I := 1 to 10 do'#10'    N := N + I;')));
end;

/// <summary>Wird der String am Anfang jedes Durchlaufs neu gesetzt, wächst er nicht über die Schleife
/// (FillProcesses in Atlas.Vcl.Diagnostics.ProcessesDialog); in einer inneren Schleife schon.</summary>
procedure TPerformanceRulesTests.StringConcatResetInEachPassSilent;
begin
  Assert.AreEqual(0, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'  begin'#10'    S := IntToStr(I);'#10'    S := S + ''x'';'#10'  end;')));
  Assert.AreEqual(1, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I, J: Integer;',
    '  for I := 1 to 10 do'#10'  begin'#10'    S := '''';'#10'    for J := 1 to 10 do'#10 +
    '      S := S + ''x'';'#10'  end;')));
  // Nur manchmal neu gesetzt (hinter then): Der String wächst über die Durchläufe.
  Assert.AreEqual(1, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'  begin'#10'    if I mod 3 = 0 then'#10'      S := '''';'#10 +
    '    S := S + ''x'';'#10'  end;')));
  // repeat … until: neu gesetzt am Anfang jedes Durchlaufs.
  Assert.AreEqual(0, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  repeat'#10'    S := IntToStr(I);'#10'    S := S + ''x'';'#10'    Inc(I);'#10'  until I > 10;')));
  // In beiden Zweigen eines if neu gesetzt (Atlas.Core.Debug.Note, Gesamtlauf 07.11.).
  Assert.AreEqual(0, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'  begin'#10'    if I = 3 then'#10'    begin'#10'      S := ''> '';'#10'    end'#10 +
    '    else'#10'      S := ''  '';'#10'    S := S + IntToStr(I);'#10'  end;')));
  // Nur im then-Zweig neu gesetzt: wächst weiter.
  Assert.AreEqual(1, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'  begin'#10'    if I = 3 then'#10'      S := ''> '';'#10 +
    '    S := S + IntToStr(I);'#10'  end;')));
end;

procedure TPerformanceRulesTests.LoopInvariantCallReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  while I < Length(Trim(Memo.Lines.Text)) do'#10'    Inc(I);'), cAllOn);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(Ord(TRuleConfidence.Medium), Ord(mFindings[0].Confidence));
  Assert.AreEqual(1, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  repeat'#10'    Inc(I);'#10'  until UpperCase(Name) = ''X'';')));
end;

procedure TPerformanceRulesTests.VariableNamedLikeRoutineSilent;
const
  cSource = 'unit U;'#10'interface'#10'implementation'#10 +
    'function Zaehle(const Format: string; Ch: Char; L: Integer): Integer;'#10'var'#10'  J, Copy: Integer;'#10 +
    'begin'#10'  J := 1;'#10'  Copy := L;'#10'  while (UpCase(Format[J]) = Ch) and (J <= L) do'#10'    Inc(J);'#10 +
    '  while J < Copy do'#10'    Inc(J);'#10'  Result := J;'#10'end;'#10'end.';
begin
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, cSource));
  // Gegentest: der Aufruf Format(...) in der Bedingung bleibt ein Treffer.
  Assert.AreEqual(1, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  while Format(''%d'', [1]) <> '''' do'#10'    Inc(I);')));
end;

procedure TPerformanceRulesTests.ArgumentChangedInLoopSilent;
begin
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;'#10'  S: string;',
    '  while Copy(S, 1, I) = ''x'' do'#10'    Inc(I);')));
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  S: string;',
    '  while Copy(S, 1, 2) = ''./'' do'#10'    S := Copy(S, 3, MaxInt);')));
end;

procedure TPerformanceRulesTests.ForBoundsAndCheapConditionSilent;
begin
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  for I := 1 to Length(Trim(S)) do'#10'    Inc(N);'#10'  while I < List.Count do'#10'    Inc(I);'#10 +
    '  while Reader.Trim do'#10'    Inc(I);')));
end;

/// <summary>.Text eines Record-Felds liest nur (Atlas.Plugin.Documentation.Layout, Settings.JsonText); Delete ändert
/// die Variable der Bedingung (Slashed in Atlas.VersionControl.Repository.WorkingCopies).</summary>
procedure TPerformanceRulesTests.FieldTextAndDeleteInLoopSilent;
const
  cSource = 'unit U;'#10'interface'#10'type'#10'  TSpan = record'#10'    Text: string;'#10'  end;'#10 +
    '  TScanner = record'#10'    Text: string;'#10'  end;'#10'  TW = class'#10'    Scanner: TScanner;'#10 +
    '    function Count(const ASpan: TSpan): Integer;'#10'  end;'#10'implementation'#10 +
    'function TW.Count(const ASpan: TSpan): Integer;'#10'begin'#10'  Result := 0;'#10 +
    '  while Result < Length(ASpan.Text) do'#10'    Inc(Result);'#10 +
    '  while (Result > 1) and (Scanner.Text[Result - 1] = '' '') do'#10'    Dec(Result);'#10 +
    '  while Result < Length(Memo.Lines.Text) do'#10'    Inc(Result);'#10'end;'#10'end.';
begin
  Assert.AreEqual(1, Count(TLoopInvariantCallRule.Create, cSource));
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  S: string;',
    '  while Copy(S, 1, 2) = ''./'' do'#10'    Delete(S, 1, 2);')));
end;

procedure TPerformanceRulesTests.ChangingReceiverForeignFieldAndPollingSilent;
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  // Der Index ändert sich in der Schleife: jede Prüfung liest ein anderes Element.
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;'#10'  L: TArray<TStrings>;',
    '  while (I < 10) and (L[I].Text = '''') do'#10'    Inc(I);')));
  Assert.AreEqual(1, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;'#10'  L: TArray<TStrings>;',
    '  while (I < 10) and (L[0].Text = '''') do'#10'    Inc(I);')));
  // FileExists ohne geänderte Argumente: Warten auf eine Datei, das Ergebnis ändert sich von außen.
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  while not FileExists(Name) do'#10'    Sleep(10);')));
  // Text ist ein Feld des Records TToken aus der Unit Woerter (Index): lesen baut keinen String auf.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Woerter;'#10'interface'#10'type'#10'  TToken = record'#10 +
    '    Text: string;'#10'  end;'#10'implementation'#10'end.', 'C:\Projekt\Woerter.pas', nil));
  mSource := 'unit U;'#10'interface'#10'uses'#10'  Woerter;'#10'function P(const AToken: TToken): Integer;'#10 +
    'implementation'#10'function P(const AToken: TToken): Integer;'#10'begin'#10'  Result := 0;'#10 +
    '  while Result < Length(AToken.Text) do'#10'    Inc(Result);'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TLoopInvariantCallRule.Create, mSource, mIndex, cAllOn,
    ''))));
  // TArt.Text ist ein Aufzählungswert (Selbstlauf, TXmlNodeKind.Text), keine Property.
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Arten;'#10'interface'#10'{$SCOPEDENUMS ON}'#10'type'#10 +
    '  TArt = (Text, Element);'#10'implementation'#10'end.', 'C:\Projekt\Arten.pas', nil));
  mSource := 'unit U;'#10'interface'#10'uses'#10'  Arten;'#10'function P(AArt: TArt): Integer;'#10 +
    'implementation'#10'function P(AArt: TArt): Integer;'#10'begin'#10'  Result := 0;'#10 +
    '  while AArt = TArt.Text do'#10'    Inc(Result);'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TLoopInvariantCallRule.Create, mSource, mIndex, cAllOn,
    ''))));
end;

procedure TPerformanceRulesTests.ReceiverMethodCalledInLoopSilent;
begin
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  while (I < 10) and (S.Text <> T) and S.Step(True) do'#10'    Inc(I);')));
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  while S.Text <> '''' do'#10'    S.Delete(0);')));
  // Gegentest: ein Aufruf an einem anderen Empfänger ändert S.Text nicht.
  Assert.AreEqual(1, Count(TLoopInvariantCallRule.Create, InRoutine('  I: Integer;',
    '  while S.Text <> '''' do'#10'    R.Delete(0);')));
end;

procedure TPerformanceRulesTests.MissingBeginUpdateReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  for I := 1 to 100 do'#10'  begin'#10'    ListBox1.Items.Add(IntToStr(I));'#10 +
    '    ListBox1.Items.Add(''x'');'#10'  end;'), cAllOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'ListBox1.Items.BeginUpdate');
end;

procedure TPerformanceRulesTests.BeginUpdatePresentSilent;
begin
  Assert.AreEqual(0, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  Memo1.Lines.BeginUpdate;'#10'  try'#10'    for I := 1 to 100 do'#10'      Memo1.Lines.Add(''x'');'#10 +
    '  finally'#10'    Memo1.Lines.EndUpdate;'#10'  end;'#10'  ListBox1.Items.Add(''y'');'#10 +
    '  for I := 1 to 3 do'#10'    List.Add(I);')));
end;

procedure TPerformanceRulesTests.BeginUpdateMenuSilent;
const
  cSource = 'unit U;'#10'interface'#10'uses Vcl.Menus;'#10'type'#10'  TF = class'#10'    FMenu: TPopupMenu;'#10 +
    '    FList: TListBox;'#10'    procedure Fill(const ANames: TArray<string>);'#10'  end;'#10'implementation'#10 +
    'procedure TF.Fill(const ANames: TArray<string>);'#10'var'#10'  Name: string;'#10'  Main: TMainMenu;'#10 +
    'begin'#10'  for Name in ANames do'#10'  begin'#10 +
    '    FMenu.Items.Add(NewItem(Name, 0, False, True, nil, 0, ''''));'#10 +
    '    Self.FMenu.Items.Add(NewLine);'#10'    Main.Items.Add(NewLine);'#10'    FList.Items.Add(Name);'#10 +
    '  end;'#10'end;'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // TMenuItem kennt kein BeginUpdate: nur die Liste wird gemeldet.
  mFindings := TRuleAssert.Findings(TMissingBeginUpdateRule.Create, cSource, cAllOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'FList.Items.BeginUpdate');
end;

/// <summary>Das Menü steckt in einem Record-Feld (FParts.Menu in Atlas.Vcl.Notifications.Window).</summary>
procedure TPerformanceRulesTests.BeginUpdateMenuInFieldSilent;
const
  cSource = 'unit U;'#10'interface'#10'uses Vcl.Menus;'#10'type'#10'  TParts = record'#10 +
    '    Menu: TPopupMenu;'#10'    List: TListBox;'#10'  end;'#10'  TF = class'#10'    FParts: TParts;'#10 +
    '    procedure Fill(const ANames: TArray<string>);'#10'  end;'#10'implementation'#10 +
    'procedure TF.Fill(const ANames: TArray<string>);'#10'var'#10'  Name: string;'#10'begin'#10 +
    '  for Name in ANames do'#10'  begin'#10'    FParts.Menu.Items.Add(NewLine);'#10 +
    '    FParts.List.Items.Add(Name);'#10'  end;'#10'end;'#10'end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TMissingBeginUpdateRule.Create, cSource, cAllOn);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'FParts.List.Items.BeginUpdate');
end;

procedure TPerformanceRulesTests.BeginUpdateNestedMenuAndPlainListSilent;
const
  cSource = 'unit U;'#10'interface'#10'uses Vcl.Menus, System.Generics.Collections;'#10'type'#10 +
    '  TNode = class'#10'  private'#10'    FItems: TObjectList<TNode>;'#10'  public'#10 +
    '    property Items: TObjectList<TNode> read FItems;'#10'  end;'#10'  TF = class'#10'  private'#10'    type'#10 +
    '      TParts = record'#10'        Menu: TPopupMenu;'#10'      end;'#10'  private'#10'    FParts: TParts;'#10 +
    '    procedure Fill(const ANames: TArray<string>; ANode: TNode);'#10'  end;'#10'implementation'#10 +
    'procedure TF.Fill(const ANames: TArray<string>; ANode: TNode);'#10'var'#10'  mName: string;'#10'begin'#10 +
    '  for mName in ANames do'#10'  begin'#10'    FParts.Menu.Items.Add(NewLine);'#10 +
    '    ANode.Items.Add(TNode.Create);'#10'  end;'#10'end;'#10'end.';
begin
  Assert.AreEqual(0, Count(TMissingBeginUpdateRule.Create, cSource));
end;

procedure TPerformanceRulesTests.BeginUpdateFewIterationsSilent;
const
  cValues = '  Dummy: Integer;'#10'const'#10 +
    '  Values: array[0..5] of string = (''a'', ''b'', ''c'', ''d'', ''e'', ''f'');'#10'var'#10;
begin
  // Feste Grenzen bzw. statisches Array der Datei mit höchstens zehn Durchläufen.
  Assert.AreEqual(0, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  for I := 1 to 10 do'#10'    ListBox1.Items.Add(IntToStr(I));')));
  Assert.AreEqual(0, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  for I := 3 downto -2 do'#10'    ListBox1.Items.Add(IntToStr(I));')));
  Assert.AreEqual(0, Count(TMissingBeginUpdateRule.Create, InRoutine(cValues + '  Value: string;',
    '  for Value in Values do'#10'    ComboBox1.Items.Add(Value);')));
  Assert.AreEqual(0, Count(TMissingBeginUpdateRule.Create, InRoutine(cValues + '  I: Integer;',
    '  for I := Low(Values) to High(Values) do'#10'    ComboBox1.Items.Add(Values[I]);')));
  // Mehr Durchläufe, verschachtelt mehr als zehn oder Grenze erst zur Laufzeit: gemeldet.
  Assert.AreEqual(1, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  for I := 0 to 10 do'#10'    ListBox1.Items.Add(IntToStr(I));')));
  Assert.AreEqual(1, Count(TMissingBeginUpdateRule.Create, InRoutine(cValues + '  I, J: Integer;',
    '  for I := 1 to 2 do'#10'    for J := 0 to High(Values) do'#10'      ComboBox1.Items.Add(Values[J]);')));
  Assert.AreEqual(1, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  for I := 0 to High(Werte) do'#10'    ComboBox1.Items.Add(Werte[I]);')));
  Assert.AreEqual(1, Count(TMissingBeginUpdateRule.Create, InRoutine('  Value: string;',
    '  for Value in Werte do'#10'    ComboBox1.Items.Add(Value);')));
end;

procedure TPerformanceRulesTests.BeginUpdateElseBranchInLoop;
begin
  // Der else-Zweig nach begin … end gehört noch zum Schleifenrumpf.
  Assert.AreEqual(2, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  for I := 0 to N do'#10'    if Odd(I) then'#10'    begin'#10'      ListBox1.Items.Add(''a'');'#10'    end'#10 +
    '    else'#10'      ListBox2.Items.Add(''b'');'#10'  ListBox3.Items.Add(''c'');')));
  Assert.AreEqual(1, Count(TMissingBeginUpdateRule.Create, InRoutine('  I: Integer;',
    '  if A then'#10'    for I := 0 to N do'#10'    begin'#10'      ListBox1.Items.Add(''a'');'#10'    end'#10 +
    '  else'#10'    ListBox2.Items.Add(''b'');')));
end;

const
  cIssueBody = '  for I := 0 to Liste.Count - 1 do'#10'  begin'#10'    SetLength(Namen, Length(Namen) + 1);'#10 +
    '    Namen[High(Namen)] := Liste[I].Name;'#10'  end;';

function SetLengthFindings(const AVars, ABody: string): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TSetLengthInLoopRule.Create, InRoutine(AVars, ABody));
end;

/// <summary>Wendet die einzige Korrektur an und prüft, dass das Ergebnis fehlerfrei parst.</summary>
function Fixed(const ASource: string; const AFinding: TRuleFinding): string;
var
  mTree: TSyntaxTree;
begin
  Assert.AreEqual(1, Integer(Length(AFinding.Fixes)));
  Result := TTextChanges.Apply(ASource, AFinding.Fixes[0].Edits);
  mTree := TPascalParser.Parse(Result);
  try
    Assert.AreEqual(0, Integer(Length(mTree.Diagnostics)), Result);
  finally
    mTree.Free;
  end;
end;

procedure TPerformanceRulesTests.SetLengthInLoopReportedWithCount;
var
  mFindings: TArray<TRuleFinding>;
begin
  Assert.IsFalse(TRuleProfiles.IsExperimental((TSetLengthInLoopRule.Create as IRule).Descriptor.Id), 'Standard an');
  mFindings := SetLengthFindings('  Namen: TArray<string>;'#10'  I: Integer;', cIssueBody);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('SetLength in der Schleife vergrößert Namen bei jedem Durchlauf; die Anzahl Liste.Count ist ' +
    'vorher bekannt.', mFindings[0].Message);
  Assert.AreEqual(10, mFindings[0].Range.StartPos.Line);
  // Andere Grenzen: 1 bis N und A bis B.
  mFindings := SetLengthFindings('  Werte: array of Integer;'#10'  I: Integer;',
    '  for I := 1 to N do'#10'  begin'#10'    SetLength(Werte, Length(Werte) + 1);'#10'    Werte[High(Werte)] := I;' +
    #10'  end;');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.EndsWith('die Anzahl N ist vorher bekannt.', mFindings[0].Message);
  mFindings := SetLengthFindings('  Werte: TBytes;'#10'  I: Integer;',
    '  for I := A to B do'#10'    SetLength(Werte, 1 + Length(Werte));');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.EndsWith('die Anzahl B - A + 1 ist vorher bekannt.', mFindings[0].Message);
end;

procedure TPerformanceRulesTests.SetLengthInLoopFixSetsLengthBefore;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := InRoutine('  Namen: TArray<string>;'#10'  I: Integer;', cIssueBody);
  mFindings := TRuleAssert.Findings(TSetLengthInLoopRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(InRoutine('  Namen: TArray<string>;'#10'  I: Integer;',
    '  SetLength(Namen, Liste.Count);'#10'  for I := 0 to Liste.Count - 1 do'#10 +
    '    Namen[I] := Liste[I].Name;'), Fixed(mSource, mFindings[0]));
  // Start bei 1: Index I - 1, Anzahl N.
  mSource := InRoutine('  Werte: array of Integer;'#10'  I: Integer;',
    '  for I := 1 to N do'#10'  begin'#10'    SetLength(Werte, Length(Werte) + 1);'#10 +
    '    Werte[Length(Werte) - 1] := I * I;'#10'  end;');
  mFindings := TRuleAssert.Findings(TSetLengthInLoopRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(InRoutine('  Werte: array of Integer;'#10'  I: Integer;',
    '  SetLength(Werte, N);'#10'  for I := 1 to N do'#10'    Werte[I - 1] := I * I;'), Fixed(mSource, mFindings[0]));
end;

procedure TPerformanceRulesTests.SetLengthInLoopFixKeepsOtherStatements;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := InRoutine('  Namen: TArray<string>;'#10'  I: Integer;',
    '  for I := 0 to High(Liste) do'#10'  begin'#10'    Log(I);'#10'    SetLength(Namen, Length(Namen) + 1);'#10 +
    '    Namen[High(Namen)] := Liste[I];'#10'  end;');
  mFindings := TRuleAssert.Findings(TSetLengthInLoopRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.EndsWith('die Anzahl High(Liste) + 1 ist vorher bekannt.', mFindings[0].Message);
  Assert.AreEqual(InRoutine('  Namen: TArray<string>;'#10'  I: Integer;',
    '  SetLength(Namen, High(Liste) + 1);'#10'  for I := 0 to High(Liste) do'#10'  begin'#10'    Log(I);'#10 +
    '    Namen[I] := Liste[I];'#10'  end;'), Fixed(mSource, mFindings[0]));
end;

procedure TPerformanceRulesTests.SetLengthInLoopWithoutCount;
var
  mFindings: TArray<TRuleFinding>;
begin
  // while, repeat, for-in, bedingtes SetLength und downto: Anzahl unbekannt, keine Korrektur.
  mFindings := SetLengthFindings('  Zeilen: TStringDynArray;',
    '  while not Eof(F) do'#10'  begin'#10'    SetLength(Zeilen, Length(Zeilen) + 1);'#10 +
    '    Readln(F, Zeilen[High(Zeilen)]);'#10'  end;');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('SetLength in der Schleife vergrößert Zeilen bei jedem Durchlauf; die Länge vor der Schleife ' +
    'setzen oder die Werte in einer TList<T> sammeln.', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(1, Integer(Length(SetLengthFindings('  A: TArray<Integer>;',
    '  repeat'#10'    SetLength(A, Succ(Length(A)));'#10'  until Fertig;'))));
  Assert.AreEqual(1, Integer(Length(SetLengthFindings('  A: TArray<Integer>;'#10'  X: Integer;',
    '  for X in Quelle do'#10'    if X > 0 then'#10'    begin'#10'      SetLength(A, Length(A) + 1);'#10 +
    '      A[High(A)] := X;'#10'    end;'))));
  mFindings := SetLengthFindings('  A: TArray<Integer>;'#10'  I: Integer;',
    '  for I := 10 downto 1 do'#10'    SetLength(A, Length(A) + 1);');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TPerformanceRulesTests.SetLengthInLoopSilentCases;
begin
  // Strings, unbekannte Typen, SetLength außerhalb einer Schleife, feste Länge, anderes Array,
  // anonyme Methode in der Schleife.
  Assert.AreEqual(0, Integer(Length(SetLengthFindings('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'    SetLength(S, Length(S) + 1);'))));
  Assert.AreEqual(0, Integer(Length(SetLengthFindings('  I: Integer;',
    '  for I := 1 to 10 do'#10'    SetLength(Unbekannt, Length(Unbekannt) + 1);'))));
  Assert.AreEqual(0, Integer(Length(SetLengthFindings('  A, B: TArray<Integer>;'#10'  I: Integer;',
    '  SetLength(A, Length(A) + 1);'#10'  for I := 1 to 10 do'#10'    SetLength(A, 10);'#10 +
    '  for I := 1 to 10 do'#10'    SetLength(A, Length(B) + 1);'#10 +
    '  for I := 1 to 10 do'#10'    TThread.Queue(nil, procedure begin SetLength(A, Length(A) + 1) end);'))));
end;

procedure TPerformanceRulesTests.SetLengthInLoopNoFixWhenArrayInUse;
var
  mFindings: TArray<TRuleFinding>;
begin
  // Array vorher schon befüllt, im Rumpf anders benutzt oder mit Break verlassen: Meldung ohne Korrektur.
  mFindings := SetLengthFindings('  Namen: TArray<string>;'#10'  I: Integer;', '  Namen := Vorgabe;'#10 + cIssueBody);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  mFindings := SetLengthFindings('  Namen: TArray<string>;'#10'  I: Integer;',
    '  for I := 0 to N - 1 do'#10'  begin'#10'    SetLength(Namen, Length(Namen) + 1);'#10 +
    '    Namen[High(Namen)] := Namen[0];'#10'  end;');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  mFindings := SetLengthFindings('  Namen: TArray<string>;'#10'  I: Integer;',
    '  for I := 0 to N - 1 do'#10'  begin'#10'    if Stop then'#10'      Break;'#10 +
    '    SetLength(Namen, Length(Namen) + 1);'#10'    Namen[High(Namen)] := '''';'#10'  end;');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
    // Result einer Funktion: Typ aus dem Kopf, nie leer vorbelegt, also keine Korrektur.
  mFindings := TRuleAssert.Findings(TSetLengthInLoopRule.Create, 'unit U;'#10'interface'#10'implementation'#10 +
    'function F(N: Integer): TArray<Integer>;'#10'var'#10'  I: Integer;'#10'begin'#10'  for I := 0 to N - 1 do'#10 +
    '  begin'#10'    SetLength(Result, Length(Result) + 1);'#10'    Result[High(Result)] := I;'#10'  end;'#10 +
    'end;'#10'end.');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TPerformanceRulesTests.SetLengthInLoopSwitchedOff;
var
  mSource: string;
begin
  mSource := InRoutine('  Namen: TArray<string>;'#10'  I: Integer;', cIssueBody);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TSetLengthInLoopRule.Create, mSource,
    '{"rules": {"setlength-in-loop": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TSetLengthInLoopRule.Create, mSource,
    '{"rules": {"setlength-in-loop": {"exclude": ["Alt/**"]}}}', 'Alt/U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TSetLengthInLoopRule.Create, mSource,
    '{"rules": {"setlength-in-loop": {"exclude": ["Alt/**"]}}}', 'Neu/U.pas'))));
end;

const
  cManagedOn = '{"rules": {"managed-param-without-const": "hint"}}';
  cKundenDaten = 'type'#10'  TKundenDaten = record'#10'    Name: string;'#10'    Nummer: Int64;'#10'  end;'#10;

/// <summary>Unit mit TKundenDaten, der Deklaration AHeader im interface und dem Rumpf ABody dazu.</summary>
function ManagedUnit(const AHeader, ABody: string): string;
begin
  Result := 'unit U;'#10'interface'#10 + cKundenDaten + AHeader + ';'#10'implementation'#10 + AHeader + ';'#10 +
    'begin'#10 + ABody + #10'end;'#10'end.';
end;

function ManagedFindings(const ASource: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TManagedParamWithoutConstRule.Create, ASource, cManagedOn);
end;

function ManagedFindings(const ASource, AConfigJson: string): TArray<TRuleFinding>; overload;
begin
  Result := TRuleAssert.Findings(TManagedParamWithoutConstRule.Create, ASource, AConfigJson);
end;

procedure TPerformanceRulesTests.ManagedParamReportedWithFix;
const
  cHeader = 'function Formatieren(Text: string; Kunde: TKundenDaten): string';
  cBody = '  Result := Text + Kunde.Name;';
var
  mSource, mExpected: string;
  mFindings: TArray<TRuleFinding>;
begin
  Assert.IsTrue(TRuleProfiles.IsExperimental((TManagedParamWithoutConstRule.Create as IRule).Descriptor.Id), 'Standard aus');
  mSource := ManagedUnit(cHeader, cBody);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TManagedParamWithoutConstRule.Create, mSource))));
  mFindings := ManagedFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Text und Kunde werden nicht verändert; mit const entfallen Referenzzählung und Kopie.',
    mFindings[0].Message);
  mExpected := ManagedUnit('function Formatieren(const Text: string; const Kunde: TKundenDaten): string', cBody);
  Assert.AreEqual(mExpected, Fixed(mSource, mFindings[0]));
  // Die korrigierte Form wird nicht mehr gemeldet.
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mExpected))));
end;

procedure TPerformanceRulesTests.ManagedParamPartlyChanged;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Text wird verändert, Kunde nicht.
  mFindings := ManagedFindings(ManagedUnit('function F(Text: string; Kunde: TKundenDaten): string',
    '  Text := Trim(Text);'#10'  Result := Text + Kunde.Name;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Kunde wird nicht verändert; mit const entfällt die Kopie.', mFindings[0].Message);
  // Gruppe: nur A bekommt const, die Gruppe wird geteilt.
  mSource := ManagedUnit('procedure P(A, B: string)', '  B := A;');
  mFindings := ManagedFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('A wird nicht verändert; mit const entfällt die Referenzzählung.', mFindings[0].Message);
  Assert.AreEqual(ManagedUnit('procedure P(const A: string; B: string)', '  B := A;'), Fixed(mSource, mFindings[0]));
  // Lokale Routine ohne eigene Deklaration: nur der Kopf des Rumpfs ändert sich.
  mSource := 'unit U;'#10'interface'#10'implementation'#10'procedure P(S: string);'#10'begin'#10 +
    '  Writeln(S);'#10'end;'#10'end.';
  mFindings := ManagedFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(StringReplace(mSource, '(S:', '(const S:', []), Fixed(mSource, mFindings[0]));
end;

procedure TPerformanceRulesTests.ManagedParamChangesSilent;
const
  cChanges: array[0..12] of string = (
    '  Kunde.Name := Text;'#10'  Text := '''';',
    '  Text[1] := ''x'';'#10'  Kunde.Nummer := 0;',
    '  Delete(Text, 1, 1);'#10'  Kunde := Default(TKundenDaten);',
    '  Aendern(Text, Kunde);',
    '  Zeiger := @Kunde;'#10'  Zeiger := @Text;',
    '  with Kunde do'#10'    Name := Text;'#10'  Text := '''';',
    '  Proc := procedure begin Writeln(Text, Kunde.Name) end;',
    '  Kunde.Leeren;'#10'  Text := '''';',
    '  for Text in Liste do ;'#10'  Kunde.Adresse.Leeren;',
    '  Obj.Mach(Text, Kunde);',
    '  inherited;',
    '  begin'#10'    var Text := 1;'#10'    var Kunde := 2;'#10'  end;',
    '  asm'#10'  end;');
var
  mChange: string;
  mSource: string;
begin
  for mChange in cChanges do
  begin
    mSource := ManagedUnit('procedure P(Text: string; Kunde: TKundenDaten)', mChange) +
      #10'procedure Aendern(var S: string; var K: TKundenDaten); begin end;';
    mSource := StringReplace(mSource, 'end.'#10'procedure Aendern', 'procedure Aendern', []) + #10'end.';
    Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource))), mChange);
  end;
end;

procedure TPerformanceRulesTests.ManagedParamKinds;
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Dynamische Arrays: lesen wird gemeldet; Elemente schreiben und SetLength verändern.
  mFindings := ManagedFindings(ManagedUnit('procedure P(A: TArray<Integer>)', '  Writeln(A[0]);'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(ManagedFindings(ManagedUnit('procedure P(A: TArray<Integer>)',
    '  A[0] := 1;')))));
  Assert.AreEqual(0, Integer(Length(ManagedFindings(ManagedUnit('procedure P(A: TBytes)',
    '  SetLength(A, 2);')))));
  // Offene Arrays werden kopiert, Elemente gehören zum Wert.
  mFindings := ManagedFindings(ManagedUnit('procedure P(A: array of string)', '  Writeln(A[0]);'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('A wird nicht verändert; mit const entfällt die Kopie.', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(ManagedFindings(ManagedUnit('procedure P(A: array of string)',
    '  A[0] := '''';')))));
  Assert.AreEqual(0, Integer(Length(ManagedFindings(ManagedUnit('procedure P(A: array of const)', '')))));
  // Interfaces: Methoden aufrufen ändert die Referenz nicht.
  mFindings := ManagedFindings(ManagedUnit('procedure P(Wert: IInterface)', '  Wert._AddRef;'));
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('Wert wird nicht verändert; mit const entfällt die Referenzzählung.', mFindings[0].Message);
  // Kleine Records, einfache Typen und Klassen kosten nichts.
  mSource := 'unit U;'#10'interface'#10'type'#10'  TPunkt = record X, Y: Integer; end;'#10 +
    'procedure P(Punkt: TPunkt; Zahl: Integer; Liste: TObject);'#10'implementation'#10 +
    'procedure P(Punkt: TPunkt; Zahl: Integer; Liste: TObject);'#10'begin'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource))));
end;

procedure TPerformanceRulesTests.ManagedParamFixedSignatureSilent;
const
  cMembers: array[0..4] of string = (
    'TBasis = class'#10'  public'#10'    procedure M(S: string); virtual;',
    'TBasis = class(TObject)'#10'  public'#10'    procedure M(S: string); override;',
    'TBasis = class(TInterfacedObject, IInterface)'#10'  public'#10'    procedure M(S: string);',
    'TBasis = class(TComponent)'#10'  published'#10'    procedure M(S: string);',
    'TBasis = class(TComponent)'#10'    procedure M(S: string);');
var
  mMember, mSource: string;
begin
  for mMember in cMembers do
  begin
    mSource := 'unit U;'#10'interface'#10'type'#10'  ' + mMember + #10'  end;'#10'implementation'#10 +
      'procedure TBasis.M(S: string);'#10'begin'#10'end;'#10'end.';
    Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource))), mMember);
  end;
  // Methode als Ereignis zugewiesen bzw. in der Formulardatei.
  mSource := 'unit U;'#10'interface'#10'type'#10'  TBasis = class'#10'  public'#10 +
    '    procedure M(S: string);'#10'    procedure N;'#10'  end;'#10'implementation'#10 +
    'procedure TBasis.M(S: string);'#10'begin'#10'end;'#10'procedure TBasis.N;'#10'begin'#10 +
    '  OnText := M;'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource))));
  mSource := StringReplace(mSource, '  OnText := M;'#10, '', []);
  Assert.AreEqual(1, Integer(Length(ManagedFindings(mSource))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.FormFindings(TManagedParamWithoutConstRule.Create, mSource,
    'object Basis: TBasis'#10'  OnText = M'#10'end'))));
  // Methode ohne Parameterliste im Rumpf: Korrektur nur in der Klasse.
  mSource := StringReplace(mSource, 'procedure TBasis.M(S: string);'#10'begin', 'procedure TBasis.M;'#10'begin', []);
  Assert.AreEqual(StringReplace(mSource, 'M(S:', 'M(const S:', []), Fixed(mSource, ManagedFindings(mSource)[0]));
end;

procedure TPerformanceRulesTests.ManagedParamHugeArrayFields;
const
  cHeader = 'procedure P(A: TLang; B: TBreit)';
var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  // Elementzahl und Größe liefen in Integer über (#4083); die Größe ist eine Untergrenze und bleibt groß.
  mSource := 'unit U;'#10'interface'#10'type'#10'  TLang = record'#10'    Werte: array[0..2147483647] of Byte;'#10 +
    '  end;'#10'  TBreit = record'#10'    Werte: array[0..299999999] of Int64;'#10'    Mehr, Noch: TLang;'#10 +
    '  end;'#10 + cHeader + ';'#10'implementation'#10 + cHeader + ';'#10'begin'#10 +
    '  Writeln(A.Werte[0] + B.Werte[0]);'#10'end;'#10'end.';
  mFindings := ManagedFindings(mSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('A und B werden nicht verändert; mit const entfällt die Kopie.', mFindings[0].Message);
end;


procedure TPerformanceRulesTests.ManagedParamOptions;

var
  mSource: string;
  mFindings: TArray<TRuleFinding>;
begin
  mSource := ManagedUnit('procedure P(Kunde: TKundenDaten)', '  Writeln(Kunde.Name);');
  Assert.AreEqual(1, Integer(Length(ManagedFindings(mSource))));
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource,
    '{"rules": {"managed-param-without-const": {"severity": "hint", "minRecordSize": 17}}}'))));
  Assert.AreEqual(1, Integer(Length(ManagedFindings(mSource,
    '{"rules": {"managed-param-without-const": {"severity": "hint", "minRecordSize": 8}}}'))));
  // ignoreOverrides: false meldet Overrides, aber ohne Korrektur (die Signatur gibt der Vorfahr vor).
  mSource := 'unit U;'#10'interface'#10'type'#10'  TBasis = class(TObject)'#10'  public'#10 +
    '    procedure M(S: string); override;'#10'  end;'#10'implementation'#10 +
    'procedure TBasis.M(S: string);'#10'begin'#10'end;'#10'end.';
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource))));
  mFindings := ManagedFindings(mSource,
    '{"rules": {"managed-param-without-const": {"severity": "hint", "ignoreOverrides": false}}}');
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual('S wird nicht verändert; mit const entfällt die Referenzzählung (override: die Signatur des ' +
    'Vorfahren mit ändern).', mFindings[0].Message);
end;

procedure TPerformanceRulesTests.ManagedParamCallsFromIndex;
var
  mIndex: ISymbolIndex;
  mSource: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Hilfe;'#10'interface'#10 +
    'procedure Lesen(const S: string);'#10'procedure Schreiben(var S: string);'#10'implementation'#10 +
    'procedure Lesen(const S: string); begin end;'#10'procedure Schreiben(var S: string); begin end;'#10'end.',
    'C:\Projekt\Hilfe.pas', nil));
  mSource := 'unit U;'#10'interface'#10'uses'#10'  Hilfe;'#10'procedure P(Text: string);'#10'implementation'#10 +
    'procedure P(Text: string);'#10'begin'#10'  Lesen(Text);'#10'end;'#10'end.';
  // Ohne Index ist die Übergabeart unbekannt: keine Meldung.
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TManagedParamWithoutConstRule.Create, mSource, mIndex,
    cManagedOn, ''))));
  mSource := StringReplace(mSource, '  Lesen(Text);', '  Schreiben(Text);', []);
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TManagedParamWithoutConstRule.Create, mSource, mIndex,
    cManagedOn, ''))));
end;

procedure TPerformanceRulesTests.ManagedParamUsedAsValueElsewhere;
const
  cHooks = 'unit Hooks;'#10'interface'#10'function LastFailed(AProject: string): TArray<string>;'#10 +
    'implementation'#10'function LastFailed(AProject: string): TArray<string>;'#10'begin'#10 +
    '  Result := [AProject];'#10'end;'#10'end.';
  cHooksFile = 'C:\P\Hooks.pas';
  cUserFile = 'C:\P\Composition.pas';

  function Run(const AUser: string): Integer;
  var
    mIndex: ISymbolIndex;
    mProject: TGroupProject;
    mContext: TRuleContext;
  begin
    mIndex := TSymbolIndex.Create;
    mIndex.AddUnit(TIndexExtractor.ExtractText(cHooks, cHooksFile, nil, nil, True));
    mIndex.AddUnit(TIndexExtractor.ExtractText(AUser, cUserFile, nil, nil, True));
    mProject := Default(TGroupProject);
    mProject.FileName := 'C:\P\App.dproj';
    mProject.Kind := TGroupProjectKind.Application;
    mProject.Sources := [cHooksFile, cUserFile];
    mContext := Default(TRuleContext);
    mContext.FileName := cHooksFile;
    mContext.RelativePath := 'Hooks.pas';
    mContext.UnitName := 'Hooks';
    mContext.Text := cHooks;
    mContext.Index := mIndex;
    mContext.ProjectFiles := TProjectGroupFiles.Create([mProject], mIndex,
      function(const AFileName: string; out AText: string): Boolean
      begin
        Result := True;
        if SameText(AFileName, cHooksFile) then
        begin
          AText := cHooks;
        end
        else if SameText(AFileName, cUserFile) then
        begin
          AText := AUser;
        end
        else
        begin
          Result := False;
        end;
      end,
      function(out AReason: string): Boolean
      begin
        Result := True;
      end);
    Result := Length(TRuleAssert.ContextFindings(TManagedParamWithoutConstRule.Create, mContext, cManagedOn));
  end;

begin
  // Atlas.IDE.Tests.Shell.Composition: GTests.OnLastFailed := LastFailed; mit TFunc<string, TArray<string>>.
  Assert.AreEqual(0, Run('unit Composition;'#10'interface'#10'implementation'#10'uses'#10'  Hooks;'#10 +
    'procedure Start;'#10'begin'#10'  GTests.OnLastFailed := LastFailed;'#10'end;'#10'end.'));
  // Als Argument.
  Assert.AreEqual(0, Run('unit Composition;'#10'interface'#10'implementation'#10'uses'#10'  Hooks;'#10 +
    'procedure Start;'#10'begin'#10'  Register(''x'', Hooks.LastFailed);'#10'end;'#10'end.'));
  // Nur aufgerufen: gemeldet.
  Assert.AreEqual(1, Run('unit Composition;'#10'interface'#10'implementation'#10'uses'#10'  Hooks;'#10 +
    'procedure Start;'#10'begin'#10'  Writeln(Length(LastFailed(''p'')));'#10'end;'#10'end.'));
end;

procedure TPerformanceRulesTests.ManagedParamSwitchedOff;
var
  mSource: string;
begin
  mSource := ManagedUnit('procedure P(Text: string)', '  Writeln(Text);');
  Assert.AreEqual(0, Integer(Length(ManagedFindings(mSource, '{"rules": {"managed-param-without-const": "off"}}'))));
  Assert.AreEqual(0, Integer(Length(TRuleAssert.Findings(TManagedParamWithoutConstRule.Create, mSource,
    '{"rules": {"managed-param-without-const": {"severity": "hint", "exclude": ["Alt/**"]}}}', 'Alt/U.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.Findings(TManagedParamWithoutConstRule.Create, mSource,
    '{"rules": {"managed-param-without-const": {"severity": "hint", "exclude": ["Alt/**"]}}}', 'Neu/U.pas'))));
end;

{ TArrayGrowthBenchmarks }

type
  /// <summary>Element mit verwalteten Feldern, wie es Index und Befunde sammeln.</summary>
  TGrowthItem = record
    Name: string;
    Path: string;
    Line: Integer;
  end;

  /// <summary>Baut ein Array aus ACount Elementen auf und liefert dessen Länge.</summary>
  TGrowthRun = reference to function(ACount: Integer): Integer;

/// <summary>Element AIndex mit eigenem Text: Seine Belegung liegt zwischen zwei Verlängerungen des Arrays.</summary>
function GrowthItem(AIndex: Integer): TGrowthItem;
begin
  Result.Name := IntToStr(AIndex);
  Result.Path := 'C:\Projekt\Quelle.pas';
  Result.Line := AIndex;
end;

/// <summary>Prüft, dass das Vierfache an Elementen höchstens das Achtfache dauert: linear wäre das Vierfache,
/// quadratisch das Sechzehnfache.</summary>
procedure AssertLinear(const AWhat: string; const ARun: TGrowthRun);
const
  cSmall = 10000;
  cFactor = 4;
  cTolerance = 8;
  cRuns = 5;
var
  mSmall, mLarge: TTestBenchmark;
  mBudgetMs: Double;
begin
  mSmall := TTestBenchmark.Measure(0, cRuns,
    procedure
    begin
      Assert.AreEqual(cSmall, ARun(cSmall));
    end);
  mBudgetMs := mSmall.BestMs * cTolerance;
  mLarge := TTestBenchmark.Measure(mBudgetMs, cRuns,
    procedure
    begin
      Assert.AreEqual(cSmall * cFactor, ARun(cSmall * cFactor));
    end);
  Assert.IsTrue(mLarge.Within(mBudgetMs), mLarge.Describe(AWhat, mBudgetMs));
end;

procedure TArrayGrowthBenchmarks.ConcatenationGrowsLinearly;
begin
  AssertLinear('A := A + [X]',
    function(ACount: Integer): Integer
    var
      mItems: TArray<TGrowthItem>;
      mIndex: Integer;
    begin
      mItems := nil;
      for mIndex := 1 to ACount do
      begin
        mItems := mItems + [GrowthItem(mIndex)];
      end;
      Result := Length(mItems);
    end);
end;

procedure TArrayGrowthBenchmarks.SetLengthGrowsLinearly;
begin
  AssertLinear('SetLength(A, Length(A) + 1)',
    function(ACount: Integer): Integer
    var
      mItems: TArray<TGrowthItem>;
      mIndex: Integer;
    begin
      mItems := nil;
      for mIndex := 1 to ACount do
      begin
        SetLength(mItems, Length(mItems) + 1);
        mItems[High(mItems)] := GrowthItem(mIndex);
      end;
      Result := Length(mItems);
    end);
end;

procedure TPerformanceRulesTests.StringConcatBeforeLeavingLoopSilent;
begin
  Assert.AreEqual(0, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  for I := 1 to 10 do'#10'  begin'#10'    if I = 3 then'#10'    begin'#10'      S := S + IntToStr(I);'#10 +
    '      Break;'#10'    end;'#10'  end;')));
  Assert.AreEqual(0, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I, J: Integer;',
    '  for I := 1 to 10 do'#10'    for J := 1 to 10 do'#10'    begin'#10'      S := S + ''x'';'#10'      Exit;'#10 +
    '    end;')));
  // Break verlässt nur die innere Schleife.
  Assert.AreEqual(1, Count(TStringConcatInLoopRule.Create, InRoutine('  S: string;'#10'  I, J: Integer;',
    '  for I := 1 to 10 do'#10'    for J := 1 to 10 do'#10'    begin'#10'      S := S + ''x'';'#10'      Break;'#10 +
    '    end;')));
end;

procedure TPerformanceRulesTests.VariableFilledByCallSilent;
begin
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  T: TToken;',
    '  while Reader.Next(T) and (Trim(T.Name) <> '''') do'#10'    Zeigen(1);')));
  Assert.AreEqual(0, Count(TLoopInvariantCallRule.Create, InRoutine('  T: TToken;',
    '  while Trim(T.Name) <> '''' do'#10'    Reader.Next(T);')));
  // Lesende Routinen der RTL ändern nichts, ein einfacher Wert als Argument im Rumpf zählt nicht.
  Assert.AreEqual(1, Count(TLoopInvariantCallRule.Create, InRoutine('  S: string;'#10'  I: Integer;',
    '  while (Length(S) > I) and (Trim(S) <> '''') do'#10'  begin'#10'    Zeigen(S);'#10'    Inc(I);'#10'  end;')));
end;

initialization
  TDUnitX.RegisterTestFixture(TPerformanceRulesTests);
  TDUnitX.RegisterTestFixture(TArrayGrowthBenchmarks);

end.
