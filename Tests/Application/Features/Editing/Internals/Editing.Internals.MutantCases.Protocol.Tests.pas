unit Editing.Internals.MutantCases.Protocol.Tests;

// Befehl atlas.server.mutantCases (#2406): Fälle als JSON mit Werten aller Parameter, Art (values/scaffold) und
// Hinweis, null ohne passende Mutante, Fehler bei falschen Argumenten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMutantCasesProtocolTests = class
  public
    [Test]
    procedure ValuesAsJson;
    [Test]
    procedure ScaffoldHasKindAndHint;
    [Test]
    procedure NullWithoutSuchMutant;
    [Test]
    procedure InvalidArguments;
    [Test]
    procedure UnreadableDocument;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Text.Json,
  Editing.Internals.MutantCases.Protocol;

const
  cUri = 'file:///C:/P/Preise.pas';
  cBreak = #13#10;
  cText = 'unit Preise;' + cBreak + 'interface' + cBreak + 'implementation' + cBreak +
    'function IsSlow(AMs, ASlowMs: Integer): Boolean;' + cBreak + 'begin' + cBreak +
    '  Result := AMs < ASlowMs;' + cBreak + 'end;' + cBreak +
    'procedure Setze(AWert: Integer);' + cBreak + 'begin' + cBreak + '  FZaehler := AWert;' + cBreak + 'end;' +
    cBreak + 'end.';

function Run(const AArguments: string): TJSONValue;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := TMutantCasesProtocol.Execute(mArguments,
      function(const AUri: string; out AText: string): Boolean
      begin
        AText := cText;
        Result := AUri = cUri;
      end, nil);
  finally
    mArguments.Free;
  end;
end;

function CaseAt(AObject: TJSONObject; AIndex: Integer): TJSONObject;
begin
  Result := (AObject.GetValue('cases') as TJSONArray).Items[AIndex] as TJSONObject;
end;

{ TMutantCasesProtocolTests }

procedure TMutantCasesProtocolTests.ValuesAsJson;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
  mValues: TJSONArray;
begin
  mValue := Run('["' + cUri + '", {"operator": "boundary", "original": "<", "replacement": "<=", "line": 5}]');
  try
    mObject := mValue as TJSONObject;
    Assert.AreEqual(cUri, TJsonRead.Text(mObject, 'uri'));
    Assert.AreEqual('IsSlow', TJsonRead.Text(mObject, 'routine'));
    Assert.AreEqual('values', TJsonRead.Text(mObject, 'kind'));
    Assert.AreEqual('', TJsonRead.Text(mObject, 'hint'));
    Assert.Contains(TJsonRead.Text(mObject, 'mutant'), 'AMs <= ASlowMs');
    Assert.AreEqual(3, Integer((mObject.GetValue('line') as TJSONNumber).AsInt), 'Kopf der Routine');
    Assert.AreEqual(1, Integer((mObject.GetValue('cases') as TJSONArray).Count));
    mValues := CaseAt(mObject, 0).GetValue('values') as TJSONArray;
    Assert.AreEqual('1', mValues.Items[0].Value);
    Assert.AreEqual('1', mValues.Items[1].Value);
    Assert.IsTrue((CaseAt(mObject, 0).GetValue('testCase') as TJSONBool).AsBoolean);
  finally
    mValue.Free;
  end;
end;

procedure TMutantCasesProtocolTests.ScaffoldHasKindAndHint;
var
  mValue: TJSONValue;
  mObject: TJSONObject;
begin
  mValue := Run('["' + cUri + '", {"operator": "statement", "original": "FZaehler := AWert", "replacement": "", ' +
    '"line": 9}]');
  try
    mObject := mValue as TJSONObject;
    Assert.AreEqual('scaffold', TJsonRead.Text(mObject, 'kind'));
    Assert.AreNotEqual('', TJsonRead.Text(mObject, 'hint'));
    Assert.AreEqual(1, Integer((mObject.GetValue('cases') as TJSONArray).Count), 'neutraler Fall');
  finally
    mValue.Free;
  end;
end;

procedure TMutantCasesProtocolTests.NullWithoutSuchMutant;
var
  mValue: TJSONValue;
begin
  mValue := Run('["' + cUri + '", {"operator": "boundary", "original": "<", "replacement": "<=", "line": 0}]');
  try
    Assert.IsTrue(mValue is TJSONNull);
  finally
    mValue.Free;
  end;
end;

procedure TMutantCasesProtocolTests.InvalidArguments;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('["' + cUri + '"]').Free;
    end, EJsonRpcError);
  Assert.WillRaise(
    procedure
    begin
      Run('[1, {}]').Free;
    end, EJsonRpcError);
end;

procedure TMutantCasesProtocolTests.UnreadableDocument;
begin
  Assert.WillRaise(
    procedure
    begin
      Run('["file:///C:/P/Anders.pas", {"operator": "boundary", "line": 5}]').Free;
    end, EJsonRpcError);
end;

end.
