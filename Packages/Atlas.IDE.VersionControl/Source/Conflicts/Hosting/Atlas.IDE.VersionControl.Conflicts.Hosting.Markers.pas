/// <summary>Merge-Konflikte im Editor: Zeilenfarben, Knopfzeile an jedem Block und Zeitgeber.</summary>
/// <remarks>
/// Merge-Konflikte im Editor (#1892):
/// - Ein Zeitgeber beobachtet die Datei im oberen Editor. Hat sich ihr Text geändert, sucht IAtlasConflictPlan die
///   Blöcke neu; ohne Marken kostet das einen Vergleich je Takt.
/// - Zeilen der eigenen Fassung sind grün hinterlegt, die der anderen blau, die der Basis und die Marken grau. Die
///   Farben passen zum Grund des Editors (TAtlasColors.ForBackground), hell wie dunkel.
/// - Hinter der ersten Marke eines Blocks stehen die Knöpfe „Meine“, „Andere“, „Beide“ und „Vergleichen“ in der Form
///   der Code Lens; den Platz teilen sie über TAtlasLineEndSlot mit den anderen Texten hinter dem Zeilenende.
/// - Ein Klick wirkt erst, wenn die Maustaste wieder oben ist: Sonst zöge der Editor ab der Klickstelle eine
///   Markierung auf.
/// Zustand, Liste der Dateien (Hosting.Files), Aktionen (Hosting.Actions), Build-Sperre (Hosting.BuildStop) und
/// Formulare (Hosting.Forms) leben nur, solange vcs.conflicts.enabled an ist. Gesichert über
/// TAtlasFeature.Conflicts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Markers;

interface

uses
  Atlas.IDE.VersionControl.Conflicts.Hosting.Files,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Services;

type
  /// <summary>Einstieg des Features in der IDE: anlegen, freigeben, Befehle.</summary>
  TAtlasIdeConflicts = class
  private class var
    /// <summary>Zustand (TConflictsState), solange das Feature läuft.</summary>
    FState: TObject;
    /// <summary>Dienste des Features.</summary>
    FServices: TAtlasConflictServices;
    /// <summary>Stand des zuletzt freigegebenen Zustands.</summary>
    FMemory: TAtlasConflictMemory;
  public
    /// <summary>AServices: Entscheidungen und Dienste von Base (aus der Shell).</summary>
    class procedure Install(const AServices: TAtlasConflictServices); static;
    /// <summary>Gibt den Zustand frei und vergisst die Dienste (Entladen des Moduls).</summary>
    class procedure Uninstall; static;
    /// <summary>Nach dem Speichern der Optionen: Zustand freigeben und, wenn eingeschaltet, neu anlegen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE gewechselt: oberen Editor neu zeichnen.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Läuft das Feature (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Zum nächsten Block, reihum durch alle Dateien mit Konflikt.</summary>
    class procedure GoToNext; static;
    /// <summary>Liste aller Dateien mit Konflikt zeigen.</summary>
    class procedure ShowList; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.UITypes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Actions,
  Atlas.IDE.VersionControl.Conflicts.Hosting.BuildStop,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Forms,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts;

const
  /// <summary>Takt, in dem der obere Editor verglichen wird.</summary>
  cTickMs = 250;
  /// <summary>Takt, solange ein Klick auf das Loslassen der Maustaste wartet.</summary>
  cClickMs = 20;
  /// <summary>Deckkraft über dem Text (0 bis 255): Zeilen einer Fassung, Marken.</summary>
  cSideAlpha = 30;
  /// <summary>Deckkraft über dem Text (0 bis 255): Marken.</summary>
  cMarkerAlpha = 60;
  /// <summary>Rahmen und Fläche eines Knopfs, Anteil seiner Farbe.</summary>
  cButtonBorder = 0.45;
  /// <summary>Fläche eines Knopfs, Anteil seiner Farbe.</summary>
  cButtonFill = 0.15;
  /// <summary>Abstand zwischen zwei Knöpfen: dieser Teil der Zeilenhöhe.</summary>
  cButtonGapPart = 4;

