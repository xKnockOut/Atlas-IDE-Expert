/// <summary>Issue-Kennungen im Editor: gepunktet unterstrichen, Kurzvorschau beim Überfahren, Strg+Klick und
/// Menü.</summary>
/// <remarks>
/// Issue-Kennungen im Editor (#1265): ATL-123, #42 und owner/repo#42 in
/// Kommentaren (und in Literalen, die mit dem Commit-Präfix beginnen) werden
/// gepunktet unterstrichen; Überfahren zeigt eine Kurzvorschau, Strg+Klick die
/// Issue-Vorschau (#1264), Strg+Umschalt+Klick den Browser, Rechtsklick ein
/// eigenes Menü. Was eine Kennung ist, rechnet die Erkennung (IAtlasCodeLinkRules,
/// von der Shell gesetzt); hier bleiben Zeitgeber, Zeichnen, Maus und Menü.
/// - Muster aus dem Tracker des aktiven Projekts (Haken Target, in der
///   Komposition TAtlasIdeIssueCommands.CodeTarget: .atlas, sonst die Zuordnung
///   #1261). Ohne Tracker keine Erkennung.
/// - Ein Zeitgeber (TickMs) liest den Stand des Puffers der Ansicht vorn
///   (TAtlasEditorSnapshots) und rechnet bei neuem Stand nur die Zustände der
///   Zeilen (Kommentar über mehrere Zeilen) neu. Kennungen sucht PaintLine nur in
///   den Zeilen, die der Editor zeichnet, und merkt sie je Zeile bis zum
///   nächsten Stand. Beim Zeichnen nie ein Netzzugriff.
/// - Unterstreichen und Hover (Kurzvorschau aus dem Zwischenspeicher, sonst
///   Kurzabfrage) stehen in Atlas.IDE.Tracker.Issues.Hosting.CodeLinkMarks. Nicht gefunden:
///   „Issue … nicht gefunden.“, die Unterstreichung bleibt.
/// - Strg+Klick und Rechtsklick werden vor dem Editor abgefangen
///   (TApplicationEvents.OnMessage wie bei den schnellen Lesezeichen #1104):
///   Die IDE springt dann nicht und öffnet ihr Kontextmenü nicht.
///   Umschalt+Rechtsklick lässt das Kontextmenü der IDE offen.
/// - issues.codeLinks aus oder Atlas aus: keine Unterstreichung, kein Hover,
///   keine Abfrage.
/// - issues.mentions an (#2139): Hinter dem Kopf einer Klasse oder Methode, die
///   ein offenes Issue nennt, stehen dessen Marken
///   (Atlas.IDE.Tracker.Issues.Hosting.MentionMarks); Hover, Strg+Klick und Menü
///   gelten für sie wie für Kennungen, auch mit issues.codeLinks aus.
/// Gesichert über TAtlasFeature.IssueLinks (#493). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CodeLinks;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.AppEvnts,
  Vcl.Menus,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Results.Model,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.CommitPulls,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Tracker.Issues.Contract.Blame,
  Atlas.IDE.Tracker.Issues.Contract.Mentions,
  Atlas.IDE.Tracker.Issues.Hosting.CodeLinkMarks;

