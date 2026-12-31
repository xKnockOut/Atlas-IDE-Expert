unit Atlas.IDE.Tracker.Issues.Hosting.CommentEditor.Tests;

// Tests des Kommentar-Editors (#1278) mit einem Fenster, aber ohne IDE: ein
// Assist mit festen, sofortigen Antworten statt Tracker und Versionsverwaltung.
// Geprüft werden das einfache Feld (issues.commentEditor aus), Vorschläge
// annehmen, Tastenkürzel, Textbausteine, Entwurf anbieten, behalten und
// löschen sowie die Einbindung in Vorschau und Beenden-Dialog.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasCommentEditorUiTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Aus: keine Leiste, keine Vorschläge, kein Entwurf; Strg+Enter sendet trotzdem.</summary>
    [Test]
    procedure PlainFieldWhenSwitchedOff;
    /// <summary>"@an" zeigt Benutzer, Pfeil und Enter setzen "@andreas " ein.</summary>
    [Test]
    procedure AcceptMention;
    /// <summary>Benutzer stehen mit Bild bzw. Initialen in der Liste (#2455), Issues und bei ausgeschalteten Bildern
    /// auch Benutzer ohne; ein Klick wählt weiterhin die Zeile.</summary>
    [Test]
    procedure MentionListShowsPeople;
    /// <summary>Bilder umgeschaltet, während die Liste offen ist: Sie zeigt ihre Zeilen neu, passt ihre Höhe an und
    /// behält die Auswahl; eine geschlossene bleibt zu.</summary>
    [Test]
    procedure OpenMentionListFollowsTheSetting;
    /// <summary>"ATL-" zeigt sofort die zuletzt geöffneten; Tab setzt die Kennung ein.</summary>
    [Test]
    procedure AcceptRecentIssue;
    /// <summary>Esc schließt erst die Liste, dann (mit gesichertem Entwurf) das Feld.</summary>
    [Test]
    procedure EscapeClosesListThenField;
    [Test]
    procedure ShortcutsBoldItalicCode;
    /// <summary>Textbaustein mit Platzhaltern an der Schreibmarke.</summary>
    [Test]
    procedure SnippetWithPlaceholders;
    /// <summary>Leeres Feld: Entwurf gleich darin mit „Verwerfen“; Verwerfen löscht ihn.</summary>
    [Test]
    procedure DraftRestoredAndDiscarded;
    /// <summary>Vorgefülltes Feld: Entwurf nur angeboten, „Übernehmen“ setzt ihn ein; die Vorgabe ist kein Entwurf.
    /// </summary>
    [Test]
    procedure DraftOfferedForPrefilledField;
    /// <summary>Unbind sichert den geänderten Text, Sent löscht den Entwurf und leert das Feld.</summary>
    [Test]
    procedure DraftKeptAndDeletedAfterSend;
    /// <summary>Vorschau setzt Markdown; leerer Text zeigt einen Hinweis.</summary>
    [Test]
    procedure PreviewToggles;
    /// <summary>Vorschau und Beenden-Dialog nutzen den Editor; CommentEdit bzw. CommentMemo ist sein Memo.</summary>
    [Test]
    procedure HostsUseEditor;
    /// <summary>Weitergegebene Notiz (#3336): Der Entwurf kommt hinter getippten Text, nur einmal, und wird wie
    /// getippter gesichert.</summary>
    [Test]
    procedure FrameTakesDraftOfNote;
    /// <summary>Gesperrt (#2437): Grund als Tooltip, auch am schlichten Feld; Tasten, offene Vorschläge und
    /// Textbausteine lassen den Text stehen. Freigegeben wie vorher.</summary>
    [Test]
    procedure LockKeepsTheTextAndSaysWhy;
    /// <summary>Nur lesend ohne Grund (beim Senden): Tooltip und Textbaustein-Knopf bleiben.</summary>
    [Test]
    procedure ReadOnlyWithoutReasonLooksTheSame;
    /// <summary>Wer sieht den Kommentar? (#2436): Die Auswahl steht auch am schlichten Feld, dann ohne die übrigen
    /// Knöpfe, und ruht, solange das Feld gesperrt ist.</summary>
    [Test]
    procedure AudienceStandsInTheBar;
    /// <summary>Der Entwurf nur für eine Gruppe wählt sie wieder, gleich beim Einsetzen bzw. mit „Übernehmen“;
    /// „Verwerfen“ nimmt die Wahl zurück.</summary>
    [Test]
    [TestCase('leeres Feld', 'False')]
    [TestCase('vorgefülltes Feld', 'True')]
    procedure DraftBringsItsGroup(AOffered: Boolean);
    /// <summary>Gespeichert wird mit der gewählten Gruppe; auch eine Wahl nach dem Tippen speichert neu.</summary>
    [Test]
    procedure DraftIsKeptWithTheGroup;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.UITypes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Forms,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.EndSteps,
  Atlas.IDE.Tracker.Issues.Internals.AudienceChoice,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.TestSupport,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules,
  Atlas.IDE.Tracker.Issues.Hosting.EndDialog,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Workflow,
  Atlas.IDE.Tracker.Issues.Contract.CommentRules,
  Atlas.IDE.Tracker.Issues.Contract.Visibility,
  Atlas.IDE.Tracker.Issues.Internals.CommentRules;

