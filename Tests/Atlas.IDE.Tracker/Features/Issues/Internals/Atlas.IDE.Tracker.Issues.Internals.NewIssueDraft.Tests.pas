/// <summary>Tests zu Atlas.IDE.Tracker.Issues.Internals.NewIssueDraft: Entwurf, Adresse und Sucheingabe aus den Eingaben
/// des Dialogs „Issue anlegen“.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.NewIssueDraft.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Entwurf, Adresse und Sucheingabe mit und ohne Vorlage.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueDraftTests = class
  public
    /// <summary>Ohne Vorlage: beschnittene Felder, Feldnamen des Trackers, Meilenstein.</summary>
    [Test]
    procedure DraftWithoutTemplate;
    /// <summary>Mit Issue-Typen ist „Typ“ kein Label; leer gilt der Typ der Vorlage.</summary>
    [Test]
    procedure IssueTypeReplacesLabel;
    /// <summary>Ein Formular liefert die Beschreibung, eine Markdown-Vorlage nicht.</summary>
    [Test]
    procedure FormReplacesDescription;
    /// <summary>Adresse: nur GitHub; mit Formular dessen Felder statt Text und Labels.</summary>
    [Test]
    procedure BrowserUrlFollowsTemplate;
    /// <summary>Die Suche bekommt den eigenen Titel ohne Präfix der Vorlage.</summary>
    [Test]
    procedure SimilarInputWithoutPrefix;
    /// <summary>Das Präfix fällt nur vorn weg, ohne auf Groß- und Kleinschreibung zu achten.</summary>
    [Test]
    procedure PrefixIsRemovedOnce;
    /// <summary>OwnText (#3805): Version und IDE aus der Vorbelegung fallen weg, Befund und Code bleiben.</summary>
    [Test]
    procedure KeepFindingInOwnText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueDraft;

/// <summary>Formular „Fehler“ mit einem Pflichtfeld und einem mehrzeiligen Feld.</summary>
function BugForm: TAtlasIssueForm;
begin
  Result := TAtlasIssueForm.Empty;
  Result.FileName := '1-fehler.yml';
  Result.Name := 'Fehler';
  Result.TitlePrefix := 'Fehler: ';
  Result.Labels := TArray<string>.Create('bug');
  Result.IssueType := 'Bug';
  Result.Fields := [TAtlasIssueFormField.Create(TAtlasIssueFormKind.Input),
    TAtlasIssueFormField.Create(TAtlasIssueFormKind.Textarea)];
  Result.Fields[0].Id := 'version';
  Result.Fields[0].Caption := 'Version';
  Result.Fields[0].Required := True;
  Result.Fields[1].Id := 'steps';
  Result.Fields[1].Caption := 'Schritte';
  Result.Fields[1].Required := True;
end;

/// <summary>Markdown-Vorlage „Wunsch“.</summary>
function WishForm: TAtlasIssueForm;
begin
  Result := TAtlasIssueForm.Empty;
  Result.FileName := '2-wunsch.md';
  Result.Name := 'Wunsch';
  Result.IsMarkdown := True;
  Result.Body := '## Was fehlt?';
end;

/// <summary>Eintrag mit dem Titel ATitle und der Vorlage AForm.</summary>
function EntryOf(const ATitle: string; const AForm: TAtlasIssueForm): TAtlasNewIssueInput;
begin
  Result := Default(TAtlasNewIssueInput);
  Result.Title := ATitle;
  Result.Description := 'Es hakt.';
  Result.HasForm := True;
  Result.Form := AForm;
end;

/// <summary>Antworten auf das Formular „Fehler“.</summary>
function AnswersOf(const AVersion, ASteps: string): TAtlasIssueFormAnswers;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0].Text := AVersion;
  Result[1].Text := ASteps;
end;

/// <summary>Tracker AProvider mit dem Projekt acme/kasse.</summary>
function TargetOf(const AProvider, AUrl: string): TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create(AProvider, AUrl, 'acme/kasse', '');
end;

{ TAtlasNewIssueDraftTests }

procedure TAtlasNewIssueDraftTests.DraftWithoutTemplate;
var
  mEntry: TAtlasNewIssueInput;
  mFields: TAtlasNewIssueFields;
  mDraft: TAtlasNewIssueDraft;
