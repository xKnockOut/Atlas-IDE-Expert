unit Atlas.Common.Architecture.UnitSplit.Writer.Tests;

// Tests des Schreibers von „Unit aufteilen“ (#2154, Stufe 2): Teile in ihre Units, Schlüsselwörter der
// Abschnitte, uses zwischen den Gruppen, Köpfe ins interface, Direktiven und initialization, Ablehnungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Architecture.UnitSplit,
  Atlas.Common.Architecture.UnitSplit.Writer;

type
  [TestFixture]
  TUnitSplitWriterTests = class
  private
    FFiles: TArray<TUnitSplitFile>;
    FReason: string;
    function Split(const AText: string; const AGroups: TArray<TUnitSplitPlanGroup>): Boolean;
    function TextOf(const AUnitName: string): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MovesClassWithItsMethodsIntoNewUnit;
    [Test]
    procedure KeeperComesFirstAndKeepsHeader;
    [Test]
    procedure AddsUsesBetweenGroups;
    [Test]
    procedure KeepsOriginalUsesInEveryUnit;
    [Test]
    procedure ImplementationRoutineUsedElsewhereGetsInterfaceHeader;
    [Test]
    procedure TypesOfMovedHeaderFollowIntoInterface;
    [Test]
    procedure MethodsOfMovedClassStayInImplementation;
    [Test]
    procedure KeeperTakesOnlyNeededUsesIntoInterface;
    [Test]
    procedure ConstantsShareOneKeyword;
    [Test]
    procedure ResourceDirectiveStaysInKeeper;
    [Test]
    procedure InitializationGoesWithItsGroup;
    [Test]
    procedure EmptyGroupWritesNoUnit;
    [Test]
    procedure WrittenUnitsParseWithoutErrors;
    [Test]
    procedure RefusesConditionalBetweenDeclarations;
    [Test]
    procedure RefusesInterfaceCycle;
    [Test]
    procedure RefusesBadAndDuplicateNames;
    [Test]
    procedure RefusesRenamedKeeper;
    [Test]
    procedure RefusesProgram;
    [Test]
    procedure ChecksUnitNames;
    [Test]
    procedure StateDirectivesMoveWithTheDeclaration;
    [Test]
    procedure ClosedStateIsNotRepeated;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Tests.SourceText;

const
  cBreak = #13#10;

/// <summary>Probe mit TAlpha (verwendet TGamma im Rumpf) und TGamma; uses im interface und implementation.
/// </summary>
function TwoClasses: string;
begin
  Result :=
    'unit Probe;' + cBreak + cBreak +
    '// Kopf der Unit.' + cBreak + cBreak +
    '{$WARN SYMBOL_PLATFORM OFF}' + cBreak + cBreak +
    'interface' + cBreak + cBreak +
    'uses' + cBreak + '  System.Classes;' + cBreak + cBreak +
    'type' + cBreak +
    '  /// <summary>Alpha.</summary>' + cBreak +
    '  TAlpha = class' + cBreak + '  public' + cBreak + '    procedure Run;' + cBreak + '  end;' + cBreak + cBreak +
    '  TGamma = class' + cBreak + '  public' + cBreak + '    procedure Run;' + cBreak + '  end;' + cBreak + cBreak +
    'implementation' + cBreak + cBreak +
    'uses' + cBreak + '  System.SysUtils;' + cBreak + cBreak +
    'procedure TAlpha.Run;' + cBreak + 'begin' + cBreak + '  TGamma.Create.Free;' + cBreak + 'end;' + cBreak +
    cBreak +
    'procedure TGamma.Run;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak +
    'end.' + cBreak;
end;

function PlanGroup(const AUnitName: string; const AMembers: TArray<string>): TUnitSplitPlanGroup;
begin
  Result.UnitName := AUnitName;
  Result.Members := AMembers;
end;

{ TUnitSplitWriterTests }

procedure TUnitSplitWriterTests.TearDown;
begin
  FFiles := nil;
  FReason := '';
end;

function TUnitSplitWriterTests.Split(const AText: string; const AGroups: TArray<TUnitSplitPlanGroup>): Boolean;
var
  mTree: TSyntaxTree;
  mProposal: TUnitSplitProposal;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    mProposal := TUnitSplitter.Evaluate(mTree, 'Probe', 1000, AGroups);
    Result := TUnitSplitWriter.Write(AText, mTree, mProposal, FFiles, FReason);
  finally
    mTree.Free;
  end;
end;

function TUnitSplitWriterTests.TextOf(const AUnitName: string): string;
var
  mFile: TUnitSplitFile;