type
  /// <summary>Assist mit festen Antworten, sofort im selben Aufruf.</summary>
  TFakeAssist = class(TInterfacedObject, IAtlasCommentAssist)
  public
    Draft: string;
    /// <summary>Gruppe zum Entwurf; leer = keine.</summary>
    Group: TAtlasCommentGroup;
    Saved: TArray<string>;
    Deleted: Integer;
    Cancelled: Integer;
    UserQueries: TArray<string>;
    function Target: TAtlasTrackerTarget;
    function Snippets: TArray<TAtlasCommentSnippet>;
    procedure FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
    procedure FindIssues(const AQuery: TAtlasIssueSearchQuery; const ADone: TAtlasCommentIssuesDone);
    procedure Values(const ADone: TAtlasCommentValuesDone);
    procedure Cancel;
    function LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
    function DraftGroup: TAtlasCommentGroup;
    procedure SaveDraft(const AText: string; const AGroup: TAtlasCommentGroup);
    procedure DeleteDraft;
  end;

{ TFakeAssist }

function TFakeAssist.Target: TAtlasTrackerTarget;
begin
  Result := TAtlasTrackerTarget.Create('youtrack', 'https://yt.firma.de', 'ATL', '');
end;

function TFakeAssist.Snippets: TArray<TAtlasCommentSnippet>;
begin
  Result := TArray<TAtlasCommentSnippet>.Create(TAtlasCommentSnippet.Create('Build', 'Bitte prüfen.'),
    TAtlasCommentSnippet.Create('Behoben', 'Behoben in {commit} auf {branch} ({issue}).'));
end;

procedure TFakeAssist.FindUsers(const AText: string; const ADone: TAtlasCommentUsersDone);
begin
  UserQueries := UserQueries + [AText];
  ADone(TArray<TAtlasTrackerUser>.Create(TAtlasTrackerUser.Create('anna', 'Anna Berger'),
    TAtlasTrackerUser.Create('andreas', 'Andreas Koch')));
end;

procedure TFakeAssist.FindIssues(const AQuery: TAtlasIssueSearchQuery; const ADone: TAtlasCommentIssuesDone);
var
  mIssue: TAtlasTrackerIssue;
begin
  mIssue := TAtlasTrackerIssue.Empty;
  mIssue.Key := 'ATL-7';
  mIssue.Title := 'Zuletzt';
  ADone(TArray<TAtlasTrackerIssue>.Create(mIssue));
end;

procedure TFakeAssist.Values(const ADone: TAtlasCommentValuesDone);
begin
  ADone(TAtlasCommentValues.Create('ATL-12', 'feature/ATL-12', '4f2c9e1', '1.2.0.0'));
end;

procedure TFakeAssist.Cancel;
begin
  Inc(Cancelled);
end;

function TFakeAssist.LoadDraft(out AText: string; out ASaved: TDateTime): Boolean;
begin
  AText := Draft;
  // Mittag (UTC): in jeder Zeitzone derselbe Tag.
  ASaved := EncodeDate(2026, 10, 28) + 0.5;
  Result := Draft <> '';
