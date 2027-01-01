/// <summary>Änderungsmarken und Zeilenhistorie im Editor: Zeitgeber, Rinne, Randanzeige, Hover und Sprung zur
/// Änderung.</summary>
/// <remarks>
/// Änderungsmarken und Zeilenhistorie (#507) im Editor:
/// - Ein Zeitgeber (150 ms) beobachtet die Datei im oberen Editor. Liegt sie
///   in einer Arbeitskopie (IAtlasVcsService, #571; Git oder SVN), holt Atlas im
///   Hintergrund ihren Stand im Repository (FileAt, Git HEAD, SVN BASE) und
///   vergleicht ihn nach einer Tipp-Pause (QuietMs) ebenfalls im Hintergrund
///   zeilenweise mit dem Puffer (TAtlasLineChanges). Ein Commit (andere
///   ChangeMarker) lädt den Stand neu. Ohne Arbeitskopie, ohne git bzw. svn
///   oder bei einer nicht versionierten Datei bleibt alles still.
/// - Rinne (editor.gitGutter): am rechten Rand ein Balken je Zeile, grün
///   hinzugefügt, blau geändert, ein rotes Dreieck an der Zeile unter einer
///   Löschung (am Dateiende an der letzten Zeile). Farben aus dem Grund der
///   Rinne (TAtlasColors.ForBackground, passt zu hellem und dunklem Thema).
/// - Verglichen wird mit der gewählten Vergleichsbasis (#898, Vorgabe letzter
///   Stand der Arbeitskopie); sie steht im Titel des Fensters. Gibt es sie
///   nicht, meldet Atlas das einmal und nimmt die Arbeitskopie.
/// - Klick auf eine Marke klappt den Block im Editor auf (editor.gitInlineDiff,
///   #898, TAtlasInlineDiff), sonst zeigt er den alten Stand in einem kleinen
///   Fenster (TAtlasTitledTip). Beide haben „Zurücksetzen“, „Beiseitelegen“,
///   „Block stagen“ und „Nach Methoden vergleichen“ (TAtlasLineActions);
///   Strg+Z nimmt die ersten beiden im Puffer zurück.
/// - GoToChange springt reihum zur nächsten bzw. vorigen Änderung
///   (keys.nextChange, keys.previousChange).
/// - Zeilenhistorie (editor.gitBlame): blame der Datei auf der Platte im
///   Hintergrund, neu nach dem Speichern und nach einem Commit. Am Ende der
///   Cursorzeile gedimmt „Autor, vor 3 Tagen · Betreff“; ungespeicherte Zeilen
///   ordnet der Vergleich Platte → Puffer zu („Noch nicht gespeichert“).
///   Überfahren zeigt den Commit mit Revision, Autor, Datum und Betreff,
///   hinter einem Merge (#2588) den, der die Zeile geändert hat, samt
///   „Merge … übersprungen“.
///   Den Platz hinter dem Zeilenende teilt der Text mit Inlay-Hints,
///   Blockende-Beschriftungen und Fehlertext (TAtlasLineTail).
/// - Beide Elemente lassen sich je Datei in .atlas ausblenden (#628).
/// - Issues in der Zeilenhistorie (#1275) kommen über TAtlasBlameHooks aus der
///   Komposition (Atlas.IDE.Tracker.Issues.Hosting.BlameLinks; der Editor kennt den Tracker
///   nicht): Messages lädt im Hintergrund nach jedem blame die ganzen
///   Nachrichten, Suffix hängt die Kennungen an die Randanzeige, Describe und
///   Link ergänzen den Hover. BlameAt sagt, welcher Commit unter der Maus
///   steht (Strg+Klick und Rechtsklick fängt der Tracker ab). Beim Zeichnen
///   fragt niemand den Tracker.
/// Seit #1905 im Modul Versionsverwaltung: Der Teil des Moduls installiert die Marken und meldet sie über
/// TAtlasLineChangesAdapter (Atlas.IDE.VersionControl.Adapters.LineChanges) bei TAtlasLineChangeMarks
/// (Atlas.IDE.Base.Core.LineChanges) an; die Haken des Trackers liegen dort und kommen über BlameHooksChanged.
/// Gezeichnet wird weiter hier (Balken am Rand der Rinne, Dreieck, Text hinter dem Zeilenende): IAtlasGutterLayer
/// zeichnet nur Marken in der Rinne je Zeile.
/// Gesichert über TAtlasFeature.LineChanges. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Markers;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services;