type
  /// <summary>Anmeldung am Editor: nur Zeichnen des Codes und Mausklicks.</summary>
  TEvents = class(TNTACodeEditorNotifier)
  protected
    /// <inheritdoc/>
    function AllowedEvents: TCodeEditorEvents; override;
    /// <inheritdoc/>
    function AllowedLineStages: TPaintLineStages; override;
  end;

  /// <summary>Gezeichnete Knopfzeile (Koordinaten des Editors, sichtbarer Teil) und die oberste sichtbare Zeile
  /// dabei.</summary>
  TButtonRow = record
    /// <summary>Editorfenster der Knöpfe; nur zum Vergleichen.</summary>
    Editor: TWinControl;
    /// <summary>Oberste sichtbare Zeile beim Zeichnen.</summary>
    TopRow: Integer;
    /// <summary>Oberkante der Zeile.</summary>
    Top: Integer;
    /// <summary>Lage je Knopf.</summary>
    Rects: array[TAtlasConflictButton] of TRect;
  end;

  /// <summary>Klick, der auf das Loslassen der Maustaste wartet.</summary>
  TPendingClick = record
    /// <summary>Ein Klick wartet.</summary>
    Active: Boolean;
    /// <summary>Anfangszeile des Blocks (0-basiert).</summary>
    Line: Integer;
    /// <summary>Gedrückter Knopf.</summary>
    Button: TAtlasConflictButton;
  end;

  /// <summary>Zustand des Features: Editorereignisse, Zeitgeber, Blöcke der gezeigten Datei.</summary>
  TConflictsState = class
  private
    /// <summary>Dienste des Features.</summary>
    FServices: TAtlasConflictServices;
    /// <summary>Empfänger der Editorereignisse.</summary>
    FEvents: TEvents;
    /// <summary>Hält FEvents am Leben.</summary>
    FEventsRef: INTACodeEditorEvents;
    /// <summary>Nummer der Anmeldung beim Editor.</summary>
    FIndex: Integer;
    /// <summary>Zeitgeber für Watch und RunClick.</summary>
    FTimer: TTimer;
    /// <summary>Dateien mit Konflikt und Statusfeld.</summary>
    FFiles: TAtlasIdeConflictFiles;
    /// <summary>Aktionen der Knöpfe und Befehle.</summary>
    FActions: TAtlasIdeConflictActions;
    /// <summary>Formulare mit Konflikt als Text öffnen.</summary>
    FForms: TAtlasIdeConflictForms;
    /// <summary>Hält Kompilieren bei offenen Marken an.</summary>
    FBuildStop: TAtlasCompileParticipant;
    /// <summary>Datei und Textstand (TAtlasEditorSnapshot.Version), zu denen FBlocks gehört.</summary>
    FFileName: string;
    /// <summary>Textstand zu FBlocks.</summary>
    FVersion: Cardinal;
    /// <summary>Blöcke der Datei im oberen Editor.</summary>
    FBlocks: TArray<TConflictBlock>;
    /// <summary>Gezeichnete Knopfzeilen nach der Anfangszeile ihres Blocks.</summary>
    FRows: TDictionary<Integer, TButtonRow>;
    /// <summary>Wartender Klick.</summary>
    FClick: TPendingClick;
    /// <summary>Zeichnen und Mausklicks des Editors anmelden.</summary>
    procedure AttachEvents;
    /// <summary>Editor abmelden, erst danach die Rückrufe leeren (#493).</summary>
    procedure DetachEvents;
    /// <summary>Takt des Zeitgebers.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Datei und Text im oberen Editor mit dem letzten Stand vergleichen und Blöcke neu suchen.</summary>
    procedure Watch;
    /// <summary>Wartenden Klick ausführen, sobald die Maustaste oben ist.</summary>
    procedure RunClick;
    /// <summary>Zeile des Editors zeichnen: Fläche der Fassung und Knöpfe.</summary>
    procedure PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Codefläche der Zeile ARect in der Farbe von APart hinterlegen.</summary>
    procedure PaintBand(const ARect: TRect; const AContext: INTACodeEditorPaintContext; APart: TAtlasConflictPart);
    /// <summary>Knöpfe des Blocks ab Zeile ALine hinter das Zeilenende zeichnen und für den Klick merken.</summary>
    procedure PaintButtons(const ARect: TRect; const AContext: INTACodeEditorPaintContext; ALine: Integer);
    /// <summary>Vergisst Knopfzeilen, an deren Stelle ARect jetzt Zeile ALine steht (eingeklappt, Zeilen darüber
    /// gelöscht).</summary>
    procedure DropCovered(const ARect: TRect; ALine: Integer);
    /// <summary>Vergisst Datei, Blöcke und Knöpfe: Im Editorfenster ist keine Datei mehr offen.</summary>
    procedure Forget;
    /// <summary>Knopf unter AX, AY in AEditor, der noch dort steht (nicht gescrollt).</summary>
    function ButtonAt(AEditor: TWinControl; AX, AY: Integer; out AClick: TPendingClick): Boolean;
    /// <summary>Klick im Editor; auf einem Knopf wartet er auf das Loslassen.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  public
    /// <summary>Legt alle Teile an und meldet den Editor an.</summary>
    constructor Create(const AServices: TAtlasConflictServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Aktionen der Knöpfe und Befehle.</summary>
    property Actions: TAtlasIdeConflictActions read FActions;
    /// <summary>Dateien mit Konflikt und Statusfeld.</summary>
    property Files: TAtlasIdeConflictFiles read FFiles;
  end;

/// <summary>Farbe der Seite APart zum Hintergrund ABack.</summary>
function ToneOf(APart: TAtlasConflictPart; ABack: TAtlasColor): TAtlasColor;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.ForBackground(ABack);
  case APart of
    TAtlasConflictPart.Mine:
      Result := mColors.Add;
    TAtlasConflictPart.Theirs:
      Result := mColors.Accent;
  else
    Result := mColors.Muted;
  end;
end;

/// <summary>Hat die Sicherung das Feature nach wiederholten Fehlern abgeschaltet?</summary>
function Tripped: Boolean;
begin
  Result := TAtlasGuard.Disabled(TAtlasFeature.Conflicts);
end;

/// <summary>Soll das Feature laufen: Dienste da, eingeschaltet, nicht von der Sicherung abgeschaltet?</summary>
function Wanted: Boolean;
begin
  Result := (TAtlasIdeConflicts.FServices.Plan <> nil) and TAtlasConflictsSettings.Current.VcsConflictsEnabled and
    not Tripped;
end;

{ TEvents }

function TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintLineEvents, cevMouseEvents];
end;

