/// <summary>Übrige Schalter der Seite Issue-Tracker (Anbieter, Vorschau, Checklisten, Board, Meldungen, Anhänge und
/// weitere).</summary>
/// <remarks>
/// Übrige Schalter der Seite Issue-Tracker: Anbieter, Zugang und Rechte,
/// Vorschau, Verweise im Code, Zeiterfassung (#1267), Checklisten, Board,
/// Sprint, Meldungen und Anhänge. Alle hängen an ihrem Schlüssel; die Seite
/// liest und schreibt sie selbst. Nur die Arten der Meldungen
/// (issues.notify.scope) lesen und schreiben Load und Save. „Beginnen“ und die
/// Muster stehen in Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsGeneral;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Hosting.SettingsRows;

type
  /// <summary>Gebundene Schalter, Zahlen, Textzeilen und Auswahlen.</summary>
  TAtlasTrackerGeneralView = record
    Tracker: TAtlasChoiceBox;
    Login: TCheckBox;
    /// <summary>issues.rights (#2437).</summary>
    Rights: TCheckBox;
    Preview: TCheckBox;
    PreviewComments: TCheckBox;
    PreviewIssueLinks: TCheckBox;
    CodeLinks: TCheckBox;
    BlameLinks: TCheckBox;
    BlamePullRequests: TCheckBox;
    BlameMaxRevisions: TEdit;
    /// <summary>issues.counts.editor (#2440).</summary>
    CountsEditor: TCheckBox;
    /// <summary>issues.mentions (#2139).</summary>
    Mentions: TCheckBox;
    /// <summary>issues.mentions.comments (#2139).</summary>
    MentionsComments: TCheckBox;
    /// <summary>issues.mentions.minimumKind (#2139).</summary>
    MentionsMinimumKind: TAtlasChoiceBox;
    PaletteSearch: TCheckBox;
    CommentEditor: TCheckBox;
    TimeTracking: TCheckBox;
    IdleMinutes: TEdit;
    TimeRounding: TEdit;
    /// <summary>issues.tags (#3803).</summary>
    Tags: TCheckBox;
    /// <summary>issues.timeWeek (#2441).</summary>
    TimeWeek: TCheckBox;
    /// <summary>issues.bulkCommands (#3804).</summary>
    BulkCommands: TCheckBox;
    PreviewChecklists: TCheckBox;
    ChecklistStatus: TCheckBox;
    ChecklistTests: TCheckBox;
    ChecklistTestsAuto: TCheckBox;
    FinishCheck: TCheckBox;
    FinishCheckTests: TCheckBox;
    FinishCheckFindings: TCheckBox;
    FinishCheckTimeout: TEdit;
    ShareWithAssistants: TCheckBox;
    DebugKnownErrors: TCheckBox;
    StatusState: TCheckBox;
    PreviewLinks: TCheckBox;
    WarnBlocked: TCheckBox;
    SprintOnStart: TAtlasChoiceBox;
    Board: TCheckBox;
    BoardConfirmMove: TCheckBox;
    BoardOnlyMine: TCheckBox;
    IdeColors: TCheckBox;
    FlowMap: TCheckBox;
    FlowMapDays: TEdit;
    FlowMapStuckDays: TEdit;
    SprintBurndown: TCheckBox;
    /// <summary>issues.sprint.report (#2441).</summary>
    SprintReport: TCheckBox;
    SprintCompare: TCheckBox;
    PreviewDevelopment: TCheckBox;
    /// <summary>issues.preview.fields (#2434).</summary>
    PreviewFields: TCheckBox;
    /// <summary>issues.preview.hiddenFields (#2434).</summary>
    PreviewHiddenFields: TEdit;
    /// <summary>issues.preview.history (#2451).</summary>
    PreviewHistory: TCheckBox;
    /// <summary>issues.preview.textFields (#3640).</summary>
    PreviewTextFields: TCheckBox;
    /// <summary>issues.preview.hiddenTextFields (#3640).</summary>
    PreviewHiddenTextFields: TEdit;
    /// <summary>issues.acceptanceFields (#3640).</summary>
    AcceptanceFields: TEdit;
    /// <summary>issues.avatars (#2455).</summary>
    Avatars: TCheckBox;
    /// <summary>issues.reactions (#2457).</summary>
    Reactions: TCheckBox;
    Notify: TCheckBox;
    NotifyInterval: TEdit;
    /// <summary>issues.notify.historyDays (#3743).</summary>
    NotifyHistoryDays: TEdit;
    NotifyScope: array[TAtlasTrackerNotifyPart] of TCheckBox;
    Attach: TCheckBox;
    AttachLogFiles: TEdit;
    AttachMaxImageWidth: TEdit;
    AttachRaiseProgram: TCheckBox;
  end;

  TAtlasTrackerGeneralPart = class
  private
    FRows: TAtlasTrackerSettingsRows;
    FView: TAtlasTrackerGeneralView;
    /// <summary>Auswahl des Anbieters anlegen.</summary>
    procedure BuildTracker;
    /// <summary>Schalter für die Anmeldung anlegen.</summary>
    procedure BuildPatterns;
    /// <summary>Schalter für Vorschau, Verweise im Code, Zeilenhistorie, Palette und Kommentarfeld anlegen.</summary>
    procedure BuildPreview;
    /// <summary>Schalter der offenen Issues, die eine Unit nennen (#2139), anlegen.</summary>
    procedure BuildMentions;
    /// <summary>Schalter der Checklisten und des Statusfelds anlegen.</summary>
    procedure BuildChecklists;
    /// <summary>Prüfung vor dem Beenden (#2053): Hauptschalter, Abschnitte und Zeitlimit.</summary>
    procedure BuildFinishCheck;
    /// <summary>Schalter des Boards anlegen.</summary>
    procedure BuildBoard;
    /// <summary>Schalter der Feldleiste (#2434), des Reiters „Verlauf“ (#2451) und der Textfelder (#3640) anlegen.
    /// </summary>
    procedure BuildPreviewFields;
    /// <summary>Schalter der Bilder (#2455) und der Stimmen und Reaktionen (#2457) anlegen.</summary>
    procedure BuildPeople;
    /// <summary>Schalter und Felder der Meldungen anlegen.</summary>
    procedure BuildNotify;
    /// <summary>Schalter und Felder für Anhänge anlegen.</summary>
    procedure BuildAttach;
    /// <summary>Gebundenen Schalter AKey mit Text AText anlegen.</summary>
    function Check(const AKey: string; AText: TAtlasOptionsTextId): TCheckBox;
    /// <summary>Gebundenes Zahlenfeld AKey mit Text AText anlegen.</summary>
    function Number(const AKey: string; AText: TAtlasOptionsTextId): TEdit;
    /// <summary>Gebundenes Textfeld AKey mit Text AText anlegen.</summary>
    function Line(const AKey: string; AText: TAtlasOptionsTextId): TEdit;
  public
    /// <summary>Teil über die Zeilen ARows.</summary>
    constructor Create(ARows: TAtlasTrackerSettingsRows);
    /// <summary>Anbieter bis Kommentar-Editor (unter den Abfragen).</summary>
    procedure BuildStart;
    /// <summary>Zeiterfassung (#1267) mit eigenem Titel.</summary>
    procedure BuildTime;
    /// <summary>Checklisten bis Anhänge (unter den Textbausteinen).</summary>
    procedure BuildMore;
    /// <summary>Eigene Zeilen aus AValues füllen; gebundene Felder hat die Seite schon geladen.</summary>
    procedure Load(const AValues: IAtlasSettingsValues);
    /// <summary>Eigene Zeilen nach AValues schreiben.</summary>
    procedure Save(const AValues: IAtlasSettingsValues);
    /// <summary>Steuerelemente des Teils.</summary>
    property View: TAtlasTrackerGeneralView read FView;
  end;

