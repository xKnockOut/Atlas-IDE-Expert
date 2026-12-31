unit Editing.Internals.SafeDelete.Plan.Tests;

// Tests für den Plan zu „Sicher löschen“ (#716) ohne Protokoll: Wahl aus dem
// JSON lesen, Folgeschritte und der Text nach dem Löschen, Verwendungen in
// derselben Datei. Die projektweiten Fälle prüft
// Editing.Internals.SafeDelete.Protocol.Tests.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TSafeDeletePlanTests = class
  private
    FIndex: ISymbolIndex;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsChoices;
    [Test]
    procedure CascadeFreesPrivateField;
    [Test]
    procedure FindsUsageInSameFile;
    [Test]
    procedure RejectsEmptyPlace;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Editing.Internals.SafeDelete.Plan;

const
  cFile = 'C:\P\Ware.pas';
  cUnit =
    'unit Ware;'#10 +                                                     // 0
    'interface'#10 +                                                      // 1
    'type'#10 +                                                           // 2
    '  TWare = class'#10 +                                                // 3
    '  private'#10 +                                                      // 4
    '    FCache: Integer;'#10 +                                           // 5
    '  public'#10 +                                                       // 6
    '    procedure Fill;'#10 +                                            // 7
    '    procedure Used;'#10 +                                            // 8
    '    procedure Go;'#10 +                                              // 9
    '  end;'#10 +                                                         // 10
    'implementation'#10#10 +
    'procedure TWare.Fill;'#10'begin'#10'  FCache := 1;'#10'end;'#10#10 +
    'procedure TWare.Used;'#10'begin'#10'end;'#10#10 +
    'procedure TWare.Go;'#10'begin'#10'  Used;'#10'end;'#10#10 +
    'end.'#10;

type
  /// <summary>Was mit dem geprüften Plan geschehen soll.</summary>
  TPlanCheck = reference to procedure(APlan: TSafeDeletePlan);

/// <summary>Prüft den Löschauftrag an ALine, ACharacter und ruft ACheck mit dem Plan.</summary>
procedure WithPlan(const AIndex: ISymbolIndex; ALine, ACharacter: Integer; const ACheck: TPlanCheck);
var
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mContext: TSafeDeleteContext;
  mPlan: TSafeDeletePlan;
begin
  mContext := Default(TSafeDeleteContext);
  mContext.Index := AIndex;
  mContext.Files := [cFile];
  mContext.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := SameText(AFileName, cFile);
    end;
  mPlan := nil;
  mResolver := nil;
  mTree := TPascalParser.Parse(cUnit);
  try
    mResolver := TNameResolver.Create(AIndex, nil);
    mPlan := TSafeDeletePlan.Create(mResolver, mTree, cFile, cUnit, mContext);
    mPlan.Analyze([TTextPosition.Create(ALine, ACharacter)]);
    ACheck(mPlan);
  finally
    mPlan.Free;
    mResolver.Free;
    mTree.Free;
  end;
end;

{ TSafeDeletePlanTests }

procedure TSafeDeletePlanTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil, nil, True));
end;

procedure TSafeDeletePlanTests.TearDown;
begin
  FIndex := nil;
end;

procedure TSafeDeletePlanTests.ReadsChoices;
var
  mJson: TJSONValue;
  mChoices: TSafeDeleteChoices;
begin
  mJson := TJSONObject.ParseJSONValue('{"overrides": true, "force": true}');
  try
    mChoices := TSafeDeleteChoices.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(mChoices.Overrides);
  Assert.IsFalse(mChoices.Cascade);
  Assert.IsTrue(mChoices.Force);
  Assert.IsFalse(TSafeDeleteChoices.FromJson(nil).Force);
end;

procedure TSafeDeletePlanTests.CascadeFreesPrivateField;
begin
  WithPlan(FIndex, 7, 15,
    procedure(APlan: TSafeDeletePlan)
    begin
      Assert.AreEqual('Fill', APlan.Names);
      Assert.AreEqual(0, Integer(Length(APlan.Usages)));
      Assert.AreEqual('FCache', string.Join(',', APlan.CascadeNames));
      Assert.IsTrue(Pos('FCache', APlan.NewText(False, False)) > 0);
      Assert.AreEqual(0, Pos('FCache', APlan.NewText(False, True)));
    end);
end;

procedure TSafeDeletePlanTests.FindsUsageInSameFile;
begin
  WithPlan(FIndex, 8, 15,
    procedure(APlan: TSafeDeletePlan)
    begin
      Assert.AreEqual(1, Integer(Length(APlan.Usages)));
      Assert.AreEqual('code', APlan.Usages[0].Kind);
      Assert.AreEqual('Used;', Trim(APlan.Usages[0].Text));
    end);
end;

procedure TSafeDeletePlanTests.RejectsEmptyPlace;
begin
  try
    WithPlan(FIndex, 1, 0,
      procedure(APlan: TSafeDeletePlan)
      begin
        Assert.AreEqual('', APlan.Names);
      end);
    Assert.Fail('Ausnahme erwartet');
  except
    on E: EJsonRpcError do
    begin
      Assert.AreNotEqual('', E.Message);
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSafeDeletePlanTests);

end.
