/// <summary>Gemeinsame Zeichenschicht der Rinne für Markierungen an Codezeilen, etwa Notizen und Lesezeichen.</summary>
/// <remarks>
/// Gemeinsame Zeichenschicht der Rinne (#401) für Markierungen an Codezeilen,
/// genutzt von den persönlichen Notizen (#545) und den benannten Lesezeichen
/// (#622). Jede Art meldet sich als Schicht (IAtlasGutterLayer) an: Base
/// über Add, Module über ihren Scope (#1455; die Liste folgt der Registry
/// sofort, ein abgemeldetes Modul erreicht keine Zeichnung mehr); ein
/// einziger Editor-Notifier zeichnet, zeigt Tooltips und merkt Rechtsklicks:
/// - Zeichnen: am Ende des Zeichnens jeder Rinnenzeile (letzte Stufe von
///   TPaintGutterStage, nach der IDE) je Schicht mit Markierung an der Zeile
///   ein kleines Symbol, von links nach rechts in der Reihenfolge der
///   Schichten (IconRect). Rechteck, Zeile und Symbole jeder gezeichneten
///   Rinnenzeile werden gemerkt.
/// - Überfahren eines Symbols zeigt nach HoverMs den Tooltip seiner Schicht
///   (TAtlasTitledTip), auf Wunsch der Schicht mit anklickbaren Links darunter
///   (TipLinks, OpenLink; etwa die Kette der Rekursionssymbole #623).
///   Verlässt die Maus Symbol und Tooltip, bleibt er wie der Hover im Text
///   kurz stehen (TAtlasSymbolTipLeave), damit sie die Links erreicht.
///   Wünscht die Schicht Code (TipCode, #2560), steht darunter ein Ausschnitt
///   aus dem Text des oberen Editors (TAtlasCodeSnippets), der Titel nennt die
///   umgebende Methode.
/// - Rechtsklick in die Rinne merkt die Zeile für die Befehle im
///   Atlas-Untermenü des Kontextmenüs (TakeLine, höchstens LineMs alt, gleiche
///   Datei); jeder andere Klick vergisst sie.
/// - Ein Zeitgeber meldet den Schichten die Datei im oberen Editor (neue Datei
///   sofort, Änderungen nach einer Tipp-Pause QuietMs), damit sie ihre
///   Markierungen neu verankern, und zeichnet den Editor bei Bedarf neu.
/// Jede Schicht ist über ihre Einstellung (Wanted) abschaltbar und über ihr
/// Feature gesichert (#493): Fehler einer Schicht schalten nur diese ab.
/// Ausblenden am Element (#628): Jede Schicht nennt ihr Element; ein in .atlas
/// ausgeblendetes Symbol (Datei oder Zeilentext) entfällt, jedes gezeichnete
/// meldet sich bei TAtlasIdeElements.
/// Die Entscheidungen (wann neu verankern, Rechtsklickzeile, Lage der Symbole) liegen in
/// Atlas.IDE.Base.Platform.GutterMarkPlan.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Platform.GutterMarks;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  ToolsAPI,
  ToolsAPI.Editor,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Editor.Elements,
  Atlas.IDE.Base.Platform.GutterMarkPlan,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.Vcl.Popup.TitledTip;

