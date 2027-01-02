unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog.Tests;

// Tests des Dialogs „Issue anlegen“ (#1268) ohne Netz: Vorbelegung, Häkchen
// „Codeausschnitt“ nach issues.create.includeCode, nichts gesendet ohne Klick
// auf „Anlegen“, Fehler lässt den Dialog offen, Listen vom Tracker und ein
// später Rückruf nach dem Schließen. GitHub (#2137): Vorlagen mit
// Formularfeldern, Pflichtfelder vor dem Senden, Meilenstein, Issue-Typ,
// Issue-Felder und „Im Browser fortsetzen“. Fehler (#2643): Vorwahl von Typ und
// Vorlage und Formularfelder aus dem Entwurf. Hinweise zu einem Fehlerbericht
// (#2646): Zeilen, Knöpfe mit „Rückgängig“, Markierung leerer Pflichtfelder;
// „Anlegen“ bleibt dabei immer möglich. Ähnliche Issues (#3805) mit einer
// Attrappe statt der Suche: Kasten unter dem Titel, „Öffnen“, „Stattdessen
// kommentieren“ und was die Suche von der Eingabe erfährt. Rechte (#2437):
// „Anlegen“ gesperrt ohne Recht im gewählten Projekt, auch nachträglich, und
// wieder frei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasNewIssueDialogTests = class
  public
    /// <summary>Abnahme: Mit issues.create.includeCode aus ist der Codeausschnitt nicht vorausgewählt.</summary>
    [Test]
    procedure IncludeCodeFollowsSetting;
    /// <summary>Abnahme: Ohne Klick auf „Anlegen“ wird nichts gesendet; ein Fehler (403) lässt den Dialog offen.
    /// </summary>
    [Test]
    procedure SendOnlyOnClick;
    [Test]
    procedure TrackersAndFields;
    [Test]
    procedure TemplateWithFormFields;
    [Test]
    procedure RequiredFieldsBlockSending;
    [Test]
    procedure MilestoneTypeAndIssueFields;
    [Test]
    procedure BrowserLinkWithTemplateValues;
    [Test]
    procedure WithoutGitHubDataRowsStayHidden;
    /// <summary>Abnahme #2643: Bei einem Fehler sind Typ und Vorlage vorgewählt, Eingetipptes bleibt.</summary>
    [Test]
    procedure BugPreselectsTypeAndTemplate;
    /// <summary>Abnahme #2643: Mit GitHub-Vorlage landen Befund und Stapel in den Formularfeldern.</summary>
    [Test]
    procedure BugDraftFillsFormFields;
    /// <summary>Abnahme #3805: Der Kasten steht zwischen Titel und Beschreibung und bewegt das Fenster mit.</summary>
    [Test]
    procedure SimilarBoxSitsBelowTitle;
    /// <summary>Abnahme #3805: je Treffer Kennung, Titel, Zustand und Alter, erledigte als „erledigt“.</summary>
    [Test]
    procedure SimilarLinesNameStateAndAge;
    /// <summary>Ein langer Zustand lässt dem Titel mindestens die Hälfte der Zeile.</summary>
    [Test]
    procedure LongStateLeavesRoomForTitle;
    /// <summary>issues.preview bzw. issues.syncState aus: nur „Öffnen“.</summary>
    [Test]
    procedure WithoutCommentEditorOnlyOpen;
    /// <summary>Abnahme #3805: Titel, Projekt, Tracker und Beschreibung erreichen die Suche, sobald sie sich ändern.
    /// </summary>
    [Test]
    procedure InputReachesSimilarSearch;
    /// <summary>Ohne eigenen Titel und Text sucht nichts: Titel-Präfix, Text und Vorbelegung der Vorlage zählen nicht.
    /// </summary>
    [Test]
    procedure TemplateTextIsNeverSearched;
    /// <summary>Abnahme #3805: Der Dialog bleibt bei Treffern und während der Suche bedienbar.</summary>
    [Test]
    procedure SimilarIssuesNeverBlockCreating;
    /// <summary>Abnahme #3805: „Öffnen“ zeigt das Issue, der Dialog bleibt offen.</summary>
    [Test]
    procedure OpenSimilarKeepsDialogOpen;
    /// <summary>Abnahme #3805: „Stattdessen kommentieren“ schließt ohne Anlegen und merkt Kennung und Entwurf.
    /// </summary>
    [Test]
    procedure CommentInsteadClosesWithDraft;
    /// <summary>Abnahme #3805: Kennung und Entwurf gehen erst an den Kommentar-Editor, wenn der Dialog freigegeben ist.
    /// </summary>
    [Test]
    procedure ExecuteHandsDraftToCommentEditor;
    /// <summary>Während des Sendens sucht nichts, und die Knöpfe des Kastens wirken nicht.</summary>
    [Test]
    procedure SendingStopsSimilarIssues;
    /// <summary>Eine Liste nach dem Schließen verfällt; die Suche erfährt genau einmal davon.</summary>
    [Test]
    procedure LateSimilarIssuesAreDropped;
    /// <summary>Dieselbe Liste noch einmal baut nichts neu (kein Flackern).</summary>
    [Test]
    procedure SameSimilarIssuesKeepControls;
    /// <summary>Wird der Kasten neu gebaut, während einer seiner Knöpfe den Fokus hat, geht er an den Titel.</summary>
    [Test]
    procedure RebuiltBoxGivesFocusToTitle;
    /// <summary>Mit Tab kommt der Kasten erst nach den Feldern, vor „Anlegen“.</summary>
    [Test]
    procedure TabReachesSimilarBoxLast;
    /// <summary>issues.create.duplicates aus: keine Suche, kein Kasten.</summary>
    [Test]
    procedure WithoutSimilarSearchNoBox;
    /// <summary>Abnahme #2646: Hinweise nur bei Fehlern, „Anlegen“ ist nie gesperrt.</summary>
    [Test]
    procedure HintsOnlyForBugsAndNeverBlock;
    /// <summary>Abnahme #2646: Ein Knopf ändert den Text, „Rückgängig“ holt ihn zurück.</summary>
    [Test]
    procedure HintButtonChangesTextWithUndo;
    /// <summary>Abnahme #2646: Leere Pflichtfelder eines Formulars stehen vor dem Senden in den Hinweisen.</summary>
    [Test]
    procedure HintsNameEmptyFormFields;
    /// <summary>issues.create.bugCheck aus: keine Zeilen, keine Uhr.</summary>
    [Test]
    procedure WithoutRulesNoHints;
    /// <summary>Jede Eingabe startet die Wartezeit neu.</summary>
    [Test]
    procedure TypingStartsTheHintDelay;
    /// <summary>Zweimal gedrückt, bevor die Zeilen folgen: Der Text ändert sich nur einmal.</summary>
    [Test]
    procedure SecondClickOnHintDoesNothing;
    /// <summary>„Ausfüllen“ führt in eine leere Zeile unter der Überschrift, auch wenn dort gleich die nächste steht.
    /// </summary>
    [Test]
    procedure FillInGoesBelowItsHeading;
    /// <summary>Entwürfe kommen auch mit #13#10 (Fehlerbericht, Notizen): Jeder Umbruch steht einmal in den Feldern,
    /// und „Ausfüllen“ trifft die Zeile unter der Überschrift.</summary>
    [Test]
    procedure DraftWithWindowsLineBreaks;
    /// <summary>Wächst das Fenster unter den Bildschirmrand, rückt es hoch und wird erst dann niedriger.</summary>
    [Test]
    procedure WindowStaysOnScreen;
    /// <summary>Das Mausrad rollt das Textfeld mit der Schreibmarke, nicht den Dialog (#4334).</summary>
    [Test]
    procedure WheelInMemoLeavesRowsAlone;
    /// <summary>Kleiner Bildschirm (1920 × 1080 bei 150 %) und fünf Treffer: Stand und Knöpfe bleiben sichtbar, den
    /// Rest erreicht der Bildlauf.</summary>
    [Test]
    procedure SmallScreenKeepsStatusAndButtons;
    /// <summary>#2437: Ohne Recht ist „Anlegen“ gesperrt (Schloss, Tooltip, Klick), Eingaben und Knöpfe daneben
    /// bleiben.</summary>
    [Test]
    procedure MissingRightLocksCreate;
    /// <summary>#2437: Ein anderes Projekt gibt frei bzw. sperrt; gefragt wird erst beim Verlassen des Felds.
    /// </summary>
    [Test]
    procedure OtherProjectIsAskedOnExit;
    /// <summary>#2437: Projekt getippt und gleich „Anlegen“: Auch dann fragt der Dialog vor dem Senden.</summary>
    [Test]
    procedure CreateAsksOnceMore;
    /// <summary>#2437: Ein anderer Tracker mit gleichem Projekt hat eigene Rechte.</summary>
    [Test]
    procedure OtherTrackerIsAsked;
    /// <summary>#2437: Rechte, die erst nach dem Öffnen kommen, sperren und geben wieder frei.</summary>
    [Test]
    procedure RightsArriveLater;
    /// <summary>#2437: Ohne Tracker bzw. ohne Frage nach Rechten bleibt alles wie bisher.</summary>
    [Test]
    procedure WithoutLockNothingChanges;
    /// <summary>Wechsel des Trackers: Präfix, Text und Typ aus der Vorlage des vorigen gehen mit ihm.</summary>
    [Test]
    procedure OtherTrackerDropsTemplate;
    /// <summary>Wechsel des Trackers: Was der Benutzer selbst geschrieben hat, bleibt.</summary>
    [Test]
    procedure OtherTrackerKeepsTypedText;
    /// <summary>Kommen die Vorlagen erst, wenn der Benutzer schon schreibt, bleibt es beim leeren Issue mit seinem
    /// Text.</summary>
    [Test]
    procedure LateTemplateKeepsTypedText;
    /// <summary>Vorlage von Hand gewechselt: Geschriebenes bleibt.</summary>
    [Test]
    procedure ChosenTemplateKeepsTypedText;
    /// <summary>Schon beim Zeigen höher als der Bildschirm: Das Fenster passt sich ein und wächst danach nicht
    /// darüber hinaus.</summary>
    [Test]
    procedure TallWindowFitsIntoScreen;
    /// <summary>Erlaubt das Repository kein leeres Issue, nimmt die Vorlage den schon geschriebenen Text auf.</summary>
    [Test]
    procedure RequiredTemplateTakesTypedText;
    /// <summary>Der Stand „Listen werden geladen …“ gilt nur, solange etwas lädt; die Meldung ohne Tracker und der
    /// Stand beim Senden bleiben.</summary>
    [Test]
    procedure OtherTrackerClearsStatus;
    /// <summary>Ein langer Stand (Fehler des Servers) wächst nach oben, nicht unter die Knöpfe.</summary>
    [Test]
    procedure LongStatusStaysAboveButtons;
    /// <summary>Passt der Dialog nicht auf den Bildschirm, bleibt der Stand über den Knöpfen zu sehen, und die Zeilen
    /// darüber rollen.</summary>
    [Test]
    procedure LowWindowKeepsStatusVisible;
    /// <summary>Issue-Felder des Repositorys machen das Fenster höher; mit dem Tracker gehen sie wieder.</summary>
    [Test]
    procedure WindowGrowsWithIssueFields;
    /// <summary>#4594: Meilensteine und Vorlagen des vorigen Projekts gehen nie an das neue.</summary>
    [Test]
    procedure OtherProjectReloadsFields;
    /// <summary>#4629: Während des Sendens sind Tracker und Projekt gesperrt; die Meldung nennt das
    /// angesprochene Projekt.</summary>
    [Test]
    procedure SendingLocksTheTarget;
    /// <summary>#4629: „&“ in einer Option der Vorlage ist zu sehen; leere Pflichtoptionen findet der
    /// Dialog weiterhin.</summary>
    [Test]
    procedure AmpersandInFormOptions;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueForm,
  Winapi.Windows,
  Winapi.Messages,
  System.StrUtils,
  System.SysUtils,
  System.DateUtils,
  System.Types,
  System.UITypes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.IssueForms,
  Atlas.IDE.Tracker.Issues.Contract.NewIssue,
  Atlas.IDE.Tracker.Issues.Contract.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Internals.IssueForms,
  Atlas.IDE.Tracker.Issues.Internals.NewIssuePlan,
  Atlas.IDE.Tracker.Issues.Internals.NewIssueSimilar,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.IssueTip,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueBox,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueDialog,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueHints,
  Atlas.IDE.Tracker.Issues.Hosting.NewIssueSimilar,
  Atlas.Tests.SourceText,
  Atlas.Vcl.Controls.ControlLocks;

