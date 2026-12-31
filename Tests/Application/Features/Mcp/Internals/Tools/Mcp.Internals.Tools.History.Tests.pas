unit Mcp.Internals.Tools.History.Tests;

// Anmeldung von get_symbol_history (#2641, Zeilen einer Datei #2588) und search_history (#2289): Name und Schema des
// Werkzeugs, ungültige Argumente als Werkzeugfehler, bevor Einstellungen oder Versionsverwaltung gelesen werden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellMcpHistoryToolsTests = class
  public
    [Test]
    procedure RegistersToolWithSchema;
    [Test]
    procedure MissingNameIsToolError;
    [Test]
    procedure LineArgumentErrors;
    [Test]
    procedure LimitOutOfRangeIsToolError;
    [Test]
    procedure UnknownFormatIsToolError;
    [Test]
    procedure RegistersTextHistoryTool;
    [Test]
    procedure TextHistoryArgumentErrors;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Mcp.Internals.Server,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.History;

/// <summary>Server nur mit get_symbol_history; der Kontext hat keine Gruppe, gültige Aufrufe gingen fehl.</summary>
function NewServer: TMcpServer;
var
  mContext: TMcpToolContext;
begin
  Result := TMcpServer.Create('Atlas', '0');
  mContext := Default(TMcpToolContext);
  mContext.Server := Result;
  RegisterSymbolHistoryTool(mContext);
end;

/// <summary>Server nur mit search_history.</summary>
function NewTextServer: TMcpServer;
var
  mContext: TMcpToolContext;
begin
  Result := TMcpServer.Create('Atlas', '0');
  mContext := Default(TMcpToolContext);
  mContext.Server := Result;
  RegisterTextHistoryTool(mContext);
end;

/// <summary>Text der Antwort auf das Werkzeug ATool mit AArguments; AIsError aus isError.</summary>
function CallToolText(const ATool, AArguments: string; out AIsError: Boolean): string;
var
  mServer: TMcpServer;
  mParams: TJSONValue;
  mAnswer: TJSONObject;
begin
  if ATool = 'search_history' then
  begin
    mServer := NewTextServer;
  end
  else
  begin
    mServer := NewServer;
  end;
  try
    mParams := TJSONObject.ParseJSONValue('{"name":"' + ATool + '","arguments":' + AArguments + '}');
    try
      mAnswer := mServer.CallTool(mParams);
      try
        AIsError := mAnswer.GetValue<Boolean>('isError', False);
        Result := mAnswer.GetValue<TJSONArray>('content').Items[0].GetValue<string>('text');
      finally
        mAnswer.Free;
      end;
    finally
      mParams.Free;
    end;
  finally
    mServer.Free;
  end;
end;

/// <summary>Text der Antwort auf get_symbol_history mit AArguments; AIsError aus isError.</summary>
function CallText(const AArguments: string; out AIsError: Boolean): string;
begin
  Result := CallToolText('get_symbol_history', AArguments, AIsError);
end;

procedure TShellMcpHistoryToolsTests.RegistersToolWithSchema;
var
  mServer: TMcpServer;
  mListed: TJSONObject;
  mTools: TJSONArray;
  mSchema: TJSONObject;
begin
  mServer := NewServer;
  try
    mListed := mServer.ListTools;
    try
      mTools := mListed.GetValue<TJSONArray>('tools');
      Assert.AreEqual(1, Integer(mTools.Count));
      Assert.AreEqual('get_symbol_history', mTools.Items[0].GetValue<string>('name'));
      mSchema := mTools.Items[0].GetValue<TJSONObject>('inputSchema');
      Assert.IsNull(mSchema.GetValue('required'), 'name oder path mit line');
      Assert.IsNotNull(mSchema.GetValue<TJSONObject>('properties').GetValue('followMoves'));
      Assert.IsNotNull(mSchema.GetValue<TJSONObject>('properties').GetValue('path'));
      Assert.AreEqual(1, mSchema.GetValue<TJSONObject>('properties').GetValue<TJSONObject>('line').GetValue<Integer>(
        'minimum'));
      Assert.IsNotNull(mSchema.GetValue<TJSONObject>('properties').GetValue('endLine'));
      Assert.AreEqual(200, mSchema.GetValue<TJSONObject>('properties').GetValue<TJSONObject>('limit').GetValue<Integer>(
        'maximum'));
    finally
      mListed.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TShellMcpHistoryToolsTests.MissingNameIsToolError;