function TEvents.AllowedLineStages: TPaintLineStages;
begin
  Result := [plsEndPaint];
end;

{ TConflictsState }

constructor TConflictsState.Create(const AServices: TAtlasConflictServices);
var
  mCompile: TAtlasCompileEvents;
  mBuildStop: TAtlasCompileParticipant;
begin
  inherited Create;
  FServices := AServices;
  FIndex := -1;
  FRows := TDictionary<Integer, TButtonRow>.Create;
  FFiles := TAtlasIdeConflictFiles.Create(AServices,
    procedure(APoint: TPoint)
    begin
      TAtlasIdeConflicts.GoToNext;
    end,
    procedure(APoint: TPoint)
    begin
      TAtlasIdeConflicts.ShowList;
    end);
  FActions := TAtlasIdeConflictActions.Create(AServices, FFiles);
  FForms := TAtlasIdeConflictForms.Create(AServices);
  mCompile := AServices.CompileEvents();
  if mCompile <> nil then
  begin
    // Die Compile-Ereignisse übernehmen den Teilnehmer; FBuildStop meldet ihn später nur ab.
    mBuildStop := TAtlasConflictBuildStop.Create(AServices);
    mCompile.Add(mBuildStop);
    FBuildStop := mBuildStop;
  end;
  AttachEvents;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TConflictsState.Destroy;
