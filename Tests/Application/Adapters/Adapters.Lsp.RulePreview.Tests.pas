unit Adapters.Lsp.RulePreview.Tests;

// Tests für den Host-Adapter, der atlas.server.rulePreview und atlas.baselineRule den Probelauf der Prüfregeln gibt
// (#2602).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspRulePreviewAdapterTests = class
  public
    [Test]
    procedure PreviewDelegatesToRules;
    [Test]
    procedure FindingsDelegateToRules;
    [Test]
    procedure PassesRefusal;
    [Test]
    procedure WrapOfNilIsNil;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Lsp.Contract,
  Rules.Builtin,
  Rules.CheckContext,
  Rules.Contract.Api,
  Rules.Providers.RulePreview,
  Adapters.Lsp.RulePreview;

const
  cAssignedFree = 'unit U;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'implementation'#10#10 +
    'procedure Weg(AList: TStringList);'#10'begin'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'end;'#10#10 +
    'end.'#10;

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cAssignedFree;
  Result := True;
end;

function Contexts: TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := TServerSettings.Default;
      AContext.RelativePath := 'U.pas';
      Result := True;
    end;
end;

function Adapter: ILspRulePreview;
var
  mRules: IRuleWorkspacePreview;
begin
  mRules := TRulePreviewProvider.Create(Contexts(), ReadText);
  Result := TLspRulePreviewAdapter.Wrap(mRules);
end;

{ TLspRulePreviewAdapterTests }

procedure TLspRulePreviewAdapterTests.PreviewDelegatesToRules;
var
  mFile: TLspRulePreviewFile;
  mError: string;
begin
  Assert.IsTrue(Adapter.Preview('C:\P\U.pas', 'redundant-assigned-free', '"hint"', mFile, mError), mError);
  Assert.IsTrue(mFile.Checked);
  Assert.AreEqual(1, mFile.After);
  Assert.AreEqual(1, mFile.Fixable);
  Assert.AreEqual(1, Integer(Length(mFile.Samples)));
  Assert.AreEqual('C:\P\U.pas', mFile.Samples[0].FileName);
  Assert.AreEqual(11, mFile.Samples[0].Range.StartPos.Line);
end;

procedure TLspRulePreviewAdapterTests.FindingsDelegateToRules;
var
  mResult: TLspRuleOverlayFindings;
  mError: string;
begin
  Assert.IsTrue(Adapter.Findings('C:\P\U.pas', 'redundant-assigned-free', '"hint"', mResult, mError), mError);
  Assert.IsTrue(mResult.Checked);
  Assert.AreEqual('U.pas', mResult.RelativePath);
  Assert.AreEqual(cAssignedFree, mResult.Text);
  Assert.AreEqual(1, Integer(Length(mResult.Findings)));
end;

procedure TLspRulePreviewAdapterTests.PassesRefusal;
var
  mFile: TLspRulePreviewFile;
  mResult: TLspRuleOverlayFindings;
  mError: string;
begin
  Assert.IsFalse(Adapter.Preview('C:\P\U.pas', 'gibt-es-nicht', '"hint"', mFile, mError));
  Assert.Contains(mError, 'gibt-es-nicht');
  mError := '';
  Assert.IsFalse(Adapter.Findings('C:\P\U.pas', 'gibt-es-nicht', '"hint"', mResult, mError));
  Assert.Contains(mError, 'gibt-es-nicht');
end;

procedure TLspRulePreviewAdapterTests.WrapOfNilIsNil;
begin
  Assert.IsTrue(TLspRulePreviewAdapter.Wrap(nil) = nil);
end;

end.
