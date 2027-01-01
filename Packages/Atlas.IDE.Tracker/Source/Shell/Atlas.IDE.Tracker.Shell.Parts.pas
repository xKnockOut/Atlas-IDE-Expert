/// <summary>Teile, Befehle, Menüeinträge, Tasten, Einstellungen und Palette des Moduls Tracker.</summary>
/// <remarks>
/// Teile, Befehle und Menüeinträge des Moduls Tracker (#1455), eigene
/// Unit neben Atlas.IDE.Tracker.Shell.Composition, damit die Komposition nur
/// anmeldet und die Adapter baut (Rolle Composition). Die Komposition übergibt
/// Scope und Zugänge (Install) und reicht Teile, Befehle, Menü, Tasten,
/// Einstellungen und Palette ihres Moduls hierher weiter. Die Adapter der Teile
/// (Kacheln, „Issue anlegen“, Zuhörer, Palette) legt
/// Atlas.IDE.Tracker.Shell.HostAdapters an.
/// - MyIssues: „Meine Issues“ (#765) in Atlas.IDE.Tracker.Shell.MyIssues; hier
///   die Befehle der Sitzung.
/// - IssueLinks und BlameIssues: Issue-Kennungen im Code (#1265) und in der
///   Zeilenhistorie (#1275) mit den Haken aus Atlas.IDE.Tracker.Shell.CodeLinkHooks;
///   Base hält die Haken nur, solange BlameIssues läuft (Regel 3).
/// - IssueMentions: offene Issues, die eine Unit nennen (#2139), mit Leiste und
///   Liste in Atlas.IDE.Tracker.Shell.Mentions; ihre Marken zeichnet IssueLinks.
/// - Avatars: Bilder der Personen (#2455) in Atlas.IDE.Tracker.Shell.Avatars.
/// - IssueCounts: Hinweis „N offene Issues erwähnen diese Unit“ an der unit-Zeile
///   (#2440) in Atlas.IDE.Tracker.Shell.IssueCounts.
/// - TestResults: Kachel „Testergebnisse“ (#763) in
///   Atlas.IDE.Tracker.Shell.TestResults.
/// Ohne MyIssues sind die Befehle des Trackers unsichtbar. Alle Anmeldungen
/// laufen über den Scope des Moduls (Regel 4). Hauptthread; nur der Transport
/// des Trackers läuft auch im Hintergrund.</remarks>
unit Atlas.IDE.Tracker.Shell.Parts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Settings;

type
  TAtlasTrackerParts = class
  public
    /// <summary>Vor Parts: AScope des Moduls, AAccess Zugang zum Tracker, ACiAccess Zugang zum Build-Server, ASettings
    /// Einstellungen des Features.</summary>
    class procedure Install(const AScope: IAtlasModuleScope; const AAccess: IAtlasTrackerAccess;
      const ACiAccess: IAtlasCiAccess; const ASettings: IAtlasIssuesSettings); static;
    /// <summary>Nach dem Abmelden (alle Teile gestoppt): Scope und Zugänge loslassen.</summary>
    class procedure Uninstall; static;
    /// <summary>Teile der Feature-Tabelle: zuerst „Meine Issues“, danach die Teile, die es brauchen.</summary>
    class function Parts: TArray<IAtlasFeaturePart>; static;
    /// <summary>Befehle des Moduls: Issue anlegen, Anmelden, Issue zeigen, Zeilenhistorie, Nennungen, offene Zeit,
    /// Board, Ablauf, Anhängen.</summary>
    class function Commands: TArray<TAtlasModuleCommand>; static;
    /// <summary>Menüeinträge: Board und Ablauf unter Ansicht › Atlas, „Issue anlegen“ im Kontextmenü des
    /// Editors.</summary>
    class function MenuEntries: TArray<TAtlasMenuEntry>; static;
    /// <summary>Tasten des Moduls; „Issue anlegen“ ohne Vorgabe.</summary>
    class function Keys: TArray<TAtlasModuleKey>; static;
    /// <summary>Geänderte Einstellungen an „Meine Issues“, Sprint und „Testergebnisse“.</summary>
    class procedure ApplySettings; static;
    /// <summary>Issues in der Befehlspalette (#1270); nil ohne „Meine Issues“.</summary>
    class function PaletteSource: IAtlasPaletteSource; static;
    /// <summary>Fenster „Atlas-Board“ als Eintrag „Issues“ der Aktivitätsleisten (#3055), rechts.</summary>
    class function ActivityItem: IAtlasActivityItem; static;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinks,
  Atlas.IDE.Tracker.Issues.Hosting.BlameLinks,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Tracker.Shell.HostAdapters,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Shell.Windows,
  Atlas.IDE.Tracker.Shell.Environment,
  Atlas.IDE.Tracker.Shell.CodeLinkHooks,
  Atlas.IDE.Tracker.Shell.Mentions,
  Atlas.IDE.Tracker.Shell.Avatars,
  Atlas.IDE.Tracker.Shell.IssueCounts,
  Atlas.IDE.Tracker.Shell.TestResults,
  Atlas.IDE.Tracker.Shell.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Board,
  Atlas.IDE.Tracker.Issues.Contract.Session;

