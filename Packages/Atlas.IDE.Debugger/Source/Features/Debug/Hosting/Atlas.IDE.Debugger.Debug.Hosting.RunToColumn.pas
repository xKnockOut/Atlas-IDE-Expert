/// <summary>Spalte „Bis hier ausführen“ im Rand (#851), solange das Programm angehalten ist.</summary>
/// <remarks>
/// Spalte „Bis hier ausführen“ im Rand (#851): Solange das Programm
/// angehalten ist und debug.runToClick an ist, steht rechts der Zeilennummern
/// eine schmale Spalte (TAtlasIdeDebugStopColumn); läuft das Programm wieder,
/// verschwindet sie.
/// - Unter dem Mauszeiger zeigt die Spalte ▶, wenn die Zeile ausführbaren Code
///   hat (IAtlasRunToCode auf dem Text des Editors).
/// - Klick: bis hier ausführen; Strg+Klick: dabei andere Haltepunkte
///   überspringen (TAtlasIdeRunTo.RunToLine). Rechtsklick merkt die Zeile für
///   die Befehle im Kontextmenü (TAtlasDebugHost.RememberGutterLine).
/// - Nach kurzem Verweilen ein Tooltip mit den Tastenhinweisen.
/// Gesichert über TAtlasFeature.Debugger. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.RunToColumn;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.IDE.Debugger.Debug.Contract.RunTo,
  Atlas.IDE.Debugger.Debug.Hosting.StopColumn,
  Atlas.IDE.Debugger.Debug.Hosting.StopColumnModel;