type
  /// <summary>Eine Art von Markierung in der Rinne. Alle Aufrufe im Hauptthread; Ausnahmen fängt
  /// TAtlasIdeGutterMarks ab und meldet sie an Feature. Module stellen ihre Schichten über den Scope bereit
  /// (#1455).</summary>
  IAtlasGutterLayer = interface
    ['{786A046F-579E-44EA-AF15-1EBA159AF606}']
    /// <summary>Sicherung (#493): Fehler gehen an dieses Feature; ist es abgeschaltet, ruht die Schicht.</summary>
    function Feature: TAtlasFeature;
    /// <summary>Gezeichnetes Element für „Ausblenden“ (#628).</summary>
    function Element: TAtlasDrawnElement;
    /// <summary>Einstellung an.</summary>
    function Wanted: Boolean;
    /// <summary>Oberer Editor zeigt AFileName mit AText: neu verankern. AOpened: Datei ist gerade nach vorn
    /// gekommen (sonst nach einer Tipp-Pause, nur bei HasMarks).</summary>
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    /// <summary>Hat AFileName Markierungen (ohne IDE-Aufrufe, zum Zeichnen)?</summary>
    function HasMarks(const AFileName: string): Boolean;
    /// <summary>Markierung an ALine (0-basiert)? ALineText ist der Text der Zeile im Editor, sofern AHasText:
    /// Passt er nicht mehr zum Anker, wartet das Symbol auf die nächste Verankerung.</summary>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean;
    /// <summary>Symbol in AIcon zeichnen; AColors passt zum Grund ABack.</summary>
    procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor);
    /// <summary>Überschrift und Text des Tooltips; False ohne Markierung.</summary>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
    /// <summary>Links unter dem Text des Tooltips; ohne Überschreiben keine.</summary>
    function TipLinks(const AFileName: string; ALine: Integer): TArray<string>;
    /// <summary>Klick auf Link Nummer AIndex (ab 0) des Tooltips an ALine.</summary>
    procedure OpenLink(const AFileName: string; ALine, AIndex: Integer);
    /// <summary>Codeausschnitt um ALine unter dem Text des Tooltips zeigen (#2560)? Ohne Überschreiben nein.
    /// </summary>
    function TipCode(const AFileName: string; ALine: Integer): Boolean;
  end;

  /// <summary>Die angemeldeten Schichten der Module in ihrer Reihenfolge.</summary>
  TAtlasGutterModuleLayers = reference to function: TArray<IAtlasGutterLayer>;

  /// <summary>Grundlage einer Schicht: ohne Links im Tooltip.</summary>
  TAtlasGutterLayer = class abstract(TInterfacedObject, IAtlasGutterLayer)
  public
    /// <inheritdoc/>
    function Feature: TAtlasFeature; virtual; abstract;
    /// <inheritdoc/>
    function Element: TAtlasDrawnElement; virtual; abstract;
    /// <inheritdoc/>
    function Wanted: Boolean; virtual; abstract;
    /// <inheritdoc/>
    procedure Track(const AFileName, AText: string; AOpened: Boolean); virtual; abstract;
    /// <inheritdoc/>
    function HasMarks(const AFileName: string): Boolean; virtual; abstract;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean; virtual; abstract;
    /// <inheritdoc/>
    procedure PaintIcon(ACanvas: TCanvas; const AIcon: TRect; const AColors: TAtlasColors;
      ABack: TAtlasColor); virtual; abstract;
    /// <inheritdoc/>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean; virtual; abstract;
    /// <inheritdoc/>
    function TipLinks(const AFileName: string; ALine: Integer): TArray<string>; virtual;
    /// <inheritdoc/>
    procedure OpenLink(const AFileName: string; ALine, AIndex: Integer); virtual;
    /// <inheritdoc/>
    function TipCode(const AFileName: string; ALine: Integer): Boolean; virtual;
  end;

  TAtlasIdeGutterMarks = class
  public const
    /// <summary>So lange gilt ein Rechtsklick in die Rinne für die Befehle.</summary>
    cLineMs = TAtlasGutterClickLine.cLineMs;
  private type
    TEvents = class(TNTACodeEditorNotifier)
    protected
      function AllowedEvents: TCodeEditorEvents; override;
      function AllowedGutterStages: TPaintGutterStages; override;
    end;
    /// <summary>Gezeichnetes Symbol: Index der Schicht und Rechteck (Koordinaten des Editors).</summary>
    TMark = record
      Layer: Integer;
      Rect: TRect;
    end;
    /// <summary>Gezeichnete Rinnenzeile (Koordinaten des Editors).</summary>
    TRow = record
      FileName: string;
      /// <summary>0-basiert.</summary>
      Line: Integer;
      Gutter: TRect;
      Marks: TArray<TMark>;
      TopRow: Integer;
    end;
    /// <summary>Symbol unter der Maus: Zeile, Schicht, seit wann, Rechteck auf dem Bildschirm.</summary>
    THover = record
      Row: TRow;
      Layer: Integer;
      Active: Boolean;
      Since: UInt64;
      Screen: TRect;
      /// <summary>Frist, in der die Maus vom Symbol in den Tooltip fahren darf.</summary>
      Leave: TAtlasSymbolTipLeave;
    end;
  private const
    cHoverMs = 300;
  private class var
    FClick: TAtlasGutterClickLine;
  private
    /// <summary>Schichten von Base (Add) und der Module (FModuleLayers); FLayers ist beides in dieser Reihenfolge:
    /// Module zuerst, wie bis #1455 Notizen und Lesezeichen vor den Rekursionssymbolen.</summary>
    FOwn: TArray<IAtlasGutterLayer>;
    FModuleLayers: TAtlasGutterModuleLayers;
    FLayers: TArray<IAtlasGutterLayer>;
    FEvents: TEvents;
    FEventsRef: INTACodeEditorEvents;
    FIndex: Integer;
    FTimer: TTimer;
    FTip: TAtlasTitledTip;
    /// <summary>Je Bildschirmzeile des Editors (EditorLineNum) die zuletzt gezeichnete Rinnenzeile.</summary>
    FRows: TDictionary<Integer, TRow>;
    FTracker: TAtlasGutterTracker;
    FHover: THover;
    FShowing: Boolean;
    /// <summary>True, wenn mindestens eine Schicht aktiv ist.</summary>
    function AnyActive: Boolean;
    /// <summary>Feature der ersten aktiven Schicht; an sie gehen Fehler außerhalb einer Schicht.</summary>
    function GuardFeature: TAtlasFeature;
    /// <summary>Rinnenzeile an der Mausstelle AX, AY im oberen Editor; False ohne Treffer.</summary>
    function RowAt(AX, AY: Integer; out ARow: TRow): Boolean;
    /// <summary>Takt des Zeitgebers: Tooltip ausblenden, wenn nichts aktiv ist, sonst verankern und Maus
    /// prüfen.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Verankert die Schichten an der Datei im oberen Editor, wenn sie neu vorn ist oder sich geändert
    /// hat.</summary>
    procedure Track;
    /// <summary>Schließt den Tooltip, wenn die Maus ihn verlassen hat; zeigt ihn, wenn sie lange genug auf dem Symbol
    /// ruht.</summary>
    procedure CheckHover;
    /// <summary>Zeigt den Tooltip der Schicht unter der Maus.</summary>
    procedure ShowTip;
    /// <summary>Blendet den Tooltip aus.</summary>
    procedure HideTip;
    /// <summary>Zeichnet nach der letzten Stufe der Rinne die Symbole der Schichten in die Zeile.</summary>
    procedure PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
    /// <summary>Mausbewegung im Editor: merkt das Symbol unter der Maus für den Tooltip.</summary>
    procedure EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
    /// <summary>Mausklick im Editor: blendet den Tooltip aus; Rechtsklick in die Rinne merkt die Zeile für das
    /// Kontextmenü.</summary>
    procedure EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  public
    /// <summary>AModuleLayers liefert die Schichten der Module (die Shell fragt die Registry); nach jeder
    /// Änderung ruft die Shell LayersChanged.</summary>
    constructor Create(const AModuleLayers: TAtlasGutterModuleLayers);
    destructor Destroy; override;
    /// <summary>Schichten neu sammeln: die der Module, dann die eigenen (Add).</summary>
    procedure LayersChanged;
    /// <summary>Schicht von Base anmelden. Die Reihenfolge bestimmt die Lage der Symbole.</summary>
    procedure Add(const ALayer: IAtlasGutterLayer);
    /// <summary>Editor neu zeichnen (etwa nach einer Änderung über einen Befehl).</summary>
    class procedure Invalidate; static;
    /// <summary>Rechteck des Symbols Nummer ASlot (0 = ganz links) in einer Rinnenzeile AGutter: senkrecht
    /// mittig, Höhe nach Zeile.</summary>
    class function IconRect(const AGutter: TRect; ASlot: Integer): TRect; static;
    /// <summary>Rechtsklick in die Rinne an ALine (0-basiert) von AFileName; gilt für die nächsten Befehle.</summary>
    class procedure RememberLine(const AFileName: string; ALine: Integer); static;
    /// <summary>Vergisst die Zeile des letzten Rechtsklicks in die Rinne.</summary>
    class procedure ForgetLine; static;
    /// <summary>Zeile des letzten Rechtsklicks in die Rinne, wenn er zu AFileName gehört und höchstens LineMs
    /// alt ist; vergisst ihn in jedem Fall (ein Klick gilt für einen Befehl).</summary>
    class function TakeLine(const AFileName: string; out ALine: Integer): Boolean; static;
  end;