begin
  for mFile in FFiles do
  begin
    if mFile.UnitName = AUnitName then
    begin
      Exit(mFile.Text);
    end;
  end;
  Result := '';
  Assert.Fail('Unit fehlt: ' + AUnitName);
end;

procedure TUnitSplitWriterTests.MovesClassWithItsMethodsIntoNewUnit;
var
  mKeeper, mGamma: string;
begin
  Assert.IsTrue(Split(TwoClasses, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]), FReason);
  Assert.AreEqual(2, Integer(Length(FFiles)));
  mKeeper := TextOf('Probe');
  mGamma := TextOf('Probe.Gamma');
  Assert.AreEqual(1, Pos('unit Probe.Gamma;', mGamma), mGamma);
  Assert.IsTrue(Pos('TGamma = class', mGamma) > 0);
  Assert.IsTrue(Pos('procedure TGamma.Run;', mGamma) > 0);
  Assert.AreEqual(0, Pos('TAlpha', mGamma));
  Assert.AreEqual(0, Pos('TGamma = class', mKeeper));
  Assert.AreEqual(0, Pos('procedure TGamma.Run;', mKeeper));
  Assert.IsTrue(Pos('  /// <summary>Alpha.</summary>' + cBreak + '  TAlpha = class', mKeeper) > 0, mKeeper);
end;

procedure TUnitSplitWriterTests.KeeperComesFirstAndKeepsHeader;
begin
  Assert.IsTrue(Split(TwoClasses, [PlanGroup('Probe.Gamma', ['TGamma']), PlanGroup('Probe', ['TAlpha'])]), FReason);
  Assert.IsTrue(FFiles[0].Keeps);
  Assert.AreEqual('Probe', FFiles[0].UnitName);
  Assert.AreEqual(1, Pos('unit Probe;' + cBreak + cBreak + '// Kopf der Unit.', FFiles[0].Text), FFiles[0].Text);
  // Die neue Unit übernimmt die Direktiven des Kopfs, nicht seinen Kommentar.
  Assert.IsTrue(Pos('{$WARN SYMBOL_PLATFORM OFF}', FFiles[1].Text) > 0);
  Assert.AreEqual(0, Pos('Kopf der Unit', FFiles[1].Text));
end;

procedure TUnitSplitWriterTests.AddsUsesBetweenGroups;
var
  mKeeper: string;
begin
  Assert.IsTrue(Split(TwoClasses, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]), FReason);
  mKeeper := TextOf('Probe');
  // TAlpha verwendet TGamma nur im Rumpf: uses im implementation-Teil.
  Assert.IsTrue(Pos('uses' + cBreak + '  System.SysUtils,' + cBreak + '  Probe.Gamma;', mKeeper) > 0, mKeeper);
  Assert.AreEqual(0, Pos('Probe.Gamma', TextOf('Probe.Gamma').Substring(Length('unit Probe.Gamma;'))));
end;

procedure TUnitSplitWriterTests.KeepsOriginalUsesInEveryUnit;
var
  mGamma: string;
begin
  Assert.IsTrue(Split(TwoClasses, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]), FReason);
  mGamma := TextOf('Probe.Gamma');
  Assert.IsTrue(Pos('interface' + cBreak + cBreak + 'uses' + cBreak + '  System.Classes;', mGamma) > 0, mGamma);
  Assert.IsTrue(Pos('implementation' + cBreak + cBreak + 'uses' + cBreak + '  System.SysUtils;', mGamma) > 0, mGamma);
end;

procedure TUnitSplitWriterTests.ImplementationRoutineUsedElsewhereGetsInterfaceHeader;
var
  mText, mHelper: string;
begin
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'type' + cBreak +
    '  TAlpha = class' + cBreak + '    procedure Run;' + cBreak + '  end;' + cBreak + cBreak +
    'implementation' + cBreak + cBreak +
    'function Helper(AValue: Integer): Integer;' + cBreak + 'begin' + cBreak + '  Result := AValue;' + cBreak +
    'end;' + cBreak + cBreak +
    'procedure TAlpha.Run;' + cBreak + 'begin' + cBreak + '  Helper(1);' + cBreak + 'end;' + cBreak + cBreak +
    'end.' + cBreak;
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Helper', ['Helper'])]), FReason);
  mHelper := TextOf('Probe.Helper');
  Assert.IsTrue(Pos('interface' + cBreak + cBreak + '  function Helper(AValue: Integer): Integer;' + cBreak +
    cBreak + 'implementation', mHelper) > 0, mHelper);
  Assert.IsTrue(Pos('function Helper(AValue: Integer): Integer;' + cBreak + 'begin', mHelper) > 0, mHelper);
  TTestSource.AssertParses(mHelper);
  TTestSource.AssertParses(TextOf('Probe'));
