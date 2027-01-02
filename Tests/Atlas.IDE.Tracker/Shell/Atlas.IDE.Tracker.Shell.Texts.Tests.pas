unit Atlas.IDE.Tracker.Shell.Texts.Tests;

// Texte des Moduls Tracker (#1455), je Feature eine Tabelle: jede Id in beiden Sprachen, gleiche Platzhalter,
// und jede Tabelle folgt der Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerStringsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    [Test]
    procedure EnglishFollowsLanguageOfBase;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
    /// <summary>Fmt jeder Tabelle der Fenster setzt die Werte in den Text der aktuellen Sprache ein.</summary>
    [Test]
    procedure FormatFillsTextOfLanguage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

/// <summary>Texttabellen der Issue-Ansichten (Issue bis Anhänge).</summary>
function IssueTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 7);
  Result[0] := TextTable('Issue', Ord(High(TAtlasIssueTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId(AIndex));
    end);
  Result[1] := TextTable('Development', Ord(High(TAtlasIssueDevTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId(AIndex));
    end);
  Result[2] := TextTable('Board', Ord(High(TAtlasBoardTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasBoardStrings.Text(TAtlasBoardTextId(AIndex));
    end);
  Result[3] := TextTable('Flow', Ord(High(TAtlasFlowTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasFlowStrings.Text(TAtlasFlowTextId(AIndex));
    end);
  Result[4] := TextTable('Workflow', Ord(High(TAtlasWorkflowTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId(AIndex));
    end);
  Result[5] := TextTable('Time', Ord(High(TAtlasTimeTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasTimeStrings.Text(TAtlasTimeTextId(AIndex));
    end);
  Result[6] := TextTable('Attach', Ord(High(TAtlasAttachTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasAttachStrings.Text(TAtlasAttachTextId(AIndex));
    end);
end;

/// <summary>Übrige Texttabellen des Trackers (Neues Issue bis Befehle).</summary>
function MoreTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 9);
  Result[8] := TextTable('QueryDialog', Ord(High(TAtlasQueryDialogTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId(AIndex));
    end);
  Result[7] := TextTable('Versions', Ord(High(TAtlasVersionTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasVersionStrings.Text(TAtlasVersionTextId(AIndex));
    end);
  Result[6] := TextTable('GitHub', Ord(High(TAtlasGitHubTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasGitHubStrings.Text(TAtlasGitHubTextId(AIndex));
    end);
  Result[0] := TextTable('NewIssue', Ord(High(TAtlasNewIssueTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasNewIssueStrings.Text(TAtlasNewIssueTextId(AIndex));
    end);
  Result[1] := TextTable('Settings', Ord(High(TAtlasOptionsTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasOptionsStrings.Text(TAtlasOptionsTextId(AIndex));
    end);
  Result[2] := TextTable('MyIssues', Ord(High(TAtlasMyIssuesTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId(AIndex));
    end);
  Result[3] := TextTable('Sprint', Ord(High(TAtlasSprintTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasSprintStrings.Text(TAtlasSprintTextId(AIndex));
    end);
  Result[4] := TextTable('TestResults', Ord(High(TAtlasTestResultsTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId(AIndex));
    end);
  Result[5] := TextTable('Commands', Ord(High(TAtlasCommandsTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId(AIndex));
    end);
end;

/// <summary>Meldungstabellen der Logik (Board, Ablauf-Karte, Issue, Workflow, Meine Issues, Testergebnisse, Zeit,
/// GitHub,
/// Reaktionen, Versionen).</summary>
function MessageTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 10);
  Result[0] := TextTable('BoardMessages', Ord(High(TAtlasBoardMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasBoardMessages.Text(TAtlasBoardMessageId(AIndex));
    end);
  Result[1] := TextTable('FlowMessages', Ord(High(TAtlasFlowMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasFlowMessages.Text(TAtlasFlowMessageId(AIndex));
    end);
  Result[2] := TextTable('IssueMessages', Ord(High(TAtlasIssueMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId(AIndex));
    end);
  Result[3] := TextTable('WorkflowMessages', Ord(High(TAtlasWorkflowMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasWorkflowMessages.Text(TAtlasWorkflowMessageId(AIndex));
    end);
  Result[4] := TextTable('MyIssuesMessages', Ord(High(TAtlasMyIssuesMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId(AIndex));
    end);
  Result[5] := TextTable('TestResultsMessages', Ord(High(TAtlasTestResultsMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasTestResultsMessages.Text(TAtlasTestResultsMessageId(AIndex));
    end);
  Result[6] := TextTable('TimeMessages', Ord(High(TAtlasTimeMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasTimeMessages.Text(TAtlasTimeMessageId(AIndex));
    end);
  Result[7] := TextTable('GitHubMessages', Ord(High(TAtlasGitHubMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasGitHubMessages.Text(TAtlasGitHubMessageId(AIndex));
    end);
  Result[8] := TextTable('ReactionMessages', Ord(High(TAtlasReactionMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasReactionMessages.Text(TAtlasReactionMessageId(AIndex));
    end);
  Result[9] := TextTable('VersionMessages', Ord(High(TAtlasVersionMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasVersionMessages.Text(TAtlasVersionMessageId(AIndex));
    end);
end;

/// <summary>Feldleiste (#2434), Reiter „Verlauf“ (#2451) und Reaktionen des Fensters „Atlas-Issue“: Texte der Ansicht
/// und Meldungen der Logik.</summary>
function FieldAndHistoryTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 5);
  Result[4] := TextTable('Reactions', Ord(High(TAtlasIssueReactionTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueReactionStrings.Text(TAtlasIssueReactionTextId(AIndex));
    end);
  Result[0] := TextTable('FieldsBar', Ord(High(TAtlasFieldsBarTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasFieldsBarStrings.Text(TAtlasFieldsBarTextId(AIndex));
    end);
  Result[1] := TextTable('IssueHistory', Ord(High(TAtlasIssueHistoryTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueHistoryStrings.Text(TAtlasIssueHistoryTextId(AIndex));
    end);
  Result[2] := TextTable('IssueFieldMessages', Ord(High(TAtlasIssueFieldMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueFieldMessages.Text(TAtlasIssueFieldMessageId(AIndex));
    end);
  Result[3] := TextTable('IssueHistoryMessages', Ord(High(TAtlasIssueHistoryMessageId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasIssueHistoryMessages.Text(TAtlasIssueHistoryMessageId(AIndex));
    end);
end;

/// <summary>Die Texttabellen aller Features des Moduls.</summary>
function Tables: TArray<TAtlasTextTable>;
begin
  Result := IssueTables + MoreTables + MessageTables + FieldAndHistoryTables;
end;

/// <summary>Je Tabelle der Fenster ein Text mit Platzhaltern, über Fmt gefüllt, mit „|“ verbunden.</summary>
function FormattedTexts: string;
begin
  Result := string.Join('|', TArray<string>.Create(
    TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevToolMissing, ['git']),
    TAtlasBoardStrings.Fmt(TAtlasBoardTextId.BoardColumnCount, ['Offen', 3]),
    TAtlasFlowStrings.Fmt(TAtlasFlowTextId.FlowOpen, [4]),
    TAtlasWorkflowStrings.Fmt(TAtlasWorkflowTextId.TrackerEndCaption, ['ATL-1']),
    TAtlasTimeStrings.Fmt(TAtlasTimeTextId.TimeBookQuestion, ['1h', 'ATL-1']),
    TAtlasAttachStrings.Fmt(TAtlasAttachTextId.AttachForm, ['Main.dfm']),
    TAtlasNewIssueStrings.Fmt(TAtlasNewIssueTextId.SuggestTitle, ['App']),
    TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.WelcomeIssuesTitleProject, ['App']),
    TAtlasSprintStrings.Fmt(TAtlasSprintTextId.WelcomeSprintDaysLeft, [5]),
    TAtlasTestResultsStrings.Fmt(TAtlasTestResultsTextId.WelcomeTestsFailed, [2]),
    TAtlasGitHubStrings.Fmt(TAtlasGitHubTextId.EndDuplicateComment, ['#7']),
    TAtlasVersionStrings.Fmt(TAtlasVersionTextId.MoveTitle, ['v2']),
    TAtlasQueryDialogStrings.Fmt(TAtlasQueryDialogTextId.Sent, ['yt.firma.de', '#Unresolved']),
    TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.SettingsIssuesValuesFailed, ['HTTP 500'])));
end;

{ TAtlasTrackerStringsTests }

procedure TAtlasTrackerStringsTests.EveryTextExistsInBothLanguages;
begin
  AssertTablesInBothLanguages(Tables);
end;

procedure TAtlasTrackerStringsTests.FollowsLanguageOfBase;
begin
  AssertTablesFollowLanguage(Tables);
end;

procedure TAtlasTrackerStringsTests.EnglishFollowsLanguageOfBase;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.IsFalse(TAtlasWorkflowStrings.English);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.IsTrue(TAtlasWorkflowStrings.English);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTrackerStringsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Issue-Tracker', 'Issue tracker',
    function: string
    begin
      Result := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ModuleName);
    end);
end;

procedure TAtlasTrackerStringsTests.FormatFillsTextOfLanguage;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('git ist nicht installiert.|Offen (3)|4 offen|ATL-1 beenden|1h auf ATL-1 buchen?|' +
      'Formular im Designer: Main.dfm|Arbeitskopien vorschlagen – App|Meine Issues · App|noch 5 Tage|' +
      '2 fehlgeschlagen|Duplikat von #7.|Offene Issues von v2 verschieben|' +
      'Gesendet an yt.firma.de: #Unresolved|Werte nicht geladen: HTTP 500', FormattedTexts);
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('git is not installed.|Offen (3)|4 open|End ATL-1|Log 1h on ATL-1?|' +
      'Form in designer: Main.dfm|Suggest working copies – App|My issues · App|5 days left|2 failed|' +
      'Duplicate of #7.|Move open issues of v2|' +
      'Sent to yt.firma.de: #Unresolved|Values not loaded: HTTP 500', FormattedTexts);
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerStringsTests);

end.
