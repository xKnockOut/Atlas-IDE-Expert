/// <summary>Tests zu den Entscheidungen des Dialogs „Issue anlegen“ ohne Fenster (#4382).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog.Choices.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue;

type
  /// <summary>Ziel, Vorlage, Entwurf, Adresse und Prüfung vor dem Senden, gemessen mit den Regeln des Roots.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueDialogChoicesTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FSaved: Integer;
    /// <summary>Regeln wie in der IDE.</summary>
    FRules: IAtlasNewIssueRules;
  public
    /// <summary>Deutsche Texte und die Regeln des Roots.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Das Projekt kommt aus dem Feld, die Sprache vom Tracker; ohne Tracker ist nichts bereit.</summary>
    [Test]
    procedure PlaceTakesProjectFromField;
    /// <summary>„Leeres Issue“ steht vorn, wenn es erlaubt ist, und verschiebt die Vorlagen um eins.</summary>
    [Test]
    procedure BlankIssueComesFirst;
    /// <summary>Vorgewählt ist das leere Issue bzw. die erste Vorlage, bei einem Fehler die dafür.</summary>
    [Test]
    procedure PresetFollowsBugAndTyping;
    /// <summary>Eine Vorlage außerhalb der Liste ist keine.</summary>
    [Test]
    procedure FormOutsideListIsNone;
    /// <summary>Das Präfix fällt nur vorn weg, ohne auf Groß- und Kleinschreibung zu achten.</summary>
    [Test]
    procedure PrefixIsRemovedOnce;
    /// <summary>Nur eine Markdown-Vorlage vorher oder nachher ändert die Beschreibung.</summary>
    [Test]
    procedure MarkdownTemplateChangesDescription;
    /// <summary>Der Codeausschnitt geht nur mit dem Häkchen ins Formular.</summary>
    [Test]
    procedure PrefillTakesCodeOnlyWhenChecked;
    /// <summary>Geschriebenes landet im ersten mehrzeiligen Feld, aber nicht doppelt.</summary>
    [Test]
    procedure TypedTextIsKept;
    /// <summary>Die Zeile über dem Formular nennt, was die Vorlage mitbringt.</summary>
    [Test]
    procedure NoteNamesTemplateValues;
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
    /// <summary>Vor dem Senden: Vorlage lesbar, Pflichtfelder gefüllt, dann die Issue-Felder.</summary>
    [Test]
    procedure ProblemsInOrder;
    /// <summary>Die Suche bekommt den eigenen Titel ohne Präfix der Vorlage.</summary>
    [Test]
    procedure SimilarInputWithoutPrefix;
    /// <summary>Ein Hinweis gilt noch, wenn seine Art dasteht, bei Pflichtfeldern auch das Feld.</summary>
    [Test]
    procedure HintIsFoundAgain;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog.Choices,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan;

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

/// <summary>Repository mit beiden Vorlagen, der Wunsch zuerst; ABlank = „Leeres Issue“ erlaubt.</summary>
function RepositoryOf(ABlank: Boolean): TAtlasNewIssueTemplates;
begin
  Result := TAtlasNewIssueTemplates.Create(TAtlasGitHubIssueMeta.Empty);
  Result.GitHub.BlankAllowed := ABlank;
  Result.GitHub.Forms := [WishForm, BugForm];
end;

/// <summary>Einrichtung mit den Regeln ARules, Beschreibung und Code.</summary>
function SetupOf(const ARules: IAtlasNewIssueRules): TAtlasNewIssueSetup;
begin
  Result := TAtlasNewIssueSetup.Empty;
  Result.Rules := ARules;
  Result.Description := 'Es hakt.';
  Result.Code := 'Halt;';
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

/// <summary>Tracker APRovider mit dem Projekt acme/kasse.</summary>
function PlaceOf(const AProvider, AUrl: string): TAtlasNewIssueGoal;
begin
  Result := Default(TAtlasNewIssueGoal);
  Result.Chosen := True;
  Result.Target := TAtlasTrackerTarget.Create(AProvider, AUrl, 'acme/kasse', '');
end;

{ TAtlasNewIssueDialogChoicesTests }

procedure TAtlasNewIssueDialogChoicesTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
  FRules := TAtlasNewIssueRules.Create;
