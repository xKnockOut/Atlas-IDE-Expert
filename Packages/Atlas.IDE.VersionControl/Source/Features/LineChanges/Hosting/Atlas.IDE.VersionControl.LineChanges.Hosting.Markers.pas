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
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services;

type
  TAtlasIdeLineChanges = class
  private class var
    FState: TObject;
    FServices: TAtlasLineChangesServices;
    FHooks: TAtlasBlameHooks;
  public
    /// <summary>AServices: Entscheidungen und Dienste von Base (aus der Shell).</summary>
    class procedure Install(const AServices: TAtlasLineChangesServices); static;
    /// <summary>Gibt den Zustand frei und vergisst Dienste und Haken des Trackers (Entladen des Moduls).</summary>
    class procedure Uninstall; static;
    /// <summary>Nach dem Speichern der Optionen: beide aus gibt alles frei, sonst neu anlegen bzw. zurücksetzen und neu
    /// zeichnen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Andere Vergleichsbasis gewählt (#898): Marken neu laden.</summary>
    class procedure BaseChanged; static;
    /// <summary>System der Datei im oberen Editor; None ohne Arbeitskopie oder ohne Marken.</summary>
    class function VcsKind: TAtlasVcsKind; static;
    /// <summary>Thema der IDE gewechselt: oberen Editor neu zeichnen (Farben aus dem Grund der Rinne).</summary>
    class procedure ThemeChanged; static;
    /// <summary>Legt den Block an der Cursorzeile beiseite (#898); ohne Block eine Zeile in der Meldungsansicht.
    /// </summary>
    class procedure ShelveAtCursor; static;
    /// <summary>Setzt den Block an der Cursorzeile zurück (#898); ohne Block eine Zeile in der Meldungsansicht.
    /// </summary>
    class procedure RevertAtCursor; static;
    /// <summary>Nimmt den Block an der Cursorzeile in den Staging-Bereich auf (#898); geht das nicht, steht der Grund
    /// in der Meldungsansicht.</summary>
    class procedure StageAtCursor; static;
    /// <summary>Klappt den Block an der Cursorzeile auf oder zu (#898); ohne Block eine Zeile in der
    /// Meldungsansicht.</summary>
    class procedure InlineDiffAtCursor; static;
    /// <summary>Steht der Cursor des oberen Editors in einem Block, den es zum jetzigen Text gibt?</summary>
    class function CursorOnChange: Boolean; static;
    /// <summary>Cursor auf die erste Zeile der nächsten (AForward) bzw. vorigen Änderung, reihum.</summary>
    class procedure GoToChange(AForward: Boolean); static;
    /// <summary>Sind die Änderungsmarken eingeschaltet (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Ist der Inline-Diff eingeschaltet (editor.gitInlineDiff)?</summary>
    class function InlineDiffWanted: Boolean; static;
    /// <summary>Letzter Vergleich für AFileName (Übersichtsleiste #519); False ohne (aus, andere Datei, keine
    /// Arbeitskopie).</summary>
    class function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
      out ALineCount: Integer): Boolean; static;
    /// <summary>Ergänzungen der Zeilenhistorie (#1275) setzen bzw. mit Default(TAtlasBlameHooks) entfernen; lädt
    /// blame neu.</summary>
    class procedure SetBlameHooks(const AHooks: TAtlasBlameHooks); static;
    /// <summary>Commit der Randanzeige unter X, Y (Fensterkoordinaten von AWnd); False ohne, bei einer nicht
    /// gespeicherten oder nicht übernommenen Zeile und nach dem Scrollen.</summary>
    class function BlameAt(AWnd: HWND; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean; static;
    /// <summary>Hover der Zeilenhistorie neu aufbauen, falls er offen ist (Daten nachgeladen).</summary>
    class procedure RefreshBlameTip; static;
    /// <summary>Hover der Zeilenhistorie schließen; der Hinweis zu einer Änderung bleibt.</summary>
    class procedure HideBlameTip; static;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BlameTexts,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.InlineDiff,
  Atlas.IDE.VersionControl.LineChanges.Hosting.MarkRows,
  Atlas.ToolsApi.Editor.Refresh,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.Plugin.Editor.Hide,
  Atlas.Plugin.EditorLines.Tail,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Paint,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Settings,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts,
  Atlas.Vcl.Theme.EditorFont;

const
  cTickMs = 150;
  /// <summary>Abstand des Hinweises zum alten Text hinter dem Zeilenende, in Spalten.</summary>
  cTipColumnGap = 3;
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

  TLineChangesState = class
  private
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FTimer: TTimer;
    FTip: TAtlasTitledTip;
    FFont: TAtlasEditorFont;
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
    // Überfahren der Historie.
    FHovering: Boolean;
    FHoverSince: UInt64;
    FHoverScreen: TRect;
    // Fenster „alter Stand“: offen für diesen Block.
    FTipChange: Integer;
    FTipEntered: Boolean;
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
    /// <summary>ACaption hinter das Zeilenende schreiben; liefert die belegte Fläche.</summary>
    function PaintBlame(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
      const ACaption, ALineText: string): TRect;
    /// <summary>Marke unter X, Y im Editor AWnd, die noch dort steht (gleiche Datei, nicht gescrollt).</summary>
    function MarkAt(AWnd: THandle; AX, AY: Integer; out ARow: TAtlasMarkRow): Boolean;
    /// <summary>Cursor auf die nächste (AForward) bzw. vorige Änderung ab der Zeile AFrom (0-basiert); ein offener
    /// Inline-Diff zieht mit.</summary>
    procedure GoFrom(AFrom: Integer; AForward: Boolean);
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>Cursor auf die nächste (AForward) bzw. vorige Änderung ab der Cursorzeile.</summary>
    procedure GoToChange(AForward: Boolean);
    /// <summary>Block an der Cursorzeile des oberen Editors; -1 ohne.</summary>
    function ChangeAtCursor: Integer;
  end;

/// <summary>Entscheidungen aus der Shell; nil, solange das Feature nicht läuft.</summary>
function Plan: IAtlasLineChangesPlan;
begin
  Result := TAtlasIdeLineChanges.FServices.Plan;
end;

/// <summary>Element in der ganzen Datei per .atlas ausgeblendet (#628)?</summary>
function ElementHidden(AElement: TAtlasDrawnElement; const AFileName: string): Boolean;
var
  mElements: IAtlasEditorElements;
begin
  mElements := TAtlasIdeLineChanges.FServices.Elements;
  Result := (mElements <> nil) and mElements.FileHidden(AElement, AFileName);
end;

/// <summary>Gezeichnetes Element an Base melden (Ausblenden per Rechtsklick, #628).</summary>
procedure ElementPainted(const ATarget: TAtlasHideTarget; const ARect: TRect; ATopRow, ALineHeight: Integer);
var
  mElements: IAtlasEditorElements;
begin
  mElements := TAtlasIdeLineChanges.FServices.Elements;
  if mElements <> nil then
  begin
    mElements.Painted(ATarget, ARect, ATopRow, ALineHeight);
  end;
end;

function Active: Boolean;
begin
  Result := (Plan <> nil) and Plan.Active(TAtlasLineChangesSettings.Shared.GitGutter,
    TAtlasLineChangesSettings.Current.GitBlame, TAtlasGuard.Disabled(TAtlasFeature.LineChanges));
end;

function Current: TLineChangesState;
begin
  Result := TLineChangesState(TAtlasIdeLineChanges.FState);
end;

/// <summary>Datei und Text im oberen Editor; False ohne.</summary>
function TopText(out AFileName, AText: string): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  AText := '';
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if Result then
  begin
    AFileName := mView.Buffer.FileName;
    AText := TAtlasEditorBuffer.Text(mView.Buffer);
  end;
end;

/// <summary>Anhang hinter der Zeit (" · ATL-97") zur Nachricht AMessage aus den Haken des Trackers; '' ohne.</summary>
function BlameSuffix(AMessage: string): string;
begin
  Result := '';
  if Assigned(TAtlasIdeLineChanges.FHooks.Suffix) then
  begin
    Result := TAtlasIdeLineChanges.FHooks.Suffix(AMessage);
  end;
end;

/// <summary>Was das Hosting zum Stand beiträgt; liest die Haken des Trackers erst beim Aufruf.</summary>
function WatchHooks: TAtlasLineWatchHooks;
var
  mMessage: TProc<string>;
begin
  mMessage := TAtlasIdeLineChanges.FServices.Message;
  Result.OldTitle := TAtlasLineChangesCaptions.OldTitle;
  Result.BaseText := TAtlasLineChangesCaptions.BaseText;
  Result.BaseMissing :=
    procedure(ABase: string)
    begin
      mMessage(TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BaseMissing, [ABase]));
    end;
  Result.Repaint :=
    procedure
    begin
      TAtlasIdeEditorRefresh.RepaintTop;
    end;
  Result.TopText := TopText;
  Result.Wanted :=
    function: Boolean
    var
      mHooks: TAtlasBlameHooks;
    begin
      mHooks := TAtlasIdeLineChanges.FHooks;
      Result := Assigned(mHooks.Wanted) and Assigned(mHooks.Messages) and mHooks.Wanted();
    end;
  Result.Loader :=
    function: TAtlasLineMessagesFunc
    var
      mHook: TAtlasBlameMessagesHook;
    begin
      // Im Hauptthread festhalten; der Lader läuft im Hintergrund.
      mHook := TAtlasIdeLineChanges.FHooks.Messages;
      Result :=
        function(const AVcs: IAtlasVersionControl; const AFileName: string;
          const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>
        begin
          Result := nil;
          if Assigned(mHook) then
          begin
            Result := mHook(AVcs, AFileName, ALines);
          end;
        end;
    end;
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

constructor TLineChangesState.Create;
var
  mServices: INTACodeEditorServices;
  mParts: TAtlasInlineDiffParts;
begin
  inherited Create;
  FIndex := -1;
  FTipChange := -1;
  FBlame.Entry := -1;
  FData := TAtlasIdeLineChanges.FServices.NewWatch(WatchHooks());
  FActions := TAtlasLineActions.Create(FData, TAtlasIdeLineChanges.FServices);
  FRows := TPaintedRows.Create;
  mParts.Data := FData;
  mParts.Actions := FActions;
  mParts.Rows := FRows;
  mParts.Go :=
    procedure(AForward: Boolean)
    begin
      GoFrom(FInline.Line, AForward);
    end;
  FInline := TAtlasInlineDiff.Create(mParts);
  FFont := TAtlasEditorFont.Create([fsItalic]);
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
  FFont.Free;
  FInline.Free;
  FRows.Free;
  FActions.Free;
  // Ergebnisse, die noch unterwegs sind, verfallen.
  FData := nil;
  TAtlasLineChangesPaint.Invalidate;
  inherited Destroy;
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
    if FData.Track(mText, FGutterOn, FBlameOn) and (FTipChange >= 0) then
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
  FHovering := False;
  FBlame.Entry := -1;
  FRows.Clear;
end;

procedure TLineChangesState.CheckHover;
var
  mInside: Boolean;
begin
  if FTip.IsShown and (FTipChange >= 0) then
  begin
    // Fenster „alter Stand“: zu, sobald die Maus es nach dem Betreten wieder verlässt.
    case Plan.ChangeTipStep(PtInRect(FTip.BoundsRect, Mouse.CursorPos), FTipEntered) of
      TAtlasChangeTipStep.Entered:
        FTipEntered := True;
      TAtlasChangeTipStep.Close:
        HideTip;
    end;
    Exit;
  end;
  if not FHovering then
  begin
    Exit;
  end;
  mInside := PtInRect(FHoverScreen, Mouse.CursorPos) or
    (FTip.IsShown and PtInRect(FTip.BoundsRect, Mouse.CursorPos));
  case Plan.BlameHoverStep(mInside, FTip.IsShown, FHoverSince, TThread.GetTickCount64) of
    TAtlasBlameHoverStep.Close:
      begin
        FHovering := False;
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
    var
      mState: TLineChangesState;
    begin
      mState := Current;
      if (mState <> nil) and mTurn.Valid then
      begin
        mState.HideTip;
        mState.FActions.Run(mActions[AIndex], AChange);
      end;
    end;
  FTipChange := AChange;
  FTipEntered := False;
  TAtlasIdeStyle.Apply(FTip, AScreen);
  FTip.ShowNote(FData.OldTitle,
    TAtlasLineChangesPaint.OldText(FData.Changes[AChange]), TAtlasLineActions.Captions(mActions),
    Point(AScreen.Right + cTipGap, AScreen.Top));
end;

procedure TLineChangesState.ShowCommit;
var
  mHover: TAtlasLineHover;
  mText: string;
  mLinks: TArray<string>;
begin
  FHovering := Plan.CommitShown(FBlame.Unsaved, FData.HasEntry(FBlame.Entry),
    FData.HasEntry(FBlame.Entry) and FData.Entry(FBlame.Entry).Uncommitted);
  if not FHovering then
  begin
    Exit;
  end;
  mHover := TAtlasLineBlameTexts.Hover(FData, FBlame.Entry, FBlame.Line,
    procedure
    begin
      TAtlasIdeLineChanges.RefreshBlameTip;
    end);
  mText := mHover.Text;
  FTipChange := -1;
  mLinks := CommitLinks(CommitOf(mHover.Entry, mHover.Message, FBlame.Line), mText);
  TAtlasIdeStyle.Apply(FTip, FHoverScreen);
  FTip.ShowNote(mHover.Title, TrimRight(mText), mLinks, Point(FHoverScreen.Left, FHoverScreen.Bottom + 2));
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
  if Assigned(TAtlasIdeLineChanges.FHooks.Describe) and
    not TAtlasIdeLineChanges.FHooks.Describe(ACommit, AText, Result) then
  begin
    Result := nil;
  end;
  mTracker := Length(Result);
  if TAtlasIdeLineChanges.FServices.UnitCompare.Offers(ACommit.FileName) then
  begin
    Result := Result + TAtlasLineActions.Captions(TAtlasLineActionList.Create(TAtlasLineAction.CompareUnit));
  end;
  mCommit := ACommit;
  mLink := TAtlasIdeLineChanges.FHooks.Link;
  mCompare := TAtlasIdeLineChanges.FServices.UnitCompare.Commit;
  mTurn := FData.Turn;
  FTip.OnLink :=
    procedure(AIndex: Integer)
    var
      mState: TLineChangesState;
    begin
      mState := Current;
      if (mState = nil) or not mTurn.Valid then
      begin
        Exit;
      end;
      mState.FHovering := False;
      mState.HideTip;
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
  FTipChange := -1;
  FTipEntered := False;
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
    mRow.Hidden := ElementHidden(TAtlasDrawnElement.GitGutter, Context.FileName);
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
  mMarks.BarWidth := Plan.BarWidth(ARect.Height);
  mMarks.DeletedSize := Plan.DeletedSize(ARect.Height);
  mBar := TAtlasLineChangesPaint.PaintMarks(AContext.Canvas.Handle, ARect,
    TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Left + 1, ARect.Top + 1), mMarks);
  // Etwas breiter als gezeichnet, damit der Klick leicht trifft.
  ARow.Rect := TRect.Create(mBar.Left - 2, ARect.Top, mBar.Right + 2, ARect.Bottom);
  mLineText := '';
  if AContext.LineState <> nil then
  begin
    mLineText := AContext.LineState.Text;
  end;
  ElementPainted(TAtlasHideTarget.Create(TAtlasDrawnElement.GitGutter, AContext.FileName,
    ARow.Line, mLineText), ARow.Rect, ARow.TopRow, ARect.Height);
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
      ElementHidden(TAtlasDrawnElement.GitBlame, Context.FileName) then
    begin
      Exit;
    end;
    mLineText := Context.LineState.Text;
    mCaption := TAtlasLineBlameTexts.Caption(FData, Context.LogicalLineNum - 1, BlameSuffix, mEntry, mUnsaved);
    if mCaption = '' then
    begin
      Exit;
    end;
    FBlame.Rect := PaintBlame(Rect, Context, mCaption, mLineText);
    FBlame.TopRow := Context.EditView.TopRow;
    FBlame.Entry := mEntry;
    FBlame.Unsaved := mUnsaved;
    FBlame.Line := Context.LogicalLineNum - 1;
    FBlame.Wnd := EditorWnd(Context);
    ElementPainted(TAtlasHideTarget.Create(TAtlasDrawnElement.GitBlame, Context.FileName,
      FBlame.Line, mLineText), FBlame.Rect, FBlame.TopRow, Rect.Height);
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
    Plan.BlameOnLine(FBlameOn and not TAtlasGuard.Disabled(TAtlasFeature.LineChanges), FData.BlameOk,
    FData.IsOf(AContext.FileName), FData.Fresh, AContext.EditView.CursorPos.Line,
    AContext.LogicalLineNum);