var
  GScope: IAtlasModuleScope;
  GIssueLinks: TAtlasIdeCodeLinks;
  GBlameIssues: TAtlasIdeBlameLinks;
  /// <summary>Haken der Zeilenhistorie bei Base.</summary>
  GBlameHook: IAtlasRegistration;
  /// <summary>Zugang zum Build-Server für „Testergebnisse“.</summary>
  GCiAccess: IAtlasCiAccess;
  /// <summary>Einstellungen des Features.</summary>
  GSettings: IAtlasIssuesSettings;

{ „Meine Issues“ }

function ActiveIssues: IAtlasIssuesSession;
begin
  Result := TAtlasTrackerShellMyIssues.Session;
end;

function SessionAvailable: Boolean;
begin
  Result := ActiveIssues <> nil;
end;

/// <summary>„Meine Issues“, solange es läuft; nil sonst.</summary>
function IssuesSession: TFunc<IAtlasIssuesSession>;
begin
  Result :=
    function: IAtlasIssuesSession
    begin
      Result := TAtlasTrackerShellMyIssues.Session;
    end;
end;

{ Teile }

/// <summary>Nach „Meine Issues“ und nicht in der Stufe Minimal.</summary>
function WithSession(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel <> TAtlasSafeLevel.Minimal) and SessionAvailable;
end;

// „Testergebnisse“ (#763): Kachel und Zuhörer der Zusammenfassungen; abgefragt wird erst beim Anzeigen.
procedure StartTestResults;
begin
  TAtlasTrackerShellTests.Start(GScope, GCiAccess, GSettings);
end;

procedure StartMyIssues;
begin
  TAtlasTrackerShellMyIssues.Start(GScope);
end;

function MyIssuesStarted: Boolean;
begin
  Result := SessionAvailable;
end;

// Issue-Kennungen im Code (#1265): issues.codeLinks prüft der Zeitgeber selbst (Schnellschalter ohne Neustart).
procedure StartIssueLinks;
begin
  GIssueLinks := TAtlasIdeCodeLinks.Create(TAtlasTrackerCodeLinkHooks.Hooks(IssuesSession(), GSettings));
end;

procedure StopIssueLinks;
begin
  FreeAndNil(GIssueLinks);
end;

function IssueLinksStarted: Boolean;
begin
  Result := GIssueLinks <> nil;
end;

// Issues in der Zeilenhistorie (#1275): issues.blameLinks prüfen die Haken selbst (Schnellschalter ohne Neustart).
procedure StartBlameIssues;
begin
  // Dieselben Haken wie die Kennungen im Code; die Zeilenhistorie bekommt ihre Ergänzungen (kein Zyklus).
  GBlameIssues := TAtlasIdeBlameLinks.Create(TAtlasTrackerCodeLinkHooks.Hooks(IssuesSession(), GSettings));
  GBlameHook := TAtlasLineChangeMarks.ProvideBlameHooks(GScope, GBlameIssues.LineHooks);
end;

procedure StopBlameIssues;
begin
  // Base hält danach keinen Haken des Moduls mehr (Regel 3).
  if GBlameHook <> nil then
  begin
    GBlameHook.Revoke;
    GBlameHook := nil;
  end;
  FreeAndNil(GBlameIssues);
end;

function BlameIssuesStarted: Boolean;
begin
  Result := GBlameIssues <> nil;
end;

/// <summary>Offene Issues im Code (#2139): issues.mentions prüft der Dienst je Takt selbst (Schnellschalter ohne
/// Neustart).</summary>
procedure StartMentions;
begin
  TAtlasTrackerShellMentions.Start(GScope);
end;

