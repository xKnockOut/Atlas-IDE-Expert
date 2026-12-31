unit Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub.Tests;

// GitHub-Teil von „Issue anlegen …“ (#2137) gegen eine Fake-Transportschicht:
// Adressen, Vorlagen aus der Arbeitskopie und aus dem Repository (base64),
// Meilensteine, Issue-Typen (Repository, sonst Organisation), Issue-Felder,
// Prüfung der Feldwerte, Rumpf des POST mit milestone, type und
// issue_field_values und was GitHub nicht übernommen hat.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubNewIssueTests = class
  private
    FDir: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UrlsOfRepositoryAndOrganisation;
    [Test]
    procedure ParsesListingAndBase64Content;
    [Test]
    procedure ParsesMilestonesTypesAndFields;
    [Test]
    procedure ValidValueByKind;
    [Test]
    procedure AddToMergesLabelsAndAddsMilestoneTypeFields;
    [Test]
    procedure AddToWithEmptyDraftAddsNothing;
    [Test]
    procedure DroppedComparesResponse;
    [Test]
    procedure LoadPrefersLocalFiles;
    [Test]
    procedure LoadReadsTemplatesFromRepository;
    [Test]
    procedure LoadWithoutTemplatesSkipsContents;
    [Test]
    procedure LocalFilesSearchUpToRepositoryRoot;
    [Test]
    procedure AddToProjectsWithoutSendFailsAll;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Internals.Files.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueGitHub,
  Atlas.Tests.TempFolder;

const
  cRepo = 'https://api.github.com/repos/acme/kasse';
  cOrg = 'https://api.github.com/orgs/acme';
  cTimeoutMs = 10000;
  /// <summary>"name: Frage / body: input a mit Beschriftung Ä" als base64 mit Zeilenumbruch wie bei GitHub.
  /// </summary>
  cContent = '{"encoding":"base64","content":"bmFtZTogRnJhZ2UKYm9keToKICAtIHR5cGU6IGlu\n' +
    'cHV0CiAgICBpZDogYQogICAgYXR0cmlidXRlczoKICAgICAgbGFiZWw6IMOECg=="}';
  cListing = '[{"type":"file","name":"frage.yml"},{"type":"dir","name":"alt"},{"type":"file","name":"config.yml"},' +
    '{"type":"file","name":"liesmich.txt"}]';
  cConfig = '{"encoding":"base64","content":"YmxhbmtfaXNzdWVzX2VuYWJsZWQ6IGZhbHNlCg=="}';
  cFields = '[{"id":11,"name":"Kunde","data_type":"text"},{"id":12,"name":"Aufwand","data_type":"number"},' +
    '{"id":13,"name":"Termin","data_type":"date"},{"id":14,"name":"Bereich","data_type":"single_select",' +
    '"options":[{"name":"Kasse"},{"name":"Lager"}]},{"id":15,"name":"Mehrfach","data_type":"multi_select"},' +
    '{"name":"ohne Kennung","data_type":"text"}]';

type
  TFakeTransport = class(TInterfacedObject, IAtlasCiTransport)
  private
    FUrls: TArray<string>;
    FTexts: TArray<string>;
  public
    Calls: TArray<string>;
    destructor Destroy; override;
    /// <summary>GET auf genau AUrl antwortet 200 mit AText; alles andere 404.</summary>
    procedure Reply(const AUrl, AText: string);
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
  end;

{ TFakeTransport }

destructor TFakeTransport.Destroy;
begin
  FUrls := nil;
  FTexts := nil;
  Calls := nil;
  inherited Destroy;
end;

procedure TFakeTransport.Reply(const AUrl, AText: string);
begin
  FUrls := FUrls + [AUrl];
  FTexts := FTexts + [AText];
end;

function TFakeTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
var
  mIndex: Integer;
begin
  Calls := Calls + [AUrl];
  AError := TAtlasCiFetchError.None;
  AStatus := 404;
  AText := '';
  Result := True;
  for mIndex := 0 to High(FUrls) do
  begin
    if FUrls[mIndex] = AUrl then
    begin
      AStatus := 200;
      AText := FTexts[mIndex];
      Exit;
    end;
  end;
end;

function Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'acme/kasse', '');
end;

