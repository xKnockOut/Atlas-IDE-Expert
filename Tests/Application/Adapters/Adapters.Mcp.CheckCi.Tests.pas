unit Adapters.Mcp.CheckCi.Tests;

// Tests des Adapters von check_ci (#3854): Anfrage an TCheckCi, Antwort als Text oder JSON, Fehler des Laufs.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCheckCiAdapterTests = class
  private
    /// <summary>Wurzel des nachgestellten Repositorys mit Tabelle und einem Package.</summary>
    FRoot: string;
  public
    /// <summary>Legt das Repository an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Löscht das Repository.</summary>
    [TearDown]
    procedure TearDown;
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
  System.IOUtils,
  System.JSON,
  Atlas.Tests.TempFolder,
  Mcp.Contract.CheckCi,
  Atlas.Tests.FakeGit,
  Core.CheckCi,
  Core.CheckCi.Plan,
  Adapters.Mcp.CheckCi;

/// <summary>Host mit Repository AFolder; ACalls entscheidet je Aufruf von git, ob er gelingt.</summary>
function Host(const AFolder: string; const ACalls: TFunc<string, Boolean>): TCheckCiHost;
begin
  Result.Git := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    begin
      AOutput := '';
      if AArgs[0] = 'rev-parse' then
      begin
        AOutput := AFolder;
        if AArgs[1] = '--verify' then
        begin
          AOutput := 'def456';
        end;
      end;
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

procedure TMcpCheckCiAdapterTests.Setup;
var
  mFolder: string;
begin
  FRoot := TPath.Combine(TPath.GetTempPath, 'AtlasMcpCheckCi' + TGUID.NewGuid.ToString);
  mFolder := TPath.Combine(FRoot, 'Tools' + PathDelim + 'CI');
  TDirectory.CreateDirectory(mFolder);
  TFile.WriteAllText(TPath.Combine(FRoot, TCheckCiPlan.cTableFile.Replace('/', PathDelim)), '{"scripts":[]}',
    TEncoding.UTF8);
  mFolder := TPath.Combine(FRoot, 'Packages' + PathDelim + 'Atlas.IDE.A');
  TDirectory.CreateDirectory(mFolder);
  TFile.WriteAllText(TPath.Combine(mFolder, 'Atlas.IDE.A.dproj'), '<Project/>', TEncoding.UTF8);
end;

procedure TMcpCheckCiAdapterTests.TearDown;
begin
  TTestTempFolder.Remove(FRoot);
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
  mJson := TJSONObject.ParseJSONValue(TMcpCheckCiAdapter.New(Host(FRoot,
    function(ACall: string): Boolean
    begin
      mCalls := mCalls + [ACall];
      Result := True;
    end)).Run(mQuery, mFailed));
  try
    Assert.IsFalse(mFailed);
    Assert.IsNotNull(mJson);
    Assert.AreEqual('def456', mJson.GetValue<string>('since'));
    Assert.AreEqual('Ordner|rev-parse --show-toplevel', mCalls[0]);
    Assert.AreEqual('v1', mJson.GetValue<string>('sinceRef'));
    Assert.AreEqual(FRoot + '|rev-parse --verify --quiet --end-of-options v1^{commit}', mCalls[1]);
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
  mText := TMcpCheckCiAdapter.New(Host(FRoot,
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
  mText := TMcpCheckCiAdapter.New(Host(FRoot,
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
