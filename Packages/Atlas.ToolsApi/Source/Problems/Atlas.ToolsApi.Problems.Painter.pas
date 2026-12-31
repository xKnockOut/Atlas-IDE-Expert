/// <summary>Unterstreicht Probleme im Editor mit Wellenlinien, Farbe nach Schweregrad.</summary>
/// <remarks>
/// Unterstreicht Probleme im Editor (#398): nach dem Zeichnen jeder Zeile
/// (PaintLine, plsEndPaint) eine Wellenlinie unter dem Bereich jedes Problems,
/// Farbe nach Schweregrad (Fehler, Warnung, Info), Hinweise gepunktet; blasse
/// Probleme (Text seither geändert) in abgeschwächter Farbe. Gezeichnet wird
/// nur, wenn die Zeile im Editor der Zeile im Speicher entspricht.
/// Direkt im DC zwischen SaveDC und RestoreDC (siehe Klammerfarben, #514).
/// Ausblenden am Element (#628): Befunde mit Regel bekommen einen
/// Unterdrückungskommentar (dann meldet der Server sie nicht mehr), andere
/// (Compiler) einen Eintrag in .atlas je Codezeile oder Datei; jede gezeichnete
/// Unterstreichung meldet sich mit Regel bei TAtlasIdeElements.
/// Fehlertext am Zeilenende (#509, editor.inlineDiagnostics): hinter dem
/// letzten Zeichen der Text der schwersten Diagnose, die in der Zeile beginnt,
/// gekürzt und mit „(+n)“ für weitere, in ihrer Farbe gedimmt zum Hintergrund
/// des Editors; ein Testfehlschlag an der Assert-Zeile kurz und grau (#1771).
/// Den Platz hinter dem Zeilenende teilt er mit Inlay-Hints und
/// Blockende-Beschriftungen (TAtlasLineTail). In der Cursorzeile erscheint der
/// Text erst eine Sekunde nach dem letzten Tastendruck; ein Zeitgeber zeichnet
/// danach neu.
/// Marken folgen ihrer Zeile sofort (#1818, editor.trackLines): Die Zeilen der
/// Befunde verfolgt die IDE (TAtlasIdeLineTracker, Kanal Befunde); gezeichnet
/// wird in Editorzeile X, was zur Quellzeile gehört, die jetzt dort steht. Eine
/// gelöschte Zeile trägt keine Marke mehr. Der nächste Stand des Speichers
/// (Tipp-Pause, Serverantwort) meldet die Zeilen neu an, nie beim Zeichnen
/// (TAtlasLinePainting, geprüft in Atlas.ToolsApi.EditorLines.Internals.Follower):
/// Das Anmelden ändert die Zeilentabelle des Editors, und das Zeichnen kommt
/// auch mitten aus anderen Vorgängen (WM_PRINTCLIENT beim Hover). Der Zeichner
/// merkt sich die Dateien (auch aus weiteren Editorfenstern) und meldet über
/// einen eigenen Zeitgeber danach je Datei an; bis dahin gilt jede Zeile als sie
/// selbst. Scheitert das Anmelden, bleibt der Stand ohne Verfolgung, bis der
/// nächste kommt: Derselbe Fehler wiederholt sich nicht bei jedem Zeichnen.
/// Beim Debuggen ausgeblendet (#2962, problems.hideWhileDebugging): Hidden setzt
/// der Controller, solange ein Programm im Debugger läuft; dann zeichnet der
/// Zeichner nichts, damit Debug-Werte am Zeilenende und unter den Bezeichnern
/// frei bleiben.
/// Weg zu einem Datenflussbefund (#2574): Zeigt der Editor einen Weg (TAtlasIdePathTrace), zeichnet der Zeichner
/// nach dem Fehlertext die Marken seiner Schritte in der Zeile (TAtlasPathPaint), auch in Zeilen ohne Befund.</remarks>
unit Atlas.ToolsApi.Problems.Painter;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Editor.LineTracking,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.PathTrace,
  Atlas.ToolsApi.Problems.LinePaint,
  Atlas.ToolsApi.Problems.Internals.PathPaint;