end;

procedure TUnitSplitWriterTests.TypesOfMovedHeaderFollowIntoInterface;
var
  mText, mHelper: string;
begin
  // Helper kommt ins interface; sein Parametertyp TList und die uses des implementation-Teils folgen.
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'uses' + cBreak + '  First;' + cBreak + cBreak +
    'type' + cBreak + '  TAlpha = class' + cBreak + '    procedure Run;' + cBreak + '  end;' + cBreak + cBreak +
    'implementation' + cBreak + cBreak + 'uses' + cBreak + '  Second;' + cBreak + cBreak +
    'type' + cBreak + '  TList = array of Integer;' + cBreak + cBreak +
    'function Helper(AList: TList): Integer;' + cBreak + 'begin' + cBreak + '  Result := 0;' + cBreak + 'end;' +
    cBreak + cBreak +
    'procedure TAlpha.Run;' + cBreak + 'begin' + cBreak + '  Helper(nil);' + cBreak + 'end;' + cBreak + cBreak +
    'end.' + cBreak;
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Helper', ['TList', 'Helper'])]),
    FReason);
  mHelper := TextOf('Probe.Helper');
  Assert.IsTrue(Pos('interface' + cBreak + cBreak + 'uses' + cBreak + '  First,' + cBreak + '  Second;' + cBreak +
    cBreak + 'type' + cBreak + '  TList = array of Integer;' + cBreak + cBreak +
    '  function Helper(AList: TList): Integer;' + cBreak + cBreak + 'implementation' + cBreak + cBreak +
    'function Helper', mHelper) > 0, mHelper);
  TTestSource.AssertParses(mHelper);
end;

procedure TUnitSplitWriterTests.MethodsOfMovedClassStayInImplementation;
var
  mText, mKeeper: string;
begin
  // TRun aus dem implementation-Teil wird von Probe.Scan gebraucht: die Klasse kommt ins interface, ihre
  // Methodenrümpfe bleiben im implementation-Teil.
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'procedure Go;' + cBreak + cBreak +
    'implementation' + cBreak + cBreak + 'type' + cBreak + '  TRun = class' + cBreak + '    procedure Step;' +
    cBreak + '  end;' + cBreak + cBreak + '  TScan = class' + cBreak + '    procedure Visit(ARun: TRun);' + cBreak +
    '  end;' + cBreak + cBreak + 'procedure TRun.Step;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak +
    'procedure TScan.Visit(ARun: TRun);' + cBreak + 'begin' + cBreak + '  ARun.Step;' + cBreak + 'end;' + cBreak +
    cBreak + 'procedure Go;' + cBreak + 'begin' + cBreak + '  TScan.Create.Visit(TRun.Create);' + cBreak + 'end;' +
    cBreak + cBreak + 'end.' + cBreak;
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['Go', 'TRun']), PlanGroup('Probe.Scan', ['TScan'])]), FReason);
  mKeeper := TextOf('Probe');
  Assert.IsTrue(Pos('  TRun = class', mKeeper) < Pos('implementation', mKeeper), mKeeper);
  Assert.IsTrue(Pos('procedure TRun.Step;', mKeeper) > Pos('implementation', mKeeper), mKeeper);
  Assert.AreEqual(1, Integer(Length(mKeeper.Split(['TRun.Step']))) - 1, mKeeper);
  TTestSource.AssertParses(mKeeper);
  TTestSource.AssertParses(TextOf('Probe.Scan'));
end;

procedure TUnitSplitWriterTests.KeeperTakesOnlyNeededUsesIntoInterface;
var
  mText, mKeeper: string;
  mTree: TSyntaxTree;
  mProposal: TUnitSplitProposal;
  mDeclares: TUnitSplitDeclares;