type
  /// <summary>Änderungsmarken und Zeilenhistorie in der IDE: laufen nach der Einstellung, Befehle. Gehört der Shell.
  /// </summary>
  TAtlasIdeLineChanges = class
  private
    FState: TObject;
    FServices: TAtlasLineChangesServices;
    FHooks: TAtlasBlameHooks;
    /// <summary>Sollen die Marken laufen: Rinne oder Zeilenhistorie eingeschaltet, nicht von der Sicherung
    /// abgeschaltet?</summary>
    function Active: Boolean;
  public
    /// <summary>AServices: Entscheidungen und Dienste von Base (aus der Shell).</summary>
    constructor Create(const AServices: TAtlasLineChangesServices);
    /// <summary>Hält die Marken an; spätere Ergebnisse verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Nach dem Speichern der Optionen: beide aus gibt alles frei, sonst neu anlegen bzw. zurücksetzen und neu
    /// zeichnen.</summary>
    procedure ApplySettings;
    /// <summary>Andere Vergleichsbasis gewählt (#898): Marken neu laden.</summary>
    procedure BaseChanged;
    /// <summary>System der Datei im oberen Editor; None ohne Arbeitskopie oder ohne Marken.</summary>
    function VcsKind: TAtlasVcsKind;
    /// <summary>Thema der IDE gewechselt: oberen Editor neu zeichnen (Farben aus dem Grund der Rinne).</summary>
    procedure ThemeChanged;
    /// <summary>Führt AAction (zurücksetzen, beiseitelegen, stagen; #898) für den Block an der Cursorzeile aus; geht
    /// das nicht oder fehlt der Block, steht der Grund in der Meldungsansicht.</summary>
    procedure RunAtCursor(AAction: TAtlasLineAction);
    /// <summary>Klappt den Block an der Cursorzeile auf oder zu (#898); ohne Block eine Zeile in der
    /// Meldungsansicht.</summary>
    procedure InlineDiffAtCursor;
    /// <summary>Steht der Cursor des oberen Editors in einem Block, den es zum jetzigen Text gibt?</summary>
    function CursorOnChange: Boolean;
    /// <summary>Cursor auf die erste Zeile der nächsten (AForward) bzw. vorigen Änderung, reihum.</summary>
    procedure GoToChange(AForward: Boolean);
    /// <summary>Sind die Änderungsmarken eingeschaltet (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Ist der Inline-Diff eingeschaltet (editor.gitInlineDiff)?</summary>
    class function InlineDiffWanted: Boolean; static;
    /// <summary>Letzter Vergleich für AFileName (Übersichtsleiste #519); False ohne (aus, andere Datei, keine
    /// Arbeitskopie).</summary>
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
      out ALineCount: Integer): Boolean;
    /// <summary>Ergänzungen der Zeilenhistorie (#1275) setzen bzw. mit Default(TAtlasBlameHooks) entfernen; lädt
    /// blame neu.</summary>
    procedure SetBlameHooks(const AHooks: TAtlasBlameHooks);
    /// <summary>Commit der Randanzeige unter X, Y (Fensterkoordinaten von AWnd); False ohne, bei einer nicht
    /// gespeicherten oder nicht übernommenen Zeile und nach dem Scrollen.</summary>
    function BlameAt(AWnd: HWND; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    /// <summary>Hover der Zeilenhistorie neu aufbauen, falls er offen ist (Daten nachgeladen).</summary>
    procedure RefreshBlameTip;
    /// <summary>Hover der Zeilenhistorie schließen; der Hinweis zu einer Änderung bleibt.</summary>
    procedure HideBlameTip;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BlameTexts,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Elements,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlineDiff,
  Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Paint,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Settings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.WatchHost;

const
  cTickMs = 150;
  /// <summary>Abstand des Hinweises zur Markierung am Rand, in Pixeln.</summary>
  cTipGap = 4;

type
  TEvents = class(TNTACodeEditorNotifier)
  protected
    function AllowedEvents: TCodeEditorEvents; override;
    function AllowedGutterStages: TPaintGutterStages; override;
    function AllowedLineStages: TPaintLineStages; override;
  end;

  /// <summary>Gezeichnete Marken, die dem Neuzeichnen und dem Bildlauf der Editoren folgen.</summary>
  TPaintedRows = class(TAtlasLineMarkRows)
  public
    /// <summary>Editor zeichnet sich ganz neu: Die Marken dieses Fensters kommen dabei wieder.</summary>
    procedure EditorBeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
    /// <summary>Nach einem Bildlauf die verschobenen Zeilen neu zeichnen, damit ihre Marken wieder gelten.</summary>
    procedure EditorScrolled(const Editor: TWinControl; const Direction: TCodeEditorScrollDirection);
  end;

  /// <summary>Gezeichnete Randanzeige der Zeilenhistorie.</summary>
  TBlameMark = record
    Rect: TRect;
    TopRow: Integer;
    /// <summary>Eintrag von blame; -1 ohne.</summary>
    Entry: Integer;
    Unsaved: Boolean;
    Wnd: HWND;
    /// <summary>Zeile im Puffer, 0-basiert.</summary>
    Line: Integer;
  end;

  /// <summary>Überfahren der Zeilenhistorie.</summary>
  TBlameHover = record
    /// <summary>Die Maus steht auf der Historie.</summary>
    Active: Boolean;
    /// <summary>Beginn in ms (TThread.GetTickCount64).</summary>
    Since: UInt64;
    /// <summary>Fläche der Historie auf dem Bildschirm.</summary>
    Screen: TRect;
  end;

  /// <summary>Kleines Fenster mit dem alten Stand eines Blocks.</summary>
  TOldStateTip = record
    /// <summary>Block, für den es offen ist; -1 ohne.</summary>
    Change: Integer;
    /// <summary>Die Maus war schon darin.</summary>
    Entered: Boolean;
  end;

  TLineChangesState = class
  private
    /// <summary>Besitzer: seine Haken des Trackers gelten jeweils jetzt.</summary>
    FOwner: TAtlasIdeLineChanges;
    /// <summary>Dienste des Besitzers.</summary>
    FServices: TAtlasLineChangesServices;
    /// <summary>Gilt, solange die Marken laufen; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FTimer: TTimer;
    FTip: TAtlasTitledTip;
    /// <summary>Schreibt die Zeilenhistorie hinter das Zeilenende.</summary>
    FBlamePaint: TAtlasBlamePaint;
    FGutterOn: Boolean;
    FBlameOn: Boolean;
    /// <summary>Stand der beobachteten Datei.</summary>
    FData: IAtlasLineWatch;
    FActions: TAtlasLineActions;
    /// <summary>Aufgeklappter Block (#898).</summary>
    FInline: TAtlasInlineDiff;
    // Gezeichnete Marken je Bildschirmzeile und der Text der Historie.
    FRows: TPaintedRows;
    FBlame: TBlameMark;
    FHover: TBlameHover;
    FOldTip: TOldStateTip;
    /// <summary>Haken für den Stand der beobachteten Datei; die des Trackers leer, sobald die Marken enden.</summary>
    function WatchHooks: TAtlasLineWatchHooks;
    /// <summary>Anhang hinter der Zeit (" · ATL-97") zur Nachricht AMessage aus den Haken des Trackers; '' ohne.
    /// </summary>
    function BlameSuffix(AMessage: string): string;
    procedure Tick(Sender: TObject);
    procedure Reset;
    procedure CheckHover;
    /// <summary>Klappt den Block AChange auf bzw. zu; ohne Inline-Diff das kleine Fenster neben der Marke AScreen.
    /// </summary>
    procedure ShowChange(AChange: Integer; const AScreen: TRect);
    procedure ShowCommit;
    /// <summary>Links unter dem Commit ACommit: die des Trackers (er ergänzt auch AText), danach „Nach Methoden
    /// vergleichen“ (#2055). Setzt auch, was ein Klick tut.</summary>
    function CommitLinks(const ACommit: TAtlasBlameCommit; var AText: string): TArray<string>;
    procedure HideTip;
    /// <summary>Commit AEntry mit der ganzen Nachricht AMessage an Pufferzeile ALine für den Tracker.</summary>
    function CommitOf(const AEntry: TAtlasVcsBlameLine; const AMessage: string; ALine: Integer): TAtlasBlameCommit;
    procedure PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Balken und Dreieck der Zeile zeichnen; ARow bekommt die Fläche für den Klick.</summary>
    procedure PaintMarks(const ARect: TRect; const AContext: INTACodeEditorPaintContext; AMark: TAtlasLineMark;
      ADeleted: Integer; var ARow: TAtlasMarkRow);
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Zeigt die Zeile von AContext die Zeilenhistorie (Cursorzeile, aktueller Vergleich)?</summary>
    function BlameWanted(AStage: TPaintLineStage; ABeforeEvent: Boolean;
      const AContext: INTACodeEditorPaintContext): Boolean;
    /// <summary>Marke unter X, Y im Editor AWnd, die noch dort steht (gleiche Datei, nicht gescrollt).</summary>
    function MarkAt(AWnd: THandle; AX, AY: Integer; out ARow: TAtlasMarkRow): Boolean;
    /// <summary>Cursor auf die nächste (AForward) bzw. vorige Änderung ab der Zeile AFrom (0-basiert); ein offener
    /// Inline-Diff zieht mit.</summary>
    procedure GoFrom(AFrom: Integer; AForward: Boolean);
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  public
    /// <summary>Beginnt mit den Diensten AServices; AOwner lebt länger.</summary>
    constructor Create(AOwner: TAtlasIdeLineChanges; const AServices: TAtlasLineChangesServices);
    destructor Destroy; override;
    /// <summary>Cursor auf die nächste (AForward) bzw. vorige Änderung ab der Cursorzeile.</summary>
    procedure GoToChange(AForward: Boolean);
    /// <summary>Block an der Cursorzeile des oberen Editors; -1 ohne.</summary>
    function ChangeAtCursor: Integer;
  end;

{ TEvents }

function TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevBeginEndPaintEvents, cevPaintGutterEvents, cevPaintLineEvents, cevMouseEvents, cevWindowEvents];
end;

