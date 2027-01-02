/// <summary>Steuerung des Fensters „Atlas-Issue“: Verlauf, laden, zeigen und die Aktionen des Fensters.</summary>
/// <remarks>
/// Steuerung des Fensters „Atlas-Issue“ (#1264): ein Fenster, dessen Inhalt
/// wechselt (FEnvironment.Views.Issue, IAtlasIssueView).
/// - Show(Ziel, Kennung): Verlauf (Zurück/Vor), sofort der letzte Stand aus dem
///   Zwischenspeicher (Speicher bzw. %LOCALAPPDATA%\Atlas\issues, höchstens 7
///   Tage), dann Laden im Hintergrund (Zeitgrenze 10 s, abbrechbar über
///   „Abbrechen“ und beim Schließen des Fensters). Ohne Netz bleibt der letzte
///   Stand mit „Stand vom …“, ohne Dialog; ohne Stand eine Meldung mit Knopf
///   zum Beheben (Token hinterlegen, Tracker-Einstellungen, Im Browser öffnen,
///   erneut versuchen).
/// - Laden und Zeigen: Atlas.IDE.Tracker.Issues.Internals.IssueLoad. Eine Abfrage zur Zeit:
///   Ein neuer Wunsch bricht die laufende ab und folgt ihr.
/// - Aus einer Meldung zu meinen Issues (#1271) öffnet Show mit Anker am
///   ersten neuen Kommentar.
/// - Links aus dem Text: Issue-Kennungen (#2645) öffnen im Fenster, ohne Zugang
///   zu ihrem Tracker im Browser; andere Adressen nur im Browser (http/https
///   ohne Benutzer).
/// - issues.preview.comments aus: Kommentare werden nicht abgefragt.
/// - Teile (Atlas.IDE.Tracker.Issues.Internals.IssueParts): gemeinsamer Stand TAtlasIdeIssueContext, Kurzabfrage für
///   den Hover TAtlasIdeIssueLookups (Lookups, #1265), Checklisten und Statusfeld
///   TAtlasIdeIssueChecklists (Checklists, #1273), Tests zu ihren Punkten
///   TAtlasIdeIssueTests (Tests, #2644), Verknüpfungen
///   TAtlasIdeIssueLinkWrites (LinkWrites, #1279), Bilder und Anhänge
///   TAtlasIdeIssueMedia, Kommentarfeld TAtlasIdeIssueComments (#1266, #1278), Sperren mangels Recht
///   TAtlasIdeIssueLocks (#2437), Beobachten TAtlasIdeIssueStar (#2435), Zusammenfassen mit KI
///   TAtlasIdeIssueSummary (#2462).
/// - Zuletzt geöffnet (#1270): jedes gezeigte Issue kommt in
///   TAtlasRecentIssues (&lt;Zwischenspeicher&gt;\recent.json); die Befehlspalette
///   zeigt sie bei leerem "#".
/// - Reiter „Entwicklung“ (#1269): TAtlasIdeIssueDevelopment folgt dem
///   gezeigten Issue, „Aktualisieren“ und „Abbrechen“ gelten auch dort; ebenso
///   der Reiter „Verlauf“ (#2451, TAtlasIdeIssueHistory).
/// - Feldleiste (#2434, TAtlasIdeIssueFields) im Reiter „Details“; nach einer
///   Änderung lädt das Issue neu.
/// - Stimmen und Reaktionen (#2457, TAtlasIdeIssueReactions) im Kopf und an
///   den Kommentaren; ein Klick schreibt sofort, danach lädt das Issue neu.
/// - „Anhängen …“ (#1276, issues.attach) im Fenster ruft den Hook Attach mit
///   Tracker und Kennung des gezeigten Issues.
/// - Protokoll anonym: nur Anbieter, Ergebnis und Fehlerart, nie Adresse,
///   Kennung, Titel oder Token.
/// Anbieter, Transport, Zugang, „Beginnen“ und die Einstellungsseite kommen
/// über Hooks (Komposition bzw. „Meine Issues“).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuePreview;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Preview,
  Atlas.IDE.Tracker.Issues.Internals.IssueTests,
  Atlas.IDE.Tracker.Issues.Internals.IssueComments,
  Atlas.IDE.Tracker.Issues.Internals.IssueStar,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Internals.FieldPrompts,
  Atlas.IDE.Tracker.Issues.Internals.IssueParts,
  Atlas.IDE.Tracker.Issues.Internals.IssueReactions,
  Atlas.IDE.Tracker.Issues.Internals.IssueLoad,
  Atlas.Plugin.Documentation.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIssuePreviewHooks = record
    Provider: TAtlasTrackerProviderHook;
    Transport: TAtlasTrackerTransportHook;
    Credentials: TAtlasTrackerCredentialsHook;
    /// <summary>„Beginnen“ wie in „Meine Issues“, im Projekt mit dem Tracker des Issues.</summary>
    Start: TProc<TAtlasTrackerTarget, TAtlasTrackerIssue>;
    /// <summary>„Beginnen“ möglich (Projekt mit Versionsverwaltung bzw. „nur merken“); nicht bei Issues aus einem
    /// Tracker ohne gezeigtes Projekt.</summary>
    CanStart: TFunc<TAtlasTrackerTarget, Boolean>;
    /// <summary>Rechte im Tracker (#2437); nil = alles erlaubt.</summary>
    Rights: IAtlasTrackerRights;
    /// <summary>Grund, warum „Beginnen“ für dieses Issue gesperrt ist (#2437); '' = frei.</summary>
    StartLock: TFunc<TAtlasTrackerTarget, TAtlasTrackerIssue, string>;
    /// <summary>Stern des gezeigten Issues (#2435); leer = kein Knopf.</summary>
    Star: TAtlasIssueStarHooks;
    /// <summary>Grund, warum „Prüfen …“ für ein Issue gesperrt ist (#2437); '' = frei.</summary>
    ReviewLock: TFunc<TAtlasTrackerTarget, TAtlasTrackerIssue, string>;
    /// <summary>Tools › Optionen › Atlas › Issue-Tracker.</summary>
    Settings: TProc;
    /// <summary>issues.syncState an und der Tracker kann schreiben (#1266).</summary>
    CanWrite: TFunc<TAtlasTrackerTarget, Boolean>;
    /// <summary>Die Kennung ist das aktuelle Issue (#1266).</summary>
    IsActive: TFunc<TAtlasTrackerTarget, string, Boolean>;
    /// <summary>„Beenden …“ für das aktuelle Issue (#1266).</summary>
    EndIssue: TProc<TAtlasTrackerTarget, string>;
    /// <summary>„Prüfen …“ zeigen (#2126): Zustand des Issues in issues.reviewStates, nicht das aktuelle.
    /// </summary>
    CanReview: TFunc<TAtlasTrackerTarget, TAtlasTrackerIssue, Boolean>;
    /// <summary>„Prüfen …“ für das gezeigte Issue (#2126).</summary>
    Review: TProc<TAtlasTrackerTarget, TAtlasTrackerIssue>;
    Comment: TAtlasIssuePreviewCommentHook;
    CommentAssist: TAtlasIssuePreviewAssistHook;
    /// <summary>Kommentar zu AKey gesendet, das Feld zeigt schon ein anderes Issue: dessen Entwurf löschen.
    /// </summary>
    CommentSent: TAtlasIssuePreviewSentHook;
    /// <summary>Zahl der Stimmen eines Issues gelesen bzw. geändert (#2457): „Meine Issues“ zieht sie nach.</summary>
    Votes: TAtlasIssueVotesHook;
    /// <summary>Auswahl, wer Kommentare zu dieser Kennung sieht (#2436); nil ohne Sichtbarkeit.</summary>
    Audience: TFunc<TAtlasTrackerTarget, string, IAtlasAudienceChoice>;
    /// <summary>Projektdatei für den Reiter „Entwicklung“ zu einem Issue dieses Trackers ('' ohne).</summary>
    Project: TFunc<TAtlasTrackerTarget, string>;
    /// <summary>„Anhängen …“ für das gezeigte Issue (#1276).</summary>
    Attach: TProc<TAtlasTrackerTarget, string>;
    /// <summary>„Anhängen …“ zeigen (issues.attach).</summary>
    CanAttach: TFunc<Boolean>;
    /// <summary>Tracker-Projekte und Verbindungen für Issue-Kennungen im Text (#2645).</summary>
    LinkTargets: TFunc<TArray<TAtlasTrackerTarget>>;
    /// <summary>Adressen der Links „issue:312“ im Text (#1123); nil = sie bleiben Text.</summary>
    IssueUrl: TAtlasDocIssueUrl;
    /// <summary>Tests zu den Punkten der Checkliste (#2644).</summary>
    Tests: TAtlasIssueTestHooks;
    /// <summary>Eigener Anmeldename für „Ich“ in der Feldleiste (#2434) und an eigenen Reaktionen (#2457); nil bzw.
    /// '' = unbekannt.</summary>
    Me: TAtlasIssueFieldsMe;
    /// <summary>Den Anmeldenamen merken, den die Feldleiste beim Tracker erfragt hat; nil = nirgends.</summary>
    KeepMe: TAtlasIssueFieldsKeepMe;
    /// <summary>„Meine Issues“ auf ein Tag eingrenzen und zeigen (#3803); False, wenn die Kachel den Tracker nicht
    /// zeigen kann.</summary>
    FilterTag: TAtlasTagFilterHook;
  end;

  TAtlasIdeIssuePreview = class(TInterfacedObject)
  private
    FHooks: TAtlasIssuePreviewHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FHistory: TAtlasIssueHistory;
    FParts: TAtlasIdeIssueParts;
    FLoad: TAtlasIdeIssueLoad;
    /// <summary>Teile anlegen; ACacheFolder: Ordner des Zwischenspeichers.</summary>
    procedure CreateParts(const ACacheFolder: string);
    /// <summary>Ereignisse und Regeln an die Ansicht AView binden.</summary>
    procedure Wire(AView: IAtlasIssueView);
    /// <summary>Behebung AFix des gezeigten Fehlers ausführen (Token, Zuordnung …).</summary>
    procedure Fix(AFix: TAtlasIssueFix);
    /// <summary>Zurück, Vor, Aktualisieren, Abbrechen, Schließen und Wiederzeigen.</summary>
    procedure AddMoveEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Laden des Issues, Zustände der Kennungen im Text (#2645) und Suche in den Reitern „Entwicklung“ und
    /// „Verlauf“ abbrechen.</summary>
    procedure CancelLoading;
    /// <summary>Felder, Verlauf und Zustände der Kennungen im Text nachholen, deren Laden beim Verbergen abbrach.
    /// </summary>
    procedure CatchUp;
    /// <summary>„Prüfen …“ (#2126) und „★ Beobachten“ (#2435) für das gezeigte Issue.</summary>
    procedure AddHeadEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Beginnen, Beenden, Browser, Kennung kopieren, Anhängen und Beobachten.</summary>
    procedure AddIssueEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Verknüpftes Issue, Beheben, Anhang, Adresse und Bilder öffnen bzw. laden.</summary>
    procedure AddOpenEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Kommentar (auch das Ende seiner Wahl beim Schließen, #2436) und Verknüpfungen (#1279) schreiben.
    /// </summary>
    procedure AddWriteEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Checkliste (#1273) und Akzeptanzkriterien (#3640) abhaken und ergänzen.</summary>
    procedure AddTaskEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Link im Text öffnen: Issue-Kennung (#2645) im Fenster, ohne Zugang zu ihrem Tracker im Browser;
    /// andere Adressen im Browser.</summary>
    procedure OpenUrl(const AUrl: string);
  public
    /// <summary>ACacheFolder: Ordner des Zwischenspeichers auf der Platte ('' = nur im Speicher). AEnvironment:
    /// Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasIssuePreviewHooks; const ACacheFolder: string;
      const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Fenster anmelden (Desktop), alten Zwischenspeicher aufräumen.</summary>
    procedure Start;
    /// <summary>Abbrechen, kurz auf die Abfragen warten, Fenster abmelden; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Issue AKey des Trackers ATarget im Fenster zeigen (öffnet es).</summary>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string); overload;
    /// <summary>Wie oben, am Kommentar zu AAnchor (UTC, erster neuer Kommentar einer Meldung, #1271); 0 = oben.
    /// </summary>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime); overload;
    /// <summary>Gezeigtes Issue neu laden, dazu die Gruppen für die Auswahl am Kommentarfeld (#2436), wenn sie fehlen.
    /// </summary>
    procedure Refresh;
    /// <summary>„Aktualisieren“: auch die Rechte (#2437) am Tracker des gezeigten Issues neu lesen.</summary>
    procedure ReloadRights;
    /// <summary>Eine Seite zurück im Verlauf.</summary>
    procedure GoBack;
    /// <summary>Eine Seite vor im Verlauf.</summary>
    procedure GoForward;
    /// <summary>Kommentarfeld und „Beenden …“ nach issues.syncState und dem aktuellen Issue (#1266), Sperren und Stern
    /// nach den Rechten (#2437), Stimmen und Reaktionen nach issues.reactions und dem Zugang (#2457); nach „Beginnen“,
    /// „Beenden“, geänderten Einstellungen, neuem Token und gelesenen Rechten. Der Inhalt bleibt stehen.</summary>
    procedure UpdateWrite;
    /// <summary>Anderer Zugang (Token): Gruppen des alten Benutzers stehen im Kommentarfeld nicht mehr zur Wahl
    /// (#2436).</summary>
    procedure AccessChanged;
    /// <summary>Stern (#2435) des gezeigten Issues nachziehen; nach jedem Umschalten, auch in „Meine Issues“.</summary>
    procedure UpdateStar;
    /// <summary>Wie Show und dann zur Checkliste blättern (Klick im Statusfeld, #1273).</summary>
    procedure ShowChecklist(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Issue AKey zeigen und zu seinen Akzeptanzkriterien (#3640) blättern.</summary>
    procedure ShowAcceptance(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Wie Show, mit ADraft als Entwurf im Kommentarfeld (#3336); ASent, wenn der Kommentar gesendet ist.
    /// </summary>
    procedure ShowComment(const ATarget: TAtlasTrackerTarget; const AKey, ADraft: string; const ASent: TProc);
    /// <summary>Rückmeldungen von ShowComment vergessen (Modulregel 3).</summary>
    procedure ForgetComments;
    /// <summary>Verknüpftes Issue zeigen: im Fenster, wenn es im selben Tracker liegt und die Vorschau an ist,
    /// sonst im Browser.</summary>
    procedure ShowLink(const ATarget: TAtlasTrackerTarget; const ALink: TAtlasTrackerLink);
    /// <summary>issues.preview an?</summary>
    class function Active: Boolean; static;
    /// <summary>Zuletzt gezeigte Issues des Trackers ATarget, neueste zuerst (#1270).</summary>
    function RecentIssues(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
    /// <summary>Die Teile, die auch andere brauchen: Kurzabfragen (#1265), Pull Requests zu Commits (#2588),
    /// Fortschritt der Checklisten (#1273), ihre Tests (#2644) und Verknüpfungen samt Prüfung vor „Beginnen“ (#1279).
    /// </summary>
    property Parts: TAtlasIdeIssueParts read FParts;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks,
  Atlas.IDE.Tracker.Issues.Internals.IssueTextLinks,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueViewRules;

/// <summary>Verlinkt Issue-Kennungen über ALinks, solange AKeep lebt; eigene Routine, damit die anonyme Methode
/// nur ihre Argumente fängt.</summary>
function TextLinker(const AKeep: IInterface; ALinks: TAtlasIdeIssueTextLinks): TAtlasIssueTextLinker;
var
  mKeep: IInterface;
begin
  mKeep := AKeep;
  Result :=
    function(const ASegments: TArray<TAtlasMarkdownSegment>): TArray<TAtlasMarkdownSegment>
    begin
      Result := ASegments;
      if mKeep <> nil then
      begin
        Result := ALinks.Linked(ASegments);
      end;
    end;
end;

{ TAtlasIdeIssuePreview }

constructor TAtlasIdeIssuePreview.Create(const AHooks: TAtlasIssuePreviewHooks; const ACacheFolder: string;
  const AEnvironment: IAtlasTrackerEnvironment);
var
  mLoad: TAtlasIssueLoadHooks;
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FHistory := TAtlasIssueHistory.Create;
  CreateParts(ACacheFolder);
  mLoad := Default(TAtlasIssueLoadHooks);
  mLoad.CanStart := FHooks.CanStart;
  mLoad.CanAttach := FHooks.CanAttach;
  mLoad.CanReview := FHooks.CanReview;
  FLoad := TAtlasIdeIssueLoad.Create(FParts, FHistory, mLoad);
end;

destructor TAtlasIdeIssuePreview.Destroy;
begin
  if FParts <> nil then
  begin
    FParts.StopWorkers;
  end;
  if FLoad <> nil then
  begin
    FLoad.ReleaseThreads(True);
  end;
  FLoad.Free;
  FParts.Free;
  FHistory.Free;
  inherited;
end;

/// <summary>Zugänge der Kommentare aus AHooks.</summary>
function CommentHooks(const AHooks: TAtlasIssuePreviewHooks): TAtlasIssueCommentHooks;
begin
  Result := Default(TAtlasIssueCommentHooks);
  Result.CanWrite := AHooks.CanWrite;
  Result.IsActive := AHooks.IsActive;
  Result.Comment := AHooks.Comment;
  Result.CommentAssist := AHooks.CommentAssist;
  Result.CommentSent := AHooks.CommentSent;
  Result.Audience := AHooks.Audience;
end;

procedure TAtlasIdeIssuePreview.CreateParts(const ACacheFolder: string);
var
  mOwner: TAtlasIdeIssuePreview;
  mHooks: TAtlasIssuePartsHooks;
begin
  // Eigene Routine: Die anonymen Methoden halten nur Self; die Teile gibt der Destruktor frei.
  mOwner := Self;
  mHooks := Default(TAtlasIssuePartsHooks);
  mHooks.Provider := FHooks.Provider;
  mHooks.Transport := FHooks.Transport;
  mHooks.LinkTargets := FHooks.LinkTargets;
  mHooks.Tests := FHooks.Tests;
  mHooks.Me := FHooks.Me;
  mHooks.KeepMe := FHooks.KeepMe;
  mHooks.Votes := FHooks.Votes;
  mHooks.Tags.Filter := FHooks.FilterTag;
  mHooks.Tags.Rights := FHooks.Rights;
  mHooks.Tags.Redraw :=
    procedure
    begin
      mOwner.FLoad.ShowCurrent;
      // Bei GitHub ist das Tag auch ein Feld, und beide Tracker führen es im Verlauf.
      mOwner.FParts.Fields.Load;
      mOwner.FParts.History.Refresh;
    end;
  mHooks.Tags.Reload :=
    procedure(AEntry: TAtlasIssueHistoryEntry)
    begin
      // Die Felder lesen mit dem Issue neu, der Verlauf nicht.
      mOwner.FParts.History.Refresh;
      mOwner.FLoad.Reload(AEntry);
    end;
  mHooks.Comments := CommentHooks(FHooks);
  mHooks.Locks.Rights := FHooks.Rights;
  mHooks.Locks.StartLock := FHooks.StartLock;
  mHooks.Star := FHooks.Star;
  mHooks.Locks.ReviewLock := FHooks.ReviewLock;
  // Nach Stop sind die Hooks leer: dann kein Projekt mehr.
  mHooks.Project :=
    function: string
    begin
      Result := '';
      if Assigned(mOwner.FHooks.Project) and (mOwner.FParts <> nil) then
      begin
        Result := mOwner.FHooks.Project(mOwner.FParts.Context.Current.Target);
      end;
    end;
  mHooks.Reload :=
    procedure(AEntry: TAtlasIssueHistoryEntry)
    begin
      mOwner.FLoad.Reload(AEntry);
    end;
  mHooks.Refresh :=
    procedure
    begin
      mOwner.Refresh;
    end;
  mHooks.FieldWritten :=
    procedure(AEntry: TAtlasIssueHistoryEntry)
    begin
      mOwner.FLoad.FieldWritten(AEntry);
    end;
  FParts := TAtlasIdeIssueParts.Create(Self, mHooks, ACacheFolder, FEnvironment);
end;

procedure TAtlasIdeIssuePreview.AddMoveEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.Back :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.GoBack;
      end;
    end;
  AEvents.Forward :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.GoForward;
      end;
    end;
  AEvents.Refresh :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.ReloadRights;
        mOwner.Refresh;
      end;
    end;
  AEvents.Cancel :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.CancelLoading;
      end;
    end;
  AEvents.Hidden :=
    procedure
    begin
      // Fenster geschlossen: auch die Bilder abbrechen; eine offene Auswahl stünde beim nächsten Zeigen noch da.
      if mKeep <> nil then
      begin
        mOwner.FParts.Fields.ClosePrompts;
        mOwner.CancelLoading;
        mOwner.FParts.Media.Cancel;
      end;
    end;
  AEvents.Shown :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.CatchUp;
      end;
    end;
end;

procedure TAtlasIdeIssuePreview.CatchUp;
var
  mView: IAtlasIssueView;
begin
  FParts.Fields.CatchUp;
  FParts.History.CatchUp;
  mView := FParts.Context.View;
  if (mView <> nil) and mView.State.HasDetails and FParts.Context.Shown.SameAs(FParts.Context.Current) then
  begin
    FParts.TextLinks.CatchUp(mView.State.Details);
  end;
end;

procedure TAtlasIdeIssuePreview.CancelLoading;
begin
  FLoad.CancelLoad;
  FParts.TextLinks.Cancel;
  FParts.Development.Cancel;
  FParts.History.Cancel;
end;

procedure TAtlasIdeIssuePreview.AddHeadEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.Review :=
    procedure
    var
      mView: IAtlasIssueView;
    begin
      mView := mOwner.FParts.Context.View;
      if (mKeep <> nil) and (mView <> nil) and mView.State.HasDetails and Assigned(mOwner.FHooks.Review) then
      begin
        mOwner.FHooks.Review(mOwner.FParts.Context.Shown.Target, mView.State.Details.Issue);
      end;
    end;
  AEvents.Star :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Star.Toggle;
      end;
    end;
end;

procedure TAtlasIdeIssuePreview.AddIssueEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.Start :=
    procedure
    var
      mView: IAtlasIssueView;
    begin
      mView := mOwner.FParts.Context.View;
      if (mKeep <> nil) and (mView <> nil) and mView.State.HasDetails and Assigned(mOwner.FHooks.Start) then
      begin
        mOwner.FHooks.Start(mOwner.FParts.Context.Shown.Target, mView.State.Details.Issue);
      end;
    end;
  AEvents.Finish :=
    procedure
    var
      mCurrent: TAtlasIssueHistoryEntry;
    begin
      if (mKeep <> nil) and mOwner.FParts.Context.HasCurrent and Assigned(mOwner.FHooks.EndIssue) then
      begin
        mCurrent := mOwner.FParts.Context.Current;
        mOwner.FHooks.EndIssue(mCurrent.Target, mCurrent.Key);
      end;
    end;
  AEvents.Browse :=
    procedure
    begin
      // Ohne Issue tut Fix nichts.
      if mKeep <> nil then
      begin
        mOwner.Fix(TAtlasIssueFix.Browser);
      end;
    end;
  AEvents.CopyKey :=
    procedure
    var
      mView: IAtlasIssueView;
    begin
      mView := mOwner.FParts.Context.View;
      if (mKeep <> nil) and (mView <> nil) and mView.State.HasDetails then
      begin
        FEnvironment.Views.Prompts.CopyText(mView.State.Details.Key);
      end;
    end;
  AEvents.Attach :=
    procedure
    begin
      if (mKeep <> nil) and mOwner.FParts.Context.HasCurrent and Assigned(mOwner.FHooks.Attach) then
      begin
        mOwner.FHooks.Attach(mOwner.FParts.Context.Current.Target, mOwner.FParts.Context.Current.Key);
      end;
    end;
end;

procedure TAtlasIdeIssuePreview.AddOpenEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.OpenLink :=
    procedure(ALink: TAtlasTrackerLink)
    begin
      if (mKeep = nil) or not mOwner.FParts.Context.HasCurrent then
      begin
        Exit;
      end;
      if ALink.Local then
      begin
        // Wie bei „Beginnen“: Angeklickt wird im gezeigten Issue, gewählt sein kann schon ein anderes.
        mOwner.Show(mOwner.FParts.Context.Shown.Target, ALink.Key);
      end
      else
      begin
        TAtlasIssuePreview.Browse(FEnvironment.Shell, ALink.Page);
      end;
    end;
  AEvents.Fix :=
    procedure(AFix: TAtlasIssueFix)
    begin
      if mKeep <> nil then
      begin
        mOwner.Fix(AFix);
      end;
    end;
  AEvents.OpenAttachment :=
    procedure(AAttachment: TAtlasTrackerAttachment)
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Media.OpenAttachment(AAttachment);
      end;
    end;
  AEvents.OpenUrl :=
    procedure(AUrl: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.OpenUrl(AUrl);
      end;
    end;
  AEvents.Images :=
    procedure(AUrls: TArray<string>)
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Media.LoadImages(AUrls);
      end;
    end;
end;

procedure TAtlasIdeIssuePreview.OpenUrl(const AUrl: string);
var
  mLink: TAtlasIssueTextLink;
begin
  case FParts.TextLinks.OpenOf(AUrl, FParts.Context, mLink) of
    TAtlasIssueLinkOpen.Page:
      // Nach dem Abmelden öffnet die leere Shell nichts mehr.
      TAtlasIssuePreview.Browse(FEnvironment.Shell, AUrl);
    TAtlasIssueLinkOpen.Preview:
      Show(mLink.Target, mLink.Key);
    TAtlasIssueLinkOpen.IssuePage:
      TAtlasIssuePreview.BrowseIssue(FEnvironment.Shell, FParts.Context.ProviderOf(mLink.Target), mLink.Target,
        mLink.Key);
    TAtlasIssueLinkOpen.None:
      begin
        // Abgemeldet oder kein Tracker zur Kennung: nichts öffnen.
      end;
  end;
end;

procedure TAtlasIdeIssuePreview.AddWriteEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.Comment :=
    procedure(AText: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Comments.Send(AText);
      end;
    end;
  AEvents.Closed :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Comments.WindowClosed;
      end;
    end;
  AEvents.CreateSubtask :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.LinkWrites.CreateSubtask;
      end;
    end;
  AEvents.AddLink :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.LinkWrites.AddLink;
      end;
    end;
end;

procedure TAtlasIdeIssuePreview.AddTaskEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  mKeep := AKeep;
  mOwner := Self;
  AEvents.ToggleTask :=
    procedure(AIndex: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Checklists.Toggle(AIndex);
      end;
    end;
  AEvents.AddTask :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Checklists.AddTask;
      end;
    end;
  AEvents.ToggleFieldTask :=
    procedure(AName: string; AIndex: Integer)
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Checklists.ToggleField(AName, AIndex);
      end;
    end;
  AEvents.AddFieldTask :=
    procedure(AName: string)
    begin
      if mKeep <> nil then
      begin
        mOwner.FParts.Checklists.AddFieldTask(AName);
      end;
    end;
end;

procedure TAtlasIdeIssuePreview.Wire(AView: IAtlasIssueView);
var
  mKeep: IInterface;
  mEvents: TAtlasIssueViewEvents;
begin
  mKeep := Self;
  FParts.Comments.Unbind;
  AView.SetRules(TAtlasIssueViewRules.Create(TextLinker(Self, FParts.TextLinks), FHooks.IssueUrl));
  mEvents := Default(TAtlasIssueViewEvents);
  AddMoveEvents(mKeep, mEvents);
  AddIssueEvents(mKeep, mEvents);
  AddHeadEvents(mKeep, mEvents);
  AddOpenEvents(mKeep, mEvents);
  AddWriteEvents(mKeep, mEvents);
  AddTaskEvents(mKeep, mEvents);
  FParts.Tests.AddEvents(mKeep, mEvents);
  FParts.Tags.AddEvents(mKeep, mEvents);
  FParts.Summary.AddEvents(mKeep, mEvents);
  AView.Events := mEvents;
  // Verlauf ergänzt die Ereignisse; die Feldleiste zeigt ihren Stand, bevor das Issue kommt.
  FParts.Development.Wire(AView);
  FParts.History.Wire(AView);
  FParts.Fields.Wire(AView);
  FParts.Reactions.Wire(AView);
  FLoad.ApplyHookFlags(AView);
  FLoad.ShowCurrent;
end;

procedure TAtlasIdeIssuePreview.Fix(AFix: TAtlasIssueFix);
var
  mProvider: IAtlasTrackerProvider;
  mCurrent: TAtlasIssueHistoryEntry;
begin
  if not FParts.Context.HasCurrent then
  begin
    Exit;
  end;
  mCurrent := FParts.Context.Current;
  case AFix of
    TAtlasIssueFix.EnterToken:
      begin
        mProvider := FParts.Context.ProviderOf(mCurrent.Target);
        if (mProvider <> nil) and Assigned(FHooks.Credentials) and FHooks.Credentials(mProvider, mCurrent.Target) then
        begin
          Refresh;
        end;
      end;
    TAtlasIssueFix.Settings:
      if Assigned(FHooks.Settings) then
      begin
        FHooks.Settings();
      end;
    TAtlasIssueFix.Browser:
      // Nur die Seite aus der eingetragenen Adresse, nie eine aus der Antwort.
      TAtlasIssuePreview.BrowseIssue(FEnvironment.Shell, FParts.Context.ProviderOf(mCurrent.Target), mCurrent.Target,
        mCurrent.Key);
    TAtlasIssueFix.Retry:
      Refresh;
    TAtlasIssueFix.None:
      begin
        // Nichts zu beheben.
      end;
  end;
end;

procedure TAtlasIdeIssuePreview.Start;
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssuePreview;
begin
  if FParts.Context.Started then
  begin
    Exit;
  end;
  mKeep := Self;
  mOwner := Self;
  FParts.Development.Start;
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879); die
  // Maustasten Zurück/Vor über dem Fenster lösen dessen Zurück bzw. Vor aus (#1889).
  FEnvironment.Views.Issue.Prepare(
    procedure(AView: IAtlasIssueView)
    begin
      if (mKeep <> nil) and mOwner.FParts.Context.Started then
      begin
        mOwner.Wire(AView);
      end;
    end);
  FParts.Context.Start;
  // Räumt im Hintergrund auf, den der Kontext erst ab jetzt annimmt.
  FParts.Fields.Start;
end;

procedure TAtlasIdeIssuePreview.Stop;
begin
  if not FParts.Context.Started then
  begin
    Exit;
  end;
  FParts.Context.Stop;
  FLoad.CancelLoad;
  FParts.Media.Cancel;
  FParts.StopWorkers;
  FLoad.ReleaseThreads(True);
  // Rückrufe des Editors nicht mehr aufrufen.
  FParts.TextLinks.Stop;
  FParts.Lookups.Clear;
  FParts.Comments.Stop;
  FParts.Locks.Stop;
  FParts.Star.Stop;
  // Eine laufende Zusammenfassung kommt danach nicht mehr an (Regel 3).
  FParts.Summary.Stop;
  FParts.Tests.Stop;
  FParts.Tags.Stop;
  FEnvironment.Views.Issue.Release;
  FLoad.Stop;
  FHooks := Default(TAtlasIssuePreviewHooks);
end;

procedure TAtlasIdeIssuePreview.Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  Show(ATarget, AKey, 0);
end;

procedure TAtlasIdeIssuePreview.Show(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime);
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  if not FParts.Context.Started or not Active or (Trim(AKey) = '') then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mView: IAtlasIssueView;
    begin
      mEntry := TAtlasIssueHistoryEntry.Create(ATarget, AKey);
      FHistory.Visit(mEntry);
      mView := FEnvironment.Views.Issue.Show;
      if mView <> nil then
      begin
        mView.SetAnchor(AAnchor);
      end;
      FLoad.Load(mEntry);
    end);
end;

procedure TAtlasIdeIssuePreview.Refresh;
begin
  if not FParts.Context.HasCurrent then
  begin
    Exit;
  end;
  FParts.Development.Refresh;
  FParts.Comments.ReloadGroups;
  FParts.History.Refresh;
  FLoad.Load(FParts.Context.Current);
end;

procedure TAtlasIdeIssuePreview.ReloadRights;
begin
  if FParts.Context.HasCurrent and (FHooks.Rights <> nil) then
  begin
    FHooks.Rights.Reload(FParts.Context.Current.Target);
  end;
end;

procedure TAtlasIdeIssuePreview.GoBack;
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  if FHistory.GoBack(mEntry) then
  begin
    FLoad.Load(mEntry);
  end;
end;

procedure TAtlasIdeIssuePreview.GoForward;
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  if FHistory.GoForward(mEntry) then
  begin
    FLoad.Load(mEntry);
  end;
end;

procedure TAtlasIdeIssuePreview.UpdateWrite;
begin
  FParts.Comments.UpdateWrite;
  FParts.Locks.Update;
  FParts.Fields.UpdateLocks;
  FParts.Tags.Update;
  FParts.Reactions.Update;
  FParts.Star.Update;
end;

procedure TAtlasIdeIssuePreview.AccessChanged;
begin
  FParts.Comments.AccessChanged;
end;

procedure TAtlasIdeIssuePreview.UpdateStar;
begin
  FParts.Star.Update;
end;

procedure TAtlasIdeIssuePreview.ShowChecklist(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mView: IAtlasIssueView;
begin
  Show(ATarget, AKey);
  mView := FParts.Context.View;
  if mView <> nil then
  begin
    mView.Parts.Checklist.Reveal;
  end;
end;

procedure TAtlasIdeIssuePreview.ShowAcceptance(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mView: IAtlasIssueView;
begin
  Show(ATarget, AKey);
  mView := FParts.Context.View;
  if mView <> nil then
  begin
    mView.Parts.Checklist.RevealAcceptance;
  end;
end;

procedure TAtlasIdeIssuePreview.ShowComment(const ATarget: TAtlasTrackerTarget; const AKey, ADraft: string;
  const ASent: TProc);
begin
  if FParts.Context.Started and Active then
  begin
    // Zuerst der Entwurf: Show setzt ihn, sobald das Feld an das Issue gebunden ist.
    FParts.Comments.AddDraft(ATarget, AKey, ADraft, ASent);
    Show(ATarget, AKey);
  end;
end;

procedure TAtlasIdeIssuePreview.ForgetComments;
begin
  FParts.Comments.ForgetDrafts;
end;

procedure TAtlasIdeIssuePreview.ShowLink(const ATarget: TAtlasTrackerTarget; const ALink: TAtlasTrackerLink);
begin
  case TAtlasIssuePreview.LinkOpen(ALink, FParts.Context.Started and Active) of
    TAtlasIssueLinkOpen.Preview:
      Show(ATarget, ALink.Key);
    TAtlasIssueLinkOpen.Page:
      TAtlasIssuePreview.Browse(FEnvironment.Shell, ALink.Page);
    TAtlasIssueLinkOpen.IssuePage:
      TAtlasIssuePreview.BrowseIssue(FEnvironment.Shell, FParts.Context.ProviderOf(ATarget), ATarget, ALink.Key);
    TAtlasIssueLinkOpen.None:
      begin
        // Nur bei Links im Text; ein verknüpftes Issue hat immer eine Seite.
      end;
  end;
end;

class function TAtlasIdeIssuePreview.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesPreview;
end;

function TAtlasIdeIssuePreview.RecentIssues(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
begin
  Result := FParts.Context.RecentIssues(ATarget);
end;

end.