var
  mCompile: TAtlasCompileEvents;
begin
  FTimer.Free;
  DetachEvents;
  mCompile := FServices.CompileEvents();
  if (FBuildStop <> nil) and (mCompile <> nil) then
  begin
    // Remove gibt den Teilnehmer frei; ohne Compile-Ereignisse hat Base ihn schon freigegeben.
    mCompile.Remove(FBuildStop);
  end;
  FForms.Free;
  FActions.Free;
  FFiles.Free;
  FRows.Free;
  TAtlasIdeEditorRefresh.InvalidateCurrent;
  inherited Destroy;
end;

procedure TConflictsState.AttachEvents;
var
  mServices: INTACodeEditorServices;
begin
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintLine := PaintLine;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
end;

procedure TConflictsState.DetachEvents;
var
  mServices: INTACodeEditorServices;
begin
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  // nil, wenn der Konstruktor vorher gescheitert ist: Sonst verdeckte dieser Fehler seinen.
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintLine := nil;
    FEvents.OnEditorMouseDown := nil;
  end;
  FEventsRef := nil;
end;

procedure TConflictsState.Tick(Sender: TObject);
begin
  if Tripped then
  begin
    Exit;
  end;
  try
    if FClick.Active then
    begin
      RunClick;
      Exit;
    end;
    Watch;
    FFiles.Poll;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Conflicts, E);
  end;
end;

procedure TConflictsState.Watch;
var
  mView: IOTAEditView;
  mSnapshot: TAtlasEditorSnapshot;
  mHad: Boolean;
begin
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Forget;
    Exit;
  end;
  mSnapshot := TAtlasEditorSnapshots.Get(mView);
  if (mSnapshot.Version = FVersion) and TPathKeys.Same(mSnapshot.FileName, FFileName) then
  begin
    Exit;
  end;
  mHad := FBlocks <> nil;
  FVersion := mSnapshot.Version;
  FFileName := mSnapshot.FileName;
  FBlocks := FServices.Plan.Blocks(mSnapshot.Text);
  FRows.Clear;
  FFiles.Track(FFileName, FBlocks);
  if mHad or (FBlocks <> nil) then
  begin
    TAtlasIdeEditorRefresh.InvalidateCurrent;
  end;
end;

procedure TConflictsState.Forget;
begin
  if FFileName = '' then
  begin
    Exit;
  end;
  FFileName := '';
  FVersion := 0;
  FBlocks := nil;
  FRows.Clear;
  FFiles.Track('', nil);
end;

procedure TConflictsState.DropCovered(const ARect: TRect; ALine: Integer);
var
  mLine: Integer;
begin
  for mLine in FRows.Keys.ToArray do
  begin
    if (mLine <> ALine) and (FRows[mLine].Top = ARect.Top) then
    begin
      FRows.Remove(mLine);
    end;
  end;
end;

procedure TConflictsState.RunClick;
var
  mView: IOTAEditView;
  mClick: TPendingClick;
  mFileName: string;
begin
  if GetAsyncKeyState(VK_LBUTTON) < 0 then
  begin
    Exit;
  end;
  mClick := FClick;
  FClick := Default(TPendingClick);
  FTimer.Interval := cTickMs;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, FFileName) then
  begin
    Exit;
  end;
  // Was der Editor für denselben Klick markiert hat, verwerfen.
  if mView.Block <> nil then
  begin
    mView.Block.Reset;
  end;
  // Eigene Variable: Solange der Vergleich offen ist, läuft der Zeitgeber weiter und kann FFileName ersetzen.
  mFileName := FFileName;
  FActions.Press(mFileName, mClick.Line, mClick.Button);