type
  /// <summary>Tracker des aktiven Projekts; False ohne.</summary>
  TAtlasCodeLinksTargetHook = reference to function(out ATarget: TAtlasTrackerTarget): Boolean;
  TAtlasCodeLinksIssueHook = reference to procedure(const ATarget: TAtlasTrackerTarget; const AKey: string);

  /// <summary>Zeile AId der Ergebnisliste AList angeklickt bzw. doppelt angeklickt.</summary>
  TAtlasCodeLinksListAction = reference to procedure(AList, AId: Integer);
  /// <summary>Liste AList mit Titel und Issues im Ergebnisfenster zeigen.</summary>
  TAtlasCodeLinksShowIssues = reference to procedure(const ATitle: string; AList: Integer;
    const AIssues: TArray<TAtlasResultIssue>);
  /// <summary>Text der Zeile AId in der Liste AList ersetzen.</summary>
  TAtlasCodeLinksIssueText = reference to procedure(AList, AId: Integer; const AText: string);
  /// <summary>Klick und Doppelklick der Issue-Liste anmelden; nil löst.</summary>
  TAtlasCodeLinksIssueActions = reference to procedure(const AOpen, ACommit: TAtlasCodeLinksListAction);

  /// <summary>Was die Kennungen von „Meine Issues“ brauchen; die Komposition setzt es (kein Zyklus
  /// Tracker ↔ Welcome).</summary>
  TAtlasCodeLinksHooks = record
    Target: TAtlasCodeLinksTargetHook;
    /// <summary>issues.commitPattern.</summary>
    CommitPattern: TFunc<string>;
    /// <summary>Erkennung der Kennungen; nil = keine Erkennung.</summary>
    Rules: IAtlasCodeLinkRules;
    /// <summary>Auswertung der Zeilenhistorie; nil = keine Issues in der Zeilenhistorie.</summary>
    BlameRules: IAtlasBlameRules;
    /// <summary>Kurzabfrage (Zwischenspeicher der Vorschau, Abfrage im Hintergrund); liefert nil ohne.</summary>
    Lookups: TFunc<IAtlasIssueLookups>;
    /// <summary>Pull Requests zu einem Commit (#2588); liefert nil mit issues.blame.pullRequests = aus.</summary>
    CommitPulls: TFunc<IAtlasCommitPulls>;
    /// <summary>issues.preview an: Strg+Klick öffnet die Vorschau (sonst den Browser).</summary>
    PreviewActive: TFunc<Boolean>;
    /// <summary>Vorschau bzw. Browser (issues.preview).</summary>
    Show: TAtlasCodeLinksIssueHook;
    Browse: TAtlasCodeLinksIssueHook;
    /// <summary>„Beginnen“ wie in „Meine Issues“.</summary>
    Start: TAtlasCodeLinksIssueHook;
    CanStart: TFunc<Boolean>;
    /// <summary>Änderungsmarken im Editor (Zeilenhistorie, #1905); liefert nil ohne.</summary>
    LineChanges: TFunc<IAtlasLineChanges>;
    /// <summary>Ergebnisfenster für „Issues zu dieser Methode“ (#1275); nil = ohne Fenster.</summary>
    ShowIssues: TAtlasCodeLinksShowIssues;
    SetIssueText: TAtlasCodeLinksIssueText;
    IssueActions: TAtlasCodeLinksIssueActions;
    /// <summary>Offene Issues, die eine Unit nennen (#2139); liefert nil, wenn die Funktion aus ist.</summary>
    Mentions: TFunc<IAtlasIssueMentions>;
  end;

  TAtlasIdeCodeLinks = class
  private const
    cTickMs = 150;
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
    /// <summary>Stand: Datei, Pufferstand, Muster (Tracker und Commit-Präfix), Zeilen und ihre Zustände.</summary>
    TState = record
      FileName: string;
      Version: Cardinal;
      PatternKey: string;
      Target: TAtlasTrackerTarget;
      Pattern: TAtlasIssueKeyPattern;
      Commit: string;
      Lines: TArray<string>;
      States: TArray<TAtlasCodeLinkState>;
      TabWidth: Integer;
      /// <summary>issues.codeLinks: Kennungen im Text unterstreichen.</summary>
      Links: Boolean;
      /// <summary>Offene Issues für die Marken; nil ohne.</summary>
      Mentions: IAtlasIssueMentions;
    end;
  private class var
    FInstance: TAtlasIdeCodeLinks;
    FSerial: Integer;
  private
    FHooks: TAtlasCodeLinksHooks;
    FSerialOf: Integer;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FTimer: TTimer;
    FHover: TAtlasCodeLinkHover;
    FAppEvents: TApplicationEvents;
    FMenu: TPopupMenu;
    FMenuHit: TAtlasCodeLinkHit;
    /// <summary>Nach einem geschluckten Drücken auch das Loslassen schlucken (WM_LBUTTONUP, WM_RBUTTONUP).
    /// </summary>
    FSwallowUp: Cardinal;
    FState: TState;
    // Gefundene Kennungen je Zeile (0-basiert) des Stands; gezeichnete je Zeile des Editors.
    FMatches: TDictionary<Integer, TArray<TAtlasIssueKeyMatch>>;
    FHits: TDictionary<Integer, TArray<TAtlasCodeLinkHit>>;
    /// <summary>Ist die Funktion eingeschaltet und eingerichtet (Kennungen oder Marken)?</summary>
    function Active: Boolean;
    /// <summary>Offene Issues für die Marken; nil, wenn issues.mentions aus ist.</summary>
    function Mentions: IAtlasIssueMentions;
    /// <summary>Werden in der aktuellen Datei Kennungen markiert?</summary>
    function Shown: Boolean;
    /// <summary>Takt: Zustand nachführen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Datei, Tracker und Muster des aktiven Editors übernehmen.</summary>
    procedure Update;
    /// <summary>Zustand zurücksetzen.</summary>
    procedure Clear;
    /// <summary>Kennungen der Zeile ALine, zwischengespeichert.</summary>
    function MatchesOf(ALine: Integer): TArray<TAtlasIssueKeyMatch>;
    /// <summary>Kennungen der gezeichneten Zeile unterstreichen.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Kennung AHit an AX, AY im Editorfenster AWnd; False ohne.</summary>
    function HitAt(AWnd: HWND; AX, AY: Integer; out AHit: TAtlasCodeLinkHit): Boolean;
    /// <summary>Maus über dem Editor: Tooltip zur Kennung unter der Maus.</summary>
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    /// <summary>Nachrichten der Anwendung: Klicks auf Kennungen abfangen.</summary>
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    /// <summary>Befehl ACommand für die Kennung AHit ausführen.</summary>
    procedure Act(const AHit: TAtlasCodeLinkHit; ACommand: Integer);
    /// <summary>Menü zur Kennung AHit an APoint zeigen.</summary>
    procedure ShowMenu(const AHit: TAtlasCodeLinkHit; const APoint: TPoint);
    /// <summary>Eintrag des Menüs gewählt.</summary>
    procedure MenuClick(Sender: TObject);
  public
    /// <summary>AHooks: Tracker, Vorschau und Beginnen aus „Meine Issues“ (alle gesetzt).</summary>
    constructor Create(const AHooks: TAtlasCodeLinksHooks);
    destructor Destroy; override;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.MentionMarks,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.Vcl.Controls.Menus;