implementation

uses
  Atlas.IDE.Tracker.Framework.Notify.Names,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

const
  cNotifyScopeKey = 'issues.notify.scope';
  cGitHubCaption = 'GitHub';
  cYouTrackCaption = 'YouTrack';

{ TAtlasTrackerGeneralPart }

constructor TAtlasTrackerGeneralPart.Create(ARows: TAtlasTrackerSettingsRows);
begin
  inherited Create;
  FRows := ARows;
end;

procedure TAtlasTrackerGeneralPart.BuildTracker;
begin
  // Anbieter (Vorgabe aus der .atlas). „Beginnen“ und die Muster stehen als Beitrag bei der Versionsverwaltung
  // (#1903, Atlas.IDE.Tracker.Issues.Hosting.SettingsBranches).
  FView.Tracker := FRows.AddChoice('issues.tracker',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesTracker),
    TArray<string>.Create(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesTrackerTeam), cGitHubCaption,
    cYouTrackCaption), TArray<string>.Create('', TAtlasTrackerTarget.cGitHub, TAtlasTrackerTarget.cYouTrack));
end;

procedure TAtlasTrackerGeneralPart.BuildPatterns;
begin
  FView.Login := Check('issues.login', TAtlasOptionsTextId.SettingsTrackerLogin);
  // Rechte im Tracker (#2437): gilt für alle Fenster des Trackers, deshalb gleich beim Zugang.
  FView.Rights := Check('issues.rights', TAtlasOptionsTextId.SettingsIssuesRights);