begin
  mEntry := EntryOf('  Leck ', TAtlasIssueForm.Empty);
  mEntry.HasForm := False;
  mEntry.IssueType := ' bug ';
  mEntry.Priority := ' hoch ';
  mEntry.Assignee := ' anna ';
  mEntry.Milestone := 2;
  mFields := TAtlasNewIssueFields.Empty;
  mFields.TypeField := 'Art';
  mFields.GitHub.Milestones := [TAtlasGitHubMilestone.Create(3, 'v1'), TAtlasGitHubMilestone.Create(5, 'v2')];
  mDraft := TAtlasNewIssueDrafts.Draft(mEntry, mFields);
  Assert.AreEqual('Leck|bug|hoch|anna|Art', string.Join('|', TArray<string>.Create(mDraft.Title, mDraft.IssueType,
    mDraft.Priority, mDraft.Assignee, mDraft.TypeField)));
  Assert.AreEqual('Es hakt.', mDraft.Description);
  Assert.AreEqual(5, mDraft.GitHub.Milestone);
  mEntry.Milestone := 3;
  Assert.AreEqual(0, TAtlasNewIssueDrafts.Draft(mEntry, mFields).GitHub.Milestone, 'Eintrag gibt es nicht');
  mEntry.Milestone := 0;
  Assert.AreEqual(0, TAtlasNewIssueDrafts.Draft(mEntry, mFields).GitHub.Milestone, '„keiner“');
end;

procedure TAtlasNewIssueDraftTests.IssueTypeReplacesLabel;
var
  mEntry: TAtlasNewIssueInput;
  mFields: TAtlasNewIssueFields;
  mDraft: TAtlasNewIssueDraft;
begin
  mEntry := EntryOf('Leck', BugForm);
  mFields := TAtlasNewIssueFields.Empty;
  Assert.AreEqual('', TAtlasNewIssueDrafts.Draft(mEntry, mFields).GitHub.IssueType, 'das Repository hat keine Typen');
  mFields.GitHub.IssueTypes := TArray<string>.Create('Bug', 'Task');
  Assert.AreEqual('Bug', TAtlasNewIssueDrafts.Draft(mEntry, mFields).GitHub.IssueType, 'Typ der Vorlage');
  mEntry.IssueType := 'Task';
  mDraft := TAtlasNewIssueDrafts.Draft(mEntry, mFields);
  Assert.AreEqual('Task', mDraft.GitHub.IssueType);
  Assert.AreEqual('', mDraft.IssueType, 'kein Label');
end;

procedure TAtlasNewIssueDraftTests.FormReplacesDescription;
var
  mEntry: TAtlasNewIssueInput;
  mDraft: TAtlasNewIssueDraft;
