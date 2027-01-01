unit Lsp.Adapters.Branches.Tests;

// Befehl atlas.server.branches (#2617): Verzweigungen einer Unit mit den Zielen ihrer Seiten als JSON, fehlende
// URI und nicht lesbare Datei als Fehler.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspBranchesTests = class
  public
    [Test]
    procedure BranchesAsJson;
    [Test]
    procedure TargetsCarryFlags;
    [Test]
    procedure UnitWithoutBranches;
    [Test]
    procedure MissingUriIsError;
    [Test]
    procedure UnreadableFileIsError;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.Branches;

const
  cUri = 'file:///C:/P/Preise.pas';
  cBreak = #13#10;
  cText = 'unit Preise;' + cBreak + 'interface' + cBreak + 'implementation' + cBreak +
    'function Satz(AMenge: Integer): Integer;' + cBreak + 'begin' + cBreak +
    '  if AMenge < 0 then' + cBreak + '    Exit(0);' + cBreak + '  if AMenge >= 100 then' + cBreak +
    '    Result := 10' + cBreak + '  else' + cBreak + '    Result := 0;' + cBreak + 'end;' + cBreak + 'end.';

function Run(const AArguments, AText: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := TLspBranches.Execute(mArguments,
      function(const AUri: string; out AText2: string): Boolean
      begin
        AText2 := AText;
        Result := AUri = cUri;
      end, nil) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

function Branches(AObject: TJSONObject): TJSONArray;
begin
  Result := AObject.GetValue('branches') as TJSONArray;
end;

function Targets(ABranch: TJSONValue): TJSONArray;
begin
  Result := (ABranch as TJSONObject).GetValue('targets') as TJSONArray;
end;

function NumberOf(AValue: TJSONValue; const AName: string): Integer;
begin
  Result := ((AValue as TJSONObject).GetValue(AName) as TJSONNumber).AsInt;
end;

function FlagOf(AValue: TJSONValue; const AName: string): Boolean;
begin
  Result := ((AValue as TJSONObject).GetValue(AName) as TJSONBool).AsBoolean;
end;

{ TLspBranchesTests }

procedure TLspBranchesTests.BranchesAsJson;
var
  mResult: TJSONObject;
  mFirst, mSecond: TJSONObject;
begin
  mResult := Run('["' + cUri + '"]', cText);
  try
    Assert.AreEqual(cUri, mResult.GetValue('uri').Value);
    Assert.AreEqual(2, NumberOf(mResult, 'count'));
    Assert.AreEqual(2, Integer(Branches(mResult).Count));
    mFirst := Branches(mResult).Items[0] as TJSONObject;
    mSecond := Branches(mResult).Items[1] as TJSONObject;
    Assert.AreEqual('if', mFirst.GetValue('kind').Value);
    Assert.AreEqual(5, NumberOf(mFirst, 'line'));
    Assert.AreEqual(2, NumberOf(mFirst, 'character'));
    Assert.AreEqual(7, NumberOf(mSecond, 'line'));
  finally
    mResult.Free;
  end;
end;

procedure TLspBranchesTests.TargetsCarryFlags;
var
  mResult: TJSONObject;
  mTargets: TJSONArray;
begin
  mResult := Run('["' + cUri + '"]', cText);
  try
    // Erster if: Exit im dann-Zweig, danach folgt der zweite if als „sonst“.
    mTargets := Targets(Branches(mResult).Items[0]);
    Assert.AreEqual(2, Integer(mTargets.Count));
    Assert.AreEqual('then', mTargets.Items[0].GetValue<string>('side'));
    Assert.AreEqual(6, NumberOf(mTargets.Items[0], 'line'));
    Assert.IsTrue(FlagOf(mTargets.Items[0], 'exclusive'));
    Assert.IsFalse(FlagOf(mTargets.Items[0], 'implicit'));
    Assert.AreEqual('else', mTargets.Items[1].GetValue<string>('side'));
    Assert.AreEqual(7, NumberOf(mTargets.Items[1], 'line'));
    Assert.IsTrue(FlagOf(mTargets.Items[1], 'implicit'));
    // Zweiter if mit else.
    mTargets := Targets(Branches(mResult).Items[1]);
    Assert.AreEqual(8, NumberOf(mTargets.Items[0], 'line'));
    Assert.AreEqual(10, NumberOf(mTargets.Items[1], 'line'));
    Assert.IsFalse(FlagOf(mTargets.Items[1], 'implicit'));
  finally
    mResult.Free;
  end;
end;

procedure TLspBranchesTests.UnitWithoutBranches;
var
  mResult: TJSONObject;
begin
  mResult := Run('["' + cUri + '"]', 'unit U;' + cBreak + 'interface' + cBreak + 'implementation' + cBreak + 'end.');
  try
    Assert.AreEqual(0, NumberOf(mResult, 'count'));
    Assert.AreEqual(0, Integer(Branches(mResult).Count));
  finally
    mResult.Free;
  end;
end;

procedure TLspBranchesTests.MissingUriIsError;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('[]', cText).Free;
    end, EJsonRpcError);
end;

procedure TLspBranchesTests.UnreadableFileIsError;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('["file:///C:/P/Anders.pas"]', cText).Free;
    end, EJsonRpcError);
end;

end.