end;

procedure TAtlasTrackerGeneralPart.BuildPreview;
begin
  // Issue-Vorschau (#1264): Hauptschalter, Kommentare darunter.
  FView.Preview := Check('issues.preview', TAtlasOptionsTextId.SettingsIssuesPreview);
  FView.PreviewComments := Check('issues.preview.comments', TAtlasOptionsTextId.SettingsIssuesPreviewComments);
  // Issue-Kennungen in Beschreibung und Kommentaren als Links (#2645).
  FView.PreviewIssueLinks := Check('issues.preview.issueLinks', TAtlasOptionsTextId.SettingsIssuesPreviewIssueLinks);
  FView.CodeLinks := Check('issues.codeLinks', TAtlasOptionsTextId.SettingsIssuesCodeLinks);
  // Issues in der Zeilenhistorie (#1275): Schalter, darunter die Grenze für „Issues zu dieser Methode“.
  FView.BlameLinks := Check('issues.blameLinks', TAtlasOptionsTextId.SettingsIssuesBlameLinks);
  // Pull Requests zum Commit (#2588).
  FView.BlamePullRequests := Check('issues.blame.pullRequests',
    TAtlasOptionsTextId.SettingsIssuesBlamePullRequests);
  FView.BlameMaxRevisions := Number('issues.blameLinks.maxRevisions',
    TAtlasOptionsTextId.SettingsIssuesBlameMaxRevisions);
  BuildMentions;
  // Issues in der Befehlspalette (#1270) und Kommentar-Editor (#1278).
  FView.PaletteSearch := Check('issues.paletteSearch', TAtlasOptionsTextId.SettingsIssuesPaletteSearch);
  FView.CommentEditor := Check('issues.commentEditor', TAtlasOptionsTextId.SettingsIssuesCommentEditor);
  // Tags zeigen und setzen (#3803).
  FView.Tags := Check('issues.tags', TAtlasOptionsTextId.SettingsIssuesTags);
  FView.BulkCommands := Check('issues.bulkCommands', TAtlasOptionsTextId.SettingsIssuesBulkCommands);
end;

procedure TAtlasTrackerGeneralPart.BuildMentions;
begin
  // Zahl der Issues, die eine Unit erwähnen, hinter der unit-Zeile (#2440).
  FView.CountsEditor := Check('issues.counts.editor', TAtlasOptionsTextId.SettingsIssuesCountsEditor);
  // Offene Issues, die eine Unit nennen (#2139): Hauptschalter, Kommentare und Genauigkeit der Marken darunter.
  FView.Mentions := Check('issues.mentions', TAtlasOptionsTextId.SettingsIssuesMentions);
  FView.MentionsComments := Check('issues.mentions.comments', TAtlasOptionsTextId.SettingsIssuesMentionsComments);
  FView.MentionsMinimumKind := FRows.AddChoice('issues.mentions.minimumKind',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesMentionsMinimumKind),
    TArray<string>.Create(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesMentionUnit),
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesMentionSymbol),
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesMentionLine)),
    TArray<string>.Create(TAtlasIssuesOptionNames.cIssuesMentionUnit,
      TAtlasIssuesOptionNames.cIssuesMentionSymbol,
    TAtlasIssuesOptionNames.cIssuesMentionLine));
