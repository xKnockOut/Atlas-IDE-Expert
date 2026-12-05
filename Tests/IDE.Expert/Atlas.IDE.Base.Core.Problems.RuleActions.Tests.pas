unit Atlas.IDE.Base.Core.Problems.RuleActions.Tests;

// Tests zu TAtlasRuleActions (#909, #1755): Die Aktionen erreichen das
// angemeldete Modul, ohne Modul geschieht nichts, und Place übernimmt den
// Bereich des Befunds.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleActionsTests = class
  public
    [Test]
    procedure WithoutModuleNothingHappens;
    [Test]
    procedure ActionsReachProvider;
    [Test]
    procedure RevokedProviderIsGone;
    [Test]
    procedure PlaceCopiesFinding;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Problems.RuleActions;

type
  TFakeRuleActions = class(TInterfacedObject, IAtlasRuleActions)
  public
    Calls: string;
    procedure Configure(const ARule: string);
    procedure Suppress(const APlace: TAtlasRuleFindingPlace);
    procedure Disable(const ARule: string);
  end;

{ TFakeRuleActions }

procedure TFakeRuleActions.Configure(const ARule: string);
begin
  Calls := Calls + 'configure:' + ARule + ';';
end;

procedure TFakeRuleActions.Suppress(const APlace: TAtlasRuleFindingPlace);
begin
  Calls := Calls + 'suppress:' + APlace.Rule + '@' + IntToStr(APlace.StartLine) + ';';
end;

procedure TFakeRuleActions.Disable(const ARule: string);
begin
  Calls := Calls + 'disable:' + ARule + ';';
end;

function Finding(const ACode: string; ALine: Integer): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Code := ACode;
  Result.StartLine := ALine;
  Result.StartCharacter := 2;
  Result.EndLine := ALine + 1;
  Result.EndCharacter := 7;
end;

{ TRuleActionsTests }

procedure TRuleActionsTests.WithoutModuleNothingHappens;
begin
  Assert.IsFalse(TAtlasRuleActions.Available);
  TAtlasRuleActions.Configure('empty-block');
  TAtlasRuleActions.Suppress(TAtlasRuleActions.Place('a.pas', Finding('empty-block', 3)));
  TAtlasRuleActions.Disable('empty-block');
  Assert.IsFalse(TAtlasRuleActions.Available, 'ohne Modul bleibt alles still');
end;

procedure TRuleActionsTests.ActionsReachProvider;
var
  mFake: TFakeRuleActions;
  mKeep: IAtlasRuleActions;
  mProvided: IAtlasRegistration;
begin
  mFake := TFakeRuleActions.Create;
  mKeep := mFake;
  mProvided := AtlasModuleRegistry.Provide(IAtlasRuleActions, mKeep);
  try
    Assert.IsTrue(TAtlasRuleActions.Available);
    TAtlasRuleActions.Configure('empty-block');
    TAtlasRuleActions.Suppress(TAtlasRuleActions.Place('a.pas', Finding('empty-block', 3)));
    TAtlasRuleActions.Disable('long-method');
    Assert.AreEqual('configure:empty-block;suppress:empty-block@3;disable:long-method;', mFake.Calls);
  finally
    mProvided.Revoke;
    mProvided := nil;
    mKeep := nil;
  end;
end;

procedure TRuleActionsTests.RevokedProviderIsGone;
var
  mFake: TFakeRuleActions;
  mKeep: IAtlasRuleActions;
  mProvided: IAtlasRegistration;
begin
  mFake := TFakeRuleActions.Create;
  mKeep := mFake;
  mProvided := AtlasModuleRegistry.Provide(IAtlasRuleActions, mKeep);
  mProvided.Revoke;
  mProvided := nil;
  Assert.IsFalse(TAtlasRuleActions.Available);
  TAtlasRuleActions.Configure('empty-block');
  Assert.AreEqual('', mFake.Calls, 'nach dem Abmelden erreicht nichts mehr den Beitrag');
  mKeep := nil;
end;

procedure TRuleActionsTests.PlaceCopiesFinding;
var
  mPlace: TAtlasRuleFindingPlace;
begin
  mPlace := TAtlasRuleActions.Place('Src\Main.pas', Finding('empty-block', 12));
  Assert.AreEqual('Src\Main.pas', mPlace.FileName);
  Assert.AreEqual('empty-block', mPlace.Rule);
  Assert.AreEqual(12, mPlace.StartLine);
  Assert.AreEqual(2, mPlace.StartCharacter);
  Assert.AreEqual(13, mPlace.EndLine);
  Assert.AreEqual(7, mPlace.EndCharacter);
  mPlace := Default(TAtlasRuleFindingPlace);
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleActionsTests);

end.