type
  TAtlasProblemsPainter = class
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedLineStages: TPaintLineStages; override;
    end;
  private
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FStore: TAtlasProblemStore;
    // Marken und Fehlertext am Zeilenende (#509).
    FLine: TAtlasProblemLinePaint;
    // Marken des Wegs zu einem Datenflussbefund (#2574).
    FPath: TAtlasPathPaint;
    FTimer: TTimer;
    FCursorKey: string;
    FCursorText: string;
    FTypedAt: UInt64;
    // Zeilenverfolgung nach dem Zeichnen anmelden (#1818).
    FFollowTimer: TTimer;
    FFollowFiles: TStringList;
    // Beim Debuggen ausgeblendet (#2962).
    FHidden: Boolean;
    /// <summary>Merkt Tastendrücke in der Cursorzeile; True, solange die Pause nicht um ist.</summary>
    function Typing(const AFileName: string; ALine: Integer; const AText: string): Boolean;
    /// <summary>Zeitgeber abgelaufen: Editor neu zeichnen lassen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Zeilen jeder vorgemerkten Datei verfolgen, die noch offen ist.</summary>
    procedure FollowTick(Sender: TObject);
    /// <summary>Zeilen der Befunde in AFileName verfolgen; nach einem Fehler bis zum nächsten Stand ohne.</summary>
    procedure FollowFile(const AFileName: string);
    /// <summary>Text der Zeile aus dem Speicher, wenn er dem Editor entspricht und gezeichnet werden soll; ABusy
    /// während der Tipp-Pause in der Cursorzeile.</summary>
    function LineToPaint(const AContext: INTACodeEditorPaintContext; ALine: Integer; out AText: string;
      out ATabWidth: Integer; out ABusy: Boolean): Boolean;
    /// <summary>Zuordnung der verfolgten Befundzeilen im Puffer von AContext (#1818); nil ohne Verfolgung oder
    /// solange der Stand noch nicht angemeldet ist (dann merkt sie die Datei für FollowTick vor).</summary>
    function Tracked(const AContext: INTACodeEditorPaintContext): TAtlasTrackedLines;
    /// <summary>Marken, Fehlertext und Marken des Wegs der Zeile ALine des geprüften Stands.</summary>
    procedure PaintStored(const ARect: TRect; const AContext: INTACodeEditorPaintContext; ALine: Integer;
      const AProblems: TArray<TAtlasProblem>; const AMarks: TArray<TAtlasPathMark>);
    /// <summary>Zeichnet nach der Zeile die Marken der Probleme; nicht beim Debuggen oder wenn die Sicherung
    /// abschaltet.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
  public
    /// <summary>AStore gehört dem Aufrufer und lebt länger als der Zeichner. AElements: Ausblenden am Element (#628).
    /// </summary>
    constructor Create(AStore: TAtlasProblemStore; const AElements: TAtlasProblemsElementHooks);
    destructor Destroy; override;
    /// <summary>Oberen Editor neu zeichnen lassen.</summary>
    class procedure Invalidate; static;
    /// <summary>Nichts zeichnen (#2962, beim Debuggen); der Aufrufer lässt danach neu zeichnen.</summary>
    property Hidden: Boolean read FHidden write FHidden;
  end;

implementation

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.ToolsApi.Problems.Internals.PathTrace,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Text.Columns,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Editor.Elements,
  Atlas.Plugin.Problems.InlineHints,
  Atlas.Plugin.Problems.Marks,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.EditorLines.Tracker;

{ TAtlasProblemsPainter.TEvents }

function TAtlasProblemsPainter.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents];
end;

function TAtlasProblemsPainter.TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TAtlasProblemsPainter }