end;

procedure TAtlasTrackerGeneralPart.BuildChecklists;
begin
  // Checklisten (#1273): in der Vorschau unter deren Hauptschalter, das Statusfeld eigenständig.
  FView.PreviewChecklists := Check('issues.preview.checklists', TAtlasOptionsTextId.SettingsIssuesPreviewChecklists);
  FView.ChecklistStatus := Check('issues.checklistStatus', TAtlasOptionsTextId.SettingsIssuesChecklistStatus);
  // Tests zu den Punkten der Checkliste (#2644): Hauptschalter, darunter das Abhaken ohne Rückfrage.
  FView.ChecklistTests := Check('issues.checklistTests', TAtlasOptionsTextId.SettingsIssuesChecklistTests);
  FView.ChecklistTestsAuto := Check('issues.checklistTests.autoCheck',
    TAtlasOptionsTextId.SettingsIssuesChecklistTestsAuto);
  // Zustand des aktuellen Issues im Statusfeld (#2124).
  FView.StatusState := Check('issues.statusState', TAtlasOptionsTextId.SettingsIssuesStatusState);
  // Begonnenes Issue für KI-Assistenten (#2051).
  FView.ShareWithAssistants := Check('issues.shareWithAssistants',
    TAtlasOptionsTextId.SettingsIssuesShareWithAssistants);
  // Bekannte Fehler beim Exception-Halt (#2460).
  FView.DebugKnownErrors := Check('issues.debugKnownErrors', TAtlasOptionsTextId.SettingsIssuesDebugKnownErrors);
  // Abhängigkeiten und Unteraufgaben (#1279): Baum in der Vorschau, Warnung beim Beginnen.
  FView.PreviewLinks := Check('issues.preview.links', TAtlasOptionsTextId.SettingsIssuesPreviewLinks);
  FView.WarnBlocked := Check('issues.warnBlocked', TAtlasOptionsTextId.SettingsIssuesWarnBlocked);
  // Beim Beginnen in den laufenden Sprint aufnehmen (#2128).
  FView.SprintOnStart := FRows.AddChoice('issues.sprintOnStart',
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSprintOnStart),
    TArray<string>.Create(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSprintAsk),
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSprintAlways),
    TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesSprintNever)),
    TArray<string>.Create(TAtlasIssuesOptionNames.cIssuesSprintAsk, TAtlasIssuesOptionNames.cIssuesSprintAlways,
    TAtlasIssuesOptionNames.cIssuesSprintNever));
end;

procedure TAtlasTrackerGeneralPart.BuildFinishCheck;
begin
  // Hauptschalter, darunter die Abschnitte und das Zeitlimit (x-parent issues.finishCheck).
  FView.FinishCheck := Check('issues.finishCheck', TAtlasOptionsTextId.SettingsIssuesFinishCheck);
  FView.FinishCheckTests := Check('issues.finishCheck.tests', TAtlasOptionsTextId.SettingsIssuesFinishCheckTests);
  FView.FinishCheckFindings := Check('issues.finishCheck.findings',
    TAtlasOptionsTextId.SettingsIssuesFinishCheckFindings);
  FView.FinishCheckTimeout := Number('issues.finishCheck.timeoutSeconds',
    TAtlasOptionsTextId.SettingsIssuesFinishCheckTimeout);
end;

