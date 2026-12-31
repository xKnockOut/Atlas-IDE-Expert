unit Rules.Internals.Builtin.Inheritance.OverrideTargets.Tests;

// Tests der Teilunit override-target-missing: override ohne virtuelle Methode im Vorfahren, sealed-Vorfahr.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInheritanceOverrideTargetsTests = class
  public
    [Test]
    procedure MissingTargetIsReported;
    [Test]
    procedure SealedAncestorIsReported;
    [Test]
    procedure MatchingOverrideIsSilent;
    [Test]
    procedure AncestorFromUsedUnitWins;
    [Test]
    procedure StreamWriteNativeIntOverrideNotReported;
    [Test]
    procedure MissingTargetStillReported;
    [Test]
    procedure WrongTypeOrCountUnderSizeOfStillReported;
    [Test]
    procedure NestedSizeOfCondition;
    [Test]
    procedure SignMismatchUnderSizeOfStillReported;
    [Test]
    procedure ElseBranchIsNoSizeOfBranch;
  end;


implementation

uses
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Rules.Internals.Builtin.Inheritance.OverrideTargets,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;


{ TInheritanceOverrideTargetsTests }

procedure TInheritanceOverrideTargetsTests.MissingTargetIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOverrideTargetMissingRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TBasis = class'#10'  public'#10'    procedure Lauf; virtual;'#10 +
    '  end;'#10'  TAbleitung = class(TBasis)'#10'  public'#10'    procedure Laufen; override;'#10'  end;'#10 +
    'implementation'#10'procedure TBasis.Lauf;'#10'begin'#10'end;'#10'procedure TAbleitung.Laufen;'#10 +
    'begin'#10'end;'#10'end.'#10);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('override-target-missing', mFindings[0].RuleId);
end;

procedure TInheritanceOverrideTargetsTests.SealedAncestorIsReported;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TOverrideTargetMissingRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TBasis = class sealed'#10'  end;'#10 +
    '  TAbleitung = class(TBasis)'#10'  end;'#10'implementation'#10'end.'#10);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual('override-target-missing', mFindings[0].RuleId);
end;

procedure TInheritanceOverrideTargetsTests.MatchingOverrideIsSilent;
begin
  TRuleAssert.Silent(TOverrideTargetMissingRule.Create,
    'unit U;'#10'interface'#10'type'#10'  TBasis = class'#10'  public'#10'    procedure Lauf; virtual;'#10 +
    '  end;'#10'  TAbleitung = class(TBasis)'#10'  public'#10'    procedure Lauf; override;'#10'  end;'#10 +
    'implementation'#10'procedure TBasis.Lauf;'#10'begin'#10'end;'#10'procedure TAbleitung.Lauf;'#10 +
    'begin'#10'end;'#10'end.'#10);
end;

/// <summary>FP mORMot: TSQLRestServerDB = class(TSQLRestServer) aus der eingebundenen Unit mORMot; eine andere Unit
/// des Projekts (SynCrossPlatformREST) deklariert ebenfalls TSQLRestServer, ohne die virtuelle Methode. Der Vorfahr
/// kommt aus der Unit im uses, nicht aus irgendeiner gleichnamigen Klasse des Index.</summary>
procedure TInheritanceOverrideTargetsTests.AncestorFromUsedUnitWins;
const
  cSources: array[0..1] of string = (
    'unit Fremd;'#10'interface'#10'type'#10'  TBasis = class'#10'  end;'#10'implementation'#10'end.',
    'unit Bibliothek;'#10'interface'#10'type'#10'  TBasis = class'#10'  public'#10'    procedure Lauf; virtual;'#10 +
    '  end;'#10'implementation'#10'procedure TBasis.Lauf;'#10'begin'#10'end;'#10'end.');
  cFiles: array[0..1] of string = ('C:\Quellen\Fremd.pas', 'C:\Quellen\Bibliothek.pas');
  cSource = 'unit Nutzer;'#10'interface'#10'uses'#10'  Bibliothek;'#10'type'#10'  TAbleitung = class(TBasis)'#10 +
    '  public'#10'    procedure Lauf; override;'#10'  end;'#10'implementation'#10'procedure TAbleitung.Lauf;'#10 +
    'begin'#10'end;'#10'end.'#10;
var
  mIndex: ISymbolIndex;
  mTree: TSyntaxTree;
  mPosition: Integer;
begin
  mIndex := TSymbolIndex.Create;
  for mPosition := 0 to High(cSources) do
  begin
    mTree := TPascalParser.Parse(cSources[mPosition]);
    try
      mIndex.AddUnit(TIndexExtractor.Extract(mTree, cFiles[mPosition]));
    finally
      mTree.Free;
    end;
  end;
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cSource, mIndex, '',
    'C:\Quellen\Nutzer.pas'))));