type
  /// <summary>Rechte für den Dialog (#2437): gesperrte Projekte, Fragen und der Rückruf nach dem Lesen.</summary>
  TLockSource = class
  private
    /// <summary>Gesperrte Projekte („Server/Projekt“).</summary>
    FLocked: TArray<string>;
    /// <summary>Gefragte Projekte.</summary>
    FAsked: TArray<string>;
    /// <summary>Was der Dialog nach dem Lesen der Rechte ausführt; nil = keiner offen.</summary>
    FRecheck: TProc;
    /// <summary>Wie oft gesendet wurde.</summary>
    FSent: Integer;
  public
    /// <summary>ASetup um die Fragen nach den Rechten ergänzt.</summary>
    function Attach(const ASetup: TAtlasNewIssueSetup): TAtlasNewIssueSetup;
    /// <summary>Dialog mit ASetup; „Anlegen“ zählt FSent.</summary>
    function Open(const ASetup: TAtlasNewIssueSetup): TAtlasNewIssueDialog;
    /// <summary>Rechte neu gelesen: ALocked sind gesperrt.</summary>
    procedure Loaded(const ALocked: TArray<string>);
  end;

{ TLockSource }

function TLockSource.Attach(const ASetup: TAtlasNewIssueSetup): TAtlasNewIssueSetup;
begin
  Result := ASetup;
  Result.LockOf :=
    function(ATarget: TAtlasTrackerTarget): string
    var
      mProject: string;
    begin
      Result := '';
      FAsked := FAsked + [ATarget.Project];
      for mProject in FLocked do
      begin
        if SameText(mProject, ATarget.Server + '/' + ATarget.Project) then
        begin
          Result := 'Kein Recht in ' + ATarget.Project;
        end;
      end;
    end;
  Result.Watch :=
    procedure(ARecheck: TProc)
    begin
      FRecheck := ARecheck;
    end;
end;

function TLockSource.Open(const ASetup: TAtlasNewIssueSetup): TAtlasNewIssueDialog;
begin
  Result := TAtlasNewIssueDialog.CreateDialog(nil, ASetup, nil,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      Inc(FSent);
    end);
end;

procedure TLockSource.Loaded(const ALocked: TArray<string>);
begin
  FLocked := ALocked;
  FRecheck();
end;


type
  /// <summary>Attrappe der Suche: merkt, was der Dialog meldet, und zeigt Listen auf Zuruf.</summary>
  TFakeSimilar = class(TInterfacedObject, IAtlasNewIssueSimilar)
  public
    /// <summary>Titel und Suchtext beim Öffnen, durch | getrennt.</summary>
    Opened: string;
    /// <summary>Rückruf des Dialogs; bleibt nach Close stehen, um eine späte Antwort nachzustellen.</summary>
    Show: TAtlasNewIssueSimilarDone;
    Inputs: TArray<TAtlasNewIssueSimilarInput>;
    /// <summary>Antwort auf CanComment.</summary>
    Comments: Boolean;
    /// <summary>Gezeigte Issues: "Projekt|Kennung", im Browser mit "|Browser".</summary>
    Shown: string;
    Closed: Integer;
    /// <summary>Kennung, zu der stattdessen kommentiert wird; leer = keine.</summary>
    Commented: string;
    /// <summary>Eingabe zu Commented.</summary>
    Draft: TAtlasNewIssueSimilarInput;
    /// <summary>Stand von Closed bei CommentInstead.</summary>
    ClosedBefore: Integer;
    /// <summary>Attrappe, bei der Kommentare möglich sind.</summary>
    constructor Create;
    /// <summary>Letzte gemeldete Eingabe.</summary>
    function Last: TAtlasNewIssueSimilarInput;
    /// <inheritdoc/>
    procedure Open(const ATitle, AQuery: string; const AShow: TAtlasNewIssueSimilarDone);
    /// <inheritdoc/>
    procedure Changed(const AInput: TAtlasNewIssueSimilarInput);
    /// <inheritdoc/>
    function CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    procedure ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string; ABrowser: Boolean);
    /// <inheritdoc/>
    procedure CommentInstead(const AKey: string; const AInput: TAtlasNewIssueSimilarInput);
    /// <inheritdoc/>
    procedure Close;
  end;

constructor TFakeSimilar.Create;
begin
  inherited Create;
  Comments := True;
end;

function TFakeSimilar.Last: TAtlasNewIssueSimilarInput;
begin
  Result := Inputs[High(Inputs)];
end;

procedure TFakeSimilar.Open(const ATitle, AQuery: string; const AShow: TAtlasNewIssueSimilarDone);
begin
  Opened := ATitle + '|' + AQuery;
  Show := AShow;
end;

procedure TFakeSimilar.Changed(const AInput: TAtlasNewIssueSimilarInput);
begin
  Inputs := Inputs + [AInput];
end;

function TFakeSimilar.CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := Comments;
end;

procedure TFakeSimilar.ShowIssue(const ATarget: TAtlasTrackerTarget; const AKey: string; ABrowser: Boolean);
begin
  Shown := ATarget.Project + '|' + AKey;
  if ABrowser then
  begin
    Shown := Shown + '|Browser';
  end;
end;

procedure TFakeSimilar.CommentInstead(const AKey: string; const AInput: TAtlasNewIssueSimilarInput);
begin
  Commented := AKey;
  Draft := AInput;
  ClosedBefore := Closed;
end;

procedure TFakeSimilar.Close;
begin
  Inc(Closed);
end;

function Setup(AIncludeCode: Boolean): TAtlasNewIssueSetup;
begin
  Result := TAtlasNewIssueSetup.Empty;
  Result.Trackers := [TAtlasNewIssueTracker.Create('Firma (YouTrack · https://yt.local)',
    TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', '')),
    TAtlasNewIssueTracker.Create('Privat (GitHub · https://github.com)',
    TAtlasTrackerTarget.Create('github', 'https://github.com', '', ''))];
  Result.TrackerIndex := 0;
  Result.Title := 'Speicherleck beim Schließen';
  Result.Description := 'Fundstelle: `Main.pas`, Zeile 3';
  Result.Code := '// TODO Speicherleck beim Schließen';
  Result.IncludeCode := AIncludeCode;
  Result.CanStart := False;
  Result.Rules := TAtlasNewIssueRules.Create;
end;

/// <summary>GitHub-Tracker gewählt, Fakten und Zuordnung wie im Plugin; AOnSend zählt bzw. merkt.</summary>
function GitHubSetup: TAtlasNewIssueSetup;
begin
  Result := Setup(True);
  Result.Trackers := [TAtlasNewIssueTracker.Create('GitHub',
    TAtlasTrackerTarget.Create('github', 'https://github.com', 'acme/kasse', ''))];
  Result.TrackerIndex := 0;
  Result.Facts.Version := '2.2.0';
  Result.Facts.Ide := 'Delphi 13 (64-Bit-IDE)';
  Result.Mappings := TAtlasIssueForms.ParseMapping(TAtlasIssueForms.cDefaultMapping);
end;

/// <summary>Vorlagen „Fehler“ (Formular mit Pflichtfeldern) und „Wunsch“ (Markdown), ohne leeres Issue.
/// </summary>
function GitHubFields: TAtlasNewIssueFields;
var
  mBlank: Boolean;
begin
  Result := TAtlasNewIssueFields.Empty;
  Result.GitHub.Forms := TAtlasIssueForms.ReadAll([TAtlasIssueFormFile.Create('1-fehler.yml', TTestSource.Lines(['name: Fehler',
    'title: "Fehler: "', 'labels: ["bug"]', 'type: Bug', 'body:', '  - type: input', '    id: version',
    '    attributes:', '      label: Atlas-Version', '    validations:', '      required: true',
    '  - type: dropdown', '    id: ide', '    attributes:', '      label: IDE', '      options:',
    '        - Delphi 12 (64-Bit-IDE)', '        - Delphi 13 (64-Bit-IDE)', '  - type: textarea', '    id: steps',
    '    attributes:', '      label: Schritte', '    validations:', '      required: true', '  - type: textarea',
    '    id: log', '    attributes:', '      label: Log', '      render: text'])),
    TAtlasIssueFormFile.Create('2-wunsch.md', TTestSource.Lines(['---', 'name: Wunsch', 'title: "[Wunsch] "', '---',
    '## Was fehlt?'])), TAtlasIssueFormFile.Create('config.yml', 'blank_issues_enabled: false')], mBlank);
  Result.GitHub.BlankAllowed := mBlank;
end;

/// <summary>Ein offenes ähnliches Issue, vor drei Tagen angelegt.</summary>
function Similar(const AKey, ATitle, AState: string): TAtlasNewIssueSimilar;
begin
  Result := Default(TAtlasNewIssueSimilar);
  Result.Key := AKey;
  Result.Title := ATitle;
  Result.State := AState;
  Result.Created := TTimeZone.Local.ToUniversalTime(Now) - 3;
end;

/// <summary>Dialog für GitHub mit der Attrappe AFake als Suche.</summary>
function SimilarDialog(const AFake: IAtlasNewIssueSimilar; const AOnSend: TAtlasNewIssueSendEvent):
  TAtlasNewIssueDialog;
var
  mSetup: TAtlasNewIssueSetup;
begin
  mSetup := GitHubSetup;
  mSetup.Similar := AFake;
  Result := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, AOnSend);
end;

/// <summary>ASetup mit den Hinweisen der Shell: Projekt Kunden 1.4.0.0, Benutzer anna.</summary>
function WithHints(const ASetup: TAtlasNewIssueSetup): TAtlasNewIssueSetup;
begin
  Result := ASetup;
  TAtlasNewIssuePlan.AddHints(Result, 'C:\Arbeit\Kunden\Kunden.dproj', '1.4.0.0', '');
  Result.HintFacts.Identity := TArray<string>.Create('anna');
end;

/// <summary>Beschriftungen der gezeigten Hinweise, durch | getrennt.</summary>
function HintLines(ADialog: TAtlasNewIssueDialog): string;
var
  mTexts: TArray<string>;
  mIndex: Integer;
begin
  mTexts := nil;
  SetLength(mTexts, Length(ADialog.Parts.Content.HintRow.Lines));
  for mIndex := 0 to High(mTexts) do
  begin
    mTexts[mIndex] := ADialog.Parts.Content.HintRow.Lines[mIndex].Caption;
  end;
  Result := string.Join('|', mTexts);
end;

/// <summary>Erwarteter Text einer Zeile.</summary>
function HintText(AKind: TAtlasNewIssueHintKind; const ADetail: string): string;
begin
  Result := TAtlasNewIssueHintRow.LineText(TAtlasNewIssueHint.Create(AKind, ADetail));
end;

{ TAtlasNewIssueDialogTests }