procedure TAtlasTrackerGeneralPart.BuildBoard;
begin
  // Board (#1272): Hauptschalter, Rückfrage beim Ziehen, Filter beim Öffnen.
  FView.Board := Check('issues.board', TAtlasOptionsTextId.SettingsIssuesBoard);
  FView.BoardConfirmMove := Check('issues.board.confirmMove', TAtlasOptionsTextId.SettingsIssuesBoardConfirmMove);
  FView.BoardOnlyMine := Check('issues.board.onlyMine', TAtlasOptionsTextId.SettingsIssuesBoardOnlyMine);
  // Farben des IDE-Themas für Issue-Fenster und Board (#2131).
  FView.IdeColors := Check('issues.ideColors', TAtlasOptionsTextId.SettingsIssuesIdeColors);
  // Ablauf-Karte (#2125): Hauptschalter, Zeitraum und Grenze „liegt lange“ darunter.
  FView.FlowMap := Check('issues.flowMap', TAtlasOptionsTextId.SettingsIssuesFlowMap);
  FView.FlowMapDays := Number('issues.flowMap.days', TAtlasOptionsTextId.SettingsIssuesFlowMapDays);
  FView.FlowMapStuckDays := Number('issues.flowMap.stuckDays', TAtlasOptionsTextId.SettingsIssuesFlowMapStuckDays);
  // Sprint-Kachel (#1277): Burndown-Linie, darunter ihre Quelle (#2441), Vergleich mit dem Vorsprint und Velocity.
  FView.SprintBurndown := Check('issues.sprint.burndown', TAtlasOptionsTextId.SettingsIssuesSprintBurndown);
  FView.SprintReport := Check('issues.sprint.report', TAtlasOptionsTextId.SettingsIssuesSprintReport);
  FView.SprintCompare := Check('issues.sprint.compare', TAtlasOptionsTextId.SettingsIssuesSprintCompare);
  // Reiter „Entwicklung“ der Vorschau (#1269).
  FView.PreviewDevelopment := Check('issues.preview.development',
    TAtlasOptionsTextId.SettingsIssuesPreviewDevelopment);
end;

procedure TAtlasTrackerGeneralPart.BuildPreviewFields;
begin
  // Feldleiste der Vorschau (#2434): Hauptschalter, darunter die ausgeblendeten Felder; Reiter „Verlauf“ (#2451).
  FView.PreviewFields := Check('issues.preview.fields', TAtlasOptionsTextId.SettingsIssuesPreviewFields);
  FView.PreviewHiddenFields := Line('issues.preview.hiddenFields',
    TAtlasOptionsTextId.SettingsIssuesPreviewHiddenFields);
  FView.PreviewHistory := Check('issues.preview.history', TAtlasOptionsTextId.SettingsIssuesPreviewHistory);
  // Textfelder (#3640): Hauptschalter, darunter die ausgeblendeten und die mit Akzeptanzkriterien.
  FView.PreviewTextFields := Check('issues.preview.textFields',
    TAtlasOptionsTextId.SettingsIssuesPreviewTextFields);
  FView.PreviewHiddenTextFields := Line('issues.preview.hiddenTextFields',
    TAtlasOptionsTextId.SettingsIssuesPreviewHiddenTextFields);
  FView.AcceptanceFields := Line('issues.acceptanceFields', TAtlasOptionsTextId.SettingsIssuesAcceptanceFields);
end;

procedure TAtlasTrackerGeneralPart.BuildPeople;
begin
  FView.Avatars := Check('issues.avatars', TAtlasOptionsTextId.SettingsIssuesAvatars);
  FView.Reactions := Check('issues.reactions', TAtlasOptionsTextId.SettingsIssuesReactions);
end;

procedure TAtlasTrackerGeneralPart.BuildNotify;
const
  cScopeTexts: array[TAtlasTrackerNotifyPart] of TAtlasOptionsTextId = (
    TAtlasOptionsTextId.SettingsIssuesNotifyAssigned, TAtlasOptionsTextId.SettingsIssuesNotifyCreated,
    TAtlasOptionsTextId.SettingsIssuesNotifyStarred, TAtlasOptionsTextId.SettingsIssuesNotifyMentioned);
var
  mPart: TAtlasTrackerNotifyPart;
begin
  // Meldungen zu meinen Issues (#1271): Hauptschalter, darunter Abstand, Aufbewahrung (#3743) und je Art (#2435,
  // #2461) ein Schalter.
  FView.Notify := Check('issues.notify', TAtlasOptionsTextId.SettingsIssuesNotify);
  FView.NotifyInterval := Number('issues.notify.intervalMinutes', TAtlasOptionsTextId.SettingsIssuesNotifyInterval);
  FView.NotifyHistoryDays := Number('issues.notify.historyDays',
    TAtlasOptionsTextId.SettingsIssuesNotifyHistoryDays);
  for mPart := Low(TAtlasTrackerNotifyPart) to High(TAtlasTrackerNotifyPart) do
  begin
    FView.NotifyScope[mPart] := FRows.AddOwnCheck(cNotifyScopeKey, TAtlasOptionsStrings.Text(cScopeTexts[mPart]));
  end;
