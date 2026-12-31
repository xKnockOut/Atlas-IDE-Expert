unit Lsp.Adapters.RuleExample.Tests;

// Tests für den Befehl atlas.server.ruleExample (#2609): Er reicht Datei, Zeile und Zeichen an die Prüfregeln und
// antwortet mit Art, Namen, erstem Argument und Zahl der Überladungen; ohne Symbol an der Stelle antwortet er mit
// kind none, bei falschen Argumenten oder fehlendem Anbieter mit einem Fehler. Die Prüfregeln sind ersetzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspRuleExampleTests = class
  public
    [Test]
    procedure AnswersTheSuggestion;
    [Test]
    procedure AnswersNoneWithoutSuggestion;
    [Test]
    procedure PassesFileAndPosition;
    [Test]
    procedure RefusesMissingOrWrongArguments;
    [Test]
    procedure RefusesWithoutProvider;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Contract,
  Lsp.Adapters.RuleExample;

type
  TFakeExample = class(TInterfacedObject, ILspRuleExample)
  public
    Suggestion: TLspRuleExampleSuggestion;
    Found: Boolean;
    LastCall: string;
    function Suggest(const AFileName: string; ALine, ACharacter: Integer;
      out ASuggestion: TLspRuleExampleSuggestion): Boolean;
  end;

function TFakeExample.Suggest(const AFileName: string; ALine, ACharacter: Integer;
  out ASuggestion: TLspRuleExampleSuggestion): Boolean;
begin
  LastCall := Format('%s:%d:%d', [AFileName, ALine, ACharacter]);
  ASuggestion := Suggestion;
  Result := Found;
end;

/// <summary>Argumente [{file, line, character}].</summary>
function Arguments(const AFile: string; ALine, ACharacter: Integer): TJSONArray;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  mObject.AddPair('file', AFile);
  mObject.AddPair('line', TJSONNumber.Create(ALine));
  mObject.AddPair('character', TJSONNumber.Create(ACharacter));
  Result := TJSONArray.Create;
  Result.AddElement(mObject);
end;

/// <summary>Führt den Befehl mit AArguments (übernommen) aus; True, wenn er mit EJsonRpcError scheitert.</summary>
function Refused(const AExample: ILspRuleExample; AArguments: TJSONArray): Boolean;
var
  mCommand: TLspRuleExample;
begin
  Result := False;
  mCommand := TLspRuleExample.Create(AExample);
  try
    try
      mCommand.Execute(AArguments).Free;
    except
      on EJsonRpcError do
      begin
        Result := True;
      end;
    end;
  finally
    mCommand.Free;
    AArguments.Free;
  end;
end;

procedure TLspRuleExampleTests.AnswersTheSuggestion;
var
  mFake: TFakeExample;
  mExample: ILspRuleExample;
  mCommand: TLspRuleExample;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mFake := TFakeExample.Create;
  mExample := mFake;
  mFake.Found := True;
  mFake.Suggestion.Kind := 'symbol';
  mFake.Suggestion.Name := 'System.Classes.TThread.Queue';
  mFake.Suggestion.Written := 'TThread.Queue';
  mFake.Suggestion.SymbolKind := 'routine';
  mFake.Suggestion.FirstArgument := 'nil';
  mFake.Suggestion.Overloads := 2;
  mFake.Suggestion.DeclaringUnit := 'System.Classes';
  mCommand := TLspRuleExample.Create(mExample);
  mArguments := Arguments('C:\P\U.pas', 4, 7);
  try
    mAnswer := mCommand.Execute(mArguments);
    try
      Assert.AreEqual('symbol', TJSONObject(mAnswer).GetValue<string>('kind'));
      Assert.AreEqual('System.Classes.TThread.Queue', TJSONObject(mAnswer).GetValue<string>('name'));
      Assert.AreEqual('TThread.Queue', TJSONObject(mAnswer).GetValue<string>('written'));
      Assert.AreEqual('routine', TJSONObject(mAnswer).GetValue<string>('symbolKind'));
      Assert.AreEqual('nil', TJSONObject(mAnswer).GetValue<string>('firstArgument'));
      Assert.AreEqual(2, TJSONObject(mAnswer).GetValue<Integer>('overloads'));
      Assert.AreEqual('System.Classes', TJSONObject(mAnswer).GetValue<string>('unit'));
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
  mFake.Suggestion := Default(TLspRuleExampleSuggestion);
end;

procedure TLspRuleExampleTests.AnswersNoneWithoutSuggestion;
var
  mFake: TFakeExample;
  mExample: ILspRuleExample;
  mCommand: TLspRuleExample;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mFake := TFakeExample.Create;
  mExample := mFake;
  mFake.Suggestion.Kind := 'none';
  mCommand := TLspRuleExample.Create(mExample);
  mArguments := Arguments('C:\P\U.pas', 0, 0);
  try
    mAnswer := mCommand.Execute(mArguments);
    try
      Assert.AreEqual('none', TJSONObject(mAnswer).GetValue<string>('kind'));
      Assert.AreEqual('', TJSONObject(mAnswer).GetValue<string>('name'));
      Assert.AreEqual(0, TJSONObject(mAnswer).GetValue<Integer>('overloads'));
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

procedure TLspRuleExampleTests.PassesFileAndPosition;
var
  mFake: TFakeExample;
  mExample: ILspRuleExample;
  mCommand: TLspRuleExample;
  mArguments: TJSONArray;
begin
  mFake := TFakeExample.Create;
  mExample := mFake;
  mCommand := TLspRuleExample.Create(mExample);
  mArguments := Arguments('C:\P\U.pas', 12, 14);
  try
    mCommand.Execute(mArguments).Free;
    Assert.AreEqual('C:\P\U.pas:12:14', mFake.LastCall);
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

procedure TLspRuleExampleTests.RefusesMissingOrWrongArguments;
var
  mExample: ILspRuleExample;
  mEmpty: TJSONArray;
  mObject: TJSONObject;
  mWithoutFile: TJSONArray;
begin
  mExample := TFakeExample.Create;
  mEmpty := TJSONArray.Create;
  mWithoutFile := TJSONArray.Create;
  mObject := TJSONObject.Create;
  mObject.AddPair('line', TJSONNumber.Create(1));
  mObject.AddPair('character', TJSONNumber.Create(1));
  mWithoutFile.AddElement(mObject);
  Assert.IsTrue(Refused(mExample, mEmpty), 'leere Liste');
  Assert.IsTrue(Refused(mExample, mWithoutFile), 'ohne Datei');
  Assert.IsTrue(Refused(mExample, Arguments('C:\P\U.pas', -1, 0)), 'negative Zeile');
  Assert.IsTrue(Refused(mExample, Arguments('C:\P\U.pas', 0, -1)), 'negatives Zeichen');
  Assert.IsFalse(Refused(mExample, Arguments('C:\P\U.pas', 0, 0)), 'gültig');
end;

procedure TLspRuleExampleTests.RefusesWithoutProvider;
begin
  Assert.IsTrue(Refused(nil, Arguments('C:\P\U.pas', 0, 0)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspRuleExampleTests);

end.