implementation

uses
  System.UITypes,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Editor.CodeSnippet,
  Winapi.Windows,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Base.Platform.Elements,
  Atlas.ToolsApi.Editor.Refresh;

function LayerActive(const ALayer: IAtlasGutterLayer): Boolean;
begin
  Result := not TAtlasGuard.Disabled(ALayer.Feature) and ALayer.Wanted;
end;

/// <summary>Aktive Schichten neu verankern; mit AOnlyMarked nur die mit Markierungen in AFileName. True, wenn
/// eine Schicht verankert hat.</summary>
function TrackLayers(const ALayers: TArray<IAtlasGutterLayer>; const AFileName, AText: string;
  AOnlyMarked: Boolean): Boolean;
var
  mLayer: IAtlasGutterLayer;
begin
  Result := False;
  for mLayer in ALayers do
  begin
    if LayerActive(mLayer) then
      try
        if not AOnlyMarked or mLayer.HasMarks(AFileName) then
        begin
          Result := True;
          mLayer.Track(AFileName, AText, not AOnlyMarked);
        end;
      except
        on E: Exception do
          TAtlasGuard.Report(mLayer.Feature, E);
      end;
  end;
end;

/// <summary>Zeigt ALayer an der Zeile ein Symbol (gewollt, Markierung, nicht in .atlas ausgeblendet, #628)?</summary>
function LayerMarks(const ALayer: IAtlasGutterLayer; const AFileName: string; ALine: Integer;
  const ALineText: string; AHasText: Boolean): Boolean;
