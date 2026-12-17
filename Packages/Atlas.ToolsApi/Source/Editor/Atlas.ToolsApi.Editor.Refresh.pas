/// <summary>Lässt den obersten Editor neu zeichnen, ohne dabei ein neues Editorfenster anzulegen (#1233).</summary>
/// <remarks>
/// Den obersten Editor neu zeichnen lassen, ohne ein Editorfenster anzulegen
/// (#1233): INTACodeEditorServices.InvalidateTopEditor legt ein neues
/// Editorfenster an, wenn keins offen ist. Beim Beenden baut die IDE die
/// Editorfenster vor den Packages ab; Funktionen, die beim Entladen den Editor
/// neu zeichnen ließen (z. B. DebugAccessViolation, DebugInlineValues), legten
/// so ein frisches EditWindow_0 an. Andere Experten hängen sich mit eigenen
/// Komponenten hinein (Beyond Compare: TBcEditorTabMenu); die IDE gab das
/// Fenster erst nach dem Entladen von deren DLL frei, Zugriffsverletzung in
/// rtl370 (Offset 133BE4). Während der Arbeit öffnete ein Neuzeichnen ohne
/// offenen Editor sonst ein leeres Editorfenster.
/// - Neu gezeichnet wird nur, solange ein Editorfenster (TEditWindow) besteht
///   und die IDE nicht beendet wird.
/// - Alle Dienste zeichnen den Editor nur hierüber neu;
///   Tools/Check-WindowHosts.ps1 prüft das.
/// TAtlasIdeEditorCover: oben im Editor überdeckte Zeilen (mitlaufender Kopf,
/// #506). Alle Zeichner malen in plsEndPaint, und die IDE ruft sie je Zeile in
/// der Reihenfolge ihrer Anmeldung auf, Module nach Base. Ihre Zeichnungen
/// (Werte beim Debuggen, Inlay-Hints, Code Lens, Markierungen, Fehlertexte,
/// Besitzhinweise) lagen deshalb über dem Kopf, sobald eine Zeile hinter ihm
/// verschwand. Statt einer Reihenfolge, die keiner in der Hand hat, fragt
/// jeder Zeichner vor dem Malen Covers und lässt überdeckte Zeilen aus. Wer
/// oben Zeilen überdeckt, meldet sich mit SetCovers an (heute nur der Kopf);
/// ohne Anmeldung ist nichts überdeckt.
/// TAtlasEditorCodeClip: Beschnitt auf die Codefläche für jeden Zeichner im
/// Editor (PaintLine, PaintText). Bei waagrechtem Bildlauf übergibt die IDE
/// Zeilen und Läufe ab dem linken Rand und beschneidet den DC nicht;
/// Fehlertext, Inlay-Hints, Marken hinter dem Zeilenende, Wellenlinien und
/// selbst gezeichnete Textläufe lägen sonst über Zeilennummern und
/// Rinnenspalten. Wer in eine Zeile zeichnet, beschneidet über Apply (in
/// seinem SaveDC/RestoreDC) oder Enter/Leave (Check-WindowHosts, code-clip).
/// Enter/Leave sichern nur den Beschnitt, nicht den ganzen DC: Wer über die
/// Canvas zeichnet und dabei Schrift oder Pinsel wechselt, bekäme sonst nach
/// RestoreDC einen Griff zurück, den die VCL inzwischen freigegeben hat. Hier
/// und nicht in einer eigenen Unit, weil fast alle Zeichner diese Unit schon
/// für Covers einbinden.
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.Refresh;

interface

uses
  System.Types,
  Winapi.Windows,
  ToolsAPI.Editor;