function CanStart(const AHooks: TAtlasCodeLinksHooks): Boolean;
begin
  Result := Assigned(AHooks.CanStart) and Assigned(AHooks.Start) and AHooks.CanStart();
end;

{ TAtlasIdeCodeLinks.TEvents }

function TAtlasIdeCodeLinks.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TAtlasIdeCodeLinks.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasIdeCodeLinks }

constructor TAtlasIdeCodeLinks.Create(const AHooks: TAtlasCodeLinksHooks);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FHooks := AHooks;
  FIndex := -1;
  Inc(FSerial);
  FSerialOf := FSerial;
  FInstance := Self;
  FMatches := TDictionary<Integer, TArray<TAtlasIssueKeyMatch>>.Create;
  FHits := TDictionary<Integer, TArray<TAtlasCodeLinkHit>>.Create;
  FHover := TAtlasCodeLinkHover.Create(AHooks.Lookups, AHooks.PreviewActive);
  FMenu := TPopupMenu.Create(nil);
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseMove := EditorMouseMove;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FAppEvents := TApplicationEvents.Create(nil);
  FAppEvents.OnMessage := AppMessage;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasIdeCodeLinks.Destroy;
var
  mServices: INTACodeEditorServices;
  mPainted: Boolean;
begin
  if FInstance = Self then
  begin
    FInstance := nil;
  end;
  FreeAndNil(FTimer);
  if FAppEvents <> nil then
  begin
    FAppEvents.OnMessage := nil;
    FreeAndNil(FAppEvents);
  end;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
    FEvents.OnEditorMouseMove := nil;
  end;
  FEventsRef := nil;
  mPainted := FHits.Count > 0;
  FreeAndNil(FMenu);
  FreeAndNil(FHover);
  Clear;
  FreeAndNil(FHits);
  FreeAndNil(FMatches);
  FMenuHit := Default(TAtlasCodeLinkHit);
  FHooks := Default(TAtlasCodeLinksHooks);
  if mPainted then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
  inherited Destroy;
end;

/// <summary>issues.codeLinks an?</summary>
function LinksOn: Boolean;
begin
  Result := TAtlasSettings.Current.IssuesCodeLinks;
end;