constructor TAtlasProblemsPainter.Create(AStore: TAtlasProblemStore; const AElements: TAtlasProblemsElementHooks);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FStore := AStore;
  FIndex := -1;
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FLine := TAtlasProblemLinePaint.Create(AElements);
  FPath := TAtlasPathPaint.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := TAtlasInlineDiagnostics.cPauseMs;
  FTimer.OnTimer := TimerTick;
  FFollowTimer := TTimer.Create(nil);
  FFollowTimer.Enabled := False;
  FFollowTimer.Interval := 1;
  FFollowTimer.OnTimer := FollowTick;
  FFollowFiles := TStringList.Create;
  FFollowFiles.CaseSensitive := False;
  FFollowFiles.Sorted := True;
  FFollowFiles.Duplicates := dupIgnore;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

destructor TAtlasProblemsPainter.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  FEvents.OnEditorPaintLine := nil;
  FEventsRef := nil;
  FreeAndNil(FTimer);
  FreeAndNil(FFollowTimer);
  FreeAndNil(FFollowFiles);
  FreeAndNil(FLine);
  FreeAndNil(FPath);
  inherited Destroy;
end;

function TAtlasProblemsPainter.Typing(const AFileName: string; ALine: Integer; const AText: string): Boolean;
var
  mKey: string;
begin
  mKey := AFileName + '|' + IntToStr(ALine);
  // Zeile gewechselt: nur merken. Gleiche Zeile mit anderem Text: getippt.
  if mKey <> FCursorKey then
  begin
    FCursorKey := mKey;
    FCursorText := AText;
  end
  else if AText <> FCursorText then
  begin
    FCursorText := AText;
    FTypedAt := TAtlasInlineDiagnostics.TypedStamp;
    // Nach der Pause einmal neu zeichnen.
    FTimer.Enabled := False;
    FTimer.Enabled := True;
  end;
  Result := TAtlasInlineDiagnostics.StillTyping(FTypedAt);
end;

procedure TAtlasProblemsPainter.TimerTick(Sender: TObject);
begin
  FTimer.Enabled := False;
  Invalidate;
end;

procedure TAtlasProblemsPainter.FollowTick(Sender: TObject);
var
  mFiles: TArray<string>;
  mFileName: string;
begin
  FFollowTimer.Enabled := False;
  mFiles := FFollowFiles.ToStringArray;
  FFollowFiles.Clear;
  if TAtlasGuard.Disabled(TAtlasFeature.Problems) then
  begin
    Exit;
  end;
  for mFileName in mFiles do
  begin
    FollowFile(mFileName);
  end;
end;

procedure TAtlasProblemsPainter.FollowFile(const AFileName: string);
var
  mStore: TAtlasProblemStore;
begin
  mStore := FStore;
  try
    // Auch in einem weiteren Editorfenster; ist die Datei inzwischen geschlossen, geschieht nichts.
    TAtlasIdeLineTracker.FollowFile(AFileName, TAtlasLineTracking.cProblems, mStore.Stamp(AFileName),
      function: TArray<Integer>
      begin
        Result := TAtlasProblemMarks.Lines(mStore.ForFile(AFileName));
      end,
      function: string
      begin
        Result := mStore.TextOf(AFileName);
      end);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
      // Bis zum nächsten Stand ohne Verfolgung (jede Zeile ist sie selbst): Sonst stellte jedes Zeichnen den
      // Zeitgeber neu, und derselbe Fehler schaltete nach drei Versuchen alle Befund-Marken ab.
      TAtlasIdeLineTracker.GiveUp(AFileName, TAtlasLineTracking.cProblems, mStore.Stamp(AFileName));
    end;
  end;
end;

function TAtlasProblemsPainter.LineToPaint(const AContext: INTACodeEditorPaintContext; ALine: Integer;
  out AText: string; out ATabWidth: Integer; out ABusy: Boolean): Boolean;
var
  mLineState: INTACodeEditorLineState;