begin
  mEntry := EntryOf('Leck', BugForm);
  mEntry.Answers := AnswersOf('2.6.0', 'Öffnen');
  mDraft := TAtlasNewIssueDrafts.Draft(mEntry, TAtlasNewIssueFields.Empty);
  Assert.IsTrue(mDraft.Description.StartsWith('### Version' + #10#10 + '2.6.0'), mDraft.Description);
  Assert.IsFalse(mDraft.Description.Contains('Es hakt.'), 'die verdeckte Beschreibung geht nicht mit');
  Assert.AreEqual('bug', string.Join(',', mDraft.GitHub.Labels));
  mEntry := EntryOf('Leck', WishForm);
  Assert.AreEqual('Es hakt.', TAtlasNewIssueDrafts.Draft(mEntry, TAtlasNewIssueFields.Empty).Description);
end;

procedure TAtlasNewIssueDraftTests.BrowserUrlFollowsTemplate;
var
  mEntry: TAtlasNewIssueInput;
  mFields: TAtlasNewIssueFields;
  mGitHub: TAtlasTrackerTarget;
  mUrl: string;
begin
  mFields := TAtlasNewIssueFields.Empty;
  mFields.GitHub.Milestones := [TAtlasGitHubMilestone.Create(3, 'v1')];
  mGitHub := TargetOf('github', 'https://github.com');
  mEntry := EntryOf('Leck', BugForm);
  mEntry.IssueType := 'docs';
  mEntry.Milestone := 1;
  mEntry.Answers := AnswersOf('2.6.0', '');
  Assert.AreEqual('', TAtlasNewIssueDrafts.BrowserUrl(mEntry, mFields, TargetOf('youtrack', 'https://yt.example')));
  mUrl := TAtlasNewIssueDrafts.BrowserUrl(mEntry, mFields, mGitHub);
  Assert.IsTrue(mUrl.StartsWith('https://github.com/acme/kasse/issues/new?template=1-fehler.yml&title=Leck'), mUrl);
  Assert.IsTrue(mUrl.Contains('&version=2.6.0'), mUrl);
  Assert.IsTrue(mUrl.Contains('milestone=v1'), mUrl);
  Assert.IsFalse(mUrl.Contains('labels='), mUrl);
  Assert.IsFalse(mUrl.Contains('body='), mUrl);
  mEntry.Form := WishForm;
  mUrl := TAtlasNewIssueDrafts.BrowserUrl(mEntry, mFields, mGitHub);
  Assert.IsTrue(mUrl.Contains('template=2-wunsch.md') and mUrl.Contains('body=Es'), mUrl);
  Assert.IsFalse(mUrl.Contains('labels='), mUrl);
  mEntry.HasForm := False;
  mUrl := TAtlasNewIssueDrafts.BrowserUrl(mEntry, mFields, mGitHub);
  Assert.IsTrue(mUrl.Contains('labels=docs') and mUrl.Contains('body=Es'), mUrl);
end;

procedure TAtlasNewIssueDraftTests.SimilarInputWithoutPrefix;
var
  mEntry: TAtlasNewIssueInput;
  mInput: TAtlasNewIssueSimilarInput;
  mPlace: TAtlasTrackerTarget;
begin
  mPlace := TargetOf('github', 'https://github.com');
  mEntry := EntryOf('Fehler: ', BugForm);
  mEntry.Answers := AnswersOf('2.6.0', 'Öffnen');
  mInput := TAtlasNewIssueDrafts.SimilarInput(mEntry, TAtlasNewIssueFields.Empty, mPlace, nil,
    Default(TAtlasIssueFormFacts));
  Assert.AreEqual('acme/kasse', mInput.Target.Project);
  Assert.AreEqual('Fehler:', mInput.Title);
  Assert.AreEqual('', mInput.OwnTitle, 'nur das Präfix ist kein eigener Titel');
  Assert.IsTrue(mInput.OwnText.Contains('Öffnen'), mInput.OwnText);
  Assert.IsFalse(mInput.OwnText.Contains('2.6.0'), 'nur die mehrzeiligen Felder');
  mEntry.HasForm := False;
  mEntry.Title := 'Leck';
  mEntry.Description := 'a'#13#10'b';
  mInput := TAtlasNewIssueDrafts.SimilarInput(mEntry, TAtlasNewIssueFields.Empty, mPlace, nil,
    Default(TAtlasIssueFormFacts));
  Assert.AreEqual('Leck', mInput.OwnTitle);
  Assert.AreEqual('a'#10'b', mInput.OwnText);
end;

procedure TAtlasNewIssueDraftTests.PrefixIsRemovedOnce;
begin
  Assert.AreEqual('Leck', BugForm.WithoutPrefix('fehler: Leck'));
  Assert.AreEqual('Leck Fehler: x', BugForm.WithoutPrefix('Leck Fehler: x'));
  Assert.AreEqual(' Leck', WishForm.WithoutPrefix(' Leck'), 'Vorlage ohne Präfix');
end;

procedure TAtlasNewIssueDraftTests.KeepFindingInOwnText;
var
  mForm: TAtlasIssueForm;
  mFacts: TAtlasIssueFormFacts;
  mMappings: TAtlasIssueFormMappings;
begin
  Assert.IsTrue(TAtlasIssueForms.Parse(TAtlasIssueFormFile.Create('f.yml', 'name: Fehler'#10'body:'#10 +
    '  - type: textarea'#10'    id: umgebung'#10'    attributes:'#10'      label: Umgebung'#10 +
    '  - type: textarea'#10'    id: log'#10'    attributes:'#10'      label: Log'#10), mForm));
  mFacts := Default(TAtlasIssueFormFacts);
  mFacts.Version := '2.6.0';
  mFacts.Ide := 'Delphi 13 (64-Bit-IDE)';
  mFacts.Finding := 'Rabatt ist falsch';
  mFacts.Code := 'X := 1;';
  mMappings := TAtlasIssueForms.ParseMapping('umgebung=Atlas {version}, {ide}; log={log}');
  Assert.AreEqual('### Umgebung'#10#10'_No response_'#10#10'### Log'#10#10'Rabatt ist falsch'#10#10'```pascal'#10 +
    'X := 1;'#10'```', TAtlasNewIssueDrafts.OwnText(mForm, '',
    TAtlasIssueForms.Prefill(mForm, mMappings, mFacts), mMappings, mFacts));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewIssueDraftTests);

end.