procedure TAtlasNewIssueDialogTests.IncludeCodeFollowsSetting;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(False), nil, nil);
  try
    Assert.IsFalse(mDialog.Parts.Content.IncludeCodeBox.Checked, 'nicht vorausgewählt');
    Assert.IsFalse(mDialog.Parts.Content.CodeMemo.Enabled);
    Assert.AreEqual('Fundstelle: `Main.pas`, Zeile 3', mDialog.Draft.Description, 'ohne Code');
    mDialog.Parts.Content.IncludeCodeBox.Checked := True;
    Assert.IsTrue(mDialog.Parts.Content.CodeMemo.Enabled);
    Assert.IsTrue(mDialog.Draft.Description.EndsWith('```pascal' + #10 + '// TODO Speicherleck beim Schließen' + #10 +
      '```'), mDialog.Draft.Description);
    Assert.IsFalse(mDialog.Parts.StartNowBox.Enabled, '„gleich beginnen“ nur mit „Meine Issues“');
  finally
    mDialog.Free;
  end;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(True), nil, nil);
  try
    Assert.IsTrue(mDialog.Parts.Content.IncludeCodeBox.Checked, 'Vorgabe an');
    Assert.IsTrue(mDialog.Draft.Description.Contains('```pascal'));
    Assert.IsFalse(mDialog.Parts.Buttons.CreateButton.Enabled, 'ohne Haken OnSend kein Anlegen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.SendOnlyOnClick;
var
  mDialog: TAtlasNewIssueDialog;
  mSent: Integer;
  mTarget: TAtlasTrackerTarget;
  mDraft: TAtlasNewIssueDraft;
  mDone: TAtlasNewIssueSendDone;
  mResult: TAtlasNewIssueResult;
begin
  mSent := 0;
  mDone := nil;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(True), nil,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      Inc(mSent);
      mTarget := ATarget;
      mDraft := ADraft;
      mDone := ADone;
    end);
  try
    mDialog.Parts.TypeBox.Text := 'Bug';
    mDialog.Parts.AssignToMeBox.Checked := True;
    Assert.IsFalse(mDialog.Parts.AssigneeBox.Enabled, '„mir zuweisen“ ersetzt Zuständig');
    Assert.AreEqual(0, mSent, 'nichts ohne Klick');
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled);
    mDialog.Parts.ProjectEdit.Text := 'KASSE';
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(1, mSent);
    Assert.IsTrue(mDialog.Sending);
    Assert.IsFalse(mDialog.Parts.Buttons.CreateButton.Enabled, 'kein zweites Senden');
    Assert.IsFalse(mDialog.Parts.Buttons.CancelButton.Enabled, 'nicht schließen, solange gesendet wird');
    Assert.AreEqual('KASSE', mTarget.Project, 'Projekt aus dem Feld');
    Assert.AreEqual('Speicherleck beim Schließen', mDraft.Title);
    Assert.AreEqual('Bug', mDraft.IssueType);
    Assert.IsTrue(mDraft.AssignToMe);
    // 403: Dialog bleibt offen und nennt die Ursache.
    mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Rejected);
    mResult.HttpStatus := 403;
    mDone(mResult);
    Assert.IsFalse(mDialog.Sending);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'offen');
    Assert.AreEqual(TAtlasNewIssueMessages.Fmt(TAtlasNewIssueMessageId.Rejected, [403]),
      mDialog.Parts.StatusLabel.Caption);
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled, 'erneut versuchen');
    // Erfolg: schließt mit OK und merkt das Ergebnis.
    mDialog.Parts.Buttons.CreateButton.Click;
    mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Created);
    mResult.Key := 'ATL-130';
    mDone(mResult);
    Assert.AreEqual(Integer(mrOk), Integer(mDialog.ModalResult));
    Assert.AreEqual('ATL-130', mDialog.IssueResult.Key);
  finally
    mDialog.Free;
  end;
  // Ein später Rückruf nach dem Schließen verfällt.
  mDone(mResult);
  mDone := nil;
end;

procedure TAtlasNewIssueDialogTests.TrackersAndFields;
var
  mDialog: TAtlasNewIssueDialog;
  mTarget: TAtlasTrackerTarget;
  mFields: TAtlasNewIssueFields;
  mLoads: Integer;
  mSetup: TAtlasNewIssueSetup;
begin
  mLoads := 0;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(True),
    procedure(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone)
    begin
      Inc(mLoads);
    end, nil);
  try
    Assert.AreEqual('ATL', mDialog.Parts.ProjectEdit.Text, 'Projekt aus der Zuordnung');
    Assert.IsTrue(mDialog.Target(mTarget));
    Assert.AreEqual('youtrack', mTarget.Provider);
    // Wechsel des Trackers: Projekt des Eintrags, Listen neu.
    mDialog.Parts.TrackerBox.Choice := 1;
    mDialog.Parts.TrackerBox.OnChange(mDialog.Parts.TrackerBox);
    Assert.AreEqual('', mDialog.Parts.ProjectEdit.Text);
    Assert.AreEqual(0, mLoads, 'GitHub ohne owner/repo: nichts zu laden');
    mDialog.Parts.ProjectEdit.Text := 'acme/kasse';
    Assert.IsTrue(mDialog.Target(mTarget));
    Assert.AreEqual('acme/kasse', mTarget.Project);
    mDialog.LoadFields;
    Assert.AreEqual(1, mLoads);
    // Listen übernehmen; was eingetippt ist, bleibt.
    mDialog.Parts.TypeBox.Text := 'eigener Typ';
    mFields := TAtlasNewIssueFields.Empty;
    mFields.TypeField := 'Typ';
    mFields.Types := TArray<string>.Create('Fehler', 'Aufgabe');
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('Fehler,Aufgabe', string.Join(',', mDialog.Parts.TypeBox.Values));
    Assert.AreEqual('eigener Typ', mDialog.Parts.TypeBox.Text);
    Assert.AreEqual('Typ', mDialog.Draft.TypeField);
    mDialog.ShowFields(TAtlasNewIssueFields.Empty, False);
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueLoadFailed),
      mDialog.Parts.StatusLabel.Caption);
  finally
    mDialog.Free;
  end;
  // Ohne Tracker: Hinweis, kein Anlegen.
  mSetup := TAtlasNewIssueSetup.Empty;
  mSetup.Title := 'x';
  mSetup.Rules := TAtlasNewIssueRules.Create;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
    end);
  try
    Assert.IsFalse(mDialog.Parts.Buttons.CreateButton.Enabled);
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueNoTracker),
      mDialog.Parts.StatusLabel.Caption);
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
end;

procedure TAtlasNewIssueDialogTests.TemplateWithFormFields;
var
  mDialog: TAtlasNewIssueDialog;
  mDraft: TAtlasNewIssueDraft;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mDialog.ShowFields(GitHubFields, True);
    Assert.IsTrue(mDialog.Parts.TemplateBox.Visible, 'Zeile „Vorlage“ mit Vorlagen');
    Assert.AreEqual('Fehler,Wunsch', string.Join(',', mDialog.Parts.TemplateBox.Values), 'ohne „Leeres Issue“');
    Assert.AreEqual(0, mDialog.Parts.TemplateBox.Choice);
    Assert.AreEqual('Fehler: Speicherleck beim Schließen', mDialog.Parts.TitleEdit.Text);
    Assert.IsTrue(mDialog.Parts.Content.FormPanel.Visible);
    Assert.AreEqual('2.2.0', mDialog.Parts.Content.FormPanel.Inputs[0].Edit.Text, 'version={version}');
    Assert.AreEqual(1, mDialog.Parts.Content.FormPanel.Inputs[1].Box.Choice -
      mDialog.Parts.Content.FormPanel.Inputs[1].BoxOffset,
      'Delphi 13 (64-Bit-IDE)');
    Assert.IsTrue(string(mDialog.Parts.Content.FormPanel.Inputs[3].Memo.Text).Contains('// TODO Speicherleck'),
      'Code ins textarea mit render');
    mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text := 'Öffnen und schließen';
    mDraft := mDialog.Draft;
    Assert.IsTrue(mDraft.Description.StartsWith('### Atlas-Version' + #10#10 + '2.2.0'), mDraft.Description);
    Assert.IsTrue(mDraft.Description.Contains('### Schritte' + #10#10 + 'Öffnen und schließen'));
    Assert.AreEqual('bug', string.Join(',', mDraft.GitHub.Labels));
    Assert.AreEqual('', mDraft.GitHub.IssueType, 'ohne Issue-Typen des Repositorys kein type');
    // Wechsel auf die Markdown-Vorlage: Präfix getauscht, ihr Text in der Beschreibung.
    mDialog.Parts.TemplateBox.Choice := 1;
    mDialog.Parts.TemplateBox.OnChange(mDialog.Parts.TemplateBox);
    Assert.AreEqual('[Wunsch] Speicherleck beim Schließen', mDialog.Parts.TitleEdit.Text);
    Assert.IsFalse(mDialog.Parts.Content.FormPanel.Visible);
    Assert.IsTrue(string(mDialog.Parts.Content.DescriptionMemo.Text).StartsWith('## Was fehlt?'));
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.RequiredFieldsBlockSending;
var
  mDialog: TAtlasNewIssueDialog;
  mSent: Integer;
begin
  mSent := 0;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      Inc(mSent);
    end);
  try
    mDialog.ShowFields(GitHubFields, True);
    mDialog.Parts.Content.FormPanel.Inputs[0].Edit.Text := '';
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(0, mSent, 'Pflichtfelder fehlen');
    Assert.AreEqual(TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueRequiredMany, ['Atlas-Version, Schritte']),
      mDialog.Parts.StatusLabel.Caption);
    mDialog.Parts.Content.FormPanel.Inputs[0].Edit.Text := '2.2.0';
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.NewIssueRequired, ['Schritte']),
      mDialog.Parts.StatusLabel.Caption);
    mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text := 'Öffnen';
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(1, mSent);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.MilestoneTypeAndIssueFields;
var
  mDialog: TAtlasNewIssueDialog;
  mFields: TAtlasNewIssueFields;
  mField: TAtlasGitHubIssueField;
  mDraft: TAtlasNewIssueDraft;
  mRules: IAtlasNewIssueRules;
begin
  mRules := TAtlasNewIssueRules.Create;
  mFields := GitHubFields;
  mFields.Types := TArray<string>.Create('bug', 'docs');
  mFields.GitHub.IssueTypes := TArray<string>.Create('Bug', 'Task');
  mFields.GitHub.Milestones := [TAtlasGitHubMilestone.Create(3, 'v2.2.0'), TAtlasGitHubMilestone.Create(5, 'v2.3.0')];
  mField := Default(TAtlasGitHubIssueField);
  mField.Id := 12;
  mField.Name := 'Aufwand';
  mField.Kind := TAtlasIssueFieldKind.Number;
  mFields.GitHub.Fields := [mField];
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mDialog.ShowFields(mFields, True);
    Assert.IsTrue(mDialog.Parts.StartNowBox.Parent.BoundsRect.Bottom <= mDialog.Parts.Body.Height,
      'das Fenster wächst um Vorlage, Meilenstein und Issue-Feld, keine Zeile fehlt');
    Assert.AreEqual('Bug,Task', string.Join(',', mDialog.Parts.TypeBox.Values), 'Issue-Typen statt Labels');
    Assert.AreEqual('Bug', mDialog.Parts.TypeBox.Text, 'Typ der Vorlage');
    Assert.IsTrue(mDialog.Parts.MilestoneBox.Visible);
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueNone) + ',v2.2.0,v2.3.0',
      string.Join(',', mDialog.Parts.MilestoneBox.Values));
    mDialog.Parts.MilestoneBox.Choice := 2;
    Assert.AreEqual(1, Integer(Length(mDialog.Parts.FieldRows.Edits)));
    mDialog.Parts.FieldRows.Edits[0].Text := 'viel';
    Assert.AreEqual('Aufwand', mDialog.Parts.FieldRows.InvalidField(mRules));
    mDialog.Parts.FieldRows.Edits[0].Text := '3';
    mDraft := mDialog.Draft;
    Assert.AreEqual('Bug', mDraft.GitHub.IssueType);
    Assert.AreEqual('', mDraft.IssueType, 'kein Label für den Typ');
    Assert.AreEqual(5, mDraft.GitHub.Milestone);
    Assert.AreEqual(1, Integer(Length(mDraft.GitHub.FieldValues)));
    Assert.AreEqual('3', mDraft.GitHub.FieldValues[0].Value);
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
end;

procedure TAtlasNewIssueDialogTests.BrowserLinkWithTemplateValues;
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
  mOpened: string;