function Field(AId: Int64; AKind: TAtlasIssueFieldKind; const AOptions: TArray<string>): TAtlasGitHubIssueField;
begin
  Result := Default(TAtlasGitHubIssueField);
  Result.Id := AId;
  Result.Name := 'Feld';
  Result.Kind := AKind;
  Result.Options := AOptions;
end;

procedure WriteFile(const AFileName, AText: string);
begin
  ForceDirectories(ExtractFileDir(AFileName));
  TFile.WriteAllText(AFileName, AText, TEncoding.UTF8);
end;

{ TAtlasGitHubNewIssueTests }

procedure TAtlasGitHubNewIssueTests.Setup;
begin
  FDir := TPath.Combine(TPath.GetTempPath, 'AtlasIssueForms-' + TGUID.NewGuid.ToString);
end;

procedure TAtlasGitHubNewIssueTests.TearDown;
begin
  TTestTempFolder.Remove(FDir);
end;

procedure TAtlasGitHubNewIssueTests.UrlsOfRepositoryAndOrganisation;
var
  mEmpty: TAtlasTrackerTarget;
begin
  Assert.AreEqual('https://github.com/acme/kasse', TAtlasGitHubNewIssue.RepositoryPage(Target));
  Assert.AreEqual(cRepo + '/contents/.github/ISSUE_TEMPLATE',
    TAtlasGitHubNewIssue.ContentsUrl(Target, TAtlasIssueForms.cFolder));
  Assert.AreEqual(cRepo + '/milestones?state=open&sort=due_on&per_page=100',
    TAtlasGitHubNewIssue.MilestonesUrl(Target));
  Assert.AreEqual(cRepo + '/issue-types,' + cOrg + '/issue-types',
    string.Join(',', TAtlasGitHubNewIssue.IssueTypesUrls(Target)));
  Assert.AreEqual(cRepo + '/issue-fields,' + cOrg + '/issue-fields',
    string.Join(',', TAtlasGitHubNewIssue.IssueFieldsUrls(Target)));
  mEmpty := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'ohne-slash', '');
  Assert.AreEqual('', TAtlasGitHubNewIssue.MilestonesUrl(mEmpty));
  Assert.AreEqual(0, Integer(Length(TAtlasGitHubNewIssue.IssueTypesUrls(mEmpty))));
end;

procedure TAtlasGitHubNewIssueTests.ParsesListingAndBase64Content;
var
  mText: string;