type
  TAtlasIdeRunToColumn = class(TAtlasIdeDebugStopColumn)
  private const
    cHoverMs = 400;
    cTextMs = 500;
  private class var
    FInstance: TAtlasIdeRunToColumn;
  private
    FHover: TAtlasDebugStopRow;
    FHovering: Boolean;
    FHoverSince: UInt64;
    FHoverScreen: TRect;
    // Text der oberen Datei für CodeLine, höchstens alle cTextMs gelesen.
    FCodeFile: string;
    FCodeText: string;
    FCode: IAtlasRunToCode;
    FCodeReadAt: UInt64;
    /// <summary>Liest den Text des obersten Editors neu, wenn es fällig ist.</summary>
    procedure ReadText;
    /// <summary>Ist Zeile ALine in AFileName eine Codezeile?</summary>
    function IsCode(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Prüft die Maus über der Spalte: verlassen oder Hinweis zeigen.</summary>
    procedure CheckHover;
    /// <summary>Maus hat die Spalte verlassen: Hinweis verbergen und neu zeichnen.</summary>
    procedure Leave;
  protected
    function Wanted: Boolean; override;
    procedure Tick; override;
    procedure Idle; override;
    procedure PaintRow(ACanvas: TCanvas; const ARow: TAtlasDebugStopRow); override;
    procedure EditorMouseDown(const AEditor: TWinControl; AButton: TMouseButton; AShift: TShiftState;
      AX, AY: Integer); override;
    procedure EditorMouseMove(const AEditor: TWinControl; AShift: TShiftState; AX, AY: Integer); override;
  public
    /// <summary>Legt die Spalte an, falls noch nicht geschehen.</summary>
    class procedure Install; static;
    /// <summary>Gibt die Spalte frei.</summary>
    class procedure Uninstall; static;
    /// <summary>Spalte angelegt?</summary>
    class function Installed: Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.RunTo,
  Atlas.IDE.Debugger.Debug.Hosting.Host;

const
  /// <summary>Abstand des Tooltips zur Zelle (Pixel).</summary>
  cTipGap = 4;

{ TAtlasIdeRunToColumn }

function TAtlasIdeRunToColumn.Wanted: Boolean;
begin
  Result := Registered and not TAtlasGuard.Disabled(TAtlasFeature.Debugger) and TAtlasIdeRunTo.Enabled and
    (TAtlasIdeDebugSession.StoppedThread <> nil);
end;

procedure TAtlasIdeRunToColumn.Idle;
begin
  Leave;
  FCodeFile := '';
end;

procedure TAtlasIdeRunToColumn.Tick;
begin
  ReadText;
  CheckHover;
end;

procedure TAtlasIdeRunToColumn.ReadText;
var
  mView: IOTAEditView;
  mText: string;
begin
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or
    not TAtlasDebugStopColumnFlow.ReadDue(TPathKeys.Same(FCodeFile, mView.Buffer.FileName),
      TThread.GetTickCount64, FCodeReadAt, cTextMs) then
  begin
    Exit;
  end;
  FCodeReadAt := TThread.GetTickCount64;
  mText := TAtlasEditorBuffer.Text(mView.Buffer);
  if TPathKeys.Same(FCodeFile, mView.Buffer.FileName) and (mText = FCodeText) then
  begin
    Exit;
  end;
  FCodeFile := mView.Buffer.FileName;
  FCodeText := mText;
  FCode := TAtlasDebugRunToSlot.Get.CodeOf(mText);
end;

function TAtlasIdeRunToColumn.IsCode(const AFileName: string; ALine: Integer): Boolean;
begin
  Result := TPathKeys.Same(AFileName, FCodeFile) and (FCode <> nil) and FCode.IsCode(ALine);
end;

procedure TAtlasIdeRunToColumn.PaintRow(ACanvas: TCanvas; const ARow: TAtlasDebugStopRow);
begin
  if TAtlasDebugStopColumnFlow.SameHover(FHovering, FHover, ARow) and IsCode(ARow.FileName, ARow.Line) then
  begin
    PaintArrow(ACanvas, ARow.Rect, False);
  end;
end;

procedure TAtlasIdeRunToColumn.EditorMouseMove(const AEditor: TWinControl; AShift: TShiftState; AX, AY: Integer);
var
  mRow: TAtlasDebugStopRow;
begin
  if not Wanted or not RowAt(AX, AY, False, mRow) or not IsCode(mRow.FileName, mRow.Line) then
  begin
    Leave;
    Exit;
  end;
  if TAtlasDebugStopColumnFlow.SameHover(FHovering, FHover, mRow) then
  begin
    Exit;
  end;
  HideTip;
  FHover := mRow;
  FHovering := True;
  FHoverSince := TThread.GetTickCount64;
  FHoverScreen := ScreenRect(AEditor, mRow);
  Invalidate;
end;

procedure TAtlasIdeRunToColumn.EditorMouseDown(const AEditor: TWinControl; AButton: TMouseButton;
  AShift: TShiftState; AX, AY: Integer);
var
  mRow: TAtlasDebugStopRow;
begin
  if not Wanted or not RowAt(AX, AY, False, mRow) then
  begin
    Exit;
  end;
  if AButton = mbRight then
  begin
    // Gilt für „Bis hier …“ und „Einmaliger Haltepunkt“ im Kontextmenü.
    TAtlasDebugHostSlot.Get.RememberGutterLine(mRow.FileName, mRow.Line);
  end
  else if (AButton = mbLeft) and IsCode(mRow.FileName, mRow.Line) then
  begin
    Leave;
    TAtlasIdeRunTo.RunToLine(mRow.FileName, mRow.Line, ssCtrl in AShift);
  end;
end;

procedure TAtlasIdeRunToColumn.CheckHover;
begin
  if not FHovering then
  begin
    Exit;
  end;
  // Maus hat die Zeile verlassen, ohne dass der Editor es gemeldet hat (anderes Fenster).
  if not PtInRect(FHoverScreen, Mouse.CursorPos) then
  begin
    Leave;
  end
  else if TAtlasDebugStopColumnFlow.TipDue(Tip.IsShown, TThread.GetTickCount64, FHoverSince, cHoverMs) then
  begin
    TAtlasIdeStyle.Apply(Tip, FHoverScreen);
    Tip.ShowNote(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.RunToTipTitle),
      TAtlasSteppingStrings.Fmt(TAtlasSteppingTextId.RunToTipText, [FHover.Line + 1]),
      Point(FHoverScreen.Right + cTipGap, FHoverScreen.Bottom + cTipGap div 2));
  end;
end;

procedure TAtlasIdeRunToColumn.Leave;
begin
  HideTip;
  if FHovering then
  begin
    FHovering := False;
    Invalidate;
  end;
end;

class procedure TAtlasIdeRunToColumn.Install;
begin
  if FInstance = nil then
  begin
    FInstance := TAtlasIdeRunToColumn.Create;
  end;
end;

class procedure TAtlasIdeRunToColumn.Uninstall;
begin
  FreeAndNil(FInstance);
end;

class function TAtlasIdeRunToColumn.Installed: Boolean;
begin
  Result := FInstance <> nil;
end;

end.