end;

function TFakeAssist.DraftGroup: TAtlasCommentGroup;
begin
  Result := Group;
end;

procedure TFakeAssist.SaveDraft(const AText: string; const AGroup: TAtlasCommentGroup);
begin
  Group := AGroup;
  Saved := Saved + [AText];
  Draft := AText;
end;

procedure TFakeAssist.DeleteDraft;
begin
  Inc(Deleted);
  Draft := '';
end;

type
  TSendCounter = class
  public
    Sends: Integer;
    Cancels: Integer;
    procedure Send(Sender: TObject);
    procedure CancelClick(Sender: TObject);
  end;

{ TSendCounter }

procedure TSendCounter.Send(Sender: TObject);
begin
  Inc(Sends);
end;

procedure TSendCounter.CancelClick(Sender: TObject);
begin
  Inc(Cancels);
end;

procedure Press(AEditor: TAtlasCommentEditor; AKey: Word; AShift: TShiftState);
var
  mKey: Word;
begin
  mKey := AKey;
  AEditor.Memo.OnKeyDown(AEditor.Memo, mKey, AShift);
end;

function NewEditor(AHost: TForm): TAtlasCommentEditor;
begin
  Result := TAtlasCommentEditor.Create(AHost);
  Result.Parent := AHost;
  Result.Align := alClient;
  // Die Regeln setzt sonst der Gastgeber (Frame, Dialoge); ohne sie reagiert das Feld auf keine Taste.
  Result.Rules := TAtlasCommentRules.Create;
  Result.Suggest.RequestDelay := 0;
end;

procedure TypeText(AEditor: TAtlasCommentEditor; const AText: string);
begin
  AEditor.Memo.Text := AText;
  AEditor.Memo.SelStart := Length(AText);
  AEditor.Suggest.Check;
end;

{ TAtlasCommentEditorUiTests }

procedure TAtlasCommentEditorUiTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasCommentEditorUiTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasCommentEditorUiTests.PlainFieldWhenSwitchedOff;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mCounter: TSendCounter;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mCounter := TSendCounter.Create;
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mEditor := NewEditor(mHost);
    mEditor.Events := TAtlasCommentEditorEvents.Create(mCounter.Send, nil);
    mAssist.Draft := 'alter Entwurf';
    mEditor.Enhanced := False;
    mEditor.Bind(mRef);
    Assert.AreEqual('', mEditor.Memo.Text, 'kein Entwurf ohne Editor');
    TypeText(mEditor, 'Danke @an');
    Assert.AreEqual(0, Integer(Length(mEditor.Suggest.Rows)), 'keine Vorschläge');
    Assert.AreEqual(0, Integer(Length(mAssist.UserQueries)), 'keine Anfrage');
    Press(mEditor, VK_RETURN, [ssCtrl]);
    Assert.AreEqual(1, mCounter.Sends, 'Strg+Enter sendet');
    mEditor.Unbind;
    Assert.AreEqual(0, Integer(Length(mAssist.Saved)), 'nichts gespeichert');
  finally
    mHost.Free;
    mCounter.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.AcceptMention;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mRef := TFakeAssist.Create;
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    TypeText(mEditor, 'Danke @an');
    Assert.AreEqual<TAtlasCommentTriggerKind>(TAtlasCommentTriggerKind.Mention, mEditor.Suggest.Trigger.Kind);
    Assert.AreEqual(2, Integer(Length(mEditor.Suggest.Rows)));
    Assert.AreEqual('@anna · Anna Berger', mEditor.Suggest.Rows[0]);
    Assert.AreEqual(0, mEditor.Suggest.Selected);
    Press(mEditor, VK_DOWN, []);
    Assert.AreEqual(1, mEditor.Suggest.Selected);
    Press(mEditor, VK_DOWN, []);
    Assert.AreEqual(1, mEditor.Suggest.Selected, 'bleibt am Ende');
    Press(mEditor, VK_RETURN, []);
    Assert.AreEqual('Danke @andreas ', mEditor.Memo.Text);
    Assert.AreEqual(15, mEditor.Memo.SelStart, 'Schreibmarke hinter dem Leerzeichen');
    Assert.AreEqual(0, Integer(Length(mEditor.Suggest.Rows)), 'Liste zu');
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.OpenMentionListFollowsTheSetting;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mRef: IAtlasCommentAssist;
  mAvatars: IAtlasAvatars;