begin
  mOpened := '';
  mSetup := GitHubSetup;
  mSetup.OnBrowse :=
    procedure(AUrl: string)
    begin
      mOpened := AUrl;
    end;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.ShowFields(GitHubFields, True);
    Assert.IsTrue(mDialog.Parts.Buttons.BrowseButton.Enabled);
    mDialog.Parts.Buttons.BrowseButton.Click;
    Assert.IsTrue(mOpened.StartsWith('https://github.com/acme/kasse/issues/new?template=1-fehler.yml&title=Fehler'),
      mOpened);
    Assert.IsTrue(mOpened.Contains('&version=2.2.0'), mOpened);
    Assert.IsFalse(mOpened.Contains('&labels='), 'Labels setzt das Formular von GitHub selbst');
  finally
    mDialog.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.WithoutGitHubDataRowsStayHidden;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(True), nil, nil);
  try
    mDialog.ShowFields(TAtlasNewIssueFields.Empty, True);
    Assert.IsFalse(mDialog.Parts.TemplateBox.Visible, 'YouTrack: keine Vorlagen');
    Assert.IsFalse(mDialog.Parts.MilestoneBox.Visible);
    Assert.AreEqual(0, mDialog.Parts.FieldRows.Height);
    Assert.IsFalse(mDialog.Parts.Content.FormPanel.Visible);
    Assert.IsFalse(mDialog.Parts.Buttons.BrowseButton.Visible, 'ohne OnBrowse kein Knopf');
    Assert.AreEqual('Fundstelle: `Main.pas`, Zeile 3', mDialog.Draft.Description.Split([#10])[0]);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.BugPreselectsTypeAndTemplate;
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
  mFields: TAtlasNewIssueFields;
  mBlank: Boolean;
begin
  // YouTrack: Typ aus der Liste, aber nie statt eines eingetippten.
  mSetup := Setup(True);
  mSetup.Bug := True;
  mFields := TAtlasNewIssueFields.Empty;
  mFields.Types := TArray<string>.Create('Aufgabe', 'Fehler');
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('Fehler', mDialog.Parts.TypeBox.Text);
    mDialog.Parts.TypeBox.Text := 'Aufgabe';
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('Aufgabe', mDialog.Parts.TypeBox.Text, 'Eingetipptes bleibt');
  finally
    mDialog.Free;
  end;
  // GitHub: die Vorlage „Fehler“ statt „Leeres Issue“ und der ersten Vorlage.
  mSetup := GitHubSetup;
  mSetup.Bug := True;
  mFields := TAtlasNewIssueFields.Empty;
  mFields.GitHub.Forms := TAtlasIssueForms.ReadAll([TAtlasIssueFormFile.Create('1-wunsch.md',
    TTestSource.Lines(['---', 'name: Wunsch', '---', 'Was fehlt?'])), TAtlasIssueFormFile.Create('2-fehler.md',
    TTestSource.Lines(['---', 'name: Fehler', 'labels: bug', '---', 'Was geschah?']))], mBlank);
  mFields.GitHub.BlankAllowed := True;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual(2, mDialog.Parts.TemplateBox.Choice, 'hinter „Leeres Issue“ und „Wunsch“');
    Assert.AreEqual('bug', string.Join(',', mDialog.Draft.GitHub.Labels));
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.BugDraftFillsFormFields;
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
begin
  mSetup := GitHubSetup;
  mSetup.Bug := True;
  mSetup.Code := '';
  mSetup.Facts.Finding := 'EAccessViolation in TKasse.Buche';
  mSetup.Facts.Stack := 'Kasse.pas:42 TKasse.Buche';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.ShowFields(GitHubFields, True);
    Assert.AreEqual('2.2.0', mDialog.Parts.Content.FormPanel.Inputs[0].Edit.Text);
    Assert.AreEqual('Kasse.pas:42 TKasse.Buche', Trim(mDialog.Parts.Content.FormPanel.Inputs[3].Memo.Text),
      'Stapel im Feld mit render');
  finally
    mDialog.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.SimilarBoxSitsBelowTitle;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mRow: TAtlasNewIssueSimilarRow;
  mHeight: Integer;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mRow := mDialog.Parts.SimilarRow;
    Assert.AreEqual(0, mRow.Height, 'ohne Treffer kein Kasten');
    // Die Vorlage tauscht die Beschreibung aus; der leere Kasten davor darf dabei nicht dahinter geraten.
    mDialog.ShowFields(GitHubFields, True);
    mHeight := mDialog.ClientHeight;
    mFake.Show([Similar('#812', 'Zugriffsverletzung beim Schließen', 'open'), Similar('#90', 'Absturz', 'open')]);
    Assert.AreEqual(2, Integer(Length(mRow.Lines)));
    Assert.IsTrue(mRow.Lines[0].Visible);
    Assert.AreEqual(mRow.NeededHeight, mRow.Height);
    Assert.AreEqual(mHeight + mRow.Height, mDialog.ClientHeight, 'Fenster wächst mit');
    Assert.AreEqual(mDialog.Parts.TitleEdit.Parent.BoundsRect.Bottom, mRow.Top, 'gleich unter dem Titel');
    Assert.AreEqual(mRow.BoundsRect.Bottom, mDialog.Parts.Content.Top, 'darunter die Beschreibung');
    mFake.Show([Similar('#812', 'Zugriffsverletzung beim Schließen', 'open')]);
    Assert.AreEqual(1, Integer(Length(mRow.Lines)));
    Assert.AreEqual(mHeight + mRow.Height, mDialog.ClientHeight, 'ein Treffer weniger');
    mFake.Show(nil);
    Assert.AreEqual(0, mRow.Height, 'keine Treffer, kein Kasten');
    Assert.AreEqual(0, mRow.ControlCount);
    Assert.AreEqual(mHeight, mDialog.ClientHeight);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.SimilarLinesNameStateAndAge;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mRow: TAtlasNewIssueSimilarRow;
  mIssues: TArray<TAtlasNewIssueSimilar>;
  mNow: TDateTime;
  mAge, mDone: string;
begin
  mNow := EncodeDate(2026, 12, 20);
  mAge := TAtlasIssueTip.AgeText(mNow - 3, mNow);
  mDone := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.SimilarResolved);
  mIssues := [Similar('#812', 'Leck beim Schließen', 'Offen'), Similar('#90', 'Leck', 'Fixed'),
    Similar('#7', 'Alt', '')];
  mIssues[0].Created := mNow - 3;
  mIssues[1].Created := mNow - 3;
  mIssues[1].Resolved := True;
  mIssues[2].Created := 0;
  Assert.AreEqual('Offen · ' + mAge, TAtlasNewIssueSimilarRow.StatusText(mIssues[0], mNow));
  Assert.AreEqual(mDone + ' · ' + mAge, TAtlasNewIssueSimilarRow.StatusText(mIssues[1], mNow),
    'erledigt sagt der Kasten, nicht der Name des Zustands');
  Assert.AreEqual('', TAtlasNewIssueSimilarRow.StatusText(mIssues[2], mNow), 'nichts bekannt');
  mIssues[2].State := 'Offen';
  Assert.AreEqual('Offen', TAtlasNewIssueSimilarRow.StatusText(mIssues[2], mNow), 'ohne Datum kein Alter');
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mFake.Show(mIssues);
    mRow := mDialog.Parts.SimilarRow;
    Assert.AreEqual('#812 Leck beim Schließen', mRow.Lines[0].Caption);
    Assert.AreEqual('#90 Leck (Fixed)', mRow.Lines[1].Hint, 'der Hinweis nennt den Zustand wie im Tracker');
    Assert.IsTrue(string(mRow.States[1].Caption).StartsWith(mDone), mRow.States[1].Caption);
    Assert.AreEqual('Offen', mRow.States[2].Caption);
    Assert.AreEqual(3, Integer(Length(mRow.OpenButtons)));
    Assert.AreEqual(3, Integer(Length(mRow.CommentButtons)));
    Assert.IsTrue(mRow.Lines[0].BoundsRect.Right <= mRow.States[0].Left, 'Titel vor dem Zustand');
    Assert.IsTrue(mRow.States[0].BoundsRect.Right <= mRow.OpenButtons[0].Left, 'Zustand vor „Öffnen“');
    Assert.IsTrue(mRow.OpenButtons[0].BoundsRect.Right <= mRow.CommentButtons[0].Left,
      '„Öffnen“ vor „Stattdessen kommentieren“');
    Assert.IsTrue(mRow.OpenButtons[0].TabOrder < mRow.CommentButtons[0].TabOrder, 'auch mit Tab');
    Assert.IsTrue(mRow.CommentButtons[0].TabOrder < mRow.OpenButtons[1].TabOrder, 'Zeile für Zeile');
    Assert.IsTrue(mRow.CommentButtons[0].BoundsRect.Right < mRow.Width, 'im Kasten');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.LongStateLeavesRoomForTitle;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mRow: TAtlasNewIssueSimilarRow;
  mState: string;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mState := 'Wartet auf die Rückmeldung des Kunden und die Freigabe durch den Fachbereich';
    mFake.Show([Similar('#812', 'Leck beim Schließen', mState)]);
    mRow := mDialog.Parts.SimilarRow;
    Assert.IsTrue(mRow.Lines[0].Width >= mRow.States[0].Width - 1, 'mindestens die Hälfte für den Titel');
    Assert.IsTrue(mRow.Lines[0].BoundsRect.Right <= mRow.States[0].Left, 'nicht übereinander');
    Assert.IsTrue(mRow.States[0].Hint.StartsWith(mState), 'der ganze Zustand steht im Hinweis');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.WithoutCommentEditorOnlyOpen;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mIssues: TArray<TAtlasNewIssueSimilar>;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mFake.Comments := False;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mIssues := [Similar('#812', 'Absturz', 'open')];
    mFake.Show(mIssues);
    Assert.AreEqual(1, Integer(Length(mDialog.Parts.SimilarRow.OpenButtons)));
    Assert.AreEqual(0, Integer(Length(mDialog.Parts.SimilarRow.CommentButtons)));
    Assert.AreEqual('', mDialog.Parts.SimilarRow.OpenButtons[0].Hint, 'von der Vorschau ist keine Rede');
    // Nach dem Einschalten von issues.preview reicht dieselbe Liste.
    mFake.Comments := True;
    mFake.Show(mIssues);
    Assert.AreEqual(1, Integer(Length(mDialog.Parts.SimilarRow.CommentButtons)));
    Assert.AreEqual(TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.SimilarCommentHint, ['#812']),
      mDialog.Parts.SimilarRow.CommentButtons[0].Hint);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.InputReachesSimilarSearch;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mSetup: TAtlasNewIssueSetup;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mSetup := Setup(False);
  mSetup.Similar := mFakeRef;
  mSetup.SimilarQuery := '"EFoo" "TMain.Close"';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    Assert.AreEqual('Speicherleck beim Schließen|"EFoo" "TMain.Close"', mFake.Opened);
    Assert.AreEqual('Speicherleck beim Schließen', mFake.Last.Title, 'schon beim Öffnen');
    Assert.AreEqual('ATL', mFake.Last.Target.Project);
    mDialog.Parts.TitleEdit.Text := 'Leck im Dialog';
    Assert.AreEqual('Leck im Dialog', mFake.Last.Title, 'Titel');
    mDialog.Parts.Content.DescriptionMemo.Text := 'Zeile 1'#13#10'Zeile 2';
    Assert.AreEqual('Zeile 1'#10'Zeile 2', mFake.Last.Description, 'Beschreibung mit #10');
    mDialog.Parts.ProjectEdit.Text := 'KASSE';
    Assert.AreEqual('KASSE', mFake.Last.Target.Project, 'anderes Projekt');
    mDialog.Parts.TrackerBox.Choice := 1;
    mDialog.Parts.TrackerBox.OnChange(mDialog.Parts.TrackerBox);
    Assert.AreEqual('github', mFake.Last.Target.Provider, 'anderer Tracker');
    Assert.AreEqual('Leck im Dialog', mFake.Last.Title);
  finally
    mDialog.Free;
  end;
end;

/// <summary>Suchtext, den die Suche aus der letzten Eingabe in AFake macht; '' = sucht nicht.</summary>
function QueryOf(AFake: TFakeSimilar): string;
var
  mWatch: TAtlasNewIssueSimilarWatch;
  mNewTarget: Boolean;
begin
  mWatch := TAtlasNewIssueSimilarWatch.Create;
  try
    mWatch.Input(AFake.Last, mNewTarget);
    Result := mWatch.Terms.Query;
  finally
    mWatch.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.TemplateTextIsNeverSearched;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mSetup: TAtlasNewIssueSetup;
  mFields: TAtlasNewIssueFields;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mSetup := GitHubSetup;
  mSetup.Title := '';
  mSetup.Description := '';
  mSetup.Similar := mFakeRef;
  mFields := GitHubFields;
  mFields.GitHub.Forms[1].TitlePrefix := 'Feature request: ';
  mFields.GitHub.Forms[1].Body := 'Describe the solution'#10'A clear and concise description';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('', QueryOf(mFake), 'Formular mit Vorbelegung');
    mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text := 'Rabatt wird doppelt gerechnet';
    Assert.AreEqual('gerechnet doppelt rabatt', QueryOf(mFake), 'eigener Text im Formular');
    mDialog.Parts.TemplateBox.Choice := 1;
    mDialog.Parts.TemplateBox.OnChange(mDialog.Parts.TemplateBox);
    Assert.AreEqual('', QueryOf(mFake), 'Markdown-Vorlage');
    Assert.IsTrue(mFake.Last.Description.Contains('concise'), 'der Kommentarentwurf behält sie');
    mDialog.Parts.Content.DescriptionMemo.Text := mDialog.Parts.Content.DescriptionMemo.Text +
      #13#10'Kassenbuch als Tabelle';
    Assert.AreEqual('kassenbuch tabelle', QueryOf(mFake), 'eigener Text unter der Vorlage');
    mDialog.Parts.TitleEdit.Text := 'Feature request: Kassenbuch';
    Assert.AreEqual('kassenbuch', QueryOf(mFake), 'eigener Titel ohne das Präfix');
    Assert.AreEqual('Feature request: Kassenbuch', mFake.Last.Title);
  finally
    mDialog.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
  mFields := TAtlasNewIssueFields.Empty;
end;

/// <summary>Sendet nichts; „Anlegen“ ist damit möglich.</summary>
function NoSend: TAtlasNewIssueSendEvent;
begin
  Result :=
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      // Die Antwort bleibt aus.
    end;
end;

procedure TAtlasNewIssueDialogTests.SimilarIssuesNeverBlockCreating;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, NoSend());
  try
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled, 'während der Suche');
    mFake.Show([Similar('#812', 'Speicherleck beim Schließen', 'open')]);
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled, 'mit Treffern');
    Assert.IsTrue(mDialog.Parts.TitleEdit.Enabled);
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.IsTrue(mDialog.Sending, 'trotz Treffern anlegen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.OpenSimilarKeepsDialogOpen;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mFake.Show([Similar('#812', 'Absturz', 'open'), Similar('#90', 'Absturz', 'closed')]);
    mDialog.Parts.SimilarRow.OpenButtons[1].Click;
    Assert.AreEqual('acme/kasse|#90', mFake.Shown);
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), 'offen');
    // Strg+Klick stellt der Kasten fest; der Dialog reicht es durch.
    mDialog.Parts.SimilarRow.OnOpen(Similar('#812', 'Absturz', 'open'), True);
    Assert.AreEqual('acme/kasse|#812|Browser', mFake.Shown);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.CommentInsteadClosesWithDraft;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, NoSend());
  try
    Assert.AreEqual('', mDialog.Similar.Instead.Key, 'ohne Klick nichts');
    mFake.Show([Similar('#812', 'Absturz', 'open')]);
    mDialog.Parts.Content.IncludeCodeBox.Checked := False;
    mDialog.Parts.SimilarRow.CommentButtons[0].Click;
    Assert.AreEqual(Integer(mrCancel), Integer(mDialog.ModalResult), 'ohne Anlegen geschlossen');
    Assert.IsFalse(mDialog.Sending);
    Assert.AreEqual('#812', mDialog.Similar.Instead.Key);
    Assert.AreEqual('acme/kasse', mDialog.Similar.Instead.Input.Target.Project);
    Assert.AreEqual('Speicherleck beim Schließen', mDialog.Similar.Instead.Input.Title);
    Assert.AreEqual('Fundstelle: `Main.pas`, Zeile 3', mDialog.Similar.Instead.Input.Description);
    Assert.AreEqual('', mFake.Commented, 'erst nach dem Dialog, also nur aus Execute');
  finally
    mDialog.Free;
  end;
