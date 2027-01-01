unit Editing.Internals.ReorderMember.Protocol.Tests;

// Befehl atlas.server.reorderMember (#2373): Argumente, Antwort und Fehler.

interface

uses
  DUnitX.TestFramework,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract;

type
  [TestFixture]
  TReorderMemberProtocolTests = class
  private
    FStore: IDocumentStore;
    function Run(ASource, ATarget: Integer; const AOptions: string): TJSONObject;
    procedure ExpectError(const AArgumentsJson: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersWithEdit;
    [Test]
    procedure DescendantAnswersMoveMember;
    [Test]
    procedure RejectionGivesError;
    [Test]
    procedure MissingArgumentsGiveError;
    [Test]
    procedure UnknownDocumentGivesError;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Editing.Internals.ReorderMember.Protocol;

const
  cMainFile = 'C:\P\Reihe.pas';
  // Zeilen: 5 A, 6 B, 8 C, 11 D (TBar).
  cText =
    'unit Reihe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '  private'#10 +
    '    procedure A;'#10 +
    '    procedure B;'#10 +
    '  public'#10 +
    '    procedure C;'#10 +
    '  end;'#10 +
    '  TBar = class(TFoo)'#10 +
    '    procedure D;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    #10'procedure TFoo.A;'#10'begin'#10'end;'#10 +
    #10'procedure TFoo.B;'#10'begin'#10'end;'#10 +
    #10'procedure TFoo.C;'#10'begin'#10'end;'#10 +
    #10'procedure TBar.D;'#10'begin'#10'end;'#10 +
    #10'end.';

/// <summary>Position {line, character} als JSON-Text.</summary>
function PositionJson(ALine: Integer): string;
begin
  Result := Format('{"line": %d, "character": 14}', [ALine]);
end;

{ TReorderMemberProtocolTests }

function TReorderMemberProtocolTests.Run(ASource, ATarget: Integer; const AOptions: string): TJSONObject;
var
  mUri, mJson: string;
  mArguments: TJSONArray;
  mReply: TJSONValue;
begin
  mUri := TDocumentUris.FromPath(cMainFile);
  FStore.Close(mUri);
  FStore.Open(mUri, 'delphi', 1, cText);
  mJson := Format('["%s", %s, %s', [mUri, PositionJson(ASource), PositionJson(ATarget)]);
  if AOptions <> '' then
  begin
    mJson := mJson + ', ' + AOptions;
  end;
  mArguments := TJSONObject.ParseJSONValue(mJson + ']') as TJSONArray;
  try
    mReply := TReorderMemberProtocol.Execute(FStore, nil, mArguments);
  finally
    mArguments.Free;
  end;
  Assert.IsTrue(mReply is TJSONObject);
  Result := TJSONObject(mReply);
end;

procedure TReorderMemberProtocolTests.ExpectError(const AArgumentsJson: string);
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue(AArgumentsJson) as TJSONArray;
  try
    Assert.WillRaise(
      procedure
      begin
        TReorderMemberProtocol.Execute(FStore, nil, mArguments).Free;
      end,
      EJsonRpcError);
  finally
    mArguments.Free;
  end;
end;

procedure TReorderMemberProtocolTests.Setup;
begin
  FStore := TDocumentStore.Create;
end;

procedure TReorderMemberProtocolTests.TearDown;
begin
  FStore := nil;
end;

procedure TReorderMemberProtocolTests.AnswersWithEdit;
var
  mReply: TJSONObject;
begin
  mReply := Run(5, 8, '{"after": true, "mode": "declaration"}');
  try
    Assert.AreEqual('A', mReply.GetValue<string>('name'));
    Assert.AreEqual('C', mReply.GetValue<string>('target'));
    Assert.AreEqual('', mReply.GetValue<string>('moveMember'));
    Assert.AreEqual('private', mReply.GetValue<string>('from'));
    Assert.AreEqual('public', mReply.GetValue<string>('to'));
    Assert.IsTrue(mReply.GetValue<Boolean>('visibilityChanged'));
    Assert.IsTrue(mReply.GetValue<Boolean>('bodyMoved'));
    Assert.IsTrue(mReply.GetValue('edit') is TJSONObject);
  finally
    mReply.Free;
  end;
  mReply := Run(5, 8, '{"after": true, "declarationOnly": true}');
  try
    Assert.IsFalse(mReply.GetValue<Boolean>('bodyMoved'), 'nur Deklaration');
  finally
    mReply.Free;
  end;
end;

procedure TReorderMemberProtocolTests.DescendantAnswersMoveMember;
var
  mReply: TJSONObject;
begin
  mReply := Run(5, 11, '');
  try
    Assert.AreEqual('down', mReply.GetValue<string>('moveMember'));
    Assert.AreEqual('TBar', mReply.GetValue<string>('target'));
    Assert.IsNull(mReply.GetValue('edit'));
  finally
    mReply.Free;
  end;
end;

procedure TReorderMemberProtocolTests.RejectionGivesError;
var
  mUri: string;
begin
  mUri := TDocumentUris.FromPath(cMainFile);
  FStore.Close(mUri);
  FStore.Open(mUri, 'delphi', 1, cText);
  ExpectError(Format('["%s", %s, %s]', [mUri, PositionJson(5), PositionJson(6)]));
end;

procedure TReorderMemberProtocolTests.MissingArgumentsGiveError;
begin
  ExpectError('["file:///C:/P/Reihe.pas", {"line": 5, "character": 4}]');
end;

procedure TReorderMemberProtocolTests.UnknownDocumentGivesError;
begin
  ExpectError('["file:///C:/P/Fehlt.pas", {"line": 5, "character": 4}, {"line": 6, "character": 4}]');
end;

initialization
  TDUnitX.RegisterTestFixture(TReorderMemberProtocolTests);

end.