function TEvents.AllowedGutterStages: TPaintGutterStages;
begin
  // Nur die letzte Stufe: Die Marken liegen über dem, was die IDE gezeichnet hat.
  Result := [High(TPaintGutterStage)];
end;

function TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TPaintedRows }

procedure TPaintedRows.EditorBeginPaint(const Editor: TWinControl; const ForceFullRepaint: Boolean);
begin
  try
    if ForceFullRepaint and (Editor <> nil) and Editor.HandleAllocated then
    begin
      ClearEditor(Editor.Handle);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

procedure TPaintedRows.EditorScrolled(const Editor: TWinControl; const Direction: TCodeEditorScrollDirection);
begin
  try
    // Der Editor verschiebt beim Bildlauf die gemalten Zeilen und zeichnet nur die neuen (#1228).
    if (Editor <> nil) and Editor.HandleAllocated and Holds(Editor.Handle) then
    begin
      Editor.Invalidate;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

{ TLineChangesState }

constructor TLineChangesState.Create(AOwner: TAtlasIdeLineChanges; const AServices: TAtlasLineChangesServices);
var
  mServices: INTACodeEditorServices;
  mParts: TAtlasInlineDiffParts;
begin
  inherited Create;
  FOwner := AOwner;
  FServices := AServices;
  FAlive := TAtlasRequestAlive.Create;
  FIndex := -1;
  FOldTip.Change := -1;
  FBlame.Entry := -1;
  FData := FServices.NewWatch(WatchHooks);
  FActions := TAtlasLineActions.Create(FData, FServices);
  FRows := TPaintedRows.Create;
  mParts.Data := FData;
  mParts.Actions := FActions;
  mParts.Rows := FRows;
  mParts.Go :=
    procedure(AForward: Boolean)
    begin
      GoFrom(FInline.Line, AForward);
    end;
  mParts.ChooseBase := FServices.ChooseBase;
  FInline := TAtlasInlineDiff.Create(mParts);
  FBlamePaint := TAtlasBlamePaint.Create;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.LineChanges;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorBeginPaint := FRows.EditorBeginPaint;
  FEvents.OnEditorScrolled := FRows.EditorScrolled;
  FEvents.OnEditorPaintGutter := PaintGutter;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseMove := EditorMouseMove;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TLineChangesState.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  FAlive.Kill;
  FTimer.Free;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorBeginPaint := nil;
  FEvents.OnEditorScrolled := nil;
  FEvents.OnEditorPaintGutter := nil;
  FEvents.OnEditorPaintLine := nil;
  FEvents.OnEditorMouseMove := nil;
  FEvents.OnEditorMouseDown := nil;
  FEventsRef := nil;
  FTip.OnLink := nil;
  FTip.Free;
  FBlamePaint.Free;
  FInline.Free;
  FRows.Free;
  FActions.Free;
  // Ergebnisse, die noch unterwegs sind, verfallen.
  FData := nil;
  TAtlasLineChangesPaint.Invalidate;
  inherited Destroy;
