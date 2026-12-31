unit Lsp.Adapters.MinimalCase.Tests;

// Tests für den Befehl atlas.server.minimalCase (#2604): Anfrage aus den Argumenten (Pfad oder URI, Vorgabe
// neutralisieren), Antwort mit allen Feldern, Fehler der Prüfregeln als ungültige Argumente, fehlende Argumente,
// Befehl ohne Anbieter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspMinimalCaseTests = class
  public
    [Test]
    procedure PassesRequestFromArguments;
    [Test]
    procedure NeutralizeIsOnByDefault;
    [Test]
    procedure AnswerHasAllFields;
    [Test]
    procedure RuleErrorBecomesInvalidParams;
    [Test]
    procedure RefusesMissingArguments;
    [Test]
    procedure RefusesMissingRule;
    /// <summary>Zu einer Compilermeldung (#3933) steht "code" statt "rule".</summary>
    [Test]
    procedure PassesCompilerCode;
    [Test]
    procedure WithoutProviderRequestFails;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Contract,
  Lsp.Adapters.MinimalCase;

type
  /// <summary>Anbieter, der die Anfrage merkt und eine feste Antwort gibt.</summary>
  TFakeMinimalCase = class(TInterfacedObject, ILspMinimalCase)
  public
    Request: TLspMinimalCaseRequest;
    Error: string;
    function Build(const ARequest: TLspMinimalCaseRequest; out AAnswer: TLspMinimalCaseAnswer;
      out AError: string): Boolean;
  end;

function TFakeMinimalCase.Build(const ARequest: TLspMinimalCaseRequest; out AAnswer: TLspMinimalCaseAnswer;
  out AError: string): Boolean;
begin
  Request := ARequest;
  AAnswer := Default(TLspMinimalCaseAnswer);
  AError := Error;
  Result := Error = '';
  if not Result then
  begin
    Exit;
  end;
  AAnswer.Text := 'unit U;'#13#10'end.';
  AAnswer.FiresStill := True;
  AAnswer.Reduced := True;
  AAnswer.Applied := TArray<string>.Create('stubs', 'reduce', 'names');
  AAnswer.Kept := TArray<string>.Create('comments');
  AAnswer.Checks := 42;
  AAnswer.OriginalLines := 120;
  AAnswer.Lines := 2;
  AAnswer.FindingLine := 1;
  AAnswer.FindingMessage := 'Meldung';
  AAnswer.Routine := 'Weg';
end;

function Execute(const AFake: ILspMinimalCase; const AArguments: string): TJSONObject;
var
  mCommand: TLspMinimalCase;
  mArguments: TJSONArray;
begin
  mCommand := TLspMinimalCase.Create(AFake);
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := mCommand.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

/// <summary>Code des Fehlers, den Execute mit AArguments wirft; 0 ohne Fehler.</summary>
function ErrorCodeOf(const AFake: ILspMinimalCase; const AArguments: string): Integer;
var
  mAnswer: TJSONObject;
begin
  Result := 0;
  try
    mAnswer := Execute(AFake, AArguments);
    mAnswer.Free;
  except
    on E: EJsonRpcError do
    begin
      Result := E.Code;
    end;
  end;
end;

{ TLspMinimalCaseTests }

procedure TLspMinimalCaseTests.PassesRequestFromArguments;
var
  mFake: TFakeMinimalCase;
  mHold: ILspMinimalCase;
  mAnswer: TJSONObject;
begin
  mFake := TFakeMinimalCase.Create;
  mHold := mFake;
  mAnswer := Execute(mHold, '[{"file": "file:///C:/P/Src/U.pas", "rule": " empty-except ", "line": 7, ' +
    '"character": 3, "neutralize": false}]');
  mAnswer.Free;
  Assert.AreEqual('C:\P\Src\U.pas', mFake.Request.FileName);
  Assert.AreEqual('empty-except', mFake.Request.RuleId);
  Assert.AreEqual(7, mFake.Request.Line);
  Assert.AreEqual(3, mFake.Request.Character);
  Assert.IsFalse(mFake.Request.Neutralize);
end;