begin
  AText := '';
  ATabWidth := 0;
  ABusy := False;
  mLineState := AContext.LineState;
  Result := (mLineState <> nil) and (AContext.EditView <> nil) and (AContext.EditView.Buffer <> nil) and
    FStore.LineText(AContext.FileName, ALine, AText);
  if not Result then
  begin
    Exit;
  end;
  ATabWidth := TAtlasEditorBuffer.TabWidth(AContext.EditView.Buffer);
  // Tipp-Pause in der Cursorzeile (#509): vor dem Vergleich, denn beim Tippen weicht der Text kurz ab.
  ABusy := (AContext.EditView.CursorPos.Line = AContext.LogicalLineNum) and
    Typing(AContext.FileName, ALine, mLineState.Text);
  // Nur, wenn die Zeile im Editor der im Speicher entspricht; nicht in .atlas ausgeblendet (#628).
  Result := (TrimRight(TTextColumns.DisplayLine(mLineState.Text, ATabWidth)) =
    TrimRight(TTextColumns.DisplayLine(AText, ATabWidth))) and
    not FLine.Hidden(TAtlasDrawnElement.Problems, AContext.FileName, AText);
end;

procedure TAtlasProblemsPainter.PaintStored(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  ALine: Integer; const AProblems: TArray<TAtlasProblem>; const AMarks: TArray<TAtlasPathMark>);
var
  mText: string;
  mTabWidth: Integer;
  mBusy, mMarked: Boolean;
begin
  // Einstellung erst hier, ohne Kopie des Einstellungsrecords: die meisten Zeilen haben keine Probleme.
  mMarked := (Length(AProblems) > 0) and TAtlasSettings.CurrentRef.ProblemMarksOn;
  if (not mMarked and (Length(AMarks) = 0)) or not LineToPaint(AContext, ALine, mText, mTabWidth, mBusy) then
  begin
    Exit;
  end;
  if mMarked then
  begin
    FLine.PaintMarks(ARect, AContext, AProblems, ALine, mText, mTabWidth);
    if not mBusy then
    begin
      FLine.PaintInline(ARect, AContext, AProblems, ALine, mText, mTabWidth);
    end;
  end;
  if Length(AMarks) > 0 then
  begin
    FPath.Paint(ARect, AContext, AMarks, mText, mTabWidth);
  end;
end;

procedure TAtlasProblemsPainter.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine, mSource: Integer;
begin
  // Durch die Sicherung abgeschaltet (#493).
  // Beim Debuggen ausgeblendet (#2962).
  if TAtlasGuard.Disabled(TAtlasFeature.Problems) or FHidden or BeforeEvent or (Stage <> plsEndPaint) or
    (Context = nil) then
  begin
    Exit;
  end;
  // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
  if TAtlasIdeEditorCover.Covers(Rect, Context) then
  begin
    Exit;
  end;
  try
    TAtlasLinePainting.Started;
    try
      mLine := Context.LogicalLineNum - 1;
      // Was jetzt in dieser Zeile steht (#1818); weggerückte oder gelöschte Zeilen tragen keine Marke.
      if TAtlasIdeLineTracker.SourceAt(Tracked(Context), mLine, mSource) then
      begin
        PaintStored(Rect, Context, mSource, FStore.OnLine(Context.FileName, mSource),
          TAtlasIdePathTrace.MarksOnLine(Context.FileName, mSource));
      end;
    finally
      TAtlasLinePainting.Finished;
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Problems, E);
  end;
end;

/// <summary>Zuordnung der verfolgten Befundzeilen zum aktuellen Stand der Datei von AContext; fehlt sie, merkt
/// sich der Zeichner die Datei für FollowTick vor und zeichnet bis dahin jede Zeile als sie selbst.</summary>
function TAtlasProblemsPainter.Tracked(const AContext: INTACodeEditorPaintContext): TAtlasTrackedLines;
var
  mFileName: string;
begin
  Result := nil;
  if not TAtlasSettings.CurrentRef.TrackLinesOn then
  begin
    Exit;
  end;
  mFileName := AContext.FileName;
  Result := TAtlasIdeLineTracker.Current(mFileName, TAtlasLineTracking.cProblems, FStore.Stamp(mFileName));
  if Result = nil then
  begin
    // Anmelden ändert die Zeilentabelle des Editors: erst nach dem Zeichnen, für jede vorgemerkte Datei.
    FFollowFiles.Add(mFileName);
    FFollowTimer.Enabled := True;
  end;
end;

class procedure TAtlasProblemsPainter.Invalidate;
begin
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

end.