begin
  Result := ALayer.Wanted and ALayer.MarkAt(AFileName, ALine, ALineText, AHasText) and
    not TAtlasIdeElements.Hidden(ALayer.Element, AFileName, ALineText);
end;

/// <summary>Farben aus dem Grund der Rinne.</summary>
function GutterColors(ACanvas: TCanvas; const ARect: TRect; out ABack: TAtlasColor): TAtlasColors;
var
  mSample: COLORREF;
begin
  mSample := GetPixel(ACanvas.Handle, ARect.Left + 1, ARect.Top + 1);
  if mSample = CLR_INVALID then
  begin
    ABack := TAtlasColor(ColorToRGB(ACanvas.Brush.Color));
  end
  else
  begin
    ABack := TAtlasColor(mSample);
  end;
  Result := TAtlasColors.ForBackground(ABack);
end;

/// <summary>Symbol der Schicht zeichnen; Pinsel und Stift des Editors bleiben unverändert.</summary>
procedure PaintLayerIcon(const ALayer: IAtlasGutterLayer; ACanvas: TCanvas; const ARect: TRect;
  const AColors: TAtlasColors; ABack: TAtlasColor);
var
  mOldBrush: TBrush;
  mOldPen: TPen;
begin
  mOldBrush := TBrush.Create;
  try
    mOldBrush.Assign(ACanvas.Brush);
    mOldPen := TPen.Create;
    try
      mOldPen.Assign(ACanvas.Pen);
      ALayer.PaintIcon(ACanvas, ARect, AColors, ABack);
    finally
      ACanvas.Pen.Assign(mOldPen);
      mOldPen.Free;
    end;
  finally
    ACanvas.Brush.Assign(mOldBrush);
    mOldBrush.Free;
  end;