/// <summary>Bilder der Personen (#2455): issues.avatars prüft der Teil bei jeder Änderung der Einstellungen.
/// </summary>
procedure StartAvatars;
begin
  TAtlasTrackerShellAvatars.Start(TAtlasTrackerShellMyIssues.Trackers, TAtlasTrackerShellMyIssues.CacheFolder);
end;

{ Befehle }

function Command(const AId, ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, ACaption, ARun, AVisible);
end;

procedure EnterCredentials;
begin
  if SessionAvailable then
  begin
    ActiveIssues.Commands.EnterCredentials;
  end;
end;

function TrackerLoginVisible: Boolean;
begin
  Result := SessionAvailable and GSettings.LoginOffered;
end;

procedure CreateIssueNow;
begin
  if SessionAvailable and ActiveIssues.Commands.CanCreateIssue then
  begin
    ActiveIssues.Commands.CreateIssue;
  end;
end;

procedure CreateIssue;
begin
  // Läuft in „Issue anlegen“ der Willkommensseite, daher deren Sicherung.
  TAtlasGuard.Run(TAtlasFeature.Tracker, CreateIssueNow);
end;

function CreateIssueVisible: Boolean;
begin
  Result := SessionAvailable and ActiveIssues.Commands.CanCreateIssue;
end;

function CreateIssueKey: Integer;
begin
  Result := GSettings.CreateIssueKey;
end;

procedure ShowPreviewPrompt;
begin
  if SessionAvailable then
  begin
    ActiveIssues.Commands.ShowPreviewPrompt;
  end;
end;

function PreviewVisible: Boolean;
begin
  Result := SessionAvailable and GSettings.PreviewOffered;
end;

procedure ShowBlameScope;
begin
  if GBlameIssues <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.BlameIssues, GBlameIssues.ShowScope);
  end;
end;

function BlameVisible: Boolean;
begin
  Result := TAtlasIdeBlameLinks.Enabled and (GBlameIssues <> nil);
end;

procedure ShowTimeOpen;
begin
  if SessionAvailable then
  begin
    ActiveIssues.Commands.ShowTimeOpen;
  end;
end;

function TimeVisible: Boolean;
begin
  Result := SessionAvailable and GSettings.TimeTrackingOffered;
end;

procedure ShowBoard;
begin
  if SessionAvailable then
  begin
    ActiveIssues.Commands.ShowBoard;
  end;
end;

function BoardVisible: Boolean;
begin
  Result := SessionAvailable and GSettings.BoardOffered;
end;

procedure ShowFlowMap;
begin
  if SessionAvailable then
  begin
    ActiveIssues.Commands.ShowFlowMap;
  end;
end;

function FlowMapVisible: Boolean;
begin
  Result := SessionAvailable and GSettings.FlowMapOffered;
end;

procedure AttachPrompt;
begin
  if SessionAvailable then
  begin
    ActiveIssues.Commands.AttachPrompt;
  end;
end;

/// <summary>Befehl „Offene Issues zu dieser Unit“.</summary>
procedure ShowMentions;
begin
  TAtlasGuard.Run(TAtlasFeature.IssueMentions, TAtlasTrackerShellMentions.ShowList);
end;

function AttachVisible: Boolean;
begin
  Result := SessionAvailable and GSettings.AttachOffered;
end;

{ TAtlasTrackerParts }

class procedure TAtlasTrackerParts.Install(const AScope: IAtlasModuleScope; const AAccess: IAtlasTrackerAccess;
  const ACiAccess: IAtlasCiAccess; const ASettings: IAtlasIssuesSettings);
begin
  GScope := AScope;
  GSettings := ASettings;
  TAtlasTrackerShellMyIssues.UseAccess(AAccess);
  TAtlasTrackerShellAvatars.UseAccess(AAccess);
  GCiAccess := ACiAccess;
  TAtlasTrackerShellWindows.Install(AScope);
end;

class procedure TAtlasTrackerParts.Uninstall;
begin
  TAtlasTrackerShellWindows.Uninstall;
  GScope := nil;
  GCiAccess := nil;
  GSettings := nil;
  TAtlasTrackerShellMyIssues.UseAccess(nil);
  TAtlasTrackerShellAvatars.UseAccess(nil);
end;