end;

function TLineChangesState.WatchHooks: TAtlasLineWatchHooks;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := FAlive;
  Result := TAtlasLineWatchHost.Hooks(FServices.Message,
    function: TAtlasBlameHooks
    begin
      Result := Default(TAtlasBlameHooks);
      if mAlive.Alive then
      begin
        Result := FOwner.FHooks;
      end;
    end);
end;

function TLineChangesState.BlameSuffix(AMessage: string): string;
begin
  Result := '';
  if Assigned(FOwner.FHooks.Suffix) then
  begin
    Result := FOwner.FHooks.Suffix(AMessage);
  end;
end;

procedure TLineChangesState.Tick(Sender: TObject);
var
  mView: IOTAEditView;
  mText: TFunc<string>;
begin
  try
    FGutterOn := TAtlasLineChangesSettings.Shared.GitGutter;
    FBlameOn := TAtlasLineChangesSettings.Current.GitBlame;
    mView := TAtlasEditorBuffer.TopView;
    if (mView = nil) or (mView.Buffer = nil) or (mView.Buffer.FileName = '') then
    begin
      FInline.Follow;
      Exit;
    end;
    // Andere Datei vorn: neu beginnen.
    if not FData.IsOf(mView.Buffer.FileName) then
    begin
      Reset;
      FData.Start(mView.Buffer.FileName, TAtlasEditorBuffer.Text(mView.Buffer));
    end;
    mText :=
      function: string
      begin
        Result := TAtlasEditorBuffer.Text(mView.Buffer);
      end;
    // Der alte Stand im Fenster passt nicht mehr zum Puffer.
    if FData.Track(mText, FGutterOn, FBlameOn) and (FOldTip.Change >= 0) then
    begin
      HideTip;
    end;
    FInline.Follow;
    CheckHover;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

procedure TLineChangesState.Reset;
begin
  FData.Reset;
  FInline.Close;
  HideTip;
  FHover.Active := False;
  FBlame.Entry := -1;
  FRows.Clear;
end;

procedure TLineChangesState.CheckHover;
var
  mInside: Boolean;
begin
  if FTip.IsShown and (FOldTip.Change >= 0) then
  begin
    // Fenster „alter Stand“: zu, sobald die Maus es nach dem Betreten wieder verlässt.
    case FServices.Plan.ChangeTipStep(PtInRect(FTip.BoundsRect, Mouse.CursorPos), FOldTip.Entered) of
      TAtlasChangeTipStep.Entered:
        FOldTip.Entered := True;
      TAtlasChangeTipStep.Close:
        HideTip;
    end;
    Exit;
  end;
  if not FHover.Active then
  begin
    Exit;
  end;
  mInside := PtInRect(FHover.Screen, Mouse.CursorPos) or
    (FTip.IsShown and PtInRect(FTip.BoundsRect, Mouse.CursorPos));
  case FServices.Plan.BlameHoverStep(mInside, FTip.IsShown, FHover.Since, TThread.GetTickCount64) of
    TAtlasBlameHoverStep.Close:
      begin
        FHover.Active := False;
        HideTip;
      end;
    TAtlasBlameHoverStep.Show:
      ShowCommit;
  end;
end;

procedure TLineChangesState.ShowChange(AChange: Integer; const AScreen: TRect);
var
  mTurn: IAtlasLineTurn;
  mActions: TAtlasLineActionList;
