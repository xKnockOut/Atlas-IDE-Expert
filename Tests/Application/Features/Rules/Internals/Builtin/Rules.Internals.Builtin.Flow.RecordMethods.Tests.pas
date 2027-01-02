unit Rules.Internals.Builtin.Flow.RecordMethods.Tests;

// Aufrufe, die einen Record anlegen: eigene, geerbte und Feldmethoden, aus der Unit und aus dem Index.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFlowRecordMethodsTests = class
  public
    /// <summary>Eigene Methoden, geerbte eines object und die eines Record-Felds belegen die Variable.</summary>
    [Test]
    procedure OwnInheritedAndFieldMethods;
    /// <summary>Andere Variable, Feldzugriff und Klassen belegen nichts.</summary>
    [Test]
    procedure OtherUsesDoNotCount;
    /// <summary>Den Typ einer anderen Unit kennt nur der Index.</summary>
    [Test]
    procedure TypeOfAnotherUnit;
    /// <summary>Ein Kreis der Vorfahren (fehlerhafter Quelltext) endet.</summary>
    [Test]
    procedure CyclicAncestorsEnd;
  end;

implementation

uses
  Atlas.Tests.RuleAssert,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Flow.RecordMethods;

const
  cTypes = 'type'#10'  TBasis = object'#10'    procedure Init;'#10'  end;'#10'  TEsc = object(TBasis)'#10 +
    '    N: Integer;'#10'    procedure Weiter;'#10'  end;'#10'  TKopf = record'#10'    procedure Leer;'#10'  end;'#10 +
    '  TDok = record'#10'    Kopf, Fuss: TKopf;'#10'  end;'#10'  TKlasse = class'#10'    procedure Init;'#10 +
    '  end;'#10;

/// <summary>Belegt der Rumpf ABody die Variable X vom Typ ATypeName? ATypes steht im interface.</summary>
function Assigns(const ATypes, ABody, ATypeName: string; const AIndex: ISymbolIndex): Boolean;
var
  mContext: TRuleContext;
  mMethods: TFlowRecordMethods;
  mRoutine: TSyntaxNode;
begin
  mContext := TRuleAssert.EmptyContext;
  mContext.Index := AIndex;
  mContext.Text := 'unit U;'#10'interface'#10 + ATypes + 'implementation'#10'procedure P;'#10'begin'#10 + ABody +
    #10'end;'#10'end.';
  mContext.Tree := TSyntaxTreeCache.Parse(mContext.Text);
  try
    mRoutine := mContext.Tree.Root.FindChild(TSyntaxKind.ImplementationSection).FindChild(TSyntaxKind.RoutineDecl);
    mMethods := TFlowRecordMethods.Create(mContext);
    try
      Result := mMethods.Calls(mRoutine.FindChild(TSyntaxKind.Block), 'X', ATypeName);
    finally
      mMethods.Free;
    end;
  finally
    mContext.Tree.Free;
  end;
end;

{ TFlowRecordMethodsTests }

procedure TFlowRecordMethodsTests.OwnInheritedAndFieldMethods;
begin
  Assert.IsTrue(Assigns(cTypes, '  X.Weiter;', 'TEsc', nil), 'eigene');
  Assert.IsTrue(Assigns(cTypes, '  X.Init;', 'TEsc', nil), 'geerbte');
  Assert.IsTrue(Assigns(cTypes, '  X.Fuss.Leer;', 'TDok', nil), 'Feld');
  Assert.IsTrue(Assigns(cTypes, '  X.Weiter;', 'U.TEsc', nil), 'mit Unit');
end;

procedure TFlowRecordMethodsTests.OtherUsesDoNotCount;
begin
  Assert.IsFalse(Assigns(cTypes, '  Y.Init;', 'TEsc', nil), 'andere Variable');
  Assert.IsFalse(Assigns(cTypes, '  X.N := 1;', 'TEsc', nil), 'Feld');
  Assert.IsFalse(Assigns(cTypes, '  X.Init;', 'TKlasse', nil), 'Klasse');
  Assert.IsFalse(Assigns(cTypes, '  X.Leer;', 'TDok', nil), 'Methode nur am Feld');
end;

procedure TFlowRecordMethodsTests.TypeOfAnotherUnit;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Basis;'#10'interface'#10 + cTypes + 'implementation'#10'end.',
    'Basis.pas', nil));
  Assert.IsTrue(Assigns('', '  X.Leer;', 'TKopf', mIndex), 'aus dem Index');
  Assert.IsFalse(Assigns('', '  X.Init;', 'TKlasse', mIndex), 'Klasse aus dem Index');
  Assert.IsFalse(Assigns('', '  X.Leer;', 'TKopf', nil), 'ohne Index');
end;

procedure TFlowRecordMethodsTests.CyclicAncestorsEnd;
const
  cCycle = 'type'#10'  TA = object(TB)'#10'    procedure Init;'#10'  end;'#10'  TB = object(TA)'#10'  end;'#10;
begin
  Assert.IsTrue(Assigns(cCycle, '  X.Init;', 'TB', nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TFlowRecordMethodsTests);

end.