class function TAtlasTrackerParts.Parts: TArray<IAtlasFeaturePart>;
begin
  // Zuerst „Meine Issues“ (Tracker und Vorschau), danach die Teile, die es brauchen; Abbau rückwärts.
  Result := [
    TAtlasFeaturePart.AtLevel('MyIssues', TAtlasSafeLevel.Safe, MyIssuesStarted, StartMyIssues,
      TAtlasTrackerShellMyIssues.Stop),
    TAtlasFeaturePart.When('Avatars', WithSession, TAtlasTrackerShellAvatars.Started, StartAvatars,
      TAtlasTrackerShellAvatars.Stop),
    TAtlasFeaturePart.When('IssueLinks', WithSession, IssueLinksStarted, StartIssueLinks, StopIssueLinks),
    TAtlasFeaturePart.When('IssueMentions', WithSession, TAtlasTrackerShellMentions.Started, StartMentions,
      TAtlasTrackerShellMentions.Stop),
    // Nach IssueMentions: Zeigt deren Leiste etwas zur Unit, bleibt der Hinweis weg. issues.counts.editor prüft
    // der Dienst (#2440) je Takt selbst (Schnellschalter ohne Neustart).
    TAtlasFeaturePart.When('IssueCounts', WithSession, TAtlasTrackerShellIssueCounts.Started,
      TAtlasTrackerShellIssueCounts.Start, TAtlasTrackerShellIssueCounts.Stop),
    TAtlasFeaturePart.When('BlameIssues', WithSession, BlameIssuesStarted, StartBlameIssues, StopBlameIssues),
    // Unabhängig von „Meine Issues“: lokale Testläufe auch ohne Tracker.
    TAtlasFeaturePart.AtLevel('TestResults', TAtlasSafeLevel.Safe, TAtlasTrackerShellTests.Started, StartTestResults,
      TAtlasTrackerShellTests.Stop)];
end;

class function TAtlasTrackerParts.Commands: TArray<TAtlasModuleCommand>;
var
  mCreate: TAtlasModuleCommand;
begin
  // Issue anlegen (#1268): aus Auswahl bzw. TODO im Editor; sichtbar mit issues.create.
  mCreate := Command('Atlas.CreateIssue', TAtlasStrings.Text(TAtlasTextId.CreateIssueCommand),
    CreateIssue, CreateIssueVisible);
  mCreate.Key := CreateIssueKey;
  Result := [
    // Zugang zum Issue-Tracker (#765): für die .atlas des aktiven Projekts; sichtbar mit TrackerLogin.
    Command('Atlas.TrackerLogin', TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.TrackerLoginCommand),
      EnterCredentials, TrackerLoginVisible),
    mCreate,
    // Issue-Vorschau (#1264): Kennung abfragen und das Issue in „Atlas-Issue“ zeigen; sichtbar mit issues.preview.
    Command('Atlas.IssueShow', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.IssuePreviewCommand), ShowPreviewPrompt,
      PreviewVisible),
    // Issues zu dieser Methode (#1275); sichtbar mit issues.blameLinks.
    Command('Atlas.BlameIssues', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.BlameIssuesCommand), ShowBlameScope,
      BlameVisible),
    // Offene Issues zu dieser Unit (#2139); sichtbar mit issues.mentions.
    Command('Atlas.IssueMentions', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.MentionsCommand), ShowMentions,
      TAtlasTrackerShellMentions.Visible),
    // Offene Zeitbuchungen (#1267): sichtbar mit issues.timeTracking.
    Command('Atlas.IssueTimeOpen', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.TimeOpenCommand), ShowTimeOpen,
      TimeVisible),
    // Atlas-Board (#1272): Sprint als Spalten nach Zustand; sichtbar mit issues.board.
    Command('Atlas.Board', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.BoardCommand), ShowBoard, BoardVisible),
    // Atlas-Ablauf (#2125): genutzte Übergänge, Verweildauer, liegen gebliebene Issues; sichtbar mit issues.flowMap.
    Command('Atlas.FlowMap', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.FlowCommand), ShowFlowMap,
      FlowMapVisible),
    // An Issue anhängen (#1276): Bildschirmfoto, Formular, Log, Debug-Notiz; sichtbar mit issues.attach.
    Command('Atlas.IssueAttach', TAtlasCommandsStrings.Text(TAtlasCommandsTextId.AttachCommand), AttachPrompt,
      AttachVisible),
    // Zugang zum Build-Server (#763): für die .atlas des aktiven Projekts; sichtbar mit ci.login und der Kachel.
    Command('Atlas.CiLogin', TAtlasTestResultsStrings.Text(TAtlasTestResultsTextId.CiLoginCommand),
      TAtlasTrackerShellTests.EnterCredentials, TAtlasTrackerShellTests.LoginVisible)];
end;