begin
  if TAtlasIdeLineChanges.InlineDiffWanted then
  begin
    FInline.Toggle(AChange);
    Exit;
  end;
  mTurn := FData.Turn;
  mActions := FActions.Available(AChange);
  FTip.OnLink :=
    procedure(AIndex: Integer)
    begin
      if mTurn.Valid then
      begin
        HideTip;
        FActions.Run(mActions[AIndex], AChange);
      end;
    end;
  FOldTip.Change := AChange;
  FOldTip.Entered := False;
  TAtlasIdeStyle.Apply(FTip, AScreen);
  FTip.ShowNote(FData.OldTitle,
    TAtlasLineChangesPaint.OldText(FData.Changes[AChange]), TAtlasLineActions.Captions(mActions),
    Point(AScreen.Right + cTipGap, AScreen.Top));
end;

procedure TLineChangesState.ShowCommit;
var
  mAlive: IAtlasRequestAlive;
  mHover: TAtlasLineHover;
  mText: string;
  mLinks: TArray<string>;
begin
  mAlive := FAlive;
  FHover.Active := FServices.Plan.CommitShown(FBlame.Unsaved, FData.Blame.HasEntry(FBlame.Entry),
    FData.Blame.HasEntry(FBlame.Entry) and FData.Blame.Entry(FBlame.Entry).Uncommitted);
  if not FHover.Active then
  begin
    Exit;
  end;
  mHover := TAtlasLineBlameTexts.Hover(FData, FBlame.Entry, FBlame.Line,
    procedure
    begin
      // Der Commit hinter einem Merge kommt später; inzwischen können die Marken aus sein.
      if mAlive.Alive then
      begin
        FOwner.RefreshBlameTip;
      end;
    end);
  mText := mHover.Text;
  FOldTip.Change := -1;
  mLinks := CommitLinks(CommitOf(mHover.Entry, mHover.Message, FBlame.Line), mText);
  TAtlasIdeStyle.Apply(FTip, FHover.Screen);
  FTip.ShowNote(mHover.Title, TrimRight(mText), mLinks, Point(FHover.Screen.Left, FHover.Screen.Bottom + 2));
end;

function TLineChangesState.CommitLinks(const ACommit: TAtlasBlameCommit; var AText: string): TArray<string>;
var
  mCommit: TAtlasBlameCommit;
  mLink: TAtlasBlameLinkHook;
  mCompare: TProc<TAtlasBlameCommit>;
  mTurn: IAtlasLineTurn;
  mTracker: Integer;
begin
  Result := nil;
  // Issues zur Nachricht (#1275): Zeilen mit Titel und Zustand, Links zu Vorschau und „Issues zu dieser Methode“.
  if Assigned(FOwner.FHooks.Describe) and
    not FOwner.FHooks.Describe(ACommit, AText, Result) then
  begin
    Result := nil;
  end;
  mTracker := Length(Result);
  if FServices.UnitCompare.Offers(ACommit.FileName) then
  begin
    Result := Result + TAtlasLineActions.Captions(TAtlasLineActionList.Create(TAtlasLineAction.CompareUnit));
  end;
  mCommit := ACommit;
  mLink := FOwner.FHooks.Link;
  mCompare := FServices.UnitCompare.Commit;
  mTurn := FData.Turn;
  FTip.OnLink :=
    procedure(AIndex: Integer)
    begin
      if not mTurn.Valid then
      begin
        Exit;
      end;
      FHover.Active := False;
      HideTip;
      if AIndex >= mTracker then
      begin
        mCompare(mCommit);
      end
      else if Assigned(mLink) then
      begin
        mLink(mCommit, AIndex);
      end;
    end;
end;

procedure TLineChangesState.HideTip;
begin
  FOldTip.Change := -1;
  FOldTip.Entered := False;
  if (FTip <> nil) and FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
end;

function TLineChangesState.CommitOf(const AEntry: TAtlasVcsBlameLine; const AMessage: string;
  ALine: Integer): TAtlasBlameCommit;
begin
  Result := Default(TAtlasBlameCommit);
  Result.FileName := FData.FileName;
  Result.Kind := FData.VcsKind;
  Result.Revision := AEntry.Revision;
  Result.Author := AEntry.Author;
  Result.Date := AEntry.Date;
  Result.Message := AMessage;
  Result.Line := ALine;
  Result.RepositoryPath := AEntry.RepositoryPath;
end;

/// <summary>Fenster des Editors, der AContext zeichnet; 0 ohne.</summary>
function EditorWnd(const AContext: INTACodeEditorPaintContext): THandle;
begin
  Result := 0;
  if AContext.EditControl <> nil then
  begin
    Result := AContext.EditControl.Handle;
  end;
end;

/// <summary>Marke der Änderung AChange in der Rinnenzeile ARect von AContext.</summary>
function RowOf(const AContext: INTACodeEditorPaintContext; const ARect: TRect; AChange: Integer): TAtlasMarkRow;
begin
  Result := Default(TAtlasMarkRow);
  Result.FileName := AContext.FileName;
  Result.Line := AContext.LogicalLineNum - 1;
  Result.Change := AChange;
  Result.Rect := ARect;
  Result.TopRow := AContext.EditView.TopRow;
  if AContext.LineState <> nil then
  begin
    Result.Code := AContext.LineState.CodeRect;
  end;
  if AContext.EditorState <> nil then
  begin
    Result.TextLeft := AContext.EditorState.GetCharacterPosPx(1, AContext.EditorLineNum).Left;
  end;
  Result.Wnd := EditorWnd(AContext);
end;

