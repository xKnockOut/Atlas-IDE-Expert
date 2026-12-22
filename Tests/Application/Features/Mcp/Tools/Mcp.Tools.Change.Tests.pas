unit Mcp.Tools.Change.Tests;

// get_affected_tests (#1353) mit units (#4053): Das Werkzeug reicht Units, Tiefe und Format an den Host weiter;
// units und base zusammen sind ein Fehler. suggest_commit_message (#2587): Titel und Arbeitsordner erreichen den
// Host, sein Fehler wird zum Fehler des Werkzeugs; split (#2589) erreicht den Host, ohne ist es aus.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpToolsChangeTests = class
  public
    [Test]
    procedure UnitsReachTheHost;
    [Test]
    procedure UnitsAndBaseExcludeEachOther;
    [Test]
    procedure CommitTitleReachesTheHost;
    [Test]
    procedure CommitMessageErrorIsToolError;
    [Test]
    procedure SplitReachesTheHost;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Mcp.Server,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.CommitMessage,
  Mcp.Tools.Context,
  Mcp.Tools.Change;

type
  /// <summary>Merkt sich die letzte Anfrage.</summary>
  TFakeAffectedTests = class(TInterfacedObject, IMcpAffectedTests)
  private
    FLast: ^TMcpAffectedQuery;
  public
    constructor Create(ALast: Pointer);
    function Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
  end;

constructor TFakeAffectedTests.Create(ALast: Pointer);
begin
  inherited Create;
  FLast := ALast;
end;

function TFakeAffectedTests.Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
begin
  FLast^ := AQuery;
  AText := 'Bericht';
  AError := '';
  Result := True;
end;

type
  /// <summary>Merkt sich die letzte Anfrage; mit leerem Titel ein Fehler.</summary>
  TFakeCommitMessage = class(TInterfacedObject, IMcpCommitMessage)
  private
    FLast: ^TMcpCommitMessageQuery;
  public
    constructor Create(ALast: Pointer);
    function Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
  end;

constructor TFakeCommitMessage.Create(ALast: Pointer);
begin
  inherited Create;
  FLast := ALast;
end;

function TFakeCommitMessage.Suggest(const AQuery: TMcpCommitMessageQuery; out AText, AError: string): Boolean;
begin
  FLast^ := AQuery;
  Result := AQuery.Title <> '';
  AText := '';
  AError := 'kein Repository';
  if Result then
  begin
    AText := 'Vorschlag';
    AError := '';
  end;
end;

/// <summary>Antwort von AName mit den Argumenten AArguments (JSON) als Text; AContext bringt die Adapter.</summary>
function CallTool(var AContext: TMcpToolContext; const AName, AArguments: string): string;
var
  mServer: TMcpServer;
  mParams, mCalled: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    AContext.Server := mServer;
    AContext.Root := 'C:\Projekt';
    RegisterAffectedTestsTool(AContext);
    RegisterCommitMessageTool(AContext);
    mParams := TJSONObject.Create;
    try
      mParams.AddPair('name', AName);
      mParams.AddPair('arguments', TJsonRead.ParseObject(AArguments));
      mCalled := mServer.CallTool(mParams);
      try
        Result := mCalled.ToJSON;
      finally
        mCalled.Free;
      end;
    finally
      mParams.Free;
    end;
  finally
    mServer.Free;
  end;
end;

/// <summary>Antwort von get_affected_tests mit den Argumenten AArguments (JSON) als Text.</summary>
function Call(const AArguments: string; out AQuery: TMcpAffectedQuery): string;
var
  mContext: TMcpToolContext;
begin
  AQuery := Default(TMcpAffectedQuery);
  mContext := Default(TMcpToolContext);
  mContext.Adapters.AffectedTests := TFakeAffectedTests.Create(@AQuery);
  Result := CallTool(mContext, 'get_affected_tests', AArguments);
end;

/// <summary>Antwort von suggest_commit_message mit den Argumenten AArguments (JSON) als Text.</summary>
function CallCommit(const AArguments: string; out AQuery: TMcpCommitMessageQuery): string;
var
  mContext: TMcpToolContext;
begin
  AQuery := Default(TMcpCommitMessageQuery);
  mContext := Default(TMcpToolContext);
  mContext.Adapters.CommitMessage := TFakeCommitMessage.Create(@AQuery);
  Result := CallTool(mContext, 'suggest_commit_message', AArguments);
end;

{ TMcpToolsChangeTests }

procedure TMcpToolsChangeTests.UnitsReachTheHost;
var
  mQuery: TMcpAffectedQuery;
begin
  Assert.Contains(Call('{"units":["Kasse","Lager/Lager.pas"],"depth":2,"format":"fpclist"}', mQuery), 'Bericht');
  Assert.AreEqual('Kasse,Lager/Lager.pas', string.Join(',', mQuery.Units));
  Assert.AreEqual(2, mQuery.Depth);
  Assert.AreEqual('fpclist', mQuery.Format);
  Assert.AreEqual('C:\Projekt', mQuery.Root);
end;

procedure TMcpToolsChangeTests.UnitsAndBaseExcludeEachOther;
var
  mQuery: TMcpAffectedQuery;
  mText: string;
begin
  mText := Call('{"units":["Kasse"],"base":"main"}', mQuery);
  Assert.Contains(mText, '"isError":true');
  Assert.Contains(mText, 'units');
  Assert.AreEqual(0, Integer(Length(mQuery.Units)), 'nicht beim Host angekommen');
end;

procedure TMcpToolsChangeTests.CommitTitleReachesTheHost;
var
  mQuery: TMcpCommitMessageQuery;
begin
  Assert.Contains(CallCommit('{"title":"Kasse: Belege (#412)"}', mQuery), 'Vorschlag');
  Assert.AreEqual('Kasse: Belege (#412)', mQuery.Title);
  Assert.AreEqual('C:\Projekt', mQuery.Root);
end;

procedure TMcpToolsChangeTests.CommitMessageErrorIsToolError;
var
  mQuery: TMcpCommitMessageQuery;
  mText: string;
begin
  mText := CallCommit('{}', mQuery);
  Assert.Contains(mText, '"isError":true');
  Assert.Contains(mText, 'kein Repository');
end;

procedure TMcpToolsChangeTests.SplitReachesTheHost;
var
  mQuery: TMcpCommitMessageQuery;
begin
  CallCommit('{"title":"T"}', mQuery);
  Assert.IsFalse(mQuery.Split, 'ohne split');
  CallCommit('{"split":true}', mQuery);
  Assert.IsTrue(mQuery.Split, 'mit split');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsChangeTests);

end.