class function TAtlasTrackerParts.Keys: TArray<TAtlasModuleKey>;
var
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  // Issue anlegen (#1268): frei belegbar, ohne Vorgabe.
  if GSettings.CreateIssueKey = 0 then
  begin
    Exit;
  end;
  mKey := Default(TAtlasModuleKey);
  mKey.Id := 'Atlas.CreateIssue';
  mKey.Caption := TAtlasStrings.Text(TAtlasTextId.CreateIssueCommand);
  mKey.Key := GSettings.CreateIssueKey;
  mKey.Priority := TAtlasKeyPriority.Shared;
  mKey.Run := CreateIssue;
  Result := [mKey];
end;

function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;

/// <summary>Eintrag im eigenen Untermenü des Atlas-Menüs („-“ = Trennlinie).</summary>
function AtlasEntry(const ACommandId: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.MenuGroupTracker);
end;

class function TAtlasTrackerParts.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mBoard, mFlow: TAtlasMenuEntry;
begin
  // Ansicht › Atlas › Board (#1272) mit dem bisherigen Text.
  mBoard := MenuEntry('Atlas.Board', TAtlasMenuPlace.ViewMenu);
  mBoard.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.BoardViewMenu);
  // Ansicht › Atlas › Ablauf (#2125).
  mFlow := MenuEntry('Atlas.FlowMap', TAtlasMenuPlace.ViewMenu);
  mFlow.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.FlowViewMenu);
  Result := [
    AtlasEntry('Atlas.IssueAttach'),
    mBoard,
    mFlow,
    // Issue anlegen (#1268): aus Auswahl bzw. TODO an der Schreibmarke, nur mit issues.create.
    MenuEntry('Atlas.CreateIssue', TAtlasMenuPlace.EditorContext)];
end;

class procedure TAtlasTrackerParts.ApplySettings;
begin
  // welcomePage.issues, issues.tracker, .query, die Muster, issues.notify, welcomePage.sprint und .versions (#765,
  // #1277).
  if SessionAvailable then
  begin
    ActiveIssues.Refresh;
  end;
  // Farben der Leiste „Offene Issues“ (#2139).
  TAtlasTrackerShellMentions.ApplySettings;
  // issues.avatars und die eingetragenen Tracker (#2455).
  TAtlasTrackerShellAvatars.ApplySettings;
  // welcomePage.tests, .maxFailures und .ci (#763).
  TAtlasTrackerShellTests.Refresh;
end;

class function TAtlasTrackerParts.PaletteSource: IAtlasPaletteSource;
begin
  Result := nil;
  if SessionAvailable then
  begin
    Result := TAtlasTrackerAdapters.PaletteSource(ActiveIssues.PaletteSearch);
  end;
end;

/// <summary>Ist „Atlas-Board“ zu sehen?</summary>
function BoardShown: Boolean;
var
  mWindow: IAtlasBoardWindow;
begin
  mWindow := TAtlasTrackerShellEnvironment.Board;
  Result := (mWindow <> nil) and mWindow.Visible;
end;

/// <summary>„Atlas-Board“ ausblenden.</summary>
procedure HideBoard;
var
  mWindow: IAtlasBoardWindow;
begin
  mWindow := TAtlasTrackerShellEnvironment.Board;
  if mWindow <> nil then
  begin
    mWindow.Hide;
  end;
end;

/// <summary>„Atlas-Board“ auf der Seite ASide einer Aktivitätsleiste andocken.</summary>
procedure DockBoard(ASide: TAtlasActivitySide);
var
  mWindow: IAtlasBoardWindow;
begin
  mWindow := TAtlasTrackerShellEnvironment.Board;
  if mWindow <> nil then
  begin
    mWindow.DockTo(ASide);
  end;
end;

class function TAtlasTrackerParts.ActivityItem: IAtlasActivityItem;
const
  cId = 'atlas.issues';
  /// <summary>Codepunkt „Mehrfachauswahl“ (Liste mit Häkchen) in Segoe Fluent Icons / MDL2 Assets.</summary>
  cGlyph = $E762;
  /// <summary>Rechte Leiste unter Projekten und Tool-Palette.</summary>
  cOrder = 30;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info := TAtlasActivityItem.NewInfo(cId, TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ActivityIssues),
    cGlyph, TAtlasActivitySide.Right, cOrder);
  mParts.IsShown := BoardShown;
  mParts.Show := ShowBoard;
  mParts.Hide := HideBoard;
  mParts.DockTo := DockBoard;
  Result := TAtlasActivityItem.Create(mParts);
end;


end.
