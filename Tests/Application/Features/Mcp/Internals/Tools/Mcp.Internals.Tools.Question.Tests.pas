unit Mcp.Internals.Tools.Question.Tests;

// Tests für ask_user und die Rückfragen anderer Werkzeuge: zuerst über den Client, sonst in der IDE, abschaltbar über
// mcp.confirm; dazu die Zustimmung zum Öffnen eines Projekts nach mcp.openProjects.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Tests.McpToolBench,
  Mcp.Internals.EditTools;

type
  [TestFixture]
  TMcpToolsQuestionTests = class
  private
    FBench: TMcpToolBench;
    FEdit: TMcpEditTools;
    /// <summary>Server mit AConfirm (mcp.confirm) und AOpenProjects (mcp.openProjects); FEdit bekommt den Weg
    /// für Rückfragen.</summary>
    procedure Prepare(AConfirm: Boolean; const AOpenProjects: string);
    /// <summary>Der Client meldet elicitation und antwortet auf jede Frage mit AAnswer.</summary>
    procedure ClientAnswers(const AAnswer: string);
    /// <summary>Darf App.dproj geöffnet werden? Der Grund steht sonst in AReason.</summary>
    function MayOpen(out AReason: string): Boolean;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AskUserReachesIde;
    [Test]
    procedure EditAsksInIde;
    /// <summary>Bietet der Client Rückfragen an, geht die Frage an ihn und nicht an die IDE.</summary>
    [Test]
    procedure EditAsksClientFirst;
    [Test]
    procedure ConfirmOffAsksNobody;
    /// <summary>mcp.openProjects gilt unabhängig von mcp.confirm.</summary>
    [Test]
    procedure OpeningFollowsPolicy;
    [Test]
    procedure CandidatesAreProjectsOfFolder;
  end;

implementation

uses
  Mcp.Internals.Settings,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.JsonRpc.Contract.Outgoing,
  Atlas.Tests.OutgoingFake,
  Atlas.Tests.TempFolder,
  Mcp.Internals.Confirm,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.Question;

const
  cState = '"projects":["C:\\P\\App.dproj"],"activeProject":"C:\\P\\App.dproj"';
  cInitialize = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{"elicitation":{}}}}';

{ TMcpToolsQuestionTests }

procedure TMcpToolsQuestionTests.Prepare(AConfirm: Boolean; const AOpenProjects: string);
var
  mSettings: TServerSettings;
  mMcp: TMcpSettings;
  mContext: TMcpToolContext;
begin
  TearDown;
  mSettings := TServerSettings.Default;
  mMcp := TMcpSettings.Defaults;
  mMcp.Confirm := AConfirm;
  mMcp.OpenProjects := AOpenProjects;
  mMcp.StoreIn(mSettings);
  FBench := TMcpToolBench.Create(mSettings);
  FEdit := TMcpEditTools.Create(TSymbolIndex.Create, nil, nil, nil, nil);
  mContext := FBench.NewContext;
  mContext.Edit := FEdit;
  RegisterQuestionTools(mContext);
end;

procedure TMcpToolsQuestionTests.TearDown;
begin
  FreeAndNil(FEdit);
  FreeAndNil(FBench);
end;

procedure TMcpToolsQuestionTests.ClientAnswers(const AAnswer: string);
var
  mDispatcher: TJsonRpcDispatcher;
  mRequest: TJSONObject;
begin
  mDispatcher := TJsonRpcDispatcher.Create;
  try
    FBench.Server.Attach(mDispatcher);
    mRequest := TJSONObject.ParseJSONValue(cInitialize) as TJSONObject;
    try
      mDispatcher.DispatchMessage(mRequest).Free;
    finally
      mRequest.Free;
    end;
  finally
    mDispatcher.Free;
  end;
  FBench.Server.Outgoing := TFixedOutgoing.Create(TJsonRpcOutgoingOutcome.Answered,
    '{"result":{"action":"accept","content":{"answer":"' + AAnswer + '"}}}');
end;