function TAtlasIdeCodeLinks.Mentions: IAtlasIssueMentions;
begin
  Result := nil;
  if Assigned(FHooks.Mentions) then
  begin
    Result := FHooks.Mentions();
  end;
end;

function TAtlasIdeCodeLinks.Active: Boolean;
begin
  Result := (FIndex >= 0) and Assigned(FHooks.Target) and (FHooks.Rules <> nil) and
    not TAtlasGuard.Disabled(TAtlasFeature.IssueLinks);
  Result := Result and TAtlasSettings.Current.Enabled and (LinksOn or (Mentions <> nil));
end;

function TAtlasIdeCodeLinks.Shown: Boolean;
begin
  Result := Active and FState.Pattern.Active and (FState.FileName <> '');
end;

procedure TAtlasIdeCodeLinks.Tick(Sender: TObject);
begin
  try
    Update;
    FHover.Check(Shown, FState.Target);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.IssueLinks, E);
  end;
end;

procedure TAtlasIdeCodeLinks.Clear;
begin
  FState := Default(TState);
  FState.Pattern := TAtlasIssueKeyPattern.Empty;
  if FMatches <> nil then
  begin
    FMatches.Clear;
  end;
  if FHits <> nil then
  begin
    FHits.Clear;
  end;
end;

/// <summary>Pascal-Ansicht vorn mit Tracker; nil, wenn es nichts zu zeigen gibt.</summary>
function ShownView(AOwner: TAtlasIdeCodeLinks; out ATarget: TAtlasTrackerTarget): IOTAEditView;
begin
  Result := nil;
  if AOwner.Active and AOwner.FHooks.Target(ATarget) then
  begin
    Result := TAtlasEditorBuffer.ActiveView;
  end;
  if (Result <> nil) and ((Result.Buffer = nil) or not AOwner.FHooks.Rules.IsPascal(Result.Buffer.FileName)) then
  begin
    Result := nil;
  end;
end;

/// <summary>Schlüssel des Stands AKey, ergänzt um den Schalter der Kennungen und den Stempel der Marken.</summary>
function StateKey(const AKey: string; ALinks: Boolean; const AMentions: IAtlasIssueMentions): string;
begin
  Result := AKey + '|' + BoolToStr(ALinks);
  if AMentions <> nil then
  begin
    Result := Result + '|' + IntToStr(AMentions.Stamp);
  end;
end;

procedure TAtlasIdeCodeLinks.Update;
var
  mMentions: IAtlasIssueMentions;
  mView: IOTAEditView;
  mSnapshot: TAtlasEditorSnapshot;
  mTarget: TAtlasTrackerTarget;
  mCommit, mKey: string;
begin
  mView := ShownView(Self, mTarget);
  if mView = nil then
  begin
    FHover.SetHit(Default(TAtlasCodeLinkHit), False);
    if FState.FileName <> '' then
    begin
      Clear;
      TAtlasIdeEditorRefresh.RepaintTop;
    end;
    Exit;
  end;
  mCommit := '';
  if Assigned(FHooks.CommitPattern) then
  begin
    mCommit := FHooks.CommitPattern();
  end;
  mMentions := Mentions;
  mKey := StateKey(FHooks.Rules.PatternKey(mTarget, mCommit), LinksOn, mMentions);
  mSnapshot := TAtlasEditorSnapshots.Get(mView);
  if FHooks.Rules.Unchanged(mSnapshot.Version, mSnapshot.FileName, mKey, FState.Version, FState.FileName,
    FState.PatternKey) then
  begin
    Exit;
  end;
  // Neuer Stand: nur die Zustände der Zeilen; Kennungen sucht erst das Zeichnen der sichtbaren Zeilen.
  FHover.SetHit(Default(TAtlasCodeLinkHit), False);
  FState.FileName := mSnapshot.FileName;
  FState.Version := mSnapshot.Version;
  FState.PatternKey := mKey;
  FState.Target := mTarget;
  FState.Pattern := FHooks.Rules.PatternFor(mTarget);
  FState.Commit := mCommit;
  FState.Lines := TTextLines.SplitLines(mSnapshot.Text);
  FState.States := FHooks.Rules.States(FState.Lines);
  FState.TabWidth := TAtlasEditorBuffer.TabWidth(mView.Buffer);
  FState.Links := LinksOn;
  FState.Mentions := mMentions;
  FMatches.Clear;
  FHits.Clear;
  TAtlasIdeEditorRefresh.RepaintTop;
