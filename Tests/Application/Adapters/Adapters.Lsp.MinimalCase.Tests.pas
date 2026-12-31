unit Adapters.Lsp.MinimalCase.Tests;

// Tests für den Host-Adapter, der atlas.server.minimalCase den Minimalfall der Prüfregeln gibt (#2604).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspMinimalCaseAdapterTests = class
  public
    [Test]
    procedure DelegatesToRules;
    [Test]
    procedure PassesRefusal;
    /// <summary>Die Nummer einer Compilermeldung (#3933) kommt an: Ohne Regel entsteht der Fall zu ihrer Stelle.
    /// </summary>
    [Test]
    procedure PassesCompilerCode;
    [Test]
    procedure WrapOfNilIsNil;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Lsp.Contract,
  Rules.Internals.Builtin,
  Rules.Contract.CheckContext,
  Rules.Contract.Api,
  Rules.Providers.MinimalCase,
  Atlas.Tests.LspRules,
  Adapters.Lsp.MinimalCase;

const
  cUnit = 'unit U;'#10#10'interface'#10#10'procedure Weg;'#10'procedure Anderes;'#10#10'implementation'#10#10 +
    'procedure Weg;'#10'begin'#10'  try'#10'    Anderes;'#10'  except'#10'  end;'#10'end;'#10#10 +
    'procedure Anderes;'#10'begin'#10'end;'#10#10'end.'#10;

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cUnit;
  Result := True;
end;

function Contexts: TRuleContextProvider;
var
  mContext: TRuleCheckContext;
begin
  mContext := Default(TRuleCheckContext);
  mContext.Rules := BuiltinRules;
  mContext.Settings := TServerSettings.Default;
  mContext.RelativePath := 'U.pas';
  Result := TTestLspRules.Fixed(mContext);
end;

function Adapter: ILspMinimalCase;
var
  mRules: IRuleMinimalCase;
begin
  mRules := TRuleMinimalCaseProvider.Create(Contexts(), ReadText);
  Result := TLspMinimalCaseAdapter.Wrap(mRules);
end;

function Request(const ARuleId: string): TLspMinimalCaseRequest;
begin
  Result := Default(TLspMinimalCaseRequest);
  Result.FileName := 'C:\P\U.pas';
  Result.RuleId := ARuleId;
  Result.Line := 11;
  Result.Neutralize := True;
end;

{ TLspMinimalCaseAdapterTests }

procedure TLspMinimalCaseAdapterTests.DelegatesToRules;
var
  mAnswer: TLspMinimalCaseAnswer;
  mError: string;
begin
  Assert.IsTrue(Adapter.Build(Request('empty-except'), mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.IsTrue(mAnswer.Checks > 0);
  Assert.IsTrue(mAnswer.Lines > 0);
  Assert.IsTrue(mAnswer.OriginalLines >= mAnswer.Lines);
  Assert.AreEqual('Weg', mAnswer.Routine);
  Assert.AreNotEqual('', mAnswer.FindingMessage);
  Assert.IsTrue(Length(mAnswer.Applied) > 0);
end;

procedure TLspMinimalCaseAdapterTests.PassesRefusal;
var
  mAnswer: TLspMinimalCaseAnswer;
  mError: string;
begin
  Assert.IsFalse(Adapter.Build(Request('gibt-es-nicht'), mAnswer, mError));
  Assert.Contains(mError, 'gibt-es-nicht');
  Assert.AreEqual('', mAnswer.Text);
end;

procedure TLspMinimalCaseAdapterTests.PassesCompilerCode;
var
  mRequest: TLspMinimalCaseRequest;
  mAnswer: TLspMinimalCaseAnswer;
  mError: string;
begin
  mRequest := Request('');
  mRequest.Code := 'E2010';
  Assert.IsTrue(Adapter.Build(mRequest, mAnswer, mError), mError);
  Assert.IsTrue(mAnswer.FiresStill, mAnswer.Text);
  Assert.AreEqual('Weg', mAnswer.Routine);
  mRequest.Snippet := 'steht nicht mehr da;';
  Assert.IsTrue(Adapter.Build(mRequest, mAnswer, mError), mError);
  Assert.IsFalse(mAnswer.FiresStill, 'die Quellzeile geht mit');
end;

procedure TLspMinimalCaseAdapterTests.WrapOfNilIsNil;
var
  mCases: IInterface;
begin
  mCases := TLspMinimalCaseAdapter.Wrap(nil);
  Assert.IsNull(mCases);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMinimalCaseAdapterTests);

end.