procedure TLineChangesState.PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine, mIndex, mDeleted: Integer;
  mMark: TAtlasLineMark;
  mRow: TAtlasMarkRow;
begin
  if BeforeEvent or (Stage <> High(TPaintGutterStage)) or (Context = nil) or (Context.EditView = nil) then
  begin
    Exit;
  end;
  if not FGutterOn or (FData.Changes = nil) or TAtlasGuard.Disabled(TAtlasFeature.LineChanges) or
    not FData.IsOf(Context.FileName) then
  begin
    Exit;
  end;
  try
    mLine := Context.LogicalLineNum - 1;
    mMark := TAtlasLineChanges.MarkAt(FData.Changes, mLine, mIndex);
    mDeleted := TAtlasLineChanges.DeletedAt(FData.Changes, mLine, Length(FData.Lines));
    if (mMark = TAtlasLineMark.None) and (mDeleted < 0) then
    begin
      FRows.Remove(EditorWnd(Context), Context.EditorLineNum);
      Exit;
    end;
    if mMark = TAtlasLineMark.None then
    begin
      mIndex := mDeleted;
    end;
    mRow := RowOf(Context, Rect, mIndex);
    // In .atlas für diese Datei ausgeblendet (#628): Der Inline-Diff am Cursor braucht trotzdem die Lage.
    mRow.Hidden := TAtlasLineElements.GutterHidden(FServices.Elements, Context.FileName);
    if not mRow.Hidden then
    begin
      PaintMarks(Rect, Context, mMark, mDeleted, mRow);
    end;
    FRows.Put(Context.EditorLineNum, mRow);
    FInline.RowPainted(mRow);
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

procedure TLineChangesState.PaintMarks(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  AMark: TAtlasLineMark; ADeleted: Integer; var ARow: TAtlasMarkRow);
var
  mMarks: TAtlasLineMarkPaint;
  mBar: TRect;
  mLineText: string;
begin
  mMarks.Mark := AMark;
  mMarks.Staged := FData.Compared.InIndex(ARow.Change);
  mMarks.Deleted := ADeleted >= 0;
  mMarks.AtEnd := (ADeleted >= 0) and (FData.Changes[ADeleted].Line >= Length(FData.Lines));
  mMarks.BarWidth := FServices.Plan.BarWidth(ARect.Height);
  mMarks.DeletedSize := FServices.Plan.DeletedSize(ARect.Height);
  mBar := TAtlasLineChangesPaint.PaintMarks(AContext.Canvas.Handle, ARect,
    TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Left + 1, ARect.Top + 1), mMarks);
  // Etwas breiter als gezeichnet, damit der Klick leicht trifft.
  ARow.Rect := TRect.Create(mBar.Left - 2, ARect.Top, mBar.Right + 2, ARect.Bottom);
  mLineText := '';
  if AContext.LineState <> nil then
  begin
    mLineText := AContext.LineState.Text;
  end;
  TAtlasLineElements.Painted(FServices.Elements,
    TAtlasLineElements.Gutter(AContext.FileName, ARow.Line, mLineText), ARow.Rect, ARow.TopRow, ARect.Height);
end;

procedure TLineChangesState.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLineText, mCaption: string;
  mEntry: Integer;
  mUnsaved: Boolean;
begin
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    // Unter dem Text der Historie, damit er lesbar bleibt.
    FInline.PaintLine(Rect, Stage, BeforeEvent, Context);
    if not BlameWanted(Stage, BeforeEvent, Context) or (Context.LineState = nil) or
      TAtlasLineElements.BlameHidden(FServices.Elements, Context.FileName) then
    begin
      Exit;
    end;
    mLineText := Context.LineState.Text;
    mCaption := TAtlasLineBlameTexts.Caption(FData, Context.LogicalLineNum - 1, BlameSuffix, mEntry, mUnsaved);
    if mCaption = '' then
    begin
      Exit;
    end;
    FBlame.Rect := FBlamePaint.Paint(Rect, Context, mCaption, mLineText);
    FBlame.TopRow := Context.EditView.TopRow;
    FBlame.Entry := mEntry;
    FBlame.Unsaved := mUnsaved;
    FBlame.Line := Context.LogicalLineNum - 1;
    FBlame.Wnd := EditorWnd(Context);
    TAtlasLineElements.Painted(FServices.Elements,
      TAtlasLineElements.Blame(Context.FileName, FBlame.Line, mLineText), FBlame.Rect, FBlame.TopRow, Rect.Height);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

function TLineChangesState.BlameWanted(AStage: TPaintLineStage; ABeforeEvent: Boolean;
  const AContext: INTACodeEditorPaintContext): Boolean;
begin
  // Nur die Cursorzeile, nur zum aktuellen Vergleich.
  Result := not ABeforeEvent and (AStage = plsEndPaint) and (AContext <> nil) and (AContext.EditView <> nil) and
    FServices.Plan.BlameOnLine(FBlameOn and not TAtlasGuard.Disabled(TAtlasFeature.LineChanges), FData.Blame.Ok,
    FData.IsOf(AContext.FileName), FData.Fresh, AContext.EditView.CursorPos.Line,
    AContext.LogicalLineNum);
end;

function TLineChangesState.MarkAt(AWnd: THandle; AX, AY: Integer; out ARow: TAtlasMarkRow): Boolean;
var
  mView: IOTAEditView;