end;

function TAtlasIdeCodeLinks.MatchesOf(ALine: Integer): TArray<TAtlasIssueKeyMatch>;
begin
  if FMatches.TryGetValue(ALine, Result) then
  begin
    Exit;
  end;
  Result := nil;
  if FState.Links then
  begin
    Result := FHooks.Rules.LineMatches(FState.Pattern, FState.Lines[ALine], FState.States[ALine], FState.Commit);
  end;
  FMatches.Add(ALine, Result);
end;

/// <summary>Zeile des Stands, die AContext zeichnet; -1, wenn sie nicht dem Stand entspricht (sonst kommt gleich
/// ein neuer Takt) oder nichts gezeigt wird.</summary>
function PaintedLine(AOwner: TAtlasIdeCodeLinks; const AContext: INTACodeEditorPaintContext): Integer;
var
  mLineState: INTACodeEditorLineState;
begin
  Result := -1;
  if not AOwner.Shown or not SameText(AContext.FileName, AOwner.FState.FileName) then
  begin
    Exit;
  end;
  mLineState := AContext.LineState;
  if mLineState <> nil then
  begin
    Result := AOwner.FHooks.Rules.PaintedLine(AContext.LogicalLineNum, mLineState.Text, AOwner.FState.Lines);
  end;
end;

/// <summary>Marken der offenen Issues hinter Zeile ALine zeichnen; Ergebnis: die gezeichneten Kennungen.</summary>
function PaintMentions(AOwner: TAtlasIdeCodeLinks; const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  ALine: Integer): TArray<TAtlasCodeLinkHit>;
var
  mKeys: TArray<string>;
begin
  Result := nil;
  // In einem mehrzeiligen Kommentar steht kein Kopf.
  if (AOwner.FState.Mentions = nil) or (AOwner.FState.States[ALine] <> TAtlasCodeLinkState.Code) then
  begin
    Exit;
  end;
  mKeys := AOwner.FState.Mentions.KeysAt(AOwner.FState.FileName, AOwner.FState.Lines[ALine]);
  if mKeys <> nil then
  begin
    Result := TAtlasMentionMarks.Paint(AOwner, ARect, AContext, AOwner.FState.Lines[ALine], mKeys);
  end;
end;

procedure TAtlasIdeCodeLinks.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mMatches: TArray<TAtlasIssueKeyMatch>;
  mHits: TArray<TAtlasCodeLinkHit>;
  mLine: Integer;
begin
  if BeforeEvent or (Stage <> plsEndPaint) or (Context = nil) or (FState.FileName = '') or
    TAtlasGuard.Disabled(TAtlasFeature.IssueLinks) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    if (Context.EditControl = nil) or (Context.EditView = nil) or (Context.EditorState = nil) then
    begin
      Exit;
    end;
    // Was diese Zeile des Editors vorher zeigte, gilt nicht mehr.
    FHits.Remove(Context.EditorLineNum);
    mLine := PaintedLine(Self, Context);
    if mLine < 0 then
    begin
      Exit;
    end;
    mHits := PaintMentions(Self, Rect, Context, mLine);
    mMatches := MatchesOf(mLine);
    if Length(mMatches) > 0 then
    begin
      mHits := mHits + TAtlasCodeLinkPainter.Paint(Rect, Context, FState.Lines[mLine], mMatches, FState.TabWidth);
    end;
    if mHits <> nil then
    begin
      FHits.AddOrSetValue(Context.EditorLineNum, mHits);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.IssueLinks, E);
  end;
end;

/// <summary>Erste gezeichnete Kennung in AWnd unter APoint.</summary>
function FindHit(AHits: TDictionary<Integer, TArray<TAtlasCodeLinkHit>>; AWnd: HWND; const APoint: TPoint;
  out AHit: TAtlasCodeLinkHit): Boolean;
var
  mHits: TArray<TAtlasCodeLinkHit>;
  mHit: TAtlasCodeLinkHit;
begin
  AHit := Default(TAtlasCodeLinkHit);
  for mHits in AHits.Values do
  begin
    for mHit in mHits do
    begin
      if (mHit.Wnd = AWnd) and PtInRect(mHit.Rect, APoint) then
      begin
        AHit := mHit;
        Exit(True);
      end;
    end;
  end;
  Result := False;
