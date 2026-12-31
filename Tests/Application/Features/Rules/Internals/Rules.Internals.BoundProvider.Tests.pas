unit Rules.Internals.BoundProvider.Tests;

// Tests der Grundlage für Anbieter mit gebundenen Regeln: Was der Host beim Anlegen mitgibt, sieht der Nachfahre.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TBoundRuleProviderTests = class
  public
    [Test]
    procedure KeepsWhatTheHostBinds;
    [Test]
    procedure WithoutProjectAndSource;
  end;

implementation

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract,
  Rules.Contract,
  Rules.Internals.BoundProvider;

type
  /// <summary>Regel ohne Prüfung.</summary>
  TSilentRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>Zeigt, was der Vorfahr behalten hat.</summary>
  TShownProvider = class(TBoundRuleProvider)
  public
    function RuleCount: Integer;
    function HasProject: Boolean;
    function HasSource: Boolean;
  end;

function TSilentRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('still', TRuleSeverity.Hint, 'Still');
end;

procedure TSilentRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  // Prüft nichts.
end;

function TShownProvider.RuleCount: Integer;
begin
  Result := Length(FRules);
end;

function TShownProvider.HasProject: Boolean;
begin
  Result := Assigned(FProject);
end;

function TShownProvider.HasSource: Boolean;
begin
  Result := Assigned(FSource);
end;

{ TBoundRuleProviderTests }

procedure TBoundRuleProviderTests.KeepsWhatTheHostBinds;
var
  mRule: IRule;
  mProject: TCheckProjectFunc;
  mSource: TPascalSourceFunc;
  mProvider: TShownProvider;
begin
  mRule := TSilentRule.Create;
  mProject :=
    function(const AFileName: string): TCheckProject
    begin
      Result := Default(TCheckProject);
    end;
  mSource :=
    function(const AFileName: string): TPascalSource
    begin
      Result := Default(TPascalSource);
    end;
  mProvider := TShownProvider.Create([mRule], mProject, mSource);
  try
    Assert.AreEqual(1, mProvider.RuleCount);
    Assert.IsTrue(mProvider.HasProject);
    Assert.IsTrue(mProvider.HasSource);
  finally
    mProvider.Free;
  end;
end;

procedure TBoundRuleProviderTests.WithoutProjectAndSource;
var
  mProvider: TShownProvider;
begin
  mProvider := TShownProvider.Create(nil, nil, nil);
  try
    Assert.AreEqual(0, mProvider.RuleCount);
    Assert.IsFalse(mProvider.HasProject);
    Assert.IsFalse(mProvider.HasSource);
  finally
    mProvider.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TBoundRuleProviderTests);

end.