end;

{ TAtlasGutterLayer }

function TAtlasGutterLayer.TipLinks(const AFileName: string; ALine: Integer): TArray<string>;
begin
  Result := nil;
end;

procedure TAtlasGutterLayer.OpenLink(const AFileName: string; ALine, AIndex: Integer);
begin
  // Ohne Links nichts zu tun.
end;

function TAtlasGutterLayer.TipCode(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeGutterMarks.TEvents }

function TAtlasIdeGutterMarks.TEvents.AllowedEvents: TCodeEditorEvents;
begin
  Result := [cevPaintGutterEvents, cevMouseEvents];
end;

function TAtlasIdeGutterMarks.TEvents.AllowedGutterStages: TPaintGutterStages;
begin
  // Nur die letzte Stufe: Die Symbole liegen über dem, was die IDE gezeichnet hat.
  Result := [High(TPaintGutterStage)];
end;

{ TAtlasIdeGutterMarks }

constructor TAtlasIdeGutterMarks.Create(const AModuleLayers: TAtlasGutterModuleLayers);
var
  mServices: INTACodeEditorServices;
begin
  inherited Create;
  FIndex := -1;
  FHover.Layer := -1;
  FModuleLayers := AModuleLayers;
  FRows := TDictionary<Integer, TRow>.Create;
  FTip := TAtlasTitledTip.Create(nil);
  FEvents := TEvents.Create;
  FEventsRef := FEvents;
  FEvents.OnEditorPaintGutter := PaintGutter;
  FEvents.OnEditorMouseMove := EditorMouseMove;
  FEvents.OnEditorMouseDown := EditorMouseDown;
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    FIndex := mServices.AddEditorEventsNotifier(FEventsRef);
  end;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := 100;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  // Schichten der schon angemeldeten Module.
  LayersChanged;
end;

destructor TAtlasIdeGutterMarks.Destroy;
var
  mServices: INTACodeEditorServices;
begin
  FTimer.Free;
  // Erst abmelden, dann freigeben (#493).
  if (FIndex >= 0) and Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    mServices.RemoveEditorEventsNotifier(FIndex);
  end;
  if FEvents <> nil then
  begin
    FEvents.OnEditorPaintGutter := nil;
    FEvents.OnEditorMouseMove := nil;
    FEvents.OnEditorMouseDown := nil;
  end;
  FEventsRef := nil;
  FTip.OnLink := nil;
  FTip.Free;
  FRows.Free;
  FModuleLayers := nil;
  FLayers := nil;
  FOwn := nil;
  ForgetLine;
  inherited Destroy;
end;

procedure TAtlasIdeGutterMarks.LayersChanged;
begin
  // Gemerkte Zeilen und der Tooltip zeigen auf Schichten nach ihrer Nummer; nach einer Änderung gilt keine mehr.
  HideTip;
  if FTip <> nil then
  begin
    FTip.OnLink := nil;
  end;
  FHover.Active := False;
  FHover.Layer := -1;
  FLayers := nil;
  if Assigned(FModuleLayers) then
  begin
    FLayers := FModuleLayers();
  end;
  FLayers := FLayers + FOwn;
  if FRows <> nil then
  begin
    FRows.Clear;
  end;
  // Eine neue Schicht soll die Datei vorn sofort kennen.
  FTracker.Reset;
  Invalidate;
end;

function TAtlasIdeGutterMarks.AnyActive: Boolean;
var
  mLayer: IAtlasGutterLayer;
begin
  Result := False;
  for mLayer in FLayers do
  begin
    if LayerActive(mLayer) then
    begin
      Exit(True);
    end;
  end;