end;

function TAtlasIdeCodeLinks.HitAt(AWnd: HWND; AX, AY: Integer; out AHit: TAtlasCodeLinkHit): Boolean;
var
  mView: IOTAEditView;
begin
  AHit := Default(TAtlasCodeLinkHit);
  Result := False;
  if not Shown or (FHits.Count = 0) then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  // Nur, wenn die Kennung noch dort steht: gleiche Datei, nicht gescrollt.
  Result := FindHit(FHits, AWnd, Point(AX, AY), AHit) and SameText(AHit.FileName, mView.Buffer.FileName) and
    (AHit.TopRow = mView.TopRow);
  if not Result then
  begin
    AHit := Default(TAtlasCodeLinkHit);
  end;
end;

procedure TAtlasIdeCodeLinks.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  mHit: TAtlasCodeLinkHit;
begin
  try
    if (Editor = nil) or not Editor.HandleAllocated or not HitAt(Editor.Handle, X, Y, mHit) then
    begin
      // Über dem Tooltip selbst bleibt er offen (Check).
      if not FHover.Over(Mouse.CursorPos) then
      begin
        FHover.SetHit(Default(TAtlasCodeLinkHit), False);
      end;
      Exit;
    end;
    FHover.SetHit(mHit, True);
    FHover.SetScreen(TRect.Create(Editor.ClientToScreen(mHit.Rect.TopLeft),
      Editor.ClientToScreen(mHit.Rect.BottomRight)));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.IssueLinks, E);
  end;
end;

procedure TAtlasIdeCodeLinks.Act(const AHit: TAtlasCodeLinkHit; ACommand: Integer);
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := AHit.Match.IssueTarget(FState.Target);
  case ACommand of
    cAtlasCodeLinkShow:
      if Assigned(FHooks.Show) then
      begin
        FHooks.Show(mTarget, AHit.Match.IssueKey);
      end;
    cAtlasCodeLinkBrowse:
      if Assigned(FHooks.Browse) then
      begin
        FHooks.Browse(mTarget, AHit.Match.IssueKey);
      end;
    cAtlasCodeLinkCopy:
      Clipboard.AsText := AHit.Match.Key;
    cAtlasCodeLinkStart:
      if CanStart(FHooks) then
      begin
        FHooks.Start(mTarget, AHit.Match.IssueKey);
      end;
  end;
end;

/// <summary>Im Hauptthread nachgereicht: eigenes Menü zu AHit an AWhere.</summary>
procedure QueueMenu(const AHit: TAtlasCodeLinkHit; const AWhere: TPoint; ASerial: Integer);
var
  mHit: TAtlasCodeLinkHit;
  mWhere: TPoint;
begin
  mHit := AHit;
  mWhere := AWhere;
  TAtlasMainThread.ForceQueue(TAtlasFeature.IssueLinks,
    procedure
    begin
      if (TAtlasIdeCodeLinks.FInstance <> nil) and (TAtlasIdeCodeLinks.FInstance.FSerialOf = ASerial) then
      begin
        TAtlasGuard.Run(TAtlasFeature.IssueLinks,
          procedure
          begin
            TAtlasIdeCodeLinks.FInstance.ShowMenu(mHit, mWhere);
          end);
      end;
    end);
end;

/// <summary>Im Hauptthread nachgereicht: Befehl ACommand für AHit.</summary>
procedure QueueAct(const AHit: TAtlasCodeLinkHit; ACommand, ASerial: Integer);
var
  mHit: TAtlasCodeLinkHit;
begin
  mHit := AHit;
  TAtlasMainThread.ForceQueue(TAtlasFeature.IssueLinks,
    procedure
    begin
      if (TAtlasIdeCodeLinks.FInstance <> nil) and (TAtlasIdeCodeLinks.FInstance.FSerialOf = ASerial) then
      begin
        TAtlasGuard.Run(TAtlasFeature.IssueLinks,
          procedure
          begin
            TAtlasIdeCodeLinks.FInstance.Act(mHit, ACommand);
          end);
      end;
    end);
end;