end;

procedure TConflictsState.PaintLine(const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mLine: Integer;
  mPart: TAtlasConflictPart;
begin
  if (FBlocks = nil) or Tripped or not TAtlasLensPill.Ready(Stage, BeforeEvent, Context, FFileName) then
  begin
    Exit;
  end;
  try
    mLine := Context.LogicalLineNum - 1;
    DropCovered(Rect, mLine);
    // Unter dem mitlaufenden Kopf nicht: Er deckt die Zeile ab, und wer nach ihm zeichnet, läge darüber.
    if TAtlasIdeEditorCover.Covers(Rect, Context) then
    begin
      FRows.Remove(mLine);
      Exit;
    end;
    mPart := FServices.Plan.PartOf(FBlocks, mLine);
    if mPart = TAtlasConflictPart.None then
    begin
      Exit;
    end;
    PaintBand(Rect, Context, mPart);
    if FServices.Plan.BlockStartingAt(FBlocks, mLine) >= 0 then
    begin
      PaintButtons(Rect, Context, mLine);
    end;
  except
    // Zeichnen darf die IDE nie stören.
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Conflicts, E);
  end;
end;

procedure TConflictsState.PaintBand(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  APart: TAtlasConflictPart);
var
  mArea: TRect;
  mTone: TAtlasColor;
  mAlpha: Byte;
begin
  mArea := TAtlasEditorCodeClip.Area(AContext, ARect);
  if mArea.IsEmpty then
  begin
    Exit;
  end;
  mTone := ToneOf(APart, TAtlasIdeStyle.SampleBack(AContext.Canvas, mArea.Right - 2, ARect.Top + 1));
  mAlpha := cSideAlpha;
  if APart = TAtlasConflictPart.Marker then
  begin
    mAlpha := cMarkerAlpha;
  end;
  TAtlasIdeStyle.Blend(AContext.Canvas.Handle, mArea, COLORREF(ColorToRGB(TColor(mTone))), mAlpha);
end;

procedure TConflictsState.PaintButtons(const ARect: TRect; const AContext: INTACodeEditorPaintContext;
  ALine: Integer);
const
  /// <summary>Beschriftung je Knopf.</summary>
  cTexts: array[TAtlasConflictButton] of TAtlasConflictTextId = (TAtlasConflictTextId.ButtonMine,
    TAtlasConflictTextId.ButtonTheirs, TAtlasConflictTextId.ButtonBoth, TAtlasConflictTextId.ButtonCompare);
  /// <summary>Seite, deren Farbe der Knopf trägt.</summary>
  cTones: array[TAtlasConflictButton] of TAtlasConflictPart = (TAtlasConflictPart.Mine, TAtlasConflictPart.Theirs,
    TAtlasConflictPart.Base, TAtlasConflictPart.Base);
var
  mSlot: TAtlasLineEndSlot;
  mBack: TAtlasColor;
  mRow: TButtonRow;
  mArea: TRect;
  mButton: TAtlasConflictButton;