function TMcpToolsQuestionTests.MayOpen(out AReason: string): Boolean;
begin
  Result := IdeOpenOf(FBench.NewContext).MayOpen('C:\P\App.dproj', AReason);
end;

procedure TMcpToolsQuestionTests.AskUserReachesIde;
begin
  Prepare(True, 'ask');
  Assert.Contains(FBench.Text('ask_user', '{"question":"Welche?"}'), 'Keine IDE mit Atlas offen');
  FBench.Plugin.Publish(cState);
  FBench.Plugin.Answer := '{"status":"answered","answer":"B"}';
  Assert.AreEqual('Antwort des Benutzers: B', FBench.Text('ask_user', '{"question":"Welche?","options":["A","B"]}'));
  Assert.Contains(FBench.Plugin.LastRequest, 'Welche?');
end;

procedure TMcpToolsQuestionTests.EditAsksInIde;
begin
  Prepare(True, 'ask');
  Assert.AreEqual(TMcpConfirm.cNotAsked, FEdit.Choose('Umbenennen?', ['Ja', 'Nein']), 'ohne IDE');
  FBench.Plugin.Publish(cState);
  FBench.Plugin.Answer := '{"status":"answered","answer":"Nein"}';
  Assert.AreEqual(1, FEdit.Choose('Umbenennen?', ['Ja', 'Nein']));
  FBench.Plugin.Answer := '{"status":"declined"}';
  Assert.AreEqual(TMcpConfirm.cNoAnswer, FEdit.Choose('Umbenennen?', ['Ja', 'Nein']));
end;

procedure TMcpToolsQuestionTests.EditAsksClientFirst;
begin
  Prepare(True, 'ask');
  FBench.Plugin.Publish(cState);
  FBench.Plugin.Answer := '{"status":"answered","answer":"Nein"}';
  ClientAnswers('Ja');
  Assert.AreEqual(0, FEdit.Choose('Umbenennen?', ['Ja', 'Nein']));
  Assert.AreEqual('', FBench.Plugin.LastRequest);
end;

procedure TMcpToolsQuestionTests.ConfirmOffAsksNobody;
begin
  Prepare(False, 'ask');
  FBench.Plugin.Publish(cState);
  FBench.Plugin.Answer := '{"status":"answered","answer":"Ja"}';
  Assert.AreEqual(TMcpConfirm.cNotAsked, FEdit.Choose('Umbenennen?', ['Ja', 'Nein']));
  Assert.AreEqual('', FBench.Plugin.LastRequest);
end;

procedure TMcpToolsQuestionTests.OpeningFollowsPolicy;
var
  mReason: string;
begin
  Prepare(False, 'always');
  Assert.IsTrue(MayOpen(mReason));
  Prepare(False, 'never');
  Assert.IsFalse(MayOpen(mReason));
  Assert.Contains(mReason, 'App.dproj');
  Prepare(False, 'ask');
  Assert.IsFalse(MayOpen(mReason), 'niemand da');
  FBench.Plugin.Publish(cState);
  FBench.Plugin.Answer := '{"status":"declined"}';
  Assert.IsFalse(MayOpen(mReason), 'abgelehnt');
  Assert.Contains(FBench.Plugin.LastRequest, 'App.dproj', 'trotz mcp.confirm = false gefragt');
end;

procedure TMcpToolsQuestionTests.CandidatesAreProjectsOfFolder;
var
  mContext: TMcpToolContext;
  mFolder: string;
begin
  Prepare(True, 'ask');
  mFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Frage-' + TGUID.NewGuid.ToString.Substring(1, 8));
  ForceDirectories(TPath.Combine(mFolder, 'Teil'));
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Teil' + PathDelim + 'App.dproj'), '<Project/>');
    TFile.WriteAllText(TPath.Combine(mFolder, 'App.dpr'), 'program App;');
    mContext := FBench.NewContext;
    mContext.Root := mFolder;
    Assert.AreEqual(TPath.Combine(mFolder, 'Teil' + PathDelim + 'App.dproj'),
      string.Join('|', IdeOpenOf(mContext).Candidates()));
  finally
    TTestTempFolder.Remove(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsQuestionTests);

end.