begin
  Assert.AreEqual('frage.yml,config.yml,liesmich.txt', string.Join(',',
    TAtlasGitHubNewIssue.ParseListing(cListing)), 'nur Dateien');
  Assert.AreEqual(0, Integer(Length(TAtlasGitHubNewIssue.ParseListing('{"message":"Not Found"}'))));
  Assert.IsTrue(TAtlasGitHubNewIssue.ParseContent(cContent, mText));
  Assert.IsTrue(mText.StartsWith('name: Frage' + #10 + 'body:'));
  Assert.IsTrue(mText.EndsWith('label: Ä' + #10), 'UTF-8');
  // „name: gr“ $FC „n“: kein UTF-8, als ANSI gelesen (#4595); TEncoding.UTF8 wirft dabei in Delphi.
  Assert.IsTrue(TAtlasGitHubNewIssue.ParseContent('{"encoding":"base64","content":"bmFtZTogZ3L8bg=="}', mText));
  Assert.IsTrue(mText.StartsWith('name: gr'));
  Assert.AreEqual(0, Pos(#$FFFD, mText), 'lesbar');
  Assert.IsFalse(TAtlasGitHubNewIssue.ParseContent('{"encoding":"none","content":"x"}', mText));
  Assert.IsFalse(TAtlasGitHubNewIssue.ParseContent('{"encoding":"base64","content":"%%"}', mText));
end;

procedure TAtlasGitHubNewIssueTests.ParsesMilestonesTypesAndFields;
var
  mMilestones: TArray<TAtlasGitHubMilestone>;
  mTypes: TArray<string>;
  mFields: TArray<TAtlasGitHubIssueField>;
begin
  Assert.IsTrue(TAtlasGitHubNewIssue.ParseMilestones('[{"number":3,"title":"v2.2.0"},{"number":0,"title":"x"},' +
    '{"number":4,"title":""},{"number":5,"title":"v2.3.0","due_on":"2026-11-20T08:00:00Z","open_issues":4,' +
    '"closed_issues":41,"html_url":"https://github.com/beispiel/atlas/milestone/5"}]', mMilestones));
  Assert.AreEqual(2, Integer(Length(mMilestones)));
  Assert.AreEqual(3, mMilestones[0].Number);
  Assert.AreEqual('v2.2.0', mMilestones[0].Title);
  Assert.AreEqual(Double(0), Double(mMilestones[0].DueOn), 0, 'ohne Datum');
  Assert.AreEqual('2026-11-20 08:00', FormatDateTime('yyyy-mm-dd hh":"nn', mMilestones[1].DueOn), 'UTC');
  Assert.AreEqual(4, mMilestones[1].OpenCount);
  Assert.AreEqual(41, mMilestones[1].ClosedCount);
  Assert.AreEqual('https://github.com/beispiel/atlas/milestone/5', mMilestones[1].Page);
  Assert.IsFalse(TAtlasGitHubNewIssue.ParseMilestones('{"message":"Not Found"}', mMilestones));
  Assert.IsTrue(TAtlasGitHubNewIssue.ParseIssueTypes('[{"name":"Bug","is_enabled":true},' +
    '{"name":"Alt","is_enabled":false},{"name":"Task"}]', mTypes));
  Assert.AreEqual('Bug,Task', string.Join(',', mTypes));
  Assert.IsTrue(TAtlasGitHubNewIssue.ParseIssueFields(cFields, mFields));
  Assert.AreEqual(4, Integer(Length(mFields)), 'ohne Mehrfachauswahl und ohne Kennung');
  Assert.AreEqual(Int64(12), mFields[1].Id);
  Assert.AreEqual<TAtlasIssueFieldKind>(TAtlasIssueFieldKind.Number, mFields[1].Kind);
  Assert.AreEqual<TAtlasIssueFieldKind>(TAtlasIssueFieldKind.Date, mFields[2].Kind);
  Assert.AreEqual<TAtlasIssueFieldKind>(TAtlasIssueFieldKind.SingleSelect, mFields[3].Kind);
  Assert.AreEqual('Kasse,Lager', string.Join(',', mFields[3].Options));
end;

procedure TAtlasGitHubNewIssueTests.ValidValueByKind;
var
  mSelect: TAtlasGitHubIssueField;
begin
  Assert.IsTrue(TAtlasGitHubNewIssue.ValidValue(Field(1, TAtlasIssueFieldKind.Number, nil), '2.5'));
  Assert.IsFalse(TAtlasGitHubNewIssue.ValidValue(Field(1, TAtlasIssueFieldKind.Number, nil), 'zwei'));
  Assert.IsTrue(TAtlasGitHubNewIssue.ValidValue(Field(1, TAtlasIssueFieldKind.Date, nil), '2026-11-13'));
  Assert.IsFalse(TAtlasGitHubNewIssue.ValidValue(Field(1, TAtlasIssueFieldKind.Date, nil), '13.11.2026'));
  Assert.IsFalse(TAtlasGitHubNewIssue.ValidValue(Field(1, TAtlasIssueFieldKind.Date, nil), '2026-13-40'));
  mSelect := Field(1, TAtlasIssueFieldKind.SingleSelect, TArray<string>.Create('Kasse', 'Lager'));
  Assert.IsTrue(TAtlasGitHubNewIssue.ValidValue(mSelect, 'kasse'));
  Assert.IsFalse(TAtlasGitHubNewIssue.ValidValue(mSelect, 'Büro'));
  Assert.IsTrue(TAtlasGitHubNewIssue.ValidValue(mSelect, ''), 'leer passt immer');
  Assert.IsTrue(TAtlasGitHubNewIssue.ValidValue(Field(1, TAtlasIssueFieldKind.Text, nil), 'frei'));
end;

procedure TAtlasGitHubNewIssueTests.AddToMergesLabelsAndAddsMilestoneTypeFields;
var
  mRoot: TJSONObject;
  mDraft: TAtlasGitHubDraft;
begin
  mDraft := TAtlasGitHubDraft.Empty;
  mDraft.Labels := TArray<string>.Create('Bug', 'triage');
  mDraft.Assignees := TArray<string>.Create('anna');
  mDraft.Milestone := 3;
  mDraft.IssueType := 'Bug';
  mDraft.FieldValues := [TAtlasGitHubFieldValue.Create(Field(12, TAtlasIssueFieldKind.Number, nil), '2.5'),
    TAtlasGitHubFieldValue.Create(Field(11, TAtlasIssueFieldKind.Text, nil), ' Kunde A '),
    TAtlasGitHubFieldValue.Create(Field(13, TAtlasIssueFieldKind.Date, nil), '')];
  mRoot := TJSONObject.ParseJSONValue('{"title":"T","labels":["bug"]}') as TJSONObject;
  try
    TAtlasGitHubNewIssue.AddTo(mRoot, mDraft);
    Assert.AreEqual('{"title":"T","labels":["bug","triage"],"assignees":["anna"],"milestone":3,"type":"Bug",' +
      '"issue_field_values":[{"field_id":12,"value":2.5},{"field_id":11,"value":"Kunde A"}]}', mRoot.ToJSON);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasGitHubNewIssueTests.AddToWithEmptyDraftAddsNothing;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.ParseJSONValue('{"title":"T"}') as TJSONObject;
  try
    TAtlasGitHubNewIssue.AddTo(mRoot, TAtlasGitHubDraft.Empty);
    Assert.AreEqual('{"title":"T"}', mRoot.ToJSON);
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasGitHubNewIssueTests.DroppedComparesResponse;
var
  mDraft: TAtlasGitHubDraft;
  mDropped: TAtlasGitHubDropped;
begin
  mDraft := TAtlasGitHubDraft.Empty;
  mDraft.Milestone := 3;
  mDraft.IssueType := 'Bug';
  mDropped := TAtlasGitHubNewIssue.Dropped('{"number":7,"milestone":{"number":3},"type":{"name":"bug"}}', mDraft);
  Assert.IsFalse(mDropped.Any);
  mDropped := TAtlasGitHubNewIssue.Dropped('{"number":7,"milestone":null,"type":null}', mDraft);
  Assert.IsTrue(mDropped.Milestone);
  Assert.IsTrue(mDropped.IssueType);
  mDropped := TAtlasGitHubNewIssue.Dropped('{"number":7}', TAtlasGitHubDraft.Empty);
  Assert.IsFalse(mDropped.Any, 'nichts verlangt, nichts fehlt');
  Assert.AreEqual('I_7', TAtlasGitHubNewIssue.NodeId('{"node_id":"I_7"}'));
end;

procedure TAtlasGitHubNewIssueTests.LoadPrefersLocalFiles;
var
  mTransport: TFakeTransport;
  mRef: IAtlasCiTransport;
  mMeta: TAtlasGitHubIssueMeta;
  mCall: string;
begin
  mTransport := TFakeTransport.Create;
  mRef := mTransport;
  mTransport.Reply(cRepo + '/milestones?state=open&sort=due_on&per_page=100', '[{"number":3,"title":"v2.2.0"}]');
  mTransport.Reply(cOrg + '/issue-types', '[{"name":"Bug"}]');
  mTransport.Reply(cRepo + '/issue-fields', cFields);
  mMeta := TAtlasGitHubNewIssue.Load(Target, mRef, TAtlasGitHubMetaRequest.Create(True,
    [TAtlasIssueFormFile.Create('b.md', 'Text'), TAtlasIssueFormFile.Create('config.yml',
    'blank_issues_enabled: false'), TAtlasIssueFormFile.Create('a.yml', 'name: A' + #10 + 'body: []')]),
    TStopwatch.StartNew, cTimeoutMs);
  Assert.AreEqual(2, Integer(Length(mMeta.Forms)));
  Assert.AreEqual('a.yml', mMeta.Forms[0].FileName);
  Assert.IsFalse(mMeta.BlankAllowed);
  Assert.AreEqual(1, Integer(Length(mMeta.Milestones)));
  Assert.AreEqual('Bug', string.Join(',', mMeta.IssueTypes), 'Typen der Organisation nach 404 beim Repository');
  Assert.AreEqual(4, Integer(Length(mMeta.Fields)));
  for mCall in mTransport.Calls do
  begin
    Assert.IsFalse(mCall.Contains('/contents/'), 'keine Vorlagen aus dem Netz: ' + mCall);
  end;
end;

procedure TAtlasGitHubNewIssueTests.LoadReadsTemplatesFromRepository;
var
  mTransport: TFakeTransport;
  mRef: IAtlasCiTransport;
  mMeta: TAtlasGitHubIssueMeta;
begin
  mTransport := TFakeTransport.Create;
  mRef := mTransport;
  mTransport.Reply(cRepo + '/contents/.github/ISSUE_TEMPLATE', cListing);
  mTransport.Reply(cRepo + '/contents/.github/ISSUE_TEMPLATE/frage.yml', cContent);
  mTransport.Reply(cRepo + '/contents/.github/ISSUE_TEMPLATE/config.yml', cConfig);
  mMeta := TAtlasGitHubNewIssue.Load(Target, mRef, TAtlasGitHubMetaRequest.Create(True, nil), TStopwatch.StartNew,
    cTimeoutMs);
  Assert.AreEqual(1, Integer(Length(mMeta.Forms)));
  Assert.AreEqual('Frage', mMeta.Forms[0].Name);
  Assert.AreEqual('Ä', mMeta.Forms[0].Fields[0].Caption);
  Assert.IsFalse(mMeta.BlankAllowed);
  Assert.AreEqual(0, Integer(Length(mMeta.Milestones)), '404: Zeile bleibt aus');
  Assert.AreEqual(0, Integer(Length(mMeta.IssueTypes)));
  Assert.AreEqual(0, Integer(Length(mMeta.Fields)));
  Assert.AreEqual(-1, string.Join(' ', mTransport.Calls).IndexOf('liesmich.txt'), 'nur Vorlagen geladen');
end;

procedure TAtlasGitHubNewIssueTests.LoadWithoutTemplatesSkipsContents;
var
  mTransport: TFakeTransport;
  mRef: IAtlasCiTransport;
  mMeta: TAtlasGitHubIssueMeta;
begin
  mTransport := TFakeTransport.Create;
  mRef := mTransport;
  mTransport.Reply(cRepo + '/contents/.github/ISSUE_TEMPLATE', cListing);
  mMeta := TAtlasGitHubNewIssue.Load(Target, mRef, TAtlasGitHubMetaRequest.Create(False, nil), TStopwatch.StartNew,
    cTimeoutMs);
  Assert.AreEqual(0, Integer(Length(mMeta.Forms)));
  Assert.IsTrue(mMeta.BlankAllowed);
  Assert.AreEqual(-1, string.Join(' ', mTransport.Calls).IndexOf('/contents/'));
end;

procedure TAtlasGitHubNewIssueTests.LocalFilesSearchUpToRepositoryRoot;
var
  mFiles: IAtlasTrackerFiles;
  mFound: TArray<TAtlasIssueFormFile>;
  mTemplates, mProject: string;
begin
  mFiles := TAtlasTrackerTestFiles.Create;
  mTemplates := TPath.Combine(TPath.Combine(TPath.Combine(FDir, 'repo'), '.github'), 'ISSUE_TEMPLATE');
  mProject := TPath.Combine(TPath.Combine(TPath.Combine(FDir, 'repo'), 'src'), 'app');
  WriteFile(TPath.Combine(mTemplates, '1-fehler.yml'), 'name: Fehler');
  WriteFile(TPath.Combine(mTemplates, 'config.yml'), 'blank_issues_enabled: false');
  WriteFile(TPath.Combine(mTemplates, 'notiz.txt'), 'x');
  WriteFile(TPath.Combine(mProject, 'App.dproj'), '<Project/>');
  mFound := TAtlasGitHubNewIssue.LocalFiles(mFiles, mProject);
  Assert.AreEqual(2, Integer(Length(mFound)), 'Vorlage und config.yml, keine anderen Dateien');
  // Die Wurzel des Repositorys (.git) beendet die Suche: Vorlagen darüber zählen nicht.
  ForceDirectories(TPath.Combine(TPath.Combine(TPath.Combine(FDir, 'repo'), 'src'), '.git'));
  Assert.AreEqual(0, Integer(Length(TAtlasGitHubNewIssue.LocalFiles(mFiles, mProject))));
end;

procedure TAtlasGitHubNewIssueTests.AddToProjectsWithoutSendFailsAll;
var
  mCall: TAtlasTrackerCall;
begin
  mCall := Default(TAtlasTrackerCall);
  Assert.AreEqual('acme/4,acme/5', string.Join(',', TAtlasGitHubNewIssue.AddToProjects(mCall, TStopwatch.StartNew,
    nil, 'I_7', TArray<string>.Create('acme/4', 'acme/5'))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubNewIssueTests);

end.