procedure TLspMinimalCaseTests.NeutralizeIsOnByDefault;
var
  mFake: TFakeMinimalCase;
  mHold: ILspMinimalCase;
  mAnswer: TJSONObject;
begin
  mFake := TFakeMinimalCase.Create;
  mHold := mFake;
  mAnswer := Execute(mHold, '[{"file": "C:\\P\\U.pas", "rule": "empty-except"}]');
  mAnswer.Free;
  Assert.IsTrue(mFake.Request.Neutralize);
  Assert.AreEqual(0, mFake.Request.Line);
end;

procedure TLspMinimalCaseTests.AnswerHasAllFields;
var
  mAnswer: TJSONObject;
  mApplied, mKept: TJSONArray;
begin
  mAnswer := Execute(TFakeMinimalCase.Create, '[{"file": "C:\\P\\U.pas", "rule": "empty-except", "line": 1}]');
  try
    Assert.AreEqual('unit U;'#13#10'end.', mAnswer.GetValue<string>('text'));
    Assert.IsTrue(mAnswer.GetValue<Boolean>('firesStill'));
    Assert.IsTrue(mAnswer.GetValue<Boolean>('reduced'));
    mApplied := mAnswer.GetValue('applied') as TJSONArray;
    mKept := mAnswer.GetValue('kept') as TJSONArray;
    Assert.AreEqual(3, Integer(mApplied.Count));
    Assert.AreEqual('reduce', mApplied.Items[1].Value);
    Assert.AreEqual(1, Integer(mKept.Count));
    Assert.AreEqual('comments', mKept.Items[0].Value);
    Assert.AreEqual(42, mAnswer.GetValue<Integer>('checks'));
    Assert.AreEqual(120, mAnswer.GetValue<Integer>('originalLines'));
    Assert.AreEqual(2, mAnswer.GetValue<Integer>('lines'));
    Assert.AreEqual(1, mAnswer.GetValue<Integer>('findingLine'));
    Assert.AreEqual('Meldung', mAnswer.GetValue<string>('findingMessage'));
    Assert.AreEqual('Weg', mAnswer.GetValue<string>('routine'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspMinimalCaseTests.RuleErrorBecomesInvalidParams;
var
  mFake: TFakeMinimalCase;
begin
  mFake := TFakeMinimalCase.Create;
  mFake.Error := 'Die Regel "x" gibt es nicht';
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams),
    ErrorCodeOf(mFake, '[{"file": "C:\\P\\U.pas", "rule": "x"}]'));
end;

procedure TLspMinimalCaseTests.RefusesMissingArguments;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams), ErrorCodeOf(TFakeMinimalCase.Create, '[]'));
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams), ErrorCodeOf(TFakeMinimalCase.Create, '[1]'));
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams),
    ErrorCodeOf(TFakeMinimalCase.Create, '[{"rule": "empty-except"}]'));
end;

procedure TLspMinimalCaseTests.PassesCompilerCode;
var
  mFake: TFakeMinimalCase;
  mHold: ILspMinimalCase;
  mAnswer: TJSONObject;
begin
  mFake := TFakeMinimalCase.Create;
  mHold := mFake;
  mAnswer := Execute(mHold, '[{"file": "C:\\P\\U.pas", "code": " E2010 ", "line": 4, "snippet": "X := Y;"}]');
  mAnswer.Free;
  Assert.AreEqual('E2010', mFake.Request.Code);
  Assert.AreEqual('', mFake.Request.RuleId);
  Assert.AreEqual('X := Y;', mFake.Request.Snippet);
  Assert.AreEqual(4, mFake.Request.Line);
end;

procedure TLspMinimalCaseTests.RefusesMissingRule;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cInvalidParams),
    ErrorCodeOf(TFakeMinimalCase.Create, '[{"file": "C:\\P\\U.pas", "rule": " "}]'));
end;

procedure TLspMinimalCaseTests.WithoutProviderRequestFails;
begin
  Assert.AreEqual(Integer(TJsonRpcErrorCode.cRequestFailed),
    ErrorCodeOf(nil, '[{"file": "C:\\P\\U.pas", "rule": "empty-except"}]'));
end;

initialization
  TDUnitX.RegisterTestFixture(TLspMinimalCaseTests);

end.