begin
  mSlot := TAtlasLineEndSlot.Take(Self, AContext, ARect, AContext.LineState.Text);
  mBack := TAtlasIdeStyle.SampleBack(AContext.Canvas, mSlot.Left, ARect.Top + 1);
  mRow := Default(TButtonRow);
  mRow.Editor := AContext.EditControl;
  mRow.TopRow := AContext.EditView.TopRow;
  mRow.Top := ARect.Top;
  mArea := TAtlasEditorCodeClip.Area(AContext, ARect);
  for mButton := Low(TAtlasConflictButton) to High(TAtlasConflictButton) do
  begin
    mRow.Rects[mButton] := mSlot.Paint(ARect, TAtlasConflictTexts.Text(cTexts[mButton]),
      TAtlasLensPillStyle.Create(ToneOf(cTones[mButton], mBack), mBack, cButtonBorder, cButtonFill, []));
    // Abstand zum nächsten Knopf nach der Zeilenhöhe, also nach Schrift und DPI.
    mSlot.Left := mRow.Rects[mButton].Right + ARect.Height div cButtonGapPart;
  end;
  mSlot.Done(mRow.Rects[High(TAtlasConflictButton)].Right);
  for mButton := Low(TAtlasConflictButton) to High(TAtlasConflictButton) do
  begin
    // Waagerecht gerollt: Unter dem Rand links ist der Knopf nicht zu sehen und nicht zu treffen.
    mRow.Rects[mButton] := TRect.Intersect(mRow.Rects[mButton], mArea);
  end;
  FRows.AddOrSetValue(ALine, mRow);
end;

function TConflictsState.ButtonAt(AEditor: TWinControl; AX, AY: Integer; out AClick: TPendingClick): Boolean;
var
  mView: IOTAEditView;
  mRow: TPair<Integer, TButtonRow>;
  mButton: TAtlasConflictButton;
begin
  AClick := Default(TPendingClick);
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, FFileName) then
  begin
    Exit(False);
  end;
  for mRow in FRows do
  begin
    for mButton := Low(TAtlasConflictButton) to High(TAtlasConflictButton) do
    begin
      if (mRow.Value.Editor = AEditor) and (mRow.Value.TopRow = mView.TopRow) and
        PtInRect(mRow.Value.Rects[mButton], Point(AX, AY)) then
      begin
        AClick.Active := True;
        AClick.Line := mRow.Key;
        AClick.Button := mButton;
      end;
    end;
  end;
  Result := AClick.Active;
end;

procedure TConflictsState.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mClick: TPendingClick;
begin
  try
    if (Button = mbLeft) and (Shift * [ssShift, ssCtrl, ssAlt] = []) and not Tripped and
      ButtonAt(Editor, X, Y, mClick) then
    begin
      FClick := mClick;
      FTimer.Interval := cClickMs;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Conflicts, E);
  end;
end;

{ TAtlasIdeConflicts }

class procedure TAtlasIdeConflicts.Install(const AServices: TAtlasConflictServices);
begin
  FServices := AServices;
  ApplySettings;
end;

class procedure TAtlasIdeConflicts.Uninstall;
begin
  FreeAndNil(FState);
  FServices := Default(TAtlasConflictServices);
  FMemory := Default(TAtlasConflictMemory);
end;

class procedure TAtlasIdeConflicts.ApplySettings;
var
  mState: TConflictsState;
begin
  // Aus: kein Zeitgeber, kein Prozess, nichts gezeichnet, kein Halt vor dem Build. An: neu, damit auch Sprache und
  // Versionsverwaltung sofort gelten.
  if FState <> nil then
  begin
    FMemory := TConflictsState(FState).Files.Memory;
  end;
  FreeAndNil(FState);
  if Wanted then
  begin
    mState := TConflictsState.Create(FServices);
    FState := mState;
    mState.Files.Recall(FMemory);
  end;
end;

class procedure TAtlasIdeConflicts.ThemeChanged;
begin
  // Die Farben kommen beim Zeichnen aus dem Grund des Editors.
  if FState <> nil then
  begin
    TAtlasIdeEditorRefresh.InvalidateCurrent;
  end;
end;

class function TAtlasIdeConflicts.Enabled: Boolean;
begin
  Result := FState <> nil;
end;

class procedure TAtlasIdeConflicts.GoToNext;
begin
  if FState <> nil then
  begin
    TConflictsState(FState).Actions.GoToNext;
  end;
end;

class procedure TAtlasIdeConflicts.ShowList;
begin
  if FState <> nil then
  begin
    TConflictsState(FState).Actions.ShowList;
  end;
end;

end.