end;

/// <summary>Drückt im gezeigten Dialog „Stattdessen kommentieren“ des ersten Treffers.</summary>
/// <remarks>ShowModal setzt ModalResult nach dem Zeigen zurück; darum als Nachricht, die erst die modale Schleife
/// abholt. Wirkt der Knopf nicht, schließt WM_CLOSE den Dialog, und der Test scheitert, statt zu hängen.</remarks>
procedure PostCommentClick;
var
  mDialog: TAtlasNewIssueDialog;
  mIndex: Integer;
begin
  for mIndex := 0 to Screen.CustomFormCount - 1 do
  begin
    if Screen.CustomForms[mIndex] is TAtlasNewIssueDialog then
    begin
      mDialog := TAtlasNewIssueDialog(Screen.CustomForms[mIndex]);
      PostMessage(mDialog.Parts.SimilarRow.CommentButtons[0].Handle, CN_COMMAND, BN_CLICKED shl 16, 0);
      PostMessage(mDialog.Handle, WM_CLOSE, 0, 0);
    end;
  end;
end;

procedure TAtlasNewIssueDialogTests.ExecuteHandsDraftToCommentEditor;
var
  mSetup: TAtlasNewIssueSetup;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mResult: TAtlasNewIssueResult;
  mStartNow: Boolean;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mSetup := GitHubSetup;
  mSetup.Similar := mFakeRef;
  Assert.IsFalse(TAtlasNewIssueDialog.Execute(mSetup,
    procedure(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone)
    begin
      // Läuft beim Zeigen des Dialogs.
      mFake.Show([Similar('#812', 'Absturz', 'open')]);
      PostCommentClick;
    end, NoSend(), mResult, mStartNow), 'nichts angelegt');
  Assert.AreEqual('#812', mFake.Commented);
  Assert.AreEqual(1, mFake.ClosedBefore, 'der Dialog ist schon freigegeben');
  Assert.AreEqual('acme/kasse', mFake.Draft.Target.Project);
  Assert.AreEqual('Speicherleck beim Schließen', mFake.Draft.Title);
  Assert.StartsWith('Fundstelle: `Main.pas`, Zeile 3', mFake.Draft.Description);
  Assert.Contains(mFake.Draft.Description, '// TODO Speicherleck beim Schließen', 'samt Codeausschnitt');
end;

procedure TAtlasNewIssueDialogTests.SendingStopsSimilarIssues;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mCount: Integer;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, NoSend());
  try
    mFake.Show([Similar('#812', 'Absturz', 'open')]);
    mCount := Length(mFake.Inputs);
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.IsTrue(mDialog.Sending);
    mDialog.Parts.TitleEdit.Text := 'Anderer Titel';
    Assert.AreEqual(mCount, Integer(Length(mFake.Inputs)), 'keine neue Suche');
    mDialog.Parts.SimilarRow.OpenButtons[0].Click;
    Assert.AreEqual('', mFake.Shown, '„Öffnen“ wirkt nicht');
    mDialog.Parts.SimilarRow.CommentButtons[0].Click;
    Assert.AreEqual(Integer(mrNone), Integer(mDialog.ModalResult), '„Stattdessen kommentieren“ wirkt nicht');
    Assert.AreEqual('', mDialog.Similar.Instead.Key);
    // Fehlgeschlagen: Es geht mit der jetzigen Eingabe weiter.
    mDialog.ShowResult(TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Unreachable));
    Assert.AreEqual('Anderer Titel', mFake.Last.Title);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.LateSimilarIssuesAreDropped;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mFake.Show([Similar('#1', 'Alt', '')]);
    Assert.AreEqual(0, mFake.Closed);
  finally
    mDialog.Free;
  end;
  Assert.AreEqual(1, mFake.Closed, 'die Suche erfährt vom Schließen');
  // Ohne Wirkung und ohne Zugriff auf den freigegebenen Dialog.
  mFake.Show([Similar('#2', 'Neu', '')]);
  Assert.AreEqual(1, mFake.Closed);
end;

procedure TAtlasNewIssueDialogTests.SameSimilarIssuesKeepControls;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mIssues: TArray<TAtlasNewIssueSimilar>;
  mButton: TObject;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mIssues := [Similar('#812', 'Absturz', 'open')];
    mFake.Show(mIssues);
    mButton := mDialog.Parts.SimilarRow.OpenButtons[0];
    mDialog.ActiveControl := mDialog.Parts.SimilarRow.OpenButtons[0];
    mFake.Show(Copy(mIssues));
    Assert.IsTrue(mButton = mDialog.Parts.SimilarRow.OpenButtons[0], 'derselbe Knopf');
    Assert.IsTrue(mButton = mDialog.ActiveControl, 'mit dem Fokus');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.RebuiltBoxGivesFocusToTitle;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mFake.Show([Similar('#812', 'Absturz', 'open')]);
    Assert.IsTrue(mDialog.ActiveControl = mDialog.Parts.Content.DescriptionMemo, 'der Kasten nimmt keinen Fokus');
    mDialog.ActiveControl := mDialog.Parts.SimilarRow.OpenButtons[0];
    mFake.Show([Similar('#90', 'Absturz', 'open')]);
    Assert.IsTrue(mDialog.ActiveControl = mDialog.Parts.TitleEdit);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.TabReachesSimilarBoxLast;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(True), nil, nil);
  try
    Assert.IsTrue(mDialog.Parts.SimilarRow.TabOrder > mDialog.Parts.Content.TabOrder, 'nach der Beschreibung');
    Assert.IsTrue(mDialog.Parts.SimilarRow.TabOrder > mDialog.Parts.StartNowBox.Parent.TabOrder,
      'nach den übrigen Feldern');
    Assert.IsTrue(mDialog.Parts.SimilarRow.Parent = mDialog.Parts.Content.Parent, 'im selben Bereich');
    Assert.IsTrue(mDialog.Parts.Body.TabOrder < mDialog.Parts.Buttons.TabOrder, 'vor „Anlegen“');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.WithoutSimilarSearchNoBox;
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
begin
  mSetup := Setup(True);
  mSetup.SimilarQuery := '"EFoo"';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.Parts.TitleEdit.Text := 'Absturz beim Start';
    mDialog.LoadFields;
    Assert.AreEqual(0, mDialog.Parts.SimilarRow.Height);
    Assert.AreEqual(0, mDialog.Parts.SimilarRow.ControlCount);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.HintsOnlyForBugsAndNeverBlock;
var
  mDialog: TAtlasNewIssueDialog;
  mHeight: Integer;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, WithHints(Setup(False)), nil,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      // Hier wird nichts gesendet.
    end);
  try
    mHeight := mDialog.ClientHeight;
    mDialog.Parts.TypeBox.Text := 'Aufgabe';
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual('', HintLines(mDialog), 'keine Hinweise ohne Fehler');
    Assert.AreEqual(mHeight, mDialog.ClientHeight);
    mDialog.Parts.TypeBox.Text := 'Bug';
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual(string.Join('|', [HintText(TAtlasNewIssueHintKind.VersionMissing, ''),
      HintText(TAtlasNewIssueHintKind.StepsMissing, ''), HintText(TAtlasNewIssueHintKind.ExpectedMissing, ''),
      HintText(TAtlasNewIssueHintKind.ActualMissing, '')]), HintLines(mDialog));
    Assert.AreEqual(mHeight + mDialog.Parts.Content.HintRow.Height, mDialog.ClientHeight, 'Fenster wächst mit');
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled, '„Anlegen“ bleibt möglich');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.HintButtonChangesTextWithUndo;
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
  mOld: string;
begin
  mSetup := WithHints(Setup(False));
  mSetup.Description := 'Version 1.4 stürzt ab'#10'## Schritte'#10'- Start'#10 +
    '## Erwartet'#10'a'#10'## Tatsächlich'#10'b';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.Parts.TypeBox.Text := 'Bug';
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual(HintText(TAtlasNewIssueHintKind.StepsUnnumbered, ''), HintLines(mDialog));
    mOld := mDialog.Parts.Content.DescriptionMemo.Text;
    mDialog.Parts.Content.HintRow.Buttons[0].Click;
    Assert.IsTrue(string(mDialog.Parts.Content.DescriptionMemo.Text).Contains('1. Start'), 'nummeriert');
    Assert.AreEqual(HintText(TAtlasNewIssueHintKind.StepsUnnumbered, ''), HintLines(mDialog),
      'die Zeilen folgen erst nach der Wartezeit');
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual(HintText(TAtlasNewIssueHintKind.StepsNumbered, ''), HintLines(mDialog));
    Assert.IsTrue(mDialog.Parts.Content.HintRow.Buttons[0] = nil, 'in Ordnung braucht keinen Knopf');
    mDialog.Parts.Content.DescriptionMemo.Undo;
    Assert.AreEqual(mOld, mDialog.Parts.Content.DescriptionMemo.Text, 'Rückgängig im Feld');
  finally
    mDialog.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.HintsNameEmptyFormFields;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, WithHints(GitHubSetup), nil, nil);
  try
    mDialog.ShowFields(GitHubFields, True);
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual(HintText(TAtlasNewIssueHintKind.FieldEmpty, 'Schritte'), HintLines(mDialog),
      'Version steht aus {version} schon da');
    mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text := 'Datei C:\Users\anna\a.ini öffnen';
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual(HintText(TAtlasNewIssueHintKind.PrivateData, 'Datei C:\Users\anna\a.ini öffnen'),
      HintLines(mDialog));
    mDialog.Parts.Content.HintRow.Buttons[0].Click;
    Assert.IsFalse(string(mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text).Contains('anna'), 'anonymisiert');
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.AreEqual('', HintLines(mDialog));
    Assert.AreEqual(0, mDialog.Parts.Content.HintRow.Height);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.WithoutRulesNoHints;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(False), nil, nil);
  try
    mDialog.Parts.TypeBox.Text := 'Bug';
    mDialog.Parts.Content.DescriptionMemo.Text := 'Absturz';
    Assert.AreEqual('', HintLines(mDialog));
    Assert.AreEqual(0, mDialog.Parts.Content.HintRow.Height);
    Assert.IsFalse(mDialog.Parts.Content.HintRow.Waiting, 'keine Uhr');
  finally
    mDialog.Free;
  end;