begin
  // cHello kommt ins interface der Ausgangsunit; nur Texts (deklariert TText) wandert mit.
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'type' + cBreak + '  TAlpha = class' + cBreak +
    '    procedure Run;' + cBreak + '  end;' + cBreak + cBreak + 'implementation' + cBreak + cBreak + 'uses' + cBreak +
    '  Texts,' + cBreak + '  Other;' + cBreak + cBreak + 'const' + cBreak + '  cHello: TText = ''x'';' + cBreak +
    cBreak + 'procedure TAlpha.Run;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak + 'procedure Gamma;' +
    cBreak + 'begin' + cBreak + '  WriteLn(cHello);' + cBreak + 'end;' + cBreak + cBreak + 'end.' + cBreak;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    mProposal := TUnitSplitter.Evaluate(mTree, 'Probe', 1000, [PlanGroup('Probe', ['TAlpha', 'cHello']),
      PlanGroup('Probe.Gamma', ['Gamma'])]);
    // Typisierte Variable: Write ist überladen.
    mDeclares :=
      function(const AUnitName, AIdentifier: string): Boolean
      begin
        Result := (AUnitName = 'Texts') and (AIdentifier = 'ttext');
      end;
    Assert.IsTrue(TUnitSplitWriter.Write(mText, mTree, mProposal, mDeclares, FFiles, FReason), FReason);
  finally
    mTree.Free;
  end;
  mKeeper := TextOf('Probe');
  Assert.IsTrue(Pos('interface' + cBreak + cBreak + 'uses' + cBreak + '  Texts;' + cBreak + cBreak + 'type', mKeeper) >
    0, mKeeper);
  Assert.IsTrue(Pos('const' + cBreak + '  cHello: TText = ''x'';' + cBreak + cBreak + 'implementation' + cBreak +
    cBreak + 'uses' + cBreak + '  Other;', mKeeper) > 0, mKeeper);
  TTestSource.AssertParses(mKeeper);
end;

procedure TUnitSplitWriterTests.ConstantsShareOneKeyword;
var
  mText, mKeeper: string;
begin
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak +
    'const' + cBreak + '  cOne = 1;' + cBreak + '  cTwo = 2;' + cBreak + '  cThree = 3;' + cBreak + cBreak +
    'implementation' + cBreak + cBreak + 'end.' + cBreak;
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['cOne', 'cThree']), PlanGroup('Probe.Two', ['cTwo'])]), FReason);
  mKeeper := TextOf('Probe');
  Assert.IsTrue(Pos('const' + cBreak + '  cOne = 1;' + cBreak + '  cThree = 3;' + cBreak, mKeeper) > 0, mKeeper);
  Assert.IsTrue(Pos('const' + cBreak + '  cTwo = 2;' + cBreak, TextOf('Probe.Two')) > 0);
end;

procedure TUnitSplitWriterTests.ResourceDirectiveStaysInKeeper;
var
  mText: string;
begin
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'implementation' + cBreak + cBreak +
    '{$R *.dfm}' + cBreak + cBreak +
    'procedure One;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak +
    'procedure Two;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak + 'end.' + cBreak;
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['Two']), PlanGroup('Probe.One', ['One'])]), FReason);
  Assert.IsTrue(Pos('{$R *.dfm}', TextOf('Probe')) > 0, TextOf('Probe'));
  Assert.AreEqual(0, Pos('{$R', TextOf('Probe.One')));
  Assert.IsTrue(Pos('procedure One;', TextOf('Probe.One')) > 0);
end;

procedure TUnitSplitWriterTests.InitializationGoesWithItsGroup;
var
  mText, mInit: string;
begin
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'implementation' + cBreak + cBreak +
    'procedure One;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak +
    'initialization' + cBreak + '  One;' + cBreak + cBreak + 'finalization' + cBreak + '  One;' + cBreak + cBreak +
    'end.' + cBreak;
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', []), PlanGroup('Probe.One', ['One', 'initialization'])]), FReason);
  mInit := TextOf('Probe.One');
  Assert.IsTrue(Pos('initialization' + cBreak + '  One;' + cBreak + cBreak + 'finalization' + cBreak + '  One;' +
    cBreak + cBreak + 'end.', mInit) > 0, mInit);
  Assert.AreEqual(0, Pos('initialization', TextOf('Probe')));
  TTestSource.AssertParses(mInit);
end;

procedure TUnitSplitWriterTests.EmptyGroupWritesNoUnit;
begin
  Assert.IsTrue(Split(TwoClasses, [PlanGroup('Probe', []), PlanGroup('Probe.Leer', [])]), FReason);
  Assert.AreEqual(1, Integer(Length(FFiles)));
end;

procedure TUnitSplitWriterTests.WrittenUnitsParseWithoutErrors;
var
  mFile: TUnitSplitFile;
begin
  Assert.IsTrue(Split(TwoClasses, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]), FReason);
  for mFile in FFiles do
  begin
    TTestSource.AssertParses(mFile.Text);
  end;
end;

procedure TUnitSplitWriterTests.RefusesConditionalBetweenDeclarations;
var
  mText: string;
begin
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'implementation' + cBreak + cBreak +
    '{$IFDEF DEBUG}' + cBreak + 'procedure One;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + '{$ENDIF}' + cBreak +
    cBreak + 'procedure Two;' + cBreak + 'begin' + cBreak + 'end;' + cBreak + cBreak + 'end.' + cBreak;
  Assert.IsFalse(Split(mText, [PlanGroup('Probe', ['Two']), PlanGroup('Probe.One', ['One'])]));
  Assert.IsTrue(Pos('7', FReason) > 0, FReason);