type
  /// <summary>True, wenn die Zeile ARect (Koordinaten des Editors) in der Ansicht, die AContext gerade zeichnet,
  /// überdeckt ist.</summary>
  TAtlasEditorCoverTest = reference to function(const ARect: TRect; const AContext: INTACodeEditorPaintContext):
    Boolean;

  TAtlasIdeEditorCover = class
  private class var
    FCovers: TAtlasEditorCoverTest;
  public
    /// <summary>Meldet an, wer oben Zeilen überdeckt; nil meldet ab.</summary>
    class procedure SetCovers(const ACovers: TAtlasEditorCoverTest); static;
    /// <summary>True, wenn die Zeile ARect von AContext überdeckt ist: Der Zeichner lässt sie aus.</summary>
    class function Covers(const ARect: TRect; const AContext: INTACodeEditorPaintContext): Boolean; static;
  end;

  TAtlasEditorCodeClip = record
  private
    FDC: HDC;
    /// <summary>Beschnitt des DC vor Enter; 0 nach Leave.</summary>
    FRegion: HRGN;
    FHadRegion: Boolean;
    FVisible: Boolean;
  public
    /// <summary>Codefläche der Zeile ARect von AContext; ohne Zeilenstand ARect.</summary>
    class function Area(const AContext: INTACodeEditorPaintContext; const ARect: TRect): TRect; static;
    /// <summary>Beschneidet ADC auf die Codefläche der Zeile ARect; der Aufrufer sichert den DC vorher
    /// (SaveDC/RestoreDC). False, wenn von der Zeile nichts sichtbar ist.</summary>
    class function Apply(ADC: HDC; const AContext: INTACodeEditorPaintContext; const ARect: TRect): Boolean;
      static;
    /// <summary>Merkt den Beschnitt des DC von AContext und beschneidet ihn auf die Codefläche der Zeile ARect;
    /// danach immer Leave (in finally).</summary>
    class function Enter(const AContext: INTACodeEditorPaintContext; const ARect: TRect): TAtlasEditorCodeClip;
      static;
    /// <summary>Stellt den Beschnitt von vor Enter wieder her.</summary>
    procedure Leave;
    /// <summary>Etwas von der Zeile ist sichtbar (sonst braucht nichts gezeichnet zu werden).</summary>
    property Visible: Boolean read FVisible;
  end;

  TAtlasIdeEditorRefresh = class
  public
    /// <summary>Steht ein Editorfenster, das neu gezeichnet werden kann (und die IDE wird nicht beendet)?</summary>
    class function EditorOpen: Boolean; static;
    /// <summary>InvalidateTopEditor, aber nur bei offenem Editorfenster.</summary>
    class procedure InvalidateTop(const AServices: INTACodeEditorServices); overload; static;
    /// <summary>Wie die Überladung für INTACodeEditorServices, für die Fassung mit Rinnenspalten.</summary>
    class procedure InvalidateTop(const AServices: INTACodeEditorServices280); overload; static;
    /// <summary>Nach Anfordern oder Abgeben einer Rinnenspalte: InvalidateTop und zusätzlich alle Editorflächen
    /// vollständig neu zeichnen. InvalidateTopEditor zeichnet nur die Zeilen neu; die Faltmarken der IDE vom
    /// alten Rinnenrand blieben stehen, bis ein Bildlauf alles neu malte (Doppelmarke beim Debuggen).</summary>
    class procedure InvalidateLayout(const AServices: INTACodeEditorServices280); static;
    /// <summary>Wie InvalidateTop, holt INTACodeEditorServices selbst; ohne Dienst nichts.</summary>
    class procedure RepaintTop; static;
    /// <summary>InvalidateTopEditorLogicalLine, aber nur bei offenem Editorfenster.</summary>
    class procedure InvalidateTopLine(const AServices: INTACodeEditorServices; ALogicalLine: Integer); static;
    /// <summary>InvalidateTop über die Editordienste der IDE; still, wenn es sie nicht gibt.</summary>
    class procedure InvalidateCurrent; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.EditorLines.CodeClip;

const
  cEditWindowClass = 'TEditWindow';
  cEditControlClass = 'TEditControl';

/// <summary>Zeichnet jedes TEditControl unterhalb von AParent vollständig neu (Rinne, Rand und Text).</summary>
procedure RedrawEditControls(AParent: TWinControl);
var
  mIndex: Integer;
  mChild: TControl;
begin
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mChild := AParent.Controls[mIndex];
    if not (mChild is TWinControl) then
    begin
      Continue;
    end;
    if mChild.ClassNameIs(cEditControlClass) and TWinControl(mChild).HandleAllocated then
    begin
      RedrawWindow(TWinControl(mChild).Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_FRAME);
    end
    else
    begin
      RedrawEditControls(TWinControl(mChild));
    end;
  end;
end;

{ TAtlasIdeEditorCover }

class procedure TAtlasIdeEditorCover.SetCovers(const ACovers: TAtlasEditorCoverTest);
begin
  FCovers := ACovers;
end;

class function TAtlasIdeEditorCover.Covers(const ARect: TRect; const AContext: INTACodeEditorPaintContext): Boolean;
begin
  Result := Assigned(FCovers) and (AContext <> nil) and FCovers(ARect, AContext);