var
  mIsError: Boolean;
begin
  Assert.StartsWith('"name"', CallText('{"name":"  "}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.StartsWith('"name"', CallText('{"line":5}', mIsError), 'line ohne path');
  Assert.IsTrue(mIsError);
end;

procedure TShellMcpHistoryToolsTests.LineArgumentErrors;
var
  mIsError: Boolean;
begin
  Assert.StartsWith('"line"', CallText('{"path":"A.pas"}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.StartsWith('"line"', CallText('{"path":"A.pas","line":0}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.StartsWith('"line"', CallText('{"path":"A.pas","line":5,"endLine":4}', mIsError));
  Assert.IsTrue(mIsError);
end;

procedure TShellMcpHistoryToolsTests.LimitOutOfRangeIsToolError;
var
  mIsError: Boolean;
begin
  Assert.StartsWith('"limit"', CallText('{"name":"TFoo.Bar","limit":0}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.StartsWith('"limit"', CallText('{"name":"TFoo.Bar","limit":201}', mIsError));
  Assert.IsTrue(mIsError);
end;

procedure TShellMcpHistoryToolsTests.UnknownFormatIsToolError;
var
  mIsError: Boolean;
begin
  Assert.Contains(CallText('{"name":"TFoo.Bar","format":"xml"}', mIsError), 'markdown');
  Assert.IsTrue(mIsError);
end;

procedure TShellMcpHistoryToolsTests.RegistersTextHistoryTool;
var
  mServer: TMcpServer;
  mListed: TJSONObject;
  mTool: TJSONValue;
  mProperties: TJSONObject;
begin
  mServer := NewTextServer;
  try
    mListed := mServer.ListTools;
    try
      Assert.AreEqual(1, Integer(mListed.GetValue<TJSONArray>('tools').Count));
      mTool := mListed.GetValue<TJSONArray>('tools').Items[0];
      Assert.AreEqual('search_history', mTool.GetValue<string>('name'));
      Assert.AreEqual('["text"]', mTool.GetValue<TJSONObject>('inputSchema').GetValue<TJSONArray>('required').ToJSON);
      mProperties := mTool.GetValue<TJSONObject>('inputSchema').GetValue<TJSONObject>('properties');
      Assert.AreEqual('["text","word","regex"]', mProperties.GetValue<TJSONObject>('mode').GetValue<TJSONArray>(
        'enum').ToJSON);
      Assert.IsNotNull(mProperties.GetValue('path'));
      Assert.IsNotNull(mProperties.GetValue('ignoreCase'));
      Assert.AreEqual('boolean', mProperties.GetValue<TJSONObject>('firstParent').GetValue<string>('type'));
    finally
      mListed.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TShellMcpHistoryToolsTests.TextHistoryArgumentErrors;
var
  mIsError: Boolean;
begin
  Assert.StartsWith('"text"', CallToolText('search_history', '{"text":""}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.StartsWith('"text"', CallToolText('search_history', '{"text":"a\nb"}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.StartsWith('"limit"', CallToolText('search_history', '{"text":"Foo","limit":201}', mIsError));
  Assert.IsTrue(mIsError);
  Assert.Contains(CallToolText('search_history', '{"text":"Foo","mode":"glob"}', mIsError), 'regex');
  Assert.IsTrue(mIsError);
  Assert.Contains(CallToolText('search_history', '{"text":"Foo(?!Bar)","mode":"regex"}', mIsError), '(?!');
  Assert.IsTrue(mIsError, 'Muster, das git nicht kennt');
  Assert.Contains(CallToolText('search_history', '{"text":"Foo","format":"xml"}', mIsError), 'markdown');
  Assert.IsTrue(mIsError);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellMcpHistoryToolsTests);

end.