/// <summary>Loslassen zum geschluckten Drücken: Ohne Drücken darf auch es nicht an den Editor; nach dem
/// Rechtsklick öffnet hier das eigene Menü.</summary>
procedure SwallowUp(AOwner: TAtlasIdeCodeLinks; const AMsg: TMsg; var AHandled: Boolean);
begin
  AOwner.FSwallowUp := 0;
  AHandled := True;
  if GetCapture = AMsg.hwnd then
  begin
    ReleaseCapture;
  end;
  if AMsg.message = WM_RBUTTONUP then
  begin
    QueueMenu(AOwner.FMenuHit, Mouse.CursorPos, AOwner.FSerialOf);
  end;
end;

/// <summary>Strg+Klick oder Rechtsklick ohne Umschalt (Umschalt+Rechtsklick: Kontextmenü der IDE)?</summary>
function IsLinkClick(AOwner: TAtlasIdeCodeLinks; const AMsg: TMsg): Boolean;
begin
  Result := (AOwner.FHooks.Rules <> nil) and AOwner.FHooks.Rules.Catches(AMsg.message = WM_LBUTTONDOWN,
    AMsg.message = WM_RBUTTONDOWN, (AMsg.wParam and MK_CONTROL) <> 0, (AMsg.wParam and MK_SHIFT) <> 0);
end;

/// <summary>Klick auf eine Kennung: Strg+Klick öffnet Vorschau bzw. Browser (Strg+Umschalt+Klick: Browser; die
/// IDE springt nicht), Rechtsklick merkt die Kennung für das Menü beim Loslassen.</summary>
procedure LinkClick(AOwner: TAtlasIdeCodeLinks; const AMsg: TMsg; var AHandled: Boolean);
var
  mHit: TAtlasCodeLinkHit;
begin
  if not AOwner.HitAt(AMsg.hwnd, SmallInt(LoWord(Cardinal(AMsg.lParam))),
    SmallInt(HiWord(Cardinal(AMsg.lParam))), mHit) then
  begin
    Exit;
  end;
  AHandled := True;
  AOwner.FHover.Hide;
  if AMsg.message = WM_RBUTTONDOWN then
  begin
    // Das eigene Menü ersetzt das Kontextmenü der IDE; es öffnet beim Loslassen.
    AOwner.FSwallowUp := WM_RBUTTONUP;
    AOwner.FMenuHit := mHit;
  end
  else
  begin
    AOwner.FSwallowUp := WM_LBUTTONUP;
    QueueAct(mHit, AOwner.FHooks.Rules.ClickCommand((AMsg.wParam and MK_SHIFT) <> 0), AOwner.FSerialOf);
  end;
end;

procedure TAtlasIdeCodeLinks.AppMessage(var Msg: TMsg; var Handled: Boolean);
begin
  try
    if (FSwallowUp <> 0) and (Msg.message = FSwallowUp) then
    begin
      SwallowUp(Self, Msg, Handled);
    end
    else if IsLinkClick(Self, Msg) then
    begin
      LinkClick(Self, Msg, Handled);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.IssueLinks, E);
  end;
end;

procedure TAtlasIdeCodeLinks.ShowMenu(const AHit: TAtlasCodeLinkHit; const APoint: TPoint);
begin
  FMenu.Items.Clear;
  FMenuHit := AHit;
  TAtlasMenus.Add(FMenu, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssueLinkMenuShow), cAtlasCodeLinkShow,
    MenuClick).Default := True;
  TAtlasMenus.Add(FMenu, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewBrowse), cAtlasCodeLinkBrowse,
    MenuClick);
  TAtlasMenus.Add(FMenu, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewCopyKey), cAtlasCodeLinkCopy,
    MenuClick);
  TAtlasMenus.Add(FMenu, '-', 0, nil);
  TAtlasMenus.Add(FMenu, TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewStart), cAtlasCodeLinkStart,
    MenuClick).Enabled := CanStart(FHooks);
  FMenu.Popup(APoint.X, APoint.Y);
end;

procedure TAtlasIdeCodeLinks.MenuClick(Sender: TObject);
var
  mCommand: Integer;
  mHit: TAtlasCodeLinkHit;
begin
  mCommand := TMenuItem(Sender).Tag;
  mHit := FMenuHit;
  TAtlasGuard.Run(TAtlasFeature.IssueLinks,
    procedure
    begin
      Act(mHit, mCommand);
    end);
end;

end.