end;

procedure TAtlasNewIssueDialogChoicesTests.TearDown;
begin
  FRules := nil;
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasNewIssueDialogChoicesTests.PlaceTakesProjectFromField;
var
  mTracker: TAtlasNewIssueTracker;
  mPlace: TAtlasNewIssueGoal;
begin
  mTracker := Default(TAtlasNewIssueTracker);
  mTracker.Target := TAtlasTrackerTarget.Create('github', 'https://github.com', 'acme/alt', '');
  mTracker.Target.Language := 'de';
  mPlace := TAtlasNewIssueGoal.Create([mTracker], 0, 'acme/kasse');
  Assert.IsTrue(mPlace.Ready);
  Assert.IsTrue(mPlace.IsGitHub);
  Assert.AreEqual('acme/kasse', mPlace.Target.Project);
  Assert.AreEqual('de', mPlace.Target.Language);
  Assert.IsFalse(TAtlasNewIssueGoal.Create([mTracker], 0, '').Ready, 'ohne Projekt');
  mPlace := TAtlasNewIssueGoal.Create([mTracker], -1, 'acme/kasse');
  Assert.IsFalse(mPlace.Chosen, 'kein Tracker gewählt');
  Assert.IsFalse(mPlace.Ready);
  Assert.IsFalse(mPlace.IsGitHub);
  Assert.AreEqual('', mPlace.Target.Project);
end;

procedure TAtlasNewIssueDialogChoicesTests.BlankIssueComesFirst;
begin
  Assert.AreEqual('Leeres Issue|Wunsch|Fehler', string.Join('|', RepositoryOf(True).Names));
  Assert.AreEqual(1, RepositoryOf(True).Offset);
  Assert.AreEqual('Wunsch|Fehler', string.Join('|', RepositoryOf(False).Names));
  Assert.AreEqual(0, RepositoryOf(False).Offset);
end;

procedure TAtlasNewIssueDialogChoicesTests.PresetFollowsBugAndTyping;
begin
  Assert.AreEqual(-1, RepositoryOf(True).Preset(FRules, False, False), 'leeres Issue');
  Assert.AreEqual(0, RepositoryOf(False).Preset(FRules, False, False), 'eine Vorlage muss sein');
  Assert.AreEqual(1, RepositoryOf(True).Preset(FRules, True, False), 'Fehler');
  Assert.AreEqual(-1, RepositoryOf(True).Preset(FRules, True, True), 'wer schreibt, bleibt beim leeren Issue');
  Assert.AreEqual(1, RepositoryOf(False).Preset(FRules, True, True), 'außer es ist nicht erlaubt');
  Assert.AreEqual(-1, TAtlasNewIssueTemplates.Create(Default(TAtlasGitHubIssueMeta)).Preset(FRules, True, False),
    'ohne Vorlagen');
end;

procedure TAtlasNewIssueDialogChoicesTests.FormOutsideListIsNone;
var
  mForm: TAtlasIssueForm;
begin
  Assert.IsTrue(RepositoryOf(True).FormAt(1, mForm));
  Assert.AreEqual('Fehler', mForm.Name);
  Assert.IsFalse(RepositoryOf(True).FormAt(-1, mForm));
  Assert.AreEqual('', mForm.Name);
  Assert.IsFalse(RepositoryOf(True).FormAt(2, mForm));
end;

procedure TAtlasNewIssueDialogChoicesTests.PrefixIsRemovedOnce;
begin
  Assert.AreEqual('Leck', TAtlasNewIssueTemplateText.WithoutPrefix(BugForm, 'fehler: Leck'));
  Assert.AreEqual('Leck Fehler: x', TAtlasNewIssueTemplateText.WithoutPrefix(BugForm, 'Leck Fehler: x'));
  Assert.AreEqual(' Leck', TAtlasNewIssueTemplateText.WithoutPrefix(WishForm, ' Leck'), 'Vorlage ohne Präfix');
end;

procedure TAtlasNewIssueDialogChoicesTests.MarkdownTemplateChangesDescription;
var
  mSetup: TAtlasNewIssueSetup;
  mText: string;