end;

/// <summary>Index mit einer RTL-Unit System.Classes, deren TStream nur die Longint-Fassung von Write kennt (die
/// NativeInt-Überladung steht im Index einer anderen Plattform hinter {$IF SizeOf(Longint) <> SizeOf(NativeInt)}).
/// </summary>
function StreamIndex: ISymbolIndex;
const
  cLibrary = 'unit System.Classes;'#10'interface'#10'type'#10'  TStream = class'#10'  public'#10 +
    '    function Write(const Buffer; Count: Longint): Longint; overload; virtual;'#10 +
    '    procedure Flush; virtual;'#10'  end;'#10'implementation'#10 +
    'function TStream.Write(const Buffer; Count: Longint): Longint;'#10'begin'#10'end;'#10 +
    'procedure TStream.Flush;'#10'begin'#10'end;'#10'end.';
var
  mTree: TSyntaxTree;
begin
  Result := TSymbolIndex.Create;
  mTree := TPascalParser.Parse(cLibrary);
  try
    Result.AddUnit(TIndexExtractor.Extract(mTree, 'C:\Quellen\System.Classes.pas'));
  finally
    mTree.Free;
  end;
end;

/// <summary>Zielplattform: Bei SizeOf(Longint) <> SizeOf(NativeInt) kennt der Index der RTL die Überladung
/// Write(NativeInt) unter Umständen nicht; der override in der bedingten Deklaration ist dann kein Fehler.</summary>
procedure TInheritanceOverrideTargetsTests.StreamWriteNativeIntOverrideNotReported;
const
  cSource = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'    function Write(const ABuffer; ACount: Longint): Longint; overload; override;'#10 +
    '{$IF SizeOf(Longint) <> SizeOf(NativeInt)}'#10 +
    '    function Write(const ABuffer; ACount: NativeInt): NativeInt; overload; override;'#10 +
    '{$IFEND}'#10'  end;'#10'implementation'#10'function TZ.Write(const ABuffer; ACount: Longint): Longint;'#10 +
    'begin'#10'end;'#10'{$IF SizeOf(Longint) <> SizeOf(NativeInt)}'#10 +
    'function TZ.Write(const ABuffer; ACount: NativeInt): NativeInt;'#10'begin'#10'end;'#10'{$IFEND}'#10'end.'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cSource,
    StreamIndex, '', 'C:\Quellen\Nutzer.pas'))));
end;

/// <summary>Fehlt das Ziel wirklich (anderer Name), bleibt der Befund, mit und ohne Bedingung.</summary>
procedure TInheritanceOverrideTargetsTests.MissingTargetStillReported;
const
  cPlain = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'    procedure Gibtesnicht; override;'#10'  end;'#10'implementation'#10 +
    'procedure TZ.Gibtesnicht;'#10'begin'#10'end;'#10'end.'#10;
  cConditional = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'{$IF RTLVersion >= 37.0}'#10 +
    '    function Write(const ABuffer; ACount: NativeInt): NativeInt; override;'#10 +
    '{$IFEND}'#10'  end;'#10'implementation'#10'end.'#10;