end;

procedure TUnitSplitWriterTests.RefusesInterfaceCycle;
var
  mText: string;
begin
  mText :=
    'unit Probe;' + cBreak + cBreak + 'interface' + cBreak + cBreak + 'type' + cBreak + '  TB = class;' + cBreak +
    '  TA = class' + cBreak + '    FB: TB;' + cBreak + '  end;' + cBreak + '  TB = class' + cBreak + '    FA: TA;' +
    cBreak + '  end;' + cBreak + cBreak + 'implementation' + cBreak + cBreak + 'end.' + cBreak;
  Assert.IsFalse(Split(mText, [PlanGroup('Probe', ['TA']), PlanGroup('Probe.B', ['TB'])]));
  Assert.IsTrue(Pos('Probe', FReason) > 0, FReason);
end;

procedure TUnitSplitWriterTests.RefusesBadAndDuplicateNames;
begin
  Assert.IsFalse(Split(TwoClasses, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.1Gamma', ['TGamma'])]));
  Assert.IsTrue(Pos('Probe.1Gamma', FReason) > 0, FReason);
  Assert.IsFalse(Split(TwoClasses, [PlanGroup('Probe', ['TAlpha']), PlanGroup('probe', ['TGamma'])]));
  Assert.IsTrue(Pos('probe', FReason) > 0, FReason);
end;

procedure TUnitSplitWriterTests.RefusesRenamedKeeper;
var
  mTree: TSyntaxTree;
  mProposal: TUnitSplitProposal;
begin
  mTree := TSyntaxTreeCache.Parse(TwoClasses);
  try
    mProposal := TUnitSplitter.Evaluate(mTree, 'Probe', 1000, [PlanGroup('Probe', ['TAlpha'])]);
    mProposal.Groups[0].UnitName := 'Probe.Neu';
    Assert.IsFalse(TUnitSplitWriter.Write(TwoClasses, mTree, mProposal, FFiles, FReason));
  finally
    mTree.Free;
  end;
  Assert.IsTrue(Pos('Probe', FReason) > 0, FReason);
end;

procedure TUnitSplitWriterTests.RefusesProgram;
begin
  Assert.IsFalse(Split('program Probe;' + cBreak + 'begin' + cBreak + 'end.' + cBreak, nil));
  Assert.AreNotEqual('', FReason);
end;

procedure TUnitSplitWriterTests.ChecksUnitNames;
begin
  Assert.IsTrue(TUnitSplitWriter.IsUnitName('Atlas.Core.Hover_2'));
  Assert.IsFalse(TUnitSplitWriter.IsUnitName(''));
  Assert.IsFalse(TUnitSplitWriter.IsUnitName('Atlas..Core'));
  Assert.IsFalse(TUnitSplitWriter.IsUnitName('Atlas.Core Hover'));
end;

procedure TUnitSplitWriterTests.StateDirectivesMoveWithTheDeclaration;
var
  mText, mGamma: string;
begin
  mText := StringReplace(TwoClasses, '  TGamma = class', '{$SCOPEDENUMS ON}' + cBreak + '  TGamma = class', []);
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]), FReason);
  mGamma := TextOf('Probe.Gamma');
  Assert.IsTrue(Pos('{$SCOPEDENUMS ON}', mGamma) > 0, mGamma);
  Assert.IsTrue(Pos('{$SCOPEDENUMS ON}', mGamma) < Pos('TGamma = class', mGamma), mGamma);
  Assert.IsTrue(Pos('{$SCOPEDENUMS ON}', TextOf('Probe')) > 0, 'Ausgangsunit behält sie');
end;

procedure TUnitSplitWriterTests.ClosedStateIsNotRepeated;
var
  mText: string;
begin
  mText := StringReplace(TwoClasses, '  /// <summary>Alpha.</summary>', '{$SCOPEDENUMS ON}' + cBreak +
    '  /// <summary>Alpha.</summary>', []);
  mText := StringReplace(mText, '  TGamma = class', '{$SCOPEDENUMS OFF}' + cBreak + '  TGamma = class', []);
  Assert.IsTrue(Split(mText, [PlanGroup('Probe', ['TAlpha']), PlanGroup('Probe.Gamma', ['TGamma'])]), FReason);
  Assert.AreEqual(0, Pos('{$SCOPEDENUMS', TextOf('Probe.Gamma')), TextOf('Probe.Gamma'));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitWriterTests);

end.