begin
  mSetup := SetupOf(FRules);
  Assert.IsTrue(TAtlasNewIssueTemplateText.Description(TAtlasIssueForm.Empty, WishForm, mSetup, mText));
  Assert.AreEqual('## Was fehlt?' + #10#10 + 'Es hakt.', mText);
  mSetup.Facts.Finding := 'Befund';
  Assert.IsTrue(TAtlasNewIssueTemplateText.Description(BugForm, WishForm, mSetup, mText));
  Assert.AreEqual('## Was fehlt?' + #10#10 + 'Befund', mText);
  Assert.IsTrue(TAtlasNewIssueTemplateText.Description(WishForm, BugForm, mSetup, mText));
  Assert.AreEqual('Es hakt.', mText, 'der Text der Vorlage geht wieder weg');
  Assert.IsFalse(TAtlasNewIssueTemplateText.Description(TAtlasIssueForm.Empty, BugForm, mSetup, mText));
end;

procedure TAtlasNewIssueDialogChoicesTests.PrefillTakesCodeOnlyWhenChecked;
var
  mSetup: TAtlasNewIssueSetup;
begin
  mSetup := SetupOf(FRules);
  mSetup.Mappings := [TAtlasIssueFormMapping.Create('version', '{code}')];
  Assert.AreEqual('', TAtlasNewIssueTemplateText.Prefill(mSetup, BugForm, False, False)[0].Text);
  Assert.IsTrue(TAtlasNewIssueTemplateText.Prefill(mSetup, BugForm, True, False)[0].Text.Contains('Halt;'));
end;

procedure TAtlasNewIssueDialogChoicesTests.TypedTextIsKept;
var
  mSetup: TAtlasNewIssueSetup;
  mAnswers: TAtlasIssueFormAnswers;
begin
  mSetup := SetupOf(FRules);
  mSetup.Mappings := [TAtlasIssueFormMapping.Create('steps', 'Vorgabe')];
  Assert.AreEqual('Vorgabe', TAtlasNewIssueTemplateText.Prefill(mSetup, BugForm, False, False)[1].Text);
  mAnswers := TAtlasNewIssueTemplateText.Prefill(mSetup, BugForm, False, True);
  Assert.AreEqual('Vorgabe' + #10#10 + 'Es hakt.', mAnswers[1].Text);
  mSetup.Mappings := [TAtlasIssueFormMapping.Create('version', '{finding}'),
    TAtlasIssueFormMapping.Create('steps', 'Vorgabe')];
  mAnswers := TAtlasNewIssueTemplateText.Prefill(mSetup, BugForm, False, True);
  Assert.AreEqual('Es hakt.', mAnswers[0].Text);
  Assert.AreEqual('Vorgabe', mAnswers[1].Text, 'steht schon in einem Feld');
end;

procedure TAtlasNewIssueDialogChoicesTests.NoteNamesTemplateValues;
var
  mForm: TAtlasIssueForm;
begin
  Assert.AreEqual('', TAtlasNewIssueTemplateText.Note(WishForm), 'die Vorlage bringt nichts mit');
  mForm := BugForm;
  mForm.Assignees := TArray<string>.Create('anna', 'ben');
  mForm.About := 'Etwas geht nicht';
  Assert.AreEqual('Etwas geht nicht' + sLineBreak + 'Aus der Vorlage: Labels bug · Zuständig anna, ben',
    TAtlasNewIssueTemplateText.Note(mForm));
  mForm.Unsupported := True;
  Assert.IsFalse(TAtlasNewIssueTemplateText.Note(mForm).Contains('bug'), 'nur, dass Atlas sie nicht zeigen kann');
end;

procedure TAtlasNewIssueDialogChoicesTests.DraftWithoutTemplate;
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
  mDraft := mEntry.Draft(FRules, mFields);
  Assert.AreEqual('Leck|bug|hoch|anna|Art', string.Join('|', TArray<string>.Create(mDraft.Title, mDraft.IssueType,
    mDraft.Priority, mDraft.Assignee, mDraft.TypeField)));
  Assert.AreEqual('Es hakt.', mDraft.Description);
  Assert.AreEqual(5, mDraft.GitHub.Milestone);
  mEntry.Milestone := 3;
  Assert.AreEqual(0, mEntry.Draft(FRules, mFields).GitHub.Milestone, 'Eintrag gibt es nicht');
  mEntry.Milestone := 0;
  Assert.AreEqual(0, mEntry.Draft(FRules, mFields).GitHub.Milestone, '„keiner“');
end;

procedure TAtlasNewIssueDialogChoicesTests.IssueTypeReplacesLabel;
var
  mEntry: TAtlasNewIssueInput;
  mFields: TAtlasNewIssueFields;
  mDraft: TAtlasNewIssueDraft;
begin
  mEntry := EntryOf('Leck', BugForm);
  mFields := TAtlasNewIssueFields.Empty;
  Assert.AreEqual('', mEntry.Draft(FRules, mFields).GitHub.IssueType, 'das Repository hat keine Typen');
  mFields.GitHub.IssueTypes := TArray<string>.Create('Bug', 'Task');
  Assert.AreEqual('Bug', mEntry.Draft(FRules, mFields).GitHub.IssueType, 'Typ der Vorlage');
  mEntry.IssueType := 'Task';
  mDraft := mEntry.Draft(FRules, mFields);
  Assert.AreEqual('Task', mDraft.GitHub.IssueType);
  Assert.AreEqual('', mDraft.IssueType, 'kein Label');
end;

procedure TAtlasNewIssueDialogChoicesTests.FormReplacesDescription;
var
  mEntry: TAtlasNewIssueInput;
  mDraft: TAtlasNewIssueDraft;
begin
  mEntry := EntryOf('Leck', BugForm);
  mEntry.Answers := AnswersOf('2.6.0', 'Öffnen');
  mDraft := mEntry.Draft(FRules, TAtlasNewIssueFields.Empty);
  Assert.IsTrue(mDraft.Description.StartsWith('### Version' + #10#10 + '2.6.0'), mDraft.Description);
  Assert.IsFalse(mDraft.Description.Contains('Es hakt.'), 'die verdeckte Beschreibung geht nicht mit');
  Assert.AreEqual('bug', string.Join(',', mDraft.GitHub.Labels));
  mEntry := EntryOf('Leck', WishForm);
  Assert.AreEqual('Es hakt.', mEntry.Draft(FRules, TAtlasNewIssueFields.Empty).Description);
end;

procedure TAtlasNewIssueDialogChoicesTests.BrowserUrlFollowsTemplate;
var
  mEntry: TAtlasNewIssueInput;
  mFields: TAtlasNewIssueFields;
  mGitHub: TAtlasNewIssueGoal;
  mUrl: string;
begin
  mFields := TAtlasNewIssueFields.Empty;
  mFields.GitHub.Milestones := [TAtlasGitHubMilestone.Create(3, 'v1')];
  mGitHub := PlaceOf('github', 'https://github.com');
  mEntry := EntryOf('Leck', BugForm);
  mEntry.IssueType := 'docs';
  mEntry.Milestone := 1;
  mEntry.Answers := AnswersOf('2.6.0', '');
  Assert.AreEqual('', mEntry.BrowserUrl(FRules, mFields, PlaceOf('youtrack', 'https://yt.example')));
  mUrl := mEntry.BrowserUrl(FRules, mFields, mGitHub);
  Assert.IsTrue(mUrl.StartsWith('https://github.com/acme/kasse/issues/new?template=1-fehler.yml&title=Leck'), mUrl);
  Assert.IsTrue(mUrl.Contains('&version=2.6.0'), mUrl);
  Assert.IsTrue(mUrl.Contains('milestone=v1'), mUrl);
  Assert.IsFalse(mUrl.Contains('labels='), mUrl);
  Assert.IsFalse(mUrl.Contains('body='), mUrl);
  mEntry.Form := WishForm;
  mUrl := mEntry.BrowserUrl(FRules, mFields, mGitHub);
  Assert.IsTrue(mUrl.Contains('template=2-wunsch.md') and mUrl.Contains('body=Es'), mUrl);
  Assert.IsFalse(mUrl.Contains('labels='), mUrl);
  mEntry.HasForm := False;
  mUrl := mEntry.BrowserUrl(FRules, mFields, mGitHub);
  Assert.IsTrue(mUrl.Contains('labels=docs') and mUrl.Contains('body=Es'), mUrl);
end;

procedure TAtlasNewIssueDialogChoicesTests.ProblemsInOrder;
var
  mEntry: TAtlasNewIssueInput;
  mFocus: string;
begin
  mEntry := EntryOf('Leck', BugForm);
  mEntry.Answers := AnswersOf('', '');
  Assert.AreEqual('Pflichtfelder ohne Wert: Version, Schritte', mEntry.Problem(FRules, 'Aufwand', mFocus));
  Assert.AreEqual('Version', mFocus);
  mEntry.Answers := AnswersOf('2.6.0', '');
  Assert.AreEqual('„Schritte“ ist ein Pflichtfeld.', mEntry.Problem(FRules, 'Aufwand', mFocus));
  Assert.AreEqual('Schritte', mFocus);
  mEntry.Answers := AnswersOf('2.6.0', 'Öffnen');
  Assert.IsTrue(mEntry.Problem(FRules, 'Aufwand', mFocus).Contains('Aufwand'));
  Assert.AreEqual('', mFocus, 'das Issue-Feld gehört nicht zum Formular');
  Assert.AreEqual('', mEntry.Problem(FRules, '', mFocus));
  mEntry.Answers := AnswersOf('', '');
  mEntry.Form.Unsupported := True;
  Assert.IsFalse(mEntry.Problem(FRules, '', mFocus).Contains('Version'), 'Vorlage nicht darstellbar');
  Assert.AreNotEqual('', mEntry.Problem(FRules, '', mFocus));
  mEntry.HasForm := False;
  Assert.AreEqual('', mEntry.Problem(FRules, '', mFocus), 'leeres Issue');
end;

procedure TAtlasNewIssueDialogChoicesTests.SimilarInputWithoutPrefix;
var
  mEntry: TAtlasNewIssueInput;
  mInput: TAtlasNewIssueSimilarInput;
  mPlace: TAtlasNewIssueGoal;
begin
  mPlace := PlaceOf('github', 'https://github.com');
  mEntry := EntryOf('Fehler: ', BugForm);
  mEntry.Answers := AnswersOf('2.6.0', 'Öffnen');
  mInput := mEntry.SimilarInput(SetupOf(FRules), TAtlasNewIssueFields.Empty, mPlace);
  Assert.AreEqual('acme/kasse', mInput.Target.Project);
  Assert.AreEqual('Fehler:', mInput.Title);
  Assert.AreEqual('', mInput.OwnTitle, 'nur das Präfix ist kein eigener Titel');
  Assert.IsTrue(mInput.OwnText.Contains('Öffnen'), mInput.OwnText);
  Assert.IsFalse(mInput.OwnText.Contains('2.6.0'), 'nur die mehrzeiligen Felder');
  mEntry.HasForm := False;
  mEntry.Title := 'Leck';
  mEntry.Description := 'a'#13#10'b';
  mInput := mEntry.SimilarInput(SetupOf(FRules), TAtlasNewIssueFields.Empty, mPlace);
  Assert.AreEqual('Leck', mInput.OwnTitle);
  Assert.AreEqual('a'#10'b', mInput.OwnText);
end;

procedure TAtlasNewIssueDialogChoicesTests.HintIsFoundAgain;
var
  mHints: TArray<TAtlasNewIssueHint>;
  mHint: TAtlasNewIssueHint;
begin
  mHints := [TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, 'Version'),
    TAtlasNewIssueHint.EmptySection(TAtlasNewIssueHintKind.StepsMissing, 'Schritte', 7)];
  Assert.AreEqual('Version', string.Join('|', TAtlasNewIssueHintChoice.EmptyFields(mHints)));
  mHint := TAtlasNewIssueHint.EmptySection(TAtlasNewIssueHintKind.StepsMissing, 'Schritte', 3);
  Assert.IsTrue(TAtlasNewIssueHintChoice.Current(mHints, mHint));
  Assert.AreEqual(7, mHint.Line, 'die Zeile von jetzt');
  mHint := TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.FieldEmpty, 'Schritte');
  Assert.IsFalse(TAtlasNewIssueHintChoice.Current(mHints, mHint), 'ein anderes Feld');
  mHint := TAtlasNewIssueHint.Create(TAtlasNewIssueHintKind.VersionMissing, '');
  Assert.IsFalse(TAtlasNewIssueHintChoice.Current(mHints, mHint));
end;

end.