end;

/// <summary>Dialog mit Hinweisen für einen Fehler mit der Beschreibung AText; die Hinweise stehen schon.</summary>
function BugDialog(const AText: string): TAtlasNewIssueDialog;
var
  mSetup: TAtlasNewIssueSetup;
begin
  mSetup := WithHints(Setup(False));
  mSetup.Description := AText;
  Result := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  Result.Parts.TypeBox.Text := 'Bug';
  Result.Parts.Content.HintRow.Elapse;
end;

procedure TAtlasNewIssueDialogTests.TypingStartsTheHintDelay;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := BugDialog('Absturz');
  try
    mDialog.Parts.Content.HintRow.Elapse;
    mDialog.Parts.Content.DescriptionMemo.Text := 'Absturz beim Start';
    Assert.IsTrue(mDialog.Parts.Content.HintRow.Waiting, 'Beschreibung');
    mDialog.Parts.Content.HintRow.Elapse;
    Assert.IsFalse(mDialog.Parts.Content.HintRow.Waiting);
    mDialog.Parts.TypeBox.OnChange(mDialog.Parts.TypeBox);
    Assert.IsTrue(mDialog.Parts.Content.HintRow.Waiting, 'Typ');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.SecondClickOnHintDoesNothing;
var
  mDialog: TAtlasNewIssueDialog;
  mText: string;
begin
  mDialog := BugDialog('Absturz');
  try
    Assert.AreEqual(HintText(TAtlasNewIssueHintKind.VersionMissing, ''),
      mDialog.Parts.Content.HintRow.Lines[0].Caption);
    mDialog.Parts.Content.HintRow.Buttons[0].Click;
    mText := mDialog.Parts.Content.DescriptionMemo.Text;
    Assert.IsTrue(mText.Contains('1.4.0.0'), mText);
    mDialog.Parts.Content.HintRow.Buttons[0].Click;
    Assert.AreEqual(mText, mDialog.Parts.Content.DescriptionMemo.Text);
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.FillInGoesBelowItsHeading;
const
  cBefore = 'Version 1.4'#13#10'Schritte:'#13#10'1. Start'#13#10'Erwartet:'#13#10;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := BugDialog(string(cBefore + 'Actual: b').Replace(#13, ''));
  try
    mDialog.Parts.Content.HintRow.Buttons[0].Click;
    Assert.AreEqual(cBefore + #13#10'Actual: b', mDialog.Parts.Content.DescriptionMemo.Text);
    Assert.AreEqual(Integer(Length(cBefore)), mDialog.Parts.Content.DescriptionMemo.SelStart, 'in der leeren Zeile');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.DraftWithWindowsLineBreaks;
const
  // Fest #13#10 statt sLineBreak: Unter Linux fiele ein doppelter Umbruch sonst nicht auf.
  cBefore = 'Version 1.4'#13#10'Schritte:'#13#10'1. Start'#13#10'Erwartet:'#13#10;
  cCode = 'begin'#13#10'end;';
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
begin
  mDialog := BugDialog(cBefore + #13#10'Actual: b');
  try
    Assert.AreEqual(cBefore + #13#10'Actual: b', mDialog.Parts.Content.DescriptionMemo.Text);
    mDialog.Parts.Content.HintRow.Buttons[0].Click;
    Assert.AreEqual(Integer(Length(cBefore)), mDialog.Parts.Content.DescriptionMemo.SelStart, 'in der leeren Zeile');
  finally
    mDialog.Free;
  end;
  // Dasselbe hinter dem Text einer Vorlage und wieder ohne sie.
  mSetup := GitHubSetup;
  mSetup.Description := 'Zeile 1'#13#10'Zeile 2';
  mSetup.Code := cCode;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    Assert.AreEqual(cCode, mDialog.Parts.Content.CodeMemo.Text);
    mDialog.ShowFields(GitHubFields, True);
    mDialog.Parts.TemplateBox.Choice := 1;
    mDialog.Parts.TemplateBox.OnChange(mDialog.Parts.TemplateBox);
    Assert.AreEqual('## Was fehlt?'#13#10#13#10'Zeile 1'#13#10'Zeile 2',
      mDialog.Parts.Content.DescriptionMemo.Text, 'Vorlage');
    mDialog.Parts.TemplateBox.Choice := 0;
    mDialog.Parts.TemplateBox.OnChange(mDialog.Parts.TemplateBox);
    Assert.AreEqual('Zeile 1'#13#10'Zeile 2', mDialog.Parts.Content.DescriptionMemo.Text, 'Entwurf');
  finally
    mDialog.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.WheelInMemoLeavesRowsAlone;
var
  mDialog: TAtlasNewIssueDialog;
  mParts: TAtlasNewIssueParts;
  mHandled: Boolean;
begin
  mDialog := SimilarDialog(nil, nil);
  try
    mParts := mDialog.Parts;
    mParts.FitIn(TRect.Create(0, 0, mDialog.Width, mDialog.ScaleValue(300)), 0);
    Assert.IsTrue(mParts.Body.VertScrollBar.IsScrollBarVisible, 'die Zeilen rollen');
    mDialog.ActiveControl := mParts.Content.DescriptionMemo;
    mHandled := True;
    mParts.Body.OnMouseWheel(mParts.Body, [], -120, TPoint.Zero, mHandled);
    Assert.IsFalse(mHandled, 'Schreibmarke in der Beschreibung');
    mDialog.ActiveControl := mParts.TitleEdit;
    mParts.Body.OnMouseWheel(mParts.Body, [], -120, TPoint.Zero, mHandled);
    Assert.IsTrue(mHandled, 'Schreibmarke im Titel');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.WindowStaysOnScreen;
var
  mArea: TRect;
begin
  mArea := TRect.Create(0, 40, 1000, 840);
  Assert.IsTrue(TRect.Create(10, 100, 510, 700) = TAtlasNewIssueLayout.InArea(TRect.Create(10, 100, 510, 700), mArea),
    'passt');
  Assert.IsTrue(TRect.Create(10, 140, 510, 840) = TAtlasNewIssueLayout.InArea(TRect.Create(10, 200, 510, 900), mArea),
    'rückt hoch');
  Assert.IsTrue(TRect.Create(10, 40, 510, 840) = TAtlasNewIssueLayout.InArea(TRect.Create(10, 100, 510, 1000), mArea),
    'zu hoch für den Bildschirm');
  Assert.IsTrue(TRect.Create(10, 20, 510, 840) = TAtlasNewIssueLayout.InArea(TRect.Create(10, 20, 510, 900), mArea),
    'vom Benutzer über den Rand gezogen: nicht nach unten schieben');
end;

/// <summary>Oberkante von AControl im Innern seines Fensters.</summary>
function TopInWindow(AControl: TControl): Integer;
begin
  Result := 0;
  while not (AControl is TCustomForm) do
  begin
    Inc(Result, AControl.Top);
    AControl := AControl.Parent;
  end;
end;

/// <summary>Zeigt ADialog fünf Treffer von AFake auf einem Bildschirm mit 672 logischen Pixeln Höhe und prüft, was
/// sichtbar ist.</summary>
procedure CheckSmallScreen(ADialog: TAtlasNewIssueDialog; AFake: TFakeSimilar; const AMessage: string);
var
  mStatus: TControl;
  mHeight: Integer;
begin
  mHeight := ADialog.ScaleValue(672);
  AFake.Show([Similar('#1', 'Leck', 'open'), Similar('#2', 'Leck', 'open'), Similar('#3', 'Leck', 'open'),
    Similar('#4', 'Leck', 'open'), Similar('#5', 'Leck', 'open')]);
  ADialog.Parts.FitIn(TRect.Create(0, 0, ADialog.Width, mHeight), 0);
  Assert.AreEqual(mHeight, ADialog.Height, AMessage + ': so hoch wie der Bildschirm');
  Assert.IsTrue(ADialog.Parts.SimilarRow.Height > 0, AMessage + ': mit Kasten');
  mStatus := ADialog.Parts.StatusLabel;
  Assert.IsTrue(TopInWindow(mStatus) + mStatus.Height <= TopInWindow(ADialog.Parts.Buttons),
    AMessage + ': Stand über den Knöpfen');
  Assert.IsTrue(ADialog.Parts.Body.BoundsRect.Bottom <= TopInWindow(mStatus), AMessage + ': Zeilen über dem Stand');
  Assert.IsTrue(ADialog.Parts.Body.VertScrollBar.IsScrollBarVisible, AMessage + ': die Zeilen rollen');
  Assert.AreEqual(ADialog.ClientHeight, TopInWindow(ADialog.Parts.Buttons) + ADialog.Parts.Buttons.Height,
    AMessage + ': Knöpfe am unteren Rand');
end;

procedure TAtlasNewIssueDialogTests.SmallScreenKeepsStatusAndButtons;
var
  mDialog: TAtlasNewIssueDialog;
  mFake: TFakeSimilar;
  mFakeRef: IAtlasNewIssueSimilar;
  mHeight: Integer;
begin
  mFake := TFakeSimilar.Create;
  mFakeRef := mFake;
  mDialog := SimilarDialog(mFakeRef, nil);
  try
    mHeight := mDialog.ClientHeight;
    Assert.IsFalse(mDialog.Parts.Body.VertScrollBar.IsScrollBarVisible, 'ohne Kasten passt alles');
    CheckSmallScreen(mDialog, mFake, 'ohne Vorlage');
    mFake.Show(nil);
    Assert.AreEqual(mHeight, mDialog.ClientHeight, 'ohne Treffer wieder wie vorher');
    Assert.IsFalse(mDialog.Parts.Body.VertScrollBar.IsScrollBarVisible);
    mDialog.ShowFields(GitHubFields, True);
    CheckSmallScreen(mDialog, mFake, 'mit Formular');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.MissingRightLocksCreate;
var
  mSource: TLockSource;
  mDialog: TAtlasNewIssueDialog;
  mCreate: TButton;
  mCaption: string;
begin
  mSource := TLockSource.Create;
  mDialog := nil;
  try
    mSource.FLocked := TArray<string>.Create('https://yt.local/ATL');
    mDialog := mSource.Open(mSource.Attach(Setup(True)));
    mCreate := mDialog.Parts.Buttons.CreateButton;
    mCaption := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueCreate);
    Assert.IsFalse(mCreate.Enabled, 'gesperrt');
    Assert.AreEqual(TAtlasControlLocks.LockedCaption(mCaption, 'x'), string(mCreate.Caption), 'Schloss');
    Assert.AreEqual('Kein Recht in ATL', mCreate.Hint, 'Tooltip');
    mDialog.Parts.TitleEdit.Text := 'Anderer Titel';
    Assert.IsFalse(mCreate.Enabled, 'Tippen gibt nicht frei');
    mCreate.OnClick(mCreate);
    Assert.AreEqual(0, mSource.FSent, 'Klick sendet nicht');
    Assert.IsFalse(mDialog.Sending);
    Assert.AreEqual('Anderer Titel', mDialog.Draft.Title, 'Eingabe bleibt');
    Assert.IsTrue(mDialog.Parts.TitleEdit.Enabled and mDialog.Parts.ProjectEdit.Enabled and
      mDialog.Parts.Content.DescriptionMemo.Enabled and mDialog.Parts.Buttons.CancelButton.Enabled, 'der Rest bleibt');
  finally
    mDialog.Free;
    mSource.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.OtherProjectIsAskedOnExit;
var
  mSource: TLockSource;
  mDialog: TAtlasNewIssueDialog;
  mCreate: TButton;
  mProject: TEdit;
begin
  mSource := TLockSource.Create;
  mDialog := nil;
  try
    mSource.FLocked := TArray<string>.Create('https://yt.local/ATL', 'https://yt.local/KASSE');
    mDialog := mSource.Open(mSource.Attach(Setup(True)));
    mCreate := mDialog.Parts.Buttons.CreateButton;
    mProject := mDialog.Parts.ProjectEdit;
    Assert.IsFalse(mCreate.Enabled, 'ATL');
    mSource.FAsked := nil;
    mProject.Text := 'WEB';
    Assert.AreEqual(0, Integer(Length(mSource.FAsked)), 'nicht je Taste: Bei GitHub läse jede Frage neu');
    Assert.IsTrue(mCreate.Enabled, 'neues Projekt: noch unbekannt');
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueCreate), string(mCreate.Caption),
      'ohne Schloss');
    Assert.AreEqual('', mCreate.Hint);
    mProject.OnExit(mProject);
    Assert.AreEqual('WEB', string.Join(',', mSource.FAsked));
    Assert.IsTrue(mCreate.Enabled, 'WEB ist erlaubt');
    mProject.Text := 'KASSE';
    mProject.OnExit(mProject);
    Assert.IsFalse(mCreate.Enabled, 'KASSE nicht');
    Assert.AreEqual('Kein Recht in KASSE', mCreate.Hint);
  finally
    mDialog.Free;
    mSource.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.CreateAsksOnceMore;
var
  mSource: TLockSource;
  mDialog: TAtlasNewIssueDialog;
  mCreate: TButton;
begin
  mSource := TLockSource.Create;
  mDialog := nil;
  try
    mSource.FLocked := TArray<string>.Create('https://yt.local/KASSE');
    mDialog := mSource.Open(mSource.Attach(Setup(True)));
    mCreate := mDialog.Parts.Buttons.CreateButton;
    mDialog.Parts.ProjectEdit.Text := 'KASSE';
    mCreate.Click;
    Assert.AreEqual(0, mSource.FSent, 'gesperrt');
    Assert.IsFalse(mCreate.Enabled);
    mDialog.Parts.ProjectEdit.Text := 'ATL';
    mCreate.Click;
    Assert.AreEqual(1, mSource.FSent, 'wieder frei');
  finally
    mDialog.Free;
    mSource.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.OtherTrackerIsAsked;
var
  mSource: TLockSource;
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
  mTracker: TAtlasNewIssueBox;
begin
  mSource := TLockSource.Create;
  mDialog := nil;
  try
    mSetup := Setup(True);
    mSetup.Trackers[1].Target := TAtlasTrackerTarget.Create('youtrack', 'https://yt.zwei', 'ATL', '');
    mSource.FLocked := TArray<string>.Create('https://yt.zwei/ATL');
    mDialog := mSource.Open(mSource.Attach(mSetup));
    mTracker := mDialog.Parts.TrackerBox;
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled, 'erster Tracker');
    mTracker.Choice := 1;
    mTracker.OnChange(mTracker);
    Assert.IsFalse(mDialog.Parts.Buttons.CreateButton.Enabled, 'zweiter Tracker');
    mTracker.Choice := 0;
    mTracker.OnChange(mTracker);
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled, 'zurück');
  finally
    mDialog.Free;
    mSource.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.RightsArriveLater;