begin
  mHost := TForm.CreateNew(nil);
  mRef := TFakeAssist.Create;
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    TypeText(mEditor, 'Danke @an');
    mEditor.Suggest.Move(1);
    mEditor.Suggest.List.Height := 1;
    TAtlasAvatarPainter.Source := nil;
    Assert.AreEqual(Ord(lbStandard), Ord(mEditor.Suggest.List.Style), 'ausgeschaltet');
    Assert.IsTrue(mEditor.Suggest.List.Height >= 2 * mEditor.Suggest.List.ItemHeight, 'Höhe neu bestimmt');
    Assert.AreEqual(1, mEditor.Suggest.List.ItemIndex);
    Assert.IsTrue(mEditor.Suggest.List.Visible);
    TAtlasAvatarPainter.Source := mAvatars;
    Assert.AreEqual(Ord(lbOwnerDrawFixed), Ord(mEditor.Suggest.List.Style), 'wieder an');
    mEditor.Suggest.Hide;
    TAtlasAvatarPainter.Source := nil;
    Assert.IsFalse(mEditor.Suggest.List.Visible, 'zu');
  finally
    TAtlasAvatarPainter.Source := nil;
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.MentionListShowsPeople;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mRef: IAtlasCommentAssist;
  mAvatars: IAtlasAvatars;
begin
  mHost := TForm.CreateNew(nil);
  mRef := TFakeAssist.Create;
  mAvatars := TAtlasFakeAvatars.Create;
  TAtlasAvatarPainter.Source := mAvatars;
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    Assert.IsFalse(Assigned(mEditor.Suggest.List), 'erst mit dem ersten Vorschlag');
    TypeText(mEditor, 'Danke @an');
    Assert.AreEqual(Ord(lbOwnerDrawFixed), Ord(mEditor.Suggest.List.Style), 'mit Bild');
    Assert.AreEqual('@anna · Anna Berger', mEditor.Suggest.List.Items[0]);
    Assert.IsTrue(mEditor.Suggest.List.Height >= 2 * mEditor.Suggest.List.ItemHeight, 'beide Zeilen sichtbar');
    TypeText(mEditor, 'siehe ATL-');
    Assert.AreEqual(Ord(lbStandard), Ord(mEditor.Suggest.List.Style), 'Issues ohne Bild');
    Assert.AreEqual('ATL-7 · Zuletzt', mEditor.Suggest.List.Items[0]);
    TAtlasAvatarPainter.Source := nil;
    TypeText(mEditor, 'Danke @an');
    Assert.AreEqual(Ord(lbStandard), Ord(mEditor.Suggest.List.Style), 'ausgeschaltet');
    mEditor.Suggest.List.ItemIndex := 1;
    mEditor.Suggest.List.OnClick(mEditor.Suggest.List);
    Assert.AreEqual('Danke @andreas ', mEditor.Memo.Text);
    Assert.IsFalse(mEditor.Suggest.List.Visible, 'Liste zu');
  finally
    TAtlasAvatarPainter.Source := nil;
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.AcceptRecentIssue;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mRef := TFakeAssist.Create;
  try
    mEditor := NewEditor(mHost);
    mEditor.Suggest.RequestDelay := TAtlasCommentEditor.cDelayMs;
    mEditor.Bind(mRef);
    TypeText(mEditor, 'siehe ATL-');
    Assert.AreEqual<TAtlasIssueSearchKind>(TAtlasIssueSearchKind.Recent, mEditor.Suggest.Trigger.Query.Kind);
    Assert.AreEqual(1, Integer(Length(mEditor.Suggest.Rows)), 'ohne Wartezeit');
    Assert.AreEqual('ATL-7 · Zuletzt', mEditor.Suggest.Rows[0]);
    Press(mEditor, VK_TAB, []);
    Assert.AreEqual('siehe ATL-7 ', mEditor.Memo.Text);
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.EscapeClosesListThenField;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mCounter: TSendCounter;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mCounter := TSendCounter.Create;
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mEditor := NewEditor(mHost);
    mEditor.Events := TAtlasCommentEditorEvents.Create(nil, mCounter.CancelClick);
    mEditor.Bind(mRef);
    TypeText(mEditor, 'Danke @an');
    Press(mEditor, VK_ESCAPE, []);
    Assert.AreEqual(0, Integer(Length(mEditor.Suggest.Rows)), 'erst die Liste');
    Assert.AreEqual(0, mCounter.Cancels);
    Press(mEditor, VK_ESCAPE, []);
    Assert.AreEqual(1, mCounter.Cancels, 'dann das Feld');
    Assert.AreEqual('Danke @an', mAssist.Draft, 'Entwurf gesichert');
  finally
    mHost.Free;
    mCounter.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.ShortcutsBoldItalicCode;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