begin
  ARow := Default(TAtlasMarkRow);
  Result := False;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  // Nur, wenn die Marke noch dort steht: gleiche Datei, nicht gescrollt.
  Result := FRows.At(AWnd, AX, AY, mView.TopRow, ARow) and FServices.Plan.MarkStillThere(ARow.FileName,
    mView.Buffer.FileName, ARow.TopRow, mView.TopRow, ARow.Change, High(FData.Changes));
end;

procedure TLineChangesState.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  mView: IOTAEditView;
  mInside: Boolean;
begin
  try
    mView := TAtlasEditorBuffer.TopView;
    mInside := FBlameOn and (FBlame.Entry >= 0) and not FBlame.Rect.IsEmpty and PtInRect(FBlame.Rect, Point(X, Y)) and
      (mView <> nil) and (mView.TopRow = FBlame.TopRow);
    if not mInside then
    begin
      if FHover.Active then
      begin
        FHover.Active := False;
        if FOldTip.Change < 0 then
        begin
          HideTip;
        end;
      end;
      Exit;
    end;
    if FHover.Active then
    begin
      Exit;
    end;
    FHover.Active := True;
    FHover.Since := TThread.GetTickCount64;
    FHover.Screen := TRect.Create(Editor.ClientToScreen(FBlame.Rect.TopLeft),
      Editor.ClientToScreen(FBlame.Rect.BottomRight));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

procedure TLineChangesState.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mRow: TAtlasMarkRow;
  mScreen: TRect;
  mTurn: IAtlasLineTurn;
  mAlive: IAtlasRequestAlive;
  mChange: Integer;
begin
  try
    HideTip;
    FHover.Active := False;
    if not FServices.Plan.OpensChange(Button = mbLeft, Shift * [ssShift, ssCtrl, ssAlt] <> [], FGutterOn,
      FData.Fresh) or not MarkAt(Editor.Handle, X, Y, mRow) then
    begin
      Exit;
    end;
    mScreen := TRect.Create(Editor.ClientToScreen(mRow.Rect.TopLeft), Editor.ClientToScreen(mRow.Rect.BottomRight));
    mTurn := FData.Turn;
    mAlive := FAlive;
    mChange := mRow.Change;
    // Erst nach dem Mausereignis: Der Editor setzt sonst danach den Cursor und schließt das Fenster.
    TAtlasMainThread.ForceQueue(TAtlasFeature.LineChanges,
      procedure
      begin
        if mAlive.Alive and mTurn.Valid and FData.Fresh and (mChange <= High(FData.Changes)) then
        begin
          ShowChange(mChange, mScreen);
        end;
      end);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.LineChanges, E);
  end;
end;

procedure TLineChangesState.GoToChange(AForward: Boolean);
var
  mView: IOTAEditView;
begin
  mView := TAtlasEditorBuffer.TopView;
  if mView <> nil then
  begin
    GoFrom(mView.CursorPos.Line - 1, AForward);
  end;
end;

procedure TLineChangesState.GoFrom(AFrom: Integer; AForward: Boolean);
var
  mView: IOTAEditView;
  mTarget: Integer;
begin
  mView := TAtlasEditorBuffer.TopView;
  if not FGutterOn or (mView = nil) or (mView.Buffer = nil) or
    not FData.IsOf(mView.Buffer.FileName) or
    not FData.Fresh then
  begin
    Exit;
  end;
  if TAtlasLineChanges.Next(FData.Changes, AFrom, Length(FData.Lines), AForward, mTarget) then
  begin
    TAtlasLineChangesPaint.GoToLine(FData.FileName, mTarget, Length(FData.Lines));
    if FInline.IsOpen then
    begin
      FInline.Open(FActions.ChangeAt(mTarget));
    end;
  end;
end;

function TLineChangesState.ChangeAtCursor: Integer;
var
  mView: IOTAEditView;
begin
  Result := -1;
  mView := TAtlasEditorBuffer.TopView;
  if FGutterOn and (mView <> nil) and (mView.Buffer <> nil) and
    FData.IsOf(mView.Buffer.FileName) then
  begin
    Result := FActions.ChangeAt(mView.CursorPos.Line - 1);
  end;
end;

{ TAtlasIdeLineChanges }

constructor TAtlasIdeLineChanges.Create(const AServices: TAtlasLineChangesServices);
begin
  inherited Create;
  FServices := AServices;
  if Active then
  begin
    FState := TLineChangesState.Create(Self, FServices);
  end;
end;

destructor TAtlasIdeLineChanges.Destroy;
begin
  FState.Free;
  inherited Destroy;
end;

function TAtlasIdeLineChanges.Active: Boolean;
begin
  Result := FServices.Plan.Active(TAtlasLineChangesSettings.Shared.GitGutter,
    TAtlasLineChangesSettings.Current.GitBlame, TAtlasGuard.Disabled(TAtlasFeature.LineChanges));
end;

procedure TAtlasIdeLineChanges.ApplySettings;
begin
  // Beide aus: kein Zeitgeber, kein Prozess, nichts gezeichnet.
  if not Active then
  begin
    FreeAndNil(FState);
    Exit;
  end;
  if FState = nil then
  begin
    FState := TLineChangesState.Create(Self, FServices);
  end
  else
  begin
    TLineChangesState(FState).Reset;
    TAtlasLineChangesPaint.Invalidate;
  end;
