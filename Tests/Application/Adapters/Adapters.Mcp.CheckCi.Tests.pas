unit Adapters.Mcp.CheckCi.Tests;

// Tests des Adapters von check_ci (#3854): Anfrage an TCheckCi, Antwort als Text oder JSON, Fehler des Laufs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCheckCiAdapterTests = class
  public
    /// <summary>Ordner, Stand und Packages kommen beim Host an; JSON auf Wunsch.</summary>
    [Test]
    procedure PassesQueryAndAnswersJson;
    /// <summary>Ohne Git-Repository: Fehler mit Grund im Text.</summary>
    [Test]
    procedure ReportsFailure;
    /// <summary>get_generated_files (#3855): Ordner kommt beim Host an, ohne Repository ein Fehler.</summary>
    [Test]
    procedure GeneratedFilesReportsFailure;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Mcp.Contract.CheckCi,
  Atlas.Tests.FakeGit,
  Core.CheckCi,
  Adapters.Mcp.CheckCi;

function Host(const ACalls: TFunc<string, Boolean>): TCheckCiHost;
begin
  Result.Git := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := '';
      Result := ACalls(ARoot + '|' + string.Join(' ', AArgs));
    end);
  Result.Check :=
    function(const AProject: string; out AJson, AError: string): Boolean
    begin
      AJson := '{"files":[]}';
      AError := '';
      Result := True;
    end;
end;

procedure TMcpCheckCiAdapterTests.PassesQueryAndAnswersJson;
var
  mCalls: TArray<string>;
  mQuery: TMcpCheckCiQuery;
  mFailed: Boolean;
  mJson: TJSONValue;
begin
  mCalls := nil;
  mQuery := Default(TMcpCheckCiQuery);
  mQuery.Root := 'Ordner';
  mQuery.Since := 'v1';
  mQuery.Packages := ['Atlas.IDE.A'];
  mQuery.Json := True;
  mJson := TJSONObject.ParseJSONValue(TMcpCheckCiAdapter.New(Host(
    function(ACall: string): Boolean
    begin
      mCalls := mCalls + [ACall];
      Result := True;
    end)).Run(mQuery, mFailed));
  try
    Assert.IsFalse(mFailed);
    Assert.IsNotNull(mJson);
    Assert.AreEqual('v1', mJson.GetValue<string>('since'));
    Assert.AreEqual('Ordner|rev-parse --show-toplevel', mCalls[0]);
  finally
    mJson.Free;
  end;
end;

procedure TMcpCheckCiAdapterTests.ReportsFailure;
var
  mQuery: TMcpCheckCiQuery;
  mFailed: Boolean;
  mText: string;
begin
  mQuery := Default(TMcpCheckCiQuery);
  mQuery.Root := 'Ordner';
  mText := TMcpCheckCiAdapter.New(Host(
    function(ACall: string): Boolean
    begin
      Result := False;
    end)).Run(mQuery, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, 'Ordner');
end;

procedure TMcpCheckCiAdapterTests.GeneratedFilesReportsFailure;
var
  mQuery: TMcpCheckCiQuery;
  mFailed: Boolean;
  mCalls: TArray<string>;
  mText: string;
begin
  mCalls := nil;
  mQuery := Default(TMcpCheckCiQuery);
  mQuery.Root := 'Ordner';
  mQuery.Json := True;
  mText := TMcpCheckCiAdapter.New(Host(
    function(ACall: string): Boolean
    begin
      mCalls := mCalls + [ACall];
      Result := False;
    end)).GeneratedFiles(mQuery, mFailed);
  Assert.IsTrue(mFailed);
  Assert.Contains(mText, 'Ordner');
  Assert.AreEqual('Ordner|rev-parse --show-toplevel', mCalls[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCheckCiAdapterTests);

end.