begin
  mHost := TForm.CreateNew(nil);
  try
    mEditor := NewEditor(mHost);
    mEditor.Memo.Text := 'ab cd';
    mEditor.Memo.SelStart := 3;
    mEditor.Memo.SelLength := 2;
    Press(mEditor, Ord('B'), [ssCtrl]);
    Assert.AreEqual('ab **cd**', mEditor.Memo.Text);
    Assert.AreEqual('cd', mEditor.Memo.SelText, 'Auswahl bleibt');
    Press(mEditor, Ord('I'), [ssCtrl]);
    Assert.AreEqual('ab **_cd_**', mEditor.Memo.Text);
    mEditor.Memo.Text := 'x := 1;';
    mEditor.Memo.SelStart := 0;
    mEditor.Memo.SelLength := 7;
    Press(mEditor, Ord('K'), [ssCtrl, ssShift]);
    Assert.AreEqual('```pascal'#13#10'x := 1;'#13#10'```', mEditor.Memo.Text);
    Assert.AreEqual('x := 1;'#10'```', Copy(mEditor.Text, 11, MaxInt), 'Text mit #10');
  finally
    mHost.Free;
  end;
end;

procedure TAtlasCommentEditorUiTests.SnippetWithPlaceholders;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mRef := TFakeAssist.Create;
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    mEditor.Memo.Text := 'Hallo. ';
    mEditor.Memo.SelStart := 7;
    mEditor.Commands.InsertSnippet(1);
    Assert.AreEqual('Hallo. Behoben in 4f2c9e1 auf feature/ATL-12 (ATL-12).', mEditor.Memo.Text);
    mEditor.Commands.InsertSnippet(9);
    Assert.AreEqual('Hallo. Behoben in 4f2c9e1 auf feature/ATL-12 (ATL-12).', mEditor.Memo.Text, 'unbekannt');
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.DraftRestoredAndDiscarded;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mAssist.Draft := 'Zeile 1'#10'Zeile 2';
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    Assert.AreEqual('Zeile 1'#13#10'Zeile 2', mEditor.Memo.Text, 'leeres Feld: gleich eingesetzt');
    Assert.IsTrue(mEditor.Parts.DraftButton.Visible);
    Assert.AreEqual('Verwerfen', mEditor.Parts.DraftButton.Caption);
    Assert.IsTrue(string(mEditor.Parts.DraftNote.Caption).StartsWith('Entwurf vom 28.10.'));
    mEditor.Parts.DraftButton.Click;
    Assert.AreEqual('', mEditor.Memo.Text);
    Assert.AreEqual(1, mAssist.Deleted);
    Assert.IsFalse(mEditor.Parts.DraftButton.Visible);
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.DraftOfferedForPrefilledField;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mAssist.Draft := 'mein Entwurf';
    mEditor := NewEditor(mHost);
    mEditor.SetText('Erledigt in x.'#10'abc');
    mEditor.Bind(mRef);
    Assert.AreEqual('Erledigt in x.'#13#10'abc', mEditor.Memo.Text, 'Vorgabe bleibt');
    Assert.AreEqual('mein Entwurf', mEditor.Draft.Offered);
    Assert.AreEqual('Übernehmen', mEditor.Parts.DraftButton.Caption);
    mEditor.Unbind;
    Assert.AreEqual(0, Integer(Length(mAssist.Saved)), 'unveränderte Vorgabe ist kein Entwurf');
    mEditor.Bind(mRef);
    mEditor.Parts.DraftButton.Click;
    Assert.AreEqual('mein Entwurf', mEditor.Memo.Text);
    Assert.AreEqual('', mEditor.Draft.Offered);
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.DraftKeptAndDeletedAfterSend;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    mEditor.Memo.Text := 'halb fertig';
    mEditor.Unbind;
    Assert.AreEqual('halb fertig', mAssist.Draft, 'beim Lösen gesichert');
    Assert.IsTrue(mAssist.Cancelled > 0, 'offene Anfragen verworfen');
    mEditor.Memo.Text := '';
    mEditor.Bind(mRef);
    Assert.AreEqual('halb fertig', mEditor.Memo.Text);
    mEditor.Sent;
    Assert.AreEqual('', mEditor.Memo.Text);
    Assert.AreEqual('', mAssist.Draft, 'gesendet: Entwurf gelöscht');
    Assert.AreEqual(1, mAssist.Deleted);
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.PreviewToggles;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
begin
  mHost := TForm.CreateNew(nil);
  try
    mEditor := NewEditor(mHost);
    mEditor.Previewing := True;
    Assert.IsTrue(mEditor.Parts.Preview.Visible);
    Assert.IsFalse(mEditor.Memo.Visible);
    Assert.AreEqual(1, mEditor.Parts.Preview.ControlCount, 'Hinweis bei leerem Text');
    Assert.AreEqual('Bearbeiten', mEditor.Parts.PreviewButton.Caption);
    mEditor.Previewing := False;
    mEditor.Memo.Text := '**fett**'#13#10#13#10'```pascal'#13#10'x := 1;'#13#10'```';
    mEditor.Previewing := True;
    Assert.IsTrue(mEditor.Parts.Preview.ControlCount >= 1, 'gesetzter Text');
    Assert.IsFalse(mEditor.Parts.SnippetButton.Enabled, 'kein Textbaustein in der Vorschau');
    mEditor.Previewing := False;
    Assert.AreEqual(0, mEditor.Parts.Preview.ControlCount, 'aufgeräumt');
    Assert.IsTrue(mEditor.Memo.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasCommentEditorUiTests.HostsUseEditor;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mDialog: TAtlasTrackerEndDialog;
  mRequest: TAtlasTrackerEndRequest;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    Assert.AreSame(mFrame.Parts.Comment.Memo, mFrame.Parts.CommentEdit);
    mFrame.Parts.Comment.Bind(mRef);
    mFrame.Parts.CommentEdit.Text := 'gesendet';
    mFrame.CommentDone('');
    Assert.AreEqual('', mFrame.Parts.CommentEdit.Text, 'Erfolg leert das Feld');
    Assert.AreEqual(1, mAssist.Deleted, 'und löscht den Entwurf');
    mFrame.Parts.CommentEdit.Text := 'bleibt';
    mFrame.CommentDone('Fehler');
    Assert.AreEqual('bleibt', mFrame.Parts.CommentEdit.Text, 'Fehler: Text bleibt');
  finally
    mHost.Free;
  end;
  Assert.AreEqual('bleibt', mAssist.Draft, 'beim Schließen der Vorschau gesichert');
  mRequest := TAtlasTrackerEndRequest.Create('ATL-1', TAtlasTrackerSyncOptions.Create(True, 'Status', ''), 'Vorlage');
  mRequest.Rules := TAtlasEndRules.Create;
  mDialog := TAtlasTrackerEndDialog.CreateDialog(nil, mRequest);
  try
    Assert.AreSame(mDialog.Parts.Editor.Memo, mDialog.Parts.Comment);
    Assert.AreEqual('Vorlage', mDialog.Parts.Comment.Text);
  finally
    mDialog.Free;
  end;
  mRef := nil;
end;

procedure TAtlasCommentEditorUiTests.FrameTakesDraftOfNote;
var
  mHost: TForm;
  mFrame: TAtlasIssueFrame;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
begin
  mHost := TForm.CreateNew(nil);
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  try
    mFrame := NewFrame(mHost, TAtlasIssueViewRules.Create);
    mFrame.Parent := mHost;
    mFrame.Parts.Comment.Bind(mRef);
    mFrame.Parts.CommentEdit.Text := 'Vorweg';
    mFrame.AddCommentDraft('Rundung prüfen'#10#10'Stelle: `Kunde.pas:43`');
    Assert.AreEqual('Vorweg'#13#10#13#10'Rundung prüfen'#13#10#13#10'Stelle: `Kunde.pas:43`',
      mFrame.Parts.CommentEdit.Text);
    mFrame.AddCommentDraft('Rundung prüfen'#10#10'Stelle: `Kunde.pas:43`');
    Assert.AreEqual('Vorweg'#13#10#13#10'Rundung prüfen'#13#10#13#10'Stelle: `Kunde.pas:43`',
      mFrame.Parts.CommentEdit.Text, 'nicht doppelt');
  finally
    mHost.Free;
  end;
  Assert.IsTrue(mAssist.Draft.Contains('Rundung prüfen'), 'beim Schließen gesichert');
  mRef := nil;
end;

procedure TAtlasCommentEditorUiTests.LockKeepsTheTextAndSaysWhy;
const
  /// <summary>Grund der Sperre.</summary>
  cReason = 'Kein Recht in ATL';
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mRef: IAtlasCommentAssist;
  mHint: string;
begin
  mHost := TForm.CreateNew(nil);
  mRef := TFakeAssist.Create;
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    mHint := mEditor.Memo.Hint;
    TypeText(mEditor, 'Danke @an');
    Assert.IsTrue(mEditor.Suggest.Shown);
    mEditor.Commands.Lock(True, cReason);
    Assert.IsTrue(mEditor.Memo.ReadOnly);
    Assert.AreEqual(cReason, mEditor.Memo.Hint);
    Assert.IsFalse(mEditor.Suggest.Shown, 'eine offene Liste setzte sonst noch etwas ein');
    Press(mEditor, VK_RETURN, []);
    Press(mEditor, Ord('B'), [ssCtrl]);
    Press(mEditor, Ord('K'), [ssCtrl, ssShift]);
    Press(mEditor, VK_SPACE, [ssCtrl]);
    Assert.AreEqual(0, Integer(mEditor.Commands.Menu.Items.Count), 'kein Menü der Textbausteine');
    mEditor.Commands.InsertSnippet(0);
    Assert.AreEqual('Danke @an', mEditor.Text);
    mEditor.Enhanced := False;
    Assert.IsTrue(mEditor.Memo.ShowHint, 'der Grund steht auch am schlichten Feld');
    mEditor.Commands.Lock(False, '');
    Assert.IsFalse(mEditor.Memo.ShowHint, 'ohne Hilfen kein Tooltip');
    mEditor.Enhanced := True;
    Assert.IsTrue(mEditor.Memo.ShowHint);
    Assert.AreEqual(mHint, mEditor.Memo.Hint);
    Assert.IsFalse(mEditor.Memo.ReadOnly);
    mEditor.Commands.InsertSnippet(0);
    Assert.AreNotEqual('Danke @an', mEditor.Text, 'wieder frei');
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.ReadOnlyWithoutReasonLooksTheSame;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mHint: string;
begin
  mHost := TForm.CreateNew(nil);
  try
    mEditor := NewEditor(mHost);
    mHint := mEditor.Memo.Hint;
    mEditor.Commands.Lock(True, '');
    Assert.IsTrue(mEditor.Memo.ReadOnly);
    Assert.AreEqual(mHint, mEditor.Memo.Hint);
    Assert.IsTrue(mEditor.Parts.SnippetButton.Enabled);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasCommentEditorUiTests.AudienceStandsInTheBar;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mChoice: IAtlasAudienceChoice;
begin
  mChoice := TAtlasAudienceChoice.Create(FixedDefault(''), nil);
  mHost := TForm.CreateNew(nil);
  try
    mEditor := NewEditor(mHost);
    Assert.IsFalse(mEditor.Parts.Audience.Visible, 'ohne Auswahl');
    mEditor.BindAudience(mChoice);
    Assert.IsTrue(mEditor.Parts.Audience.Visible);
    Assert.IsTrue(mEditor.Parts.PreviewButton.Visible);
    mEditor.Enhanced := False;
    Assert.IsTrue(mEditor.Parts.Bar.Visible, 'auch am schlichten Feld');
    Assert.IsTrue(mEditor.Parts.Audience.Visible);
    Assert.IsFalse(mEditor.Parts.PreviewButton.Visible);
    Assert.IsFalse(mEditor.Parts.SnippetButton.Visible);
    mEditor.Commands.Lock(True, '');
    Assert.IsFalse(mEditor.Parts.Audience.Enabled, 'gesperrt');
    mEditor.Commands.Lock(False, '');
    Assert.IsTrue(mEditor.Parts.Audience.Enabled);
    mEditor.BindAudience(nil);
    Assert.IsFalse(mEditor.Parts.Bar.Visible, 'leere Leiste');
    mEditor.Enhanced := True;
    Assert.IsTrue(mEditor.Parts.Bar.Visible);
    Assert.IsTrue(mEditor.Parts.SnippetButton.Visible);
    Assert.IsFalse(mEditor.Parts.Audience.Visible);
  finally
    mHost.Free;
  end;
end;

procedure TAtlasCommentEditorUiTests.DraftBringsItsGroup(AOffered: Boolean);
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
  mChoice: IAtlasAudienceChoice;
begin
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  mChoice := TAtlasAudienceChoice.Create(FixedDefault(''), nil);
  mHost := TForm.CreateNew(nil);
  try
    mAssist.Draft := 'nur für uns';
    mAssist.Group := TAtlasCommentGroup.Create('3-2', 'Team B');
    mEditor := NewEditor(mHost);
    if AOffered then
    begin
      mEditor.SetText('Erledigt in x.');
    end;
    mEditor.Bind(mRef);
    mEditor.BindAudience(mChoice);
    if AOffered then
    begin
      Assert.IsFalse(mChoice.Audience.Limited, 'nur angeboten');
      mEditor.Parts.DraftButton.Click;
    end;
    Assert.AreEqual('nur für uns', mEditor.Memo.Text);
    Assert.AreEqual('Team B', mEditor.Parts.Audience.Audience.Group.Name);
    if not AOffered then
    begin
      mEditor.Parts.DraftButton.Click;
      Assert.AreEqual('', mEditor.Memo.Text);
      Assert.IsFalse(mChoice.Audience.Limited, 'verworfen');
    end;
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

procedure TAtlasCommentEditorUiTests.DraftIsKeptWithTheGroup;
var
  mHost: TForm;
  mEditor: TAtlasCommentEditor;
  mAssist: TFakeAssist;
  mRef: IAtlasCommentAssist;
  mChoice: IAtlasAudienceChoice;
begin
  mAssist := TFakeAssist.Create;
  mRef := mAssist;
  mChoice := TAtlasAudienceChoice.Create(FixedDefault(''), nil);
  mChoice.Offer(TArray<TAtlasCommentGroup>.Create(TAtlasCommentGroup.Create('3-2', 'Team B')));
  mHost := TForm.CreateNew(nil);
  try
    mEditor := NewEditor(mHost);
    mEditor.Bind(mRef);
    mEditor.BindAudience(mChoice);
    mEditor.Memo.Text := 'nur für uns';
    mEditor.Draft.Keep;
    Assert.AreEqual('', mAssist.Group.Name, 'für alle');
    mEditor.Parts.Audience.Choice := 1;
    mEditor.Parts.Audience.OnChange(mEditor.Parts.Audience);
    Assert.IsTrue(mEditor.Draft.Waiting, 'die Wahl speichert den Entwurf neu');
    mEditor.Unbind;
    Assert.AreEqual('3-2', mAssist.Group.Id);
    Assert.AreEqual('nur für uns', mAssist.Draft);
  finally
    mHost.Free;
    mRef := nil;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommentEditorUiTests);

end.