end;

function TLineChangesState.PaintBlame(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  const ACaption, ALineText: string): TRect;
var
  mCell: TRect;
  mKey: string;
  mX: Integer;
  mClip: TAtlasEditorCodeClip;
begin
  mCell := AContext.EditorState.GetCharacterPosPx(
    TAtlasLineChangesPaint.EndColumn(ALineText, TAtlasEditorBuffer.TabWidth(AContext.EditView.Buffer)) + cTipColumnGap,
    AContext.EditorLineNum);
  mKey := TAtlasLineTail.KeyOf(AContext.FileName, AContext.LogicalLineNum, AContext.EditorLineNum, ARect.Top);
  mX := TAtlasLineTail.Start(Self, mKey, mCell.Left);
  FFont.Follow(AContext.Canvas.Font);
  // Nach waagrechtem Bildlauf nicht über Zeilennummern und Rinnenspalten.
  mClip := TAtlasEditorCodeClip.Enter(AContext, ARect);
  try
    // Hintergrund des Editor-Farbschemas am rechten Rand (dort steht nichts).
    Result := TAtlasLineChangesPaint.PaintCaption(AContext.Canvas.Handle, ARect, mX, ACaption, FFont.Font.Handle,
      TAtlasIdeStyle.SampleBack(AContext.Canvas, ARect.Right - 2, ARect.Top + 1));
  finally
    mClip.Leave;
  end;
  TAtlasLineTail.Finish(Self, mKey, Result.Right);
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
  Result := FRows.At(AWnd, AX, AY, mView.TopRow, ARow) and Plan.MarkStillThere(ARow.FileName,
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
      if FHovering then
      begin
        FHovering := False;
        if FTipChange < 0 then
        begin
          HideTip;
        end;
      end;
      Exit;
    end;
    if FHovering then
    begin
      Exit;
    end;
    FHovering := True;
    FHoverSince := TThread.GetTickCount64;
    FHoverScreen := TRect.Create(Editor.ClientToScreen(FBlame.Rect.TopLeft),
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
  mChange: Integer;
begin
  try
    HideTip;
    FHovering := False;
    if not Plan.OpensChange(Button = mbLeft, Shift * [ssShift, ssCtrl, ssAlt] <> [], FGutterOn,
      FData.Fresh) or not MarkAt(Editor.Handle, X, Y, mRow) then
    begin
      Exit;
    end;
    mScreen := TRect.Create(Editor.ClientToScreen(mRow.Rect.TopLeft), Editor.ClientToScreen(mRow.Rect.BottomRight));
    mTurn := FData.Turn;
    mChange := mRow.Change;
    // Erst nach dem Mausereignis: Der Editor setzt sonst danach den Cursor und schließt das Fenster.
    TAtlasMainThread.ForceQueue(TAtlasFeature.LineChanges,
      procedure
      var
        mState: TLineChangesState;
      begin
        mState := Current;
        if (mState <> nil) and mTurn.Valid and mState.FData.Fresh and
          (mChange <= High(mState.FData.Changes)) then
        begin
          mState.ShowChange(mChange, mScreen);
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

class procedure TAtlasIdeLineChanges.Install(const AServices: TAtlasLineChangesServices);
begin
  FServices := AServices;
  FreeAndNil(FState);
  if Active then
  begin
    FState := TLineChangesState.Create;
  end;
end;

class procedure TAtlasIdeLineChanges.Uninstall;
begin
  FreeAndNil(FState);
  FServices := Default(TAtlasLineChangesServices);
  // Danach hält das Modul keinen Haken des Trackers mehr.
  FHooks := Default(TAtlasBlameHooks);
end;

class procedure TAtlasIdeLineChanges.ApplySettings;
begin
  // Beide aus: kein Zeitgeber, kein Prozess, nichts gezeichnet.
  if not Active then
  begin
    FreeAndNil(FState);
    Exit;
  end;
  if FState = nil then
  begin
    FState := TLineChangesState.Create;
  end
  else
  begin
    TLineChangesState(FState).Reset;
    TAtlasLineChangesPaint.Invalidate;
  end;
end;

class procedure TAtlasIdeLineChanges.BaseChanged;
begin
  if FState <> nil then
  begin
    TLineChangesState(FState).FData.ForgetMissingBase;
  end;
  ApplySettings;
end;

class function TAtlasIdeLineChanges.VcsKind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.None;
  if FState <> nil then
  begin
    Result := TLineChangesState(FState).FData.VcsKind;
  end;
end;

class procedure TAtlasIdeLineChanges.ThemeChanged;
begin
  // Die Farben kommen beim Zeichnen aus dem Grund der Rinne; das Fenster des Inline-Diffs behielte die alten.
  if FState <> nil then
  begin
    Current.FInline.Close;
    TAtlasLineChangesPaint.Invalidate;
  end;
end;

class procedure TAtlasIdeLineChanges.GoToChange(AForward: Boolean);
begin
  if FState <> nil then
  begin
    TLineChangesState(FState).GoToChange(AForward);
  end;
end;

class function TAtlasIdeLineChanges.CursorOnChange: Boolean;
begin
  Result := (FState <> nil) and (TLineChangesState(FState).ChangeAtCursor >= 0);
end;

/// <summary>Führt AAction für den Block an der Cursorzeile aus.</summary>
procedure RunAtCursor(AAction: TAtlasLineAction);
var
  mState: TLineChangesState;
begin
  mState := Current;
  if mState <> nil then
  begin
    mState.HideTip;
    mState.FInline.Close;
    mState.FActions.Run(AAction, mState.ChangeAtCursor);
  end;
end;

class procedure TAtlasIdeLineChanges.ShelveAtCursor;
begin
  RunAtCursor(TAtlasLineAction.Shelve);
end;

class procedure TAtlasIdeLineChanges.RevertAtCursor;
begin
  RunAtCursor(TAtlasLineAction.Revert);
end;

class procedure TAtlasIdeLineChanges.StageAtCursor;
begin
  RunAtCursor(TAtlasLineAction.Stage);
end;

class procedure TAtlasIdeLineChanges.InlineDiffAtCursor;
var
  mState: TLineChangesState;
  mChange: Integer;
begin
  mState := Current;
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

class function TAtlasIdeLineChanges.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
var
  mState: TLineChangesState;
begin
  AChanges := nil;
  ALineCount := 0;
  mState := Current;
  Result := (mState <> nil) and mState.FGutterOn and mState.FData.HeadOk and (Length(mState.FData.Lines) > 0) and
    mState.FData.IsOf(AFileName);
  if Result then
  begin
    AChanges := mState.FData.Changes;
    ALineCount := Length(mState.FData.Lines);
  end;
end;

class procedure TAtlasIdeLineChanges.SetBlameHooks(const AHooks: TAtlasBlameHooks);
begin
  FHooks := AHooks;
  // Randanzeige und Nachrichten passen zu den neuen Haken erst nach einem neuen blame.
  if FState <> nil then
  begin
    TLineChangesState(FState).Reset;
    TAtlasLineChangesPaint.Invalidate;
  end;
end;

class function TAtlasIdeLineChanges.BlameAt(AWnd: HWND; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
var
  mState: TLineChangesState;
  mView: IOTAEditView;
  mHover: TAtlasLineHover;
begin
  ACommit := Default(TAtlasBlameCommit);
  mState := Current;
  Result := (mState <> nil) and mState.FBlameOn and mState.FData.BlameOk and
    mState.FData.HasEntry(mState.FBlame.Entry) and not mState.FBlame.Unsaved and (AWnd <> 0) and
    (mState.FBlame.Wnd = AWnd) and not mState.FBlame.Rect.IsEmpty and PtInRect(mState.FBlame.Rect, Point(AX, AY));
  if not Result then
  begin
    Exit;
  end;
  // Nur, solange die Anzeige dort steht: gleiche Datei, nicht gescrollt, übernommene Zeile.
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil) and
    mState.FData.IsOf(mView.Buffer.FileName) and
    (mView.TopRow = mState.FBlame.TopRow) and not mState.FData.Entry(mState.FBlame.Entry).Uncommitted;
  if Result then
  begin
    // Wie im Hover: hinter einem Merge der Commit, der die Zeile geändert hat.
    mHover := TAtlasLineBlameTexts.Hover(mState.FData, mState.FBlame.Entry, mState.FBlame.Line, nil);
    ACommit := mState.CommitOf(mHover.Entry, mHover.Message, mState.FBlame.Line);
  end;
end;

class procedure TAtlasIdeLineChanges.RefreshBlameTip;
var
  mState: TLineChangesState;
begin
  mState := Current;
  if (mState <> nil) and mState.FHovering and mState.FTip.IsShown and (mState.FTipChange < 0) then
  begin
    mState.ShowCommit;
  end;
end;

class procedure TAtlasIdeLineChanges.HideBlameTip;
var
  mState: TLineChangesState;
begin
  mState := Current;
  if (mState <> nil) and (mState.FTipChange < 0) then
  begin
    mState.FHovering := False;
    mState.HideTip;
  end;
end;

end.
