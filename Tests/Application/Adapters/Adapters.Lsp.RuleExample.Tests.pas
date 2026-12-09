unit Adapters.Lsp.RuleExample.Tests;

// Tests für den Host-Adapter, der atlas.server.ruleExample den Vorschlag der Prüfregeln gibt (#2609): Art, Namen und
// Zahlen gehen unverändert über die Grenze; ohne Anbieter gibt es keinen Adapter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspRuleExampleAdapterTests = class
  public
    [Test]
    procedure SymbolSuggestionIsTranslated;
    [Test]
    procedure UsedUnitSuggestionIsTranslated;
    [Test]
    procedure NoSuggestionIsNone;
    [Test]
    procedure WrapOfNilIsNil;
  end;

implementation

uses
  Lsp.Contract,
  Rules.Contract.Api,
  Adapters.Lsp.RuleExample;

type
  /// <summary>Anbieter mit festem Vorschlag; merkt sich die Stelle.</summary>
  TFakeExample = class(TInterfacedObject, IRuleWorkspaceExample)
  public
    Suggestion: TRuleExampleSuggestion;
    Found: Boolean;
    LastFile: string;
    LastLine, LastCharacter: Integer;
    function Suggest(const AFileName: string; ALine, ACharacter: Integer;
      out ASuggestion: TRuleExampleSuggestion): Boolean;
  end;

function TFakeExample.Suggest(const AFileName: string; ALine, ACharacter: Integer;
  out ASuggestion: TRuleExampleSuggestion): Boolean;
begin
  LastFile := AFileName;
  LastLine := ALine;
  LastCharacter := ACharacter;
  ASuggestion := Suggestion;
  Result := Found;
end;

procedure TLspRuleExampleAdapterTests.SymbolSuggestionIsTranslated;
var
  mFake: TFakeExample;
  mRules: IRuleWorkspaceExample;
  mSuggestion: TLspRuleExampleSuggestion;
begin
  mFake := TFakeExample.Create;
  mRules := mFake;
  mFake.Found := True;
  mFake.Suggestion.Kind := TRuleExampleKind.Symbol;
  mFake.Suggestion.Name := 'System.Classes.TThread.Queue';
  mFake.Suggestion.Written := 'TThread.Queue';
  mFake.Suggestion.SymbolKind := 'routine';
  mFake.Suggestion.FirstArgument := 'nil';
  mFake.Suggestion.Overloads := 3;
  mFake.Suggestion.DeclaringUnit := 'System.Classes';
  Assert.IsTrue(TLspRuleExampleAdapter.Wrap(mRules).Suggest('C:\P\U.pas', 4, 7, mSuggestion));
  Assert.AreEqual('symbol', mSuggestion.Kind);
  Assert.AreEqual('System.Classes.TThread.Queue', mSuggestion.Name);
  Assert.AreEqual('TThread.Queue', mSuggestion.Written);
  Assert.AreEqual('routine', mSuggestion.SymbolKind);
  Assert.AreEqual('nil', mSuggestion.FirstArgument);
  Assert.AreEqual(3, mSuggestion.Overloads);
  Assert.AreEqual('System.Classes', mSuggestion.DeclaringUnit);
  Assert.AreEqual('C:\P\U.pas', mFake.LastFile);
  Assert.AreEqual(4, mFake.LastLine);
  Assert.AreEqual(7, mFake.LastCharacter);
  mFake.Suggestion := Default(TRuleExampleSuggestion);
  mFake := nil;
end;

procedure TLspRuleExampleAdapterTests.UsedUnitSuggestionIsTranslated;
var
  mFake: TFakeExample;
  mRules: IRuleWorkspaceExample;
  mSuggestion: TLspRuleExampleSuggestion;
begin
  mFake := TFakeExample.Create;
  mRules := mFake;
  mFake.Found := True;
  mFake.Suggestion.Kind := TRuleExampleKind.UsedUnit;
  mFake.Suggestion.Name := 'Alt.Werkzeug';
  Assert.IsTrue(TLspRuleExampleAdapter.Wrap(mRules).Suggest('C:\P\U.pas', 0, 0, mSuggestion));
  Assert.AreEqual('uses', mSuggestion.Kind);
  Assert.AreEqual('Alt.Werkzeug', mSuggestion.Name);
  mFake.Suggestion := Default(TRuleExampleSuggestion);
  mFake := nil;
end;

procedure TLspRuleExampleAdapterTests.NoSuggestionIsNone;
var
  mFake: TFakeExample;
  mRules: IRuleWorkspaceExample;
  mSuggestion: TLspRuleExampleSuggestion;
begin
  mFake := TFakeExample.Create;
  mRules := mFake;
  Assert.IsFalse(TLspRuleExampleAdapter.Wrap(mRules).Suggest('C:\P\U.pas', 0, 0, mSuggestion));
  Assert.AreEqual('none', mSuggestion.Kind);
  Assert.AreEqual('', mSuggestion.Name);
  mFake := nil;
end;

procedure TLspRuleExampleAdapterTests.WrapOfNilIsNil;
begin
  Assert.IsTrue(TLspRuleExampleAdapter.Wrap(nil) = nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspRuleExampleAdapterTests);

end.