begin
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cPlain,
    StreamIndex, '', 'C:\Quellen\Nutzer.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cConditional,
    StreamIndex, '', 'C:\Quellen\Nutzer.pas'))));
end;

/// <summary>Gleicher Name unter {$IF SizeOf}, aber anderer Parametertyp oder andere Parameterzahl: kein Ersatz für
/// die Überladung, der Befund bleibt.</summary>
procedure TInheritanceOverrideTargetsTests.WrongTypeOrCountUnderSizeOfStillReported;
const
  cHead = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'{$IF SizeOf(Longint) <> SizeOf(NativeInt)}'#10;
  cTail = #10'{$IFEND}'#10'  end;'#10'implementation'#10'end.'#10;
begin
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create,
    cHead + '    function Write(const ABuffer; ACount: string): Longint; override;' + cTail, StreamIndex, '',
    'C:\Quellen\Nutzer.pas'))));
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create,
    cHead + '    function Write(const ABuffer; ACount, AExtra: NativeInt): NativeInt; override;' + cTail, StreamIndex,
    '', 'C:\Quellen\Nutzer.pas'))));
end;

/// <summary>SizeOf in der äußeren, RTLVersion in der inneren Bedingung: Die äußere zählt, der override schweigt.
/// </summary>
procedure TInheritanceOverrideTargetsTests.NestedSizeOfCondition;
const
  cSource = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'{$IF SizeOf(Longint) <> SizeOf(NativeInt)}'#10'{$IF RTLVersion >= 37.0}'#10 +
    '    function Write(const ABuffer; ACount: NativeInt): NativeInt; overload; override;'#10 +
    '{$IFEND}'#10'{$IFEND}'#10'  end;'#10'implementation'#10'end.'#10;
begin
  Assert.AreEqual(0, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cSource,
    StreamIndex, '', 'C:\Quellen\Nutzer.pas'))));
end;

/// <summary>Cardinal gegen Longint unterscheidet sich im Vorzeichen, auf keiner Plattform gleich: Befund bleibt.
/// </summary>
procedure TInheritanceOverrideTargetsTests.SignMismatchUnderSizeOfStillReported;
const
  cSource = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'{$IF SizeOf(Longint) <> SizeOf(NativeInt)}'#10 +
    '    function Write(const ABuffer; ACount: Cardinal): Longint; overload; override;'#10 +
    '{$IFEND}'#10'  end;'#10'implementation'#10'end.'#10;
begin
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cSource,
    StreamIndex, '', 'C:\Quellen\Nutzer.pas'))));
end;

/// <summary>Der Zweig nach {$ELSE} einer SizeOf-Bedingung ist kein SizeOf-Zweig: Befund bleibt. Die Bedingung ist
/// sicher falsch (ein nie definiertes Symbol), damit der else-Zweig aktiv ist und im Baum steht.</summary>
procedure TInheritanceOverrideTargetsTests.ElseBranchIsNoSizeOfBranch;
const
  cSource = 'unit Nutzer;'#10'interface'#10'uses'#10'  System.Classes;'#10'type'#10'  TZ = class(TStream)'#10 +
    '  public'#10'{$IF Defined(ATLAS_NIE_DEFINIERT) and (SizeOf(Longint) <> SizeOf(NativeInt))}'#10'    procedure Flush; override;'#10 +
    '{$ELSE}'#10 +
    '    function Write(const ABuffer; ACount: NativeInt): NativeInt; overload; override;'#10 +
    '{$IFEND}'#10'  end;'#10'implementation'#10'end.'#10;
begin
  Assert.AreEqual(1, Integer(Length(TRuleAssert.IndexFindings(TOverrideTargetMissingRule.Create, cSource,
    StreamIndex, '', 'C:\Quellen\Nutzer.pas'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TInheritanceOverrideTargetsTests);

end.