end;

{ TAtlasEditorCodeClip }

class function TAtlasEditorCodeClip.Area(const AContext: INTACodeEditorPaintContext; const ARect: TRect): TRect;
var
  mLineState: INTACodeEditorLineState;
begin
  Result := ARect;
  mLineState := AContext.LineState;
  if mLineState <> nil then
  begin
    Result := TAtlasCodeClip.Visible(ARect, mLineState.CodeRect);
  end;
end;

class function TAtlasEditorCodeClip.Apply(ADC: HDC; const AContext: INTACodeEditorPaintContext;
  const ARect: TRect): Boolean;
var
  mArea: TRect;
begin
  mArea := Area(AContext, ARect);
  IntersectClipRect(ADC, mArea.Left, mArea.Top, mArea.Right, mArea.Bottom);
  Result := not mArea.IsEmpty;
end;

class function TAtlasEditorCodeClip.Enter(const AContext: INTACodeEditorPaintContext;
  const ARect: TRect): TAtlasEditorCodeClip;
begin
  Result.FDC := AContext.Canvas.Handle;
  Result.FRegion := CreateRectRgn(0, 0, 0, 0);
  // 1: eigener Beschnitt gesetzt, 0: keiner, -1: Fehler (dann wie keiner).
  Result.FHadRegion := GetClipRgn(Result.FDC, Result.FRegion) = 1;
  Result.FVisible := Apply(Result.FDC, AContext, ARect);
end;

procedure TAtlasEditorCodeClip.Leave;
begin
  if FRegion = 0 then
  begin
    Exit;
  end;
  if FHadRegion then
  begin
    SelectClipRgn(FDC, FRegion);
  end
  else
  begin
    SelectClipRgn(FDC, 0);
  end;
  DeleteObject(FRegion);
  FRegion := 0;
end;

{ TAtlasIdeEditorRefresh }

class function TAtlasIdeEditorRefresh.EditorOpen: Boolean;
var
  mIndex: Integer;
  mForm: TCustomForm;
begin
  if Application.Terminated or (Application.MainForm = nil) or
    (csDestroying in Application.MainForm.ComponentState) then
  begin
    Exit(False);
  end;
  for mIndex := 0 to Screen.CustomFormCount - 1 do
  begin
    mForm := Screen.CustomForms[mIndex];
    if SameText(mForm.ClassName, cEditWindowClass) and not (csDestroying in mForm.ComponentState) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class procedure TAtlasIdeEditorRefresh.InvalidateTop(const AServices: INTACodeEditorServices);
begin
  if (AServices <> nil) and EditorOpen then
  begin
    AServices.InvalidateTopEditor;
  end;
end;

class procedure TAtlasIdeEditorRefresh.InvalidateTop(const AServices: INTACodeEditorServices280);
begin
  if (AServices <> nil) and EditorOpen then
  begin
    AServices.InvalidateTopEditor;
  end;
end;

class procedure TAtlasIdeEditorRefresh.InvalidateLayout(const AServices: INTACodeEditorServices280);
var
  mIndex: Integer;
  mForm: TCustomForm;
begin
  InvalidateTop(AServices);
  if not EditorOpen then
  begin
    Exit;
  end;
  for mIndex := 0 to Screen.CustomFormCount - 1 do
  begin
    mForm := Screen.CustomForms[mIndex];
    if SameText(mForm.ClassName, cEditWindowClass) and not (csDestroying in mForm.ComponentState) then
    begin
      RedrawEditControls(mForm);
    end;
  end;
end;

class procedure TAtlasIdeEditorRefresh.RepaintTop;
var
  mEditors: INTACodeEditorServices;
begin
  if Supports(BorlandIDEServices, INTACodeEditorServices, mEditors) then
  begin
    InvalidateTop(mEditors);
  end;
end;

class procedure TAtlasIdeEditorRefresh.InvalidateTopLine(const AServices: INTACodeEditorServices;
  ALogicalLine: Integer);
begin
  if (AServices <> nil) and EditorOpen then
  begin
    AServices.InvalidateTopEditorLogicalLine(ALogicalLine);
  end;
end;

class procedure TAtlasIdeEditorRefresh.InvalidateCurrent;
var
  mServices: INTACodeEditorServices;
begin
  if Supports(BorlandIDEServices, INTACodeEditorServices, mServices) then
  begin
    InvalidateTop(mServices);
  end;
end;

end.