end;

procedure TAtlasIdeLineChanges.BaseChanged;
begin
  if FState <> nil then
  begin
    TLineChangesState(FState).FData.ForgetMissingBase;
  end;
  ApplySettings;
end;

function TAtlasIdeLineChanges.VcsKind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.None;
  if FState <> nil then
  begin
    Result := TLineChangesState(FState).FData.VcsKind;
  end;
end;

procedure TAtlasIdeLineChanges.ThemeChanged;
begin
  // Die Farben kommen beim Zeichnen aus dem Grund der Rinne; das Fenster des Inline-Diffs behielte die alten.
  if FState <> nil then
  begin
    TLineChangesState(FState).FInline.Close;
    TAtlasLineChangesPaint.Invalidate;
  end;
end;

procedure TAtlasIdeLineChanges.GoToChange(AForward: Boolean);
begin
  if FState <> nil then
  begin
    TLineChangesState(FState).GoToChange(AForward);
  end;
end;

function TAtlasIdeLineChanges.CursorOnChange: Boolean;
begin
  Result := (FState <> nil) and (TLineChangesState(FState).ChangeAtCursor >= 0);
end;

procedure TAtlasIdeLineChanges.RunAtCursor(AAction: TAtlasLineAction);
var
  mState: TLineChangesState;
begin
  mState := TLineChangesState(FState);
  if mState <> nil then
  begin
    mState.HideTip;
    mState.FInline.Close;
    mState.FActions.Run(AAction, mState.ChangeAtCursor);
  end;
end;

procedure TAtlasIdeLineChanges.InlineDiffAtCursor;
var
  mState: TLineChangesState;
  mChange: Integer;
begin
  mState := TLineChangesState(FState);
  if mState = nil then
  begin
    Exit;
  end;
  mChange := mState.ChangeAtCursor;
  if mState.FActions.Check(mChange) then
  begin
    mState.HideTip;
    mState.FInline.Toggle(mChange);
  end;
end;

class function TAtlasIdeLineChanges.Enabled: Boolean;
begin
  Result := TAtlasLineChangesSettings.Shared.GitGutter;
end;

class function TAtlasIdeLineChanges.InlineDiffWanted: Boolean;
begin
  Result := TAtlasLineChangesSettings.Current.GitInlineDiff;
end;

function TAtlasIdeLineChanges.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
var
  mState: TLineChangesState;
begin
  AChanges := nil;
  ALineCount := 0;
  mState := TLineChangesState(FState);
  Result := (mState <> nil) and mState.FGutterOn and mState.FData.HeadOk and (Length(mState.FData.Lines) > 0) and
    mState.FData.IsOf(AFileName);
  if Result then
  begin
    AChanges := mState.FData.Changes;
    ALineCount := Length(mState.FData.Lines);
  end;
end;

procedure TAtlasIdeLineChanges.SetBlameHooks(const AHooks: TAtlasBlameHooks);
begin
  FHooks := AHooks;
  // Randanzeige und Nachrichten passen zu den neuen Haken erst nach einem neuen blame.
  if FState <> nil then
  begin
    TLineChangesState(FState).Reset;
    TAtlasLineChangesPaint.Invalidate;
  end;
end;

function TAtlasIdeLineChanges.BlameAt(AWnd: HWND; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
var
  mState: TLineChangesState;
  mView: IOTAEditView;
  mHover: TAtlasLineHover;
begin
  ACommit := Default(TAtlasBlameCommit);
  mState := TLineChangesState(FState);
  Result := (mState <> nil) and mState.FBlameOn and mState.FData.Blame.Ok and
    mState.FData.Blame.HasEntry(mState.FBlame.Entry) and not mState.FBlame.Unsaved and (AWnd <> 0) and
    (mState.FBlame.Wnd = AWnd) and not mState.FBlame.Rect.IsEmpty and PtInRect(mState.FBlame.Rect, Point(AX, AY));
  if not Result then
  begin
    Exit;
  end;
  // Nur, solange die Anzeige dort steht: gleiche Datei, nicht gescrollt, übernommene Zeile.
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and
    mState.FData.IsOf(mView.Buffer.FileName) and
    (mView.TopRow = mState.FBlame.TopRow) and not mState.FData.Blame.Entry(mState.FBlame.Entry).Uncommitted;
  if Result then
  begin
    // Wie im Hover: hinter einem Merge der Commit, der die Zeile geändert hat.
    mHover := TAtlasLineBlameTexts.Hover(mState.FData, mState.FBlame.Entry, mState.FBlame.Line, nil);
    ACommit := mState.CommitOf(mHover.Entry, mHover.Message, mState.FBlame.Line);
  end;
end;

procedure TAtlasIdeLineChanges.RefreshBlameTip;
var
  mState: TLineChangesState;
begin
  mState := TLineChangesState(FState);
  if (mState <> nil) and mState.FHover.Active and mState.FTip.IsShown and (mState.FOldTip.Change < 0) then
  begin
    mState.ShowCommit;
  end;
end;

procedure TAtlasIdeLineChanges.HideBlameTip;
var
  mState: TLineChangesState;
begin
  mState := TLineChangesState(FState);
  if (mState <> nil) and (mState.FOldTip.Change < 0) then
  begin
    mState.FHover.Active := False;
    mState.HideTip;
  end;
end;

end.