end;

function TAtlasIdeGutterMarks.GuardFeature: TAtlasFeature;
var
  mLayer: IAtlasGutterLayer;
begin
  // Fehler außerhalb einer Schicht (Puffer lesen, Tooltip) gehen an die erste aktive Schicht.
  for mLayer in FLayers do
  begin
    if LayerActive(mLayer) then
    begin
      Exit(mLayer.Feature);
    end;
  end;
  if Length(FLayers) > 0 then
  begin
    Result := FLayers[0].Feature;
  end
  else
  begin
    Result := TAtlasFeature.Notes;
  end;
end;

function TAtlasIdeGutterMarks.RowAt(AX, AY: Integer; out ARow: TRow): Boolean;
var
  mRow: TRow;
  mView: IOTAEditView;
begin
  ARow := Default(TRow);
  ARow.Line := -1;
  Result := False;
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  for mRow in FRows.Values do
  begin
    if PtInRect(mRow.Gutter, Point(AX, AY)) then
    begin
      // Nur, wenn die Zeile noch dort steht: gleiche Datei, nicht gescrollt.
      if not TPathKeys.Same(mRow.FileName, mView.Buffer.FileName) or (mRow.TopRow <> mView.TopRow) then
      begin
        Exit;
      end;
      ARow := mRow;
      Exit(True);
    end;
  end;
end;

procedure TAtlasIdeGutterMarks.Tick(Sender: TObject);
begin
  try
    if not AnyActive then
    begin
      HideTip;
      FHover.Active := False;
      if FShowing then
      begin
        FShowing := False;
        FRows.Clear;
        // Beim Wiedereinschalten die Datei vorn neu zuordnen.
        FTracker.Reset;
        Invalidate;
      end;
      Exit;
    end;
    Track;
    CheckHover;
  except
    on E: Exception do
      TAtlasGuard.Report(GuardFeature, E);
  end;
end;

procedure TAtlasIdeGutterMarks.Track;
var
  mView: IOTAEditView;
  mText: string;
begin
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or (mView.Buffer.FileName = '') then
  begin
    Exit;
  end;
  mText := TAtlasEditorSnapshots.Get(mView).Text;
  case FTracker.Step(mView.Buffer.FileName, mText, TThread.GetTickCount64) of
    TAtlasGutterTrackAction.NewFile:
      begin
        // Andere Datei vorn: gleich zuordnen, damit ihre Symbole erscheinen.
        FRows.Clear;
        HideTip;
        TrackLayers(FLayers, FTracker.FileName, mText, False);
        FShowing := True;
        Invalidate;
      end;
    // Nach der Tipp-Pause neu verankern; nur Dateien mit Markierungen kosten etwas. Auch ohne Bewegung neu
    // zeichnen: Die Zeile einer Markierung wurde vielleicht nur bearbeitet.
    TAtlasGutterTrackAction.Retrack:
      if TrackLayers(FLayers, FTracker.FileName, FTracker.Text, True) then
      begin
        Invalidate;
      end;
  end;
end;

procedure TAtlasIdeGutterMarks.CheckHover;
var
  mInside: Boolean;
  mStep: TAtlasSymbolTipStep;
begin
  if not FHover.Active then
  begin
    Exit;
  end;
  // Auch, wenn der Editor das Verlassen nicht meldet (Maus über dem Tooltip oder einem anderen Fenster).
  mInside := PtInRect(FHover.Screen, Mouse.CursorPos) or (FTip.IsShown and PtInRect(FTip.BoundsRect, Mouse.CursorPos));
  // Wait: Die Maus ist auf dem Weg in den Tooltip, er bleibt stehen.
  mStep := FHover.Leave.Step(mInside, FTip.IsShown, TThread.GetTickCount64);
  if mStep = TAtlasSymbolTipStep.Close then
  begin
    FHover.Active := False;
    HideTip;
  end
  else if (mStep = TAtlasSymbolTipStep.Stay) and not FTip.IsShown and
    (TThread.GetTickCount64 - FHover.Since >= cHoverMs) then
  begin
    ShowTip;
  end;