var
  mSource: TLockSource;
  mDialog: TAtlasNewIssueDialog;
  mCreate: TButton;
begin
  mSource := TLockSource.Create;
  mDialog := nil;
  try
    mDialog := mSource.Open(mSource.Attach(Setup(True)));
    mCreate := mDialog.Parts.Buttons.CreateButton;
    mDialog.Parts.TypeBox.Text := 'Fehler';
    Assert.IsTrue(mCreate.Enabled, 'noch unbekannt');
    mSource.Loaded(TArray<string>.Create('https://yt.local/ATL'));
    Assert.IsFalse(mCreate.Enabled, 'gelesen: kein Recht');
    Assert.AreEqual('Kein Recht in ATL', mCreate.Hint);
    mSource.Loaded(nil);
    Assert.IsTrue(mCreate.Enabled, 'Recht bekommen');
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueCreate), string(mCreate.Caption));
    Assert.AreEqual('Fehler', mDialog.Draft.IssueType, 'Eingabe bleibt');
    mDialog.Parts.TitleEdit.Text := '';
    mSource.Loaded(nil);
    Assert.IsFalse(mCreate.Enabled, 'ohne Titel weiter aus, aber ohne Schloss');
    Assert.AreEqual('', mCreate.Hint);
    FreeAndNil(mDialog);
    Assert.IsFalse(Assigned(mSource.FRecheck), 'geschlossen: kein Rückruf mehr');
  finally
    mDialog.Free;
    mSource.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.WithoutLockNothingChanges;
var
  mSource: TLockSource;
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
begin
  mSource := TLockSource.Create;
  mDialog := nil;
  try
    mDialog := mSource.Open(Setup(True));
    mDialog.Parts.ProjectEdit.OnExit(mDialog.Parts.ProjectEdit);
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(1, mSource.FSent, 'ohne LockOf und Watch');
    FreeAndNil(mDialog);
    // Tracker ohne Projekt: nichts zu fragen.
    mSetup := Setup(True);
    mSetup.TrackerIndex := 1;
    mDialog := mSource.Open(mSource.Attach(mSetup));
    Assert.AreEqual(0, Integer(Length(mSource.FAsked)));
  finally
    mDialog.Free;
    mSource.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

/// <summary>Fehler mit gewähltem GitHub-Repository, dazu ein YouTrack-Projekt.</summary>
function BugSetup: TAtlasNewIssueSetup;
begin
  Result := GitHubSetup;
  Result.Bug := True;
  Result.Trackers := Result.Trackers + [TAtlasNewIssueTracker.Create('YouTrack',
    TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', ''))];
end;

/// <summary>Listen eines Repositorys mit den Markdown-Vorlagen „Wunsch“ und „Fehler“ und dem Label „bug“; ABlank
/// erlaubt das leere Issue.</summary>
function MarkdownFields(ABlank: Boolean): TAtlasNewIssueFields;
var
  mBlank: Boolean;
begin
  Result := TAtlasNewIssueFields.Empty;
  Result.Types := TArray<string>.Create('bug', 'docs');
  Result.GitHub.Forms := TAtlasIssueForms.ReadAll([TAtlasIssueFormFile.Create('1-wunsch.md', TTestSource.Lines(['---',
    'name: Wunsch', '---', 'Was fehlt?'])), TAtlasIssueFormFile.Create('2-fehler.md', TTestSource.Lines(['---',
    'name: Fehler', 'title: "Fehler: "', 'labels: bug', '---', '## Schritte']))], mBlank);
  Result.GitHub.BlankAllowed := ABlank;
end;

/// <summary>Eintrag AIndex der Liste „Tracker“ wie von Hand wählen.</summary>
procedure ChooseTracker(ADialog: TAtlasNewIssueDialog; AIndex: Integer);
begin
  ADialog.Parts.TrackerBox.Choice := AIndex;
  ADialog.Parts.TrackerBox.OnChange(ADialog.Parts.TrackerBox);
end;

procedure TAtlasNewIssueDialogTests.OtherTrackerDropsTemplate;
var
  mDialog: TAtlasNewIssueDialog;
  mFields: TAtlasNewIssueFields;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, BugSetup, nil, nil);
  try
    mDialog.ShowFields(MarkdownFields(True), True);
    Assert.AreEqual('Fehler: Speicherleck beim Schließen', mDialog.Parts.TitleEdit.Text);
    Assert.AreEqual('## Schritte'#13#10#13#10'Fundstelle: `Main.pas`, Zeile 3',
      mDialog.Parts.Content.DescriptionMemo.Text);
    Assert.AreEqual('bug', mDialog.Parts.TypeBox.Text);
    ChooseTracker(mDialog, 1);
    Assert.AreEqual('Speicherleck beim Schließen', mDialog.Parts.TitleEdit.Text, 'ohne Präfix');
    Assert.AreEqual('Fundstelle: `Main.pas`, Zeile 3', mDialog.Parts.Content.DescriptionMemo.Text, 'ohne Vorlage');
    Assert.AreEqual('', mDialog.Parts.TypeBox.Text, 'ohne Typ');
    mFields := TAtlasNewIssueFields.Empty;
    mFields.Types := TArray<string>.Create('Aufgabe', 'Fehler');
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('Fehler', mDialog.Parts.TypeBox.Text, 'Typ des neuen Trackers');
    // Auch der Issue-Typ, den eine Vorlage nennt, war nie die Wahl des Benutzers.
    ChooseTracker(mDialog, 0);
    mFields := GitHubFields;
    mFields.GitHub.IssueTypes := TArray<string>.Create('Bug', 'Task');
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('Bug', mDialog.Parts.TypeBox.Text, 'Typ der Vorlage');
    ChooseTracker(mDialog, 1);
    Assert.AreEqual('', mDialog.Parts.TypeBox.Text);
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
end;

procedure TAtlasNewIssueDialogTests.OtherTrackerKeepsTypedText;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, BugSetup, nil, nil);
  try
    mDialog.ShowFields(MarkdownFields(True), True);
    mDialog.Parts.Content.DescriptionMemo.Text := '## Schritte'#13#10'1. Kasse öffnen';
    mDialog.Parts.TypeBox.Text := 'docs';
    ChooseTracker(mDialog, 1);
    Assert.AreEqual('## Schritte'#13#10'1. Kasse öffnen', mDialog.Parts.Content.DescriptionMemo.Text);
    Assert.AreEqual('docs', mDialog.Parts.TypeBox.Text);
    Assert.AreEqual('Speicherleck beim Schließen', mDialog.Parts.TitleEdit.Text, 'das Präfix kam von der Vorlage');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.LateTemplateKeepsTypedText;
const
  cTyped = 'Schritte:'#13#10'1. Kasse öffnen';
var
  mDialog: TAtlasNewIssueDialog;
  mFields: TAtlasNewIssueFields;
begin
  // Vorlage als Markdown.
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, BugSetup, nil, nil);
  try
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    mDialog.ShowFields(MarkdownFields(True), True);
    Assert.AreEqual(cTyped, mDialog.Parts.Content.DescriptionMemo.Text, 'Markdown');
    Assert.AreEqual(0, mDialog.Parts.TemplateBox.Choice, '„Leeres Issue“');
    Assert.AreEqual('bug', mDialog.Parts.TypeBox.Text, 'der Typ ist trotzdem vorgewählt');
    // Die Vorlagen des nächsten Repositorys drängen sich auch nicht mehr vor.
    ChooseTracker(mDialog, 0);
    mDialog.ShowFields(MarkdownFields(True), True);
    Assert.AreEqual(cTyped, mDialog.Parts.Content.DescriptionMemo.Text, 'nächstes Repository');
    Assert.AreEqual(0, mDialog.Parts.TemplateBox.Choice);
  finally
    mDialog.Free;
  end;
  // Vorlage als Formular.
  mFields := GitHubFields;
  mFields.GitHub.BlankAllowed := True;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, BugSetup, nil, nil);
  try
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual(0, mDialog.Parts.TemplateBox.Choice, '„Leeres Issue“ statt Formular');
    Assert.IsFalse(mDialog.Parts.Content.FormPanel.Visible, 'das Feld verschwindet nicht beim Schreiben');
    Assert.IsTrue(mDialog.Draft.Description.StartsWith('Schritte:'#10'1. Kasse öffnen'), mDialog.Draft.Description);
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
end;

procedure TAtlasNewIssueDialogTests.ChosenTemplateKeepsTypedText;
const
  cTyped = '1. Kasse öffnen';
var
  mDialog: TAtlasNewIssueDialog;

  procedure Choose(AIndex: Integer);
  begin
    mDialog.Parts.TemplateBox.Choice := AIndex;
    mDialog.Parts.TemplateBox.OnChange(mDialog.Parts.TemplateBox);
  end;

begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, BugSetup, nil, nil);
  try
    mDialog.ShowFields(MarkdownFields(True), True);
    Choose(0);
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    Choose(2);
    Assert.AreEqual('## Schritte'#13#10#13#10 + cTyped, mDialog.Parts.Content.DescriptionMemo.Text, 'gewählt');
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped + '!';
    Choose(0);
    Assert.AreEqual(cTyped + '!', mDialog.Parts.Content.DescriptionMemo.Text, 'abgewählt');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.RequiredTemplateTakesTypedText;
const
  cTyped = 'Schritte:'#13#10'1. Kasse öffnen';
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
  mFields: TAtlasNewIssueFields;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, BugSetup, nil, nil);
  try
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    mDialog.ShowFields(MarkdownFields(False), True);
    Assert.AreEqual(1, mDialog.Parts.TemplateBox.Choice, 'die Vorlage für Fehler');
    Assert.AreEqual('## Schritte'#13#10#13#10 + cTyped, mDialog.Parts.Content.DescriptionMemo.Text);
  finally
    mDialog.Free;
  end;
  // Formular: Das Feld „Log“ bekommt den Stapel, der Text kommt ins erste mehrzeilige.
  mSetup := BugSetup;
  mSetup.Code := '';
  mSetup.Facts.Finding := 'EAccessViolation in TKasse.Buche';
  mSetup.Facts.Stack := 'Kasse.pas:42 TKasse.Buche';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    mDialog.ShowFields(GitHubFields, True);
    Assert.IsTrue(mDialog.Parts.Content.FormPanel.Visible);
    Assert.AreEqual(cTyped, mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text, 'Schritte');
    Assert.AreEqual('Kasse.pas:42 TKasse.Buche', mDialog.Parts.Content.FormPanel.Inputs[3].Memo.Text, 'Log');
  finally
    mDialog.Free;
  end;
  // Steht der Text über die Zuordnung schon in einem Feld, kommt er nicht noch einmal dazu.
  mSetup.Mappings := TAtlasIssueForms.ParseMapping('log={finding}');
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    mDialog.ShowFields(GitHubFields, True);
    Assert.AreEqual('', mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text, 'nicht doppelt');
    Assert.AreEqual(cTyped, mDialog.Parts.Content.FormPanel.Inputs[3].Memo.Text, 'Zuordnung');
  finally
    mDialog.Free;
  end;
  // Das Feld hat eine Vorgabe der Vorlage: dahinter.
  mFields := GitHubFields;
  mFields.GitHub.Forms[0].Fields[2].Value := '1. …';
  mFields.GitHub.Forms[0].Fields[3].Value := 'keins';
  mSetup.Mappings := nil;
  mSetup.Facts.Stack := '';
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, nil, nil);
  try
    mDialog.Parts.Content.DescriptionMemo.Text := cTyped;
    mDialog.ShowFields(mFields, True);
    Assert.AreEqual('1. …'#13#10#13#10 + cTyped, mDialog.Parts.Content.FormPanel.Inputs[2].Memo.Text, 'angehängt');
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

procedure TAtlasNewIssueDialogTests.OtherTrackerClearsStatus;
var
  mDialog: TAtlasNewIssueDialog;
  mSetup: TAtlasNewIssueSetup;
  mLoads: Integer;
  mLoad: TAtlasNewIssueLoadEvent;
begin
  mLoads := 0;
  mLoad :=
    procedure(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone)
    begin
      Inc(mLoads);
    end;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, Setup(True), mLoad,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      // Das Senden bleibt offen.
    end);
  try
    mDialog.LoadFields;
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueLoading),
      mDialog.Parts.StatusLabel.Caption);
    ChooseTracker(mDialog, 1);
    Assert.AreEqual(1, mLoads, 'GitHub ohne owner/repo: nichts zu laden');
    Assert.AreEqual('', mDialog.Parts.StatusLabel.Caption, 'es lädt nichts mehr');
    ChooseTracker(mDialog, 0);
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueLoading),
      mDialog.Parts.StatusLabel.Caption, 'lädt wieder');
    mDialog.Parts.Buttons.CreateButton.Click;
    ChooseTracker(mDialog, 1);
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueSending),
      mDialog.Parts.StatusLabel.Caption, 'beim Senden');
  finally
    mDialog.Free;
  end;
  mSetup := TAtlasNewIssueSetup.Empty;
  mSetup.Rules := TAtlasNewIssueRules.Create;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, mSetup, mLoad, nil);
  try
    ChooseTracker(mDialog, -1);
    Assert.AreEqual(TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId.NewIssueNoTracker),
      mDialog.Parts.StatusLabel.Caption, 'ohne Tracker');
  finally
    mDialog.Free;
  end;
  mLoad := nil;
  mSetup := TAtlasNewIssueSetup.Empty;