end;

procedure TAtlasTrackerGeneralPart.Load(const AValues: IAtlasSettingsValues);
var
  mPart: TAtlasTrackerNotifyPart;
  mScope: TAtlasTrackerNotifyScope;
begin
  mScope := TAtlasIssueNotifyNames.Parse(AValues.ReadString(cNotifyScopeKey));
  for mPart := Low(TAtlasTrackerNotifyPart) to High(TAtlasTrackerNotifyPart) do
  begin
    FView.NotifyScope[mPart].Checked := mPart in mScope;
  end;
end;

procedure TAtlasTrackerGeneralPart.Save(const AValues: IAtlasSettingsValues);
var
  mPart: TAtlasTrackerNotifyPart;
  mScope: TAtlasTrackerNotifyScope;
begin
  mScope := [];
  for mPart := Low(TAtlasTrackerNotifyPart) to High(TAtlasTrackerNotifyPart) do
  begin
    if FView.NotifyScope[mPart].Checked then
    begin
      Include(mScope, mPart);
    end;
  end;
  AValues.WriteString(cNotifyScopeKey, TAtlasIssueNotifyNames.Text(mScope));
end;

procedure TAtlasTrackerGeneralPart.BuildAttach;
begin
  // An Issue anhängen (#1276): Hauptschalter, Logdateien und Bildbreite darunter.
  FView.Attach := Check('issues.attach', TAtlasOptionsTextId.SettingsIssuesAttach);
  FView.AttachLogFiles := Line('issues.attach.logFiles', TAtlasOptionsTextId.SettingsIssuesAttachLogFiles);
  FView.AttachMaxImageWidth := Number('issues.attach.maxImageWidth',
    TAtlasOptionsTextId.SettingsIssuesAttachMaxImageWidth);
  FView.AttachRaiseProgram := Check('issues.attach.raiseProgram',
    TAtlasOptionsTextId.SettingsIssuesAttachRaiseProgram);
end;

function TAtlasTrackerGeneralPart.Check(const AKey: string; AText: TAtlasOptionsTextId): TCheckBox;
begin
  Result := FRows.AddCheck(AKey, TAtlasOptionsStrings.Text(AText));
end;

function TAtlasTrackerGeneralPart.Number(const AKey: string; AText: TAtlasOptionsTextId): TEdit;
begin
  Result := FRows.AddNumber(AKey, TAtlasOptionsStrings.Text(AText));
end;

function TAtlasTrackerGeneralPart.Line(const AKey: string; AText: TAtlasOptionsTextId): TEdit;
begin
  Result := FRows.AddText(AKey, TAtlasOptionsStrings.Text(AText));
end;

procedure TAtlasTrackerGeneralPart.BuildStart;
begin
  BuildTracker;
  BuildPatterns;
  BuildPreview;
end;

procedure TAtlasTrackerGeneralPart.BuildTime;
begin
  // Hauptschalter, Leerlauf, Rundung und der Reiter „Diese Woche“ (x-parent issues.timeTracking).
  FRows.AddTitle(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesTimeTitle));
  FView.TimeTracking := Check('issues.timeTracking', TAtlasOptionsTextId.SettingsIssuesTimeTracking);
  FView.IdleMinutes := Number('issues.idleMinutes', TAtlasOptionsTextId.SettingsIssuesIdleMinutes);
  FView.TimeRounding := Number('issues.timeRounding', TAtlasOptionsTextId.SettingsIssuesTimeRounding);
  FView.TimeWeek := Check('issues.timeWeek', TAtlasOptionsTextId.SettingsIssuesTimeWeek);
end;

procedure TAtlasTrackerGeneralPart.BuildMore;
begin
  BuildChecklists;
  BuildFinishCheck;
  BuildBoard;
  BuildPreviewFields;
  BuildPeople;
  BuildNotify;
  BuildAttach;
end;

end.