end;

procedure TAtlasIdeGutterMarks.ShowTip;
const
  cTipGap = 4;
var
  mLayer: IAtlasGutterLayer;
  mTitle, mText, mFileName: string;
  mLine: Integer;
  mAt: TPoint;
  mCode: TAtlasCodeSnippet;
begin
  if (FHover.Layer < 0) or (FHover.Layer > High(FLayers)) then
  begin
    FHover.Active := False;
    Exit;
  end;
  mLayer := FLayers[FHover.Layer];
  if not LayerActive(mLayer) or not mLayer.TipText(FHover.Row.FileName, FHover.Row.Line, mTitle, mText) then
  begin
    FHover.Active := False;
    Exit;
  end;
  FTip.GuardFeature := mLayer.Feature;
  mFileName := FHover.Row.FileName;
  mLine := FHover.Row.Line;
  // Ein Klick auf einen Link geht an die Schicht; danach schließt der Tooltip.
  FTip.OnLink :=
    procedure(AIndex: Integer)
    begin
      HideTip;
      FHover.Active := False;
      mLayer.OpenLink(mFileName, mLine, AIndex);
    end;
  TAtlasIdeStyle.Apply(FTip, FHover.Screen);
  mAt := Point(FHover.Screen.Right + cTipGap, FHover.Screen.Bottom + 2);
  // Codeausschnitt aus dem Text des letzten Blicks auf den oberen Editor (ungespeicherte Änderungen inklusive).
  if mLayer.TipCode(mFileName, mLine) and TPathKeys.Same(FTracker.FileName, mFileName) then
  begin
    mCode := TAtlasCodeSnippets.Cut(FTracker.Text, mLine);
    if not mCode.IsEmpty then
    begin
      if mCode.Title <> '' then
      begin
        mTitle := mTitle + ' · ' + mCode.Title;
      end;
      FTip.ShowCode(mTitle, mText, mCode, mAt);
      Exit;
    end;
  end;
  FTip.ShowNote(mTitle, mText, mLayer.TipLinks(mFileName, mLine), mAt);
end;


procedure TAtlasIdeGutterMarks.HideTip;
begin
  FHover.Leave.Reset;
  TAtlasTitledTip.HideShown(FTip);
end;


procedure TAtlasIdeGutterMarks.PaintGutter(const Rect: TRect; const Stage: TPaintGutterStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext);
var
  mRow: TRow;
  mIcon: TMark;
  mLineState: INTACodeEditorLineState;
  mLineText: string;
  mColors: TAtlasColors;
  mBack: TAtlasColor;
  mIndex: Integer;
  mLayer: IAtlasGutterLayer;
  mPrepared: Boolean;
begin
  if BeforeEvent or (Stage <> High(TPaintGutterStage)) or (Context = nil) or (Context.EditView = nil) then
  begin
    Exit;
  end;
  mRow := Default(TRow);
  mRow.FileName := Context.FileName;
  mRow.Line := Context.LogicalLineNum - 1;
  mRow.Gutter := Rect;
  mRow.TopRow := Context.EditView.TopRow;
  mLineState := Context.LineState;
  mLineText := '';
  if mLineState <> nil then
  begin
    mLineText := mLineState.Text;
  end;
  mColors := TAtlasColors.Light;
  mBack := 0;
  mPrepared := False;
  for mIndex := 0 to High(FLayers) do
  begin
    mLayer := FLayers[mIndex];
    try
      if not TAtlasGuard.Disabled(mLayer.Feature) and
        LayerMarks(mLayer, Context.FileName, mRow.Line, mLineText, mLineState <> nil) then
      begin
        // Farben einmal je Zeile aus dem Grund der Rinne.
        if not mPrepared then
        begin
          mColors := GutterColors(Context.Canvas, Rect, mBack);
          mPrepared := True;
        end;
        mIcon.Layer := mIndex;
        mIcon.Rect := IconRect(Rect, Length(mRow.Marks));
        PaintLayerIcon(mLayer, Context.Canvas, mIcon.Rect, mColors, mBack);
        mRow.Marks := mRow.Marks + [mIcon];
        TAtlasIdeElements.Painted(
          TAtlasIdeElements.Target(mLayer.Element, Context.FileName, mRow.Line, mLineText), mIcon.Rect, mRow.TopRow,
          Rect.Height);
      end;
    except
      // Zeichnen darf die IDE nie stören.
      on E: Exception do
        TAtlasGuard.Report(mLayer.Feature, E);
    end;
  end;
  FRows.AddOrSetValue(Context.EditorLineNum, mRow);