end;

/// <summary>Unterkante von AControl im Dialog.</summary>
function BottomIn(AControl: TControl): Integer;
begin
  Result := TopInWindow(AControl) + AControl.Height;
end;

procedure TAtlasNewIssueDialogTests.LongStatusStaysAboveButtons;
const
  cWords = 150;
var
  mDialog: TAtlasNewIssueDialog;
  mHeight: Integer;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mHeight := mDialog.Parts.StatusLabel.Height;
    mDialog.Parts.StatusLabel.Caption := DupeString('Fehler ', cWords);
    Assert.IsTrue(mDialog.Parts.StatusLabel.Height > mHeight + mDialog.Parts.Buttons.Height, 'höher als die Knöpfe');
    Assert.IsTrue(BottomIn(mDialog.Parts.StatusLabel) <= TopInWindow(mDialog.Parts.Buttons), 'Stand über den Knöpfen');
    Assert.AreEqual(mDialog.ClientHeight, BottomIn(mDialog.Parts.Buttons), 'Knöpfe am unteren Rand');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.LowWindowKeepsStatusVisible;
const
  cMissing = 300;
var
  mDialog: TAtlasNewIssueDialog;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mDialog.ShowFields(GitHubFields, True);
    Assert.IsFalse(mDialog.Parts.Body.VertScrollBar.IsScrollBarVisible, 'alles passt');
    // So viel nimmt der Bildschirm dem Fenster.
    mDialog.Constraints.MinHeight := 0;
    mDialog.ClientHeight := mDialog.ClientHeight - cMissing;
    Assert.IsTrue(BottomIn(mDialog.Parts.StatusLabel) <= TopInWindow(mDialog.Parts.Buttons), 'Stand über den Knöpfen');
    Assert.AreEqual(mDialog.ClientHeight, BottomIn(mDialog.Parts.Buttons), 'Knöpfe am unteren Rand');
    Assert.IsTrue(BottomIn(mDialog.Parts.Body) <= TopInWindow(mDialog.Parts.StatusLabel),
      'die Zeilen enden über dem Stand');
    Assert.IsTrue(mDialog.Parts.Body.AutoScroll and mDialog.Parts.Body.VertScrollBar.IsScrollBarVisible, 'sie rollen');
    mDialog.ClientHeight := mDialog.ClientHeight + cMissing;
    Assert.IsFalse(mDialog.Parts.Body.VertScrollBar.IsScrollBarVisible, 'wieder hoch genug');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.TallWindowFitsIntoScreen;
const
  cMissing = 200;
  cMore = 40;
var
  mDialog: TAtlasNewIssueDialog;
  mArea: TRect;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mDialog.Top := 0;
    mArea := TRect.Create(0, 0, mDialog.Width, mDialog.Height - cMissing);
    mDialog.Parts.FitIn(mArea, 0);
    Assert.AreEqual(mArea.Height, mDialog.Height, 'eingepasst');
    Assert.IsTrue(mDialog.Constraints.MinHeight <= mArea.Height, 'die Mindesthöhe hält es nicht fest');
    mDialog.Parts.FitIn(mArea, cMore);
    Assert.AreEqual(mArea.Height, mDialog.Height, 'wächst nicht darüber hinaus');
    Assert.IsTrue(BottomIn(mDialog.Parts.StatusLabel) <= TopInWindow(mDialog.Parts.Buttons), 'Stand über den Knöpfen');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.WindowGrowsWithIssueFields;
var
  mDialog: TAtlasNewIssueDialog;
  mFields: TAtlasNewIssueFields;
  mField: TAtlasGitHubIssueField;
  mHeight: Integer;
begin
  mField := Default(TAtlasGitHubIssueField);
  mField.Name := 'Aufwand';
  mField.Kind := TAtlasIssueFieldKind.Number;
  mFields := TAtlasNewIssueFields.Empty;
  mFields.GitHub.Fields := [mField, mField];
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mHeight := mDialog.ClientHeight;
    mDialog.ShowFields(mFields, True);
    Assert.IsTrue(mDialog.Parts.FieldRows.Height > 0, 'Zeilen');
    Assert.AreEqual(mHeight + mDialog.Parts.FieldRows.Height, mDialog.ClientHeight, 'Fenster wächst mit');
    ChooseTracker(mDialog, 0);
    Assert.AreEqual(0, mDialog.Parts.FieldRows.Height);
    Assert.AreEqual(mHeight, mDialog.ClientHeight, 'und schrumpft wieder');
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
end;

procedure TAtlasNewIssueDialogTests.OtherProjectReloadsFields;
var
  mDialog: TAtlasNewIssueDialog;
  mFields: TAtlasNewIssueFields;
  mLoads: TArray<string>;
  mSent: Integer;
  mProject: TEdit;
begin
  mLoads := nil;
  mSent := 0;
  mFields := MarkdownFields(True);
  mFields.GitHub.Milestones := [TAtlasGitHubMilestone.Create(3, 'v2.2.0')];
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup,
    procedure(const ATarget: TAtlasTrackerTarget; const ADone: TAtlasNewIssueFieldsDone)
    begin
      mLoads := mLoads + [ATarget.Project];
    end,
    procedure(const ATarget: TAtlasTrackerTarget; const ADraft: TAtlasNewIssueDraft;
      const ADone: TAtlasNewIssueSendDone)
    begin
      Inc(mSent);
    end);
  try
    mProject := mDialog.Parts.ProjectEdit;
    mDialog.ShowFields(mFields, True);
    mDialog.Parts.MilestoneBox.Choice := 1;
    mProject.OnExit(mProject);
    Assert.AreEqual('', string.Join(',', mLoads), 'dasselbe Projekt');
    Assert.AreEqual(3, mDialog.Draft.GitHub.Milestone);
    mProject.Text := 'acme/lager';
    mProject.OnExit(mProject);
    Assert.AreEqual('acme/lager', string.Join(',', mLoads));
    Assert.AreEqual(0, mDialog.Draft.GitHub.Milestone);
    Assert.IsFalse(mDialog.Parts.Buttons.CreateButton.Enabled, 'erst mit den Feldern des neuen Projekts');
    mProject.Text := 'acme/markt';
    mProject.OnExit(mProject);
    Assert.IsFalse(mDialog.Parts.Buttons.CreateButton.Enabled, 'noch ein Wechsel, bevor sie da sind');
    mDialog.ShowFields(TAtlasNewIssueFields.Empty, True);
    Assert.IsTrue(mDialog.Parts.Buttons.CreateButton.Enabled);
    // Klick, ohne das Feld zu verlassen.
    mDialog.ShowFields(mFields, True);
    mProject.Text := 'acme/kasse';
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(0, mSent, 'lädt zuerst');
    Assert.AreEqual('acme/lager,acme/markt,acme/kasse', string.Join(',', mLoads));
    mDialog.ShowFields(TAtlasNewIssueFields.Empty, True);
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.AreEqual(1, mSent);
  finally
    mDialog.Free;
  end;
  mFields := TAtlasNewIssueFields.Empty;
  mLoads := nil;
end;

procedure TAtlasNewIssueDialogTests.SendingLocksTheTarget;
var
  mDialog: TAtlasNewIssueDialog;
  mResult: TAtlasNewIssueResult;
begin
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, NoSend());
  try
    mDialog.Parts.Buttons.CreateButton.Click;
    Assert.IsTrue(mDialog.Sending);
    Assert.IsFalse(mDialog.Parts.ProjectEdit.Enabled, 'Projekt gesperrt');
    Assert.IsFalse(mDialog.Parts.TrackerBox.Enabled, 'Tracker gesperrt');
    mResult := TAtlasNewIssueResult.Create(TAtlasNewIssueOutcome.Rejected);
    mResult.HttpStatus := 404;
    mDialog.ShowResult(mResult);
    Assert.AreEqual(TAtlasNewIssueRules.ResultTextOf(mResult, 'acme/kasse', 'https://github.com'),
      mDialog.Parts.StatusLabel.Caption);
    Assert.IsTrue(mDialog.Parts.ProjectEdit.Enabled and mDialog.Parts.TrackerBox.Enabled, 'wieder frei');
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasNewIssueDialogTests.AmpersandInFormOptions;
var
  mDialog: TAtlasNewIssueDialog;
  mFields: TAtlasNewIssueFields;
  mInput: TAtlasNewIssueFormInput;
  mColor: TColor;
  mBlank: Boolean;
begin
  mFields := TAtlasNewIssueFields.Empty;
  mFields.GitHub.Forms := TAtlasIssueForms.ReadAll([TAtlasIssueFormFile.Create('1-fehler.yml', TTestSource.Lines([
    'name: Fehler', 'body:', '  - type: checkboxes', '    attributes:', '      label: Bereiche', '      options:',
    '        - label: Drag & Drop', '        - label: Suche']))], mBlank);
  mFields.GitHub.BlankAllowed := False;
  mDialog := TAtlasNewIssueDialog.CreateDialog(nil, GitHubSetup, nil, nil);
  try
    mDialog.ShowFields(mFields, True);
    mInput := mDialog.Parts.Content.FormPanel.Inputs[0];
    Assert.AreEqual('Drag && Drop', string(mInput.Checks[0].Caption));
    mColor := mInput.Caption.Font.Color;
    mDialog.Parts.Content.FormPanel.MarkEmpty(['Drag & Drop']);
    Assert.AreNotEqual(Integer(mColor), Integer(mInput.Caption.Font.Color), 'als leer gezeigt');
  finally
    mDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewIssueDialogTests);

end.