end;

procedure TAtlasIdeGutterMarks.EditorMouseMove(const Editor: TWinControl; Shift: TShiftState; X, Y: Integer);
var
  mRow: TRow;
  mIcon: TMark;
  mFound: Integer;
begin
  try
    mFound := -1;
    if not AnyActive then
    begin
      FHover.Active := False;
      HideTip;
      Exit;
    end;
    if RowAt(X, Y, mRow) then
    begin
      for mIcon in mRow.Marks do
      begin
        if PtInRect(mIcon.Rect, Point(X, Y)) then
        begin
          mFound := mIcon.Layer;
          Break;
        end;
      end;
    end;
    if mFound < 0 then
    begin
      // Auf dem Weg in den Tooltip: Er bleibt kurz stehen (CheckHover).
      CheckHover;
      Exit;
    end;
    if FHover.Active and (FHover.Layer = mFound) and TPathKeys.Same(FHover.Row.FileName, mRow.FileName) and
      (FHover.Row.Line = mRow.Line) then
    begin
      Exit;
    end;
    HideTip;
    FHover.Row := mRow;
    FHover.Layer := mFound;
    FHover.Active := True;
    FHover.Since := TThread.GetTickCount64;
    for mIcon in mRow.Marks do
    begin
      if mIcon.Layer = mFound then
      begin
        FHover.Screen := TRect.Create(Editor.ClientToScreen(mIcon.Rect.TopLeft),
          Editor.ClientToScreen(mIcon.Rect.BottomRight));
      end;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(GuardFeature, E);
  end;
end;

procedure TAtlasIdeGutterMarks.EditorMouseDown(const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  mRow: TRow;
begin
  try
    HideTip;
    FHover.Active := False;
    // Rechtsklick in die Rinne: Diese Zeile gilt für die Befehle im Kontextmenü.
    if (Button = mbRight) and AnyActive and RowAt(X, Y, mRow) and (mRow.Line >= 0) then
    begin
      RememberLine(mRow.FileName, mRow.Line);
    end
    else
    begin
      ForgetLine;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(GuardFeature, E);
  end;
end;

procedure TAtlasIdeGutterMarks.Add(const ALayer: IAtlasGutterLayer);
begin
  FOwn := FOwn + [ALayer];
  LayersChanged;
end;

class procedure TAtlasIdeGutterMarks.Invalidate;
begin
  TAtlasIdeEditorRefresh.InvalidateCurrent;
end;

class function TAtlasIdeGutterMarks.IconRect(const AGutter: TRect; ASlot: Integer): TRect;
begin
  Result := TAtlasGutterLayout.IconRect(AGutter, ASlot);
end;

class procedure TAtlasIdeGutterMarks.RememberLine(const AFileName: string; ALine: Integer);
begin
  FClick.Remember(AFileName, ALine, TThread.GetTickCount64);
end;

class procedure TAtlasIdeGutterMarks.ForgetLine;
begin
  FClick.Forget;
end;

class function TAtlasIdeGutterMarks.TakeLine(const AFileName: string; out ALine: Integer): Boolean;
begin
  Result := FClick.Take(AFileName, TThread.GetTickCount64, ALine);
end;

end.
