/// <summary>Eingabefeld für die Beschriftung direkt im Designer (#748).</summary>
/// <remarks>
/// Randloses Fenster genau über dem Text der Komponente, in deren Schrift, mit Akzentrahmen; mindestens so breit wie
/// die Komponente, wächst beim Tippen.
///   ┌──────────────┐
///   │Name:|        │   Enter übernimmt, Esc verwirft, Tab/Umschalt+Tab
///   └──────────────┘   übernimmt und geht weiter, Strg+H: Text/TextHint.
/// Umschalt+Enter fügt bei mehrzeiligen Captions einen Zeilenumbruch ein. Ein
/// Klick daneben übernimmt. Tastenkürzel der IDE greifen während der Eingabe
/// nicht (IsShortCut); Strg+A/C/X/V/Z bedient das Feld selbst.
/// Basis ist TAtlasPopupForm (ohne Rahmen, Abo beim Themendienst): Bei einem
/// Wechsel des IDE-Themas holt das Feld Akzent und Grund neu. Rahmen und Feld
/// zeichnet nicht der VCL-Stil, sondern die Farben der Palette (StyleElements
/// leer), damit der Akzentrahmen sichtbar bleibt. Die Schrift übernimmt Name,
/// Größe und Stil der Komponente, die Farbe aber vom Thema: Der Grund ist die
/// Fläche des Themas, schwarzer Text wäre im dunklen Thema kaum lesbar.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.CaptionEditor;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Wie die Eingabe endet: verworfen, übernommen, übernommen und weiter (vor, zurück), übernommen
  /// und Text/TextHint getauscht.</summary>
  TAtlasCaptionEnd = (Cancel, Commit, CommitNext, CommitBack, Toggle);

  TAtlasCaptionDone = reference to procedure(AEnd: TAtlasCaptionEnd; const AText: string);

  TAtlasCaptionEditor = class(TAtlasPopupForm)
  private const
    cBorder = 2;
    cPadding = 12;
  private
    FLogic: TAtlasDesignerLogic;
    FMemo: TMemo;
    FOnDone: TAtlasCaptionDone;
    FOwnerWindow: HWND;
    FMultiLine: Boolean;
    FMinWidth: Integer;
    FMinHeight: Integer;
    FDone: Boolean;
    FPassChar: Boolean;
    /// <summary>Tasten: Enter, Tab und Esc beenden die Eingabe, Strg-Tasten bearbeiten.</summary>
    procedure MemoKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Schluckt die Zeichen von Tab, Enter und Esc.</summary>
    procedure MemoKeyPress(Sender: TObject; var AKey: Char);
    /// <summary>Text geändert: Feld wachsen lassen.</summary>
    procedure MemoChange(Sender: TObject);
    /// <summary>Fokus verloren: Eingabe übernehmen.</summary>
    procedure FormDeactivate(Sender: TObject);
    /// <summary>Beendet die Eingabe einmal mit AEnd.</summary>
    procedure Finish(AEnd: TAtlasCaptionEnd);
    /// <summary>Bearbeitungstaste AKey mit Strg (alles markieren, …).</summary>
    procedure EditKey(AKey: Word);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    /// <summary>Akzent, Grund und Textfarbe des neuen Themas.</summary>
    procedure ColorsChanged; override;
    /// <summary>Schrift der Komponente (AFont, darf nil sein) in der Textfarbe des Themas.</summary>
    procedure UseFont(AFont: TFont);
    /// <summary>Passt die Größe des Felds an den Text an.</summary>
    procedure Grow;
  public
    /// <summary>AOwnerWindow: Hauptfenster der IDE.</summary>
    constructor CreateEditor(AOwner: TComponent; AOwnerWindow: HWND; const AColors: TAtlasColors;
      ALogic: TAtlasDesignerLogic);
    function IsShortCut(var Message: TWMKey): Boolean; override;
    /// <summary>Über AScreen (Bildschirm) öffnen; AOnDone meldet das Ende genau einmal.</summary>
    procedure Open(const AScreen: TRect; AFont: TFont; AAlignment: TAlignment; const AText: string;
      AMultiLine: Boolean; const AOnDone: TAtlasCaptionDone);
    /// <summary>Eingabefeld.</summary>
    property Memo: TMemo read FMemo;
  end;

implementation

uses
  System.Math,
  Atlas.Vcl.Theme.Scaling;

{ TAtlasCaptionEditor }

constructor TAtlasCaptionEditor.CreateEditor(AOwner: TComponent; AOwnerWindow: HWND; const AColors: TAtlasColors;
  ALogic: TAtlasDesignerLogic);
begin
  FOwnerWindow := AOwnerWindow;
  // Lage setzt Open über dem Text der Komponente.
  inherited CreatePopup(AOwner, AColors);
  FLogic := ALogic;
  // Das Feld zeichnet Windows, nicht das Fenster: ohne Puffer wie ein gewöhnliches Eingabefeld.
  DoubleBuffered := False;
  StyleElements := [];
  TAtlasControlScaling.SetPadding(Self, cBorder, cBorder, cBorder, cBorder);
  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.Align := alClient;
  FMemo.BorderStyle := bsNone;
  FMemo.WantReturns := True;
  FMemo.WantTabs := True;
  FMemo.WordWrap := False;
  FMemo.ScrollBars := ssNone;
  FMemo.StyleElements := [];
  FMemo.OnKeyDown := MemoKeyDown;
  FMemo.OnKeyPress := MemoKeyPress;
  FMemo.OnChange := MemoChange;
  OnDeactivate := FormDeactivate;
  ColorsChanged;
end;

procedure TAtlasCaptionEditor.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP;
  Params.ExStyle := Params.ExStyle or WS_EX_TOOLWINDOW;
  // Liegt bündig über dem Text der Komponente: ohne den Schatten der Popups.
  Params.WindowClass.Style := Params.WindowClass.Style and not CS_DROPSHADOW;
  if FOwnerWindow <> 0 then
  begin
    Params.WndParent := FOwnerWindow;
  end;
end;

procedure TAtlasCaptionEditor.ColorsChanged;
begin
  // Der Akzent als Grund des Fensters ist der Rahmen um das Feld (Padding).
  Color := TColor(Colors.Accent);
  FMemo.Color := TColor(Colors.Surface);
  FMemo.Font.Color := TColor(Colors.Text);
end;

procedure TAtlasCaptionEditor.UseFont(AFont: TFont);
begin
  if AFont <> nil then
  begin
    FMemo.Font.Assign(AFont);
  end;
  // Der Grund ist die Fläche des Themas, nicht die Farbe der Komponente: Textfarbe passend dazu.
  FMemo.Font.Color := TColor(Colors.Text);
end;

function TAtlasCaptionEditor.IsShortCut(var Message: TWMKey): Boolean;
var
  mShift: TShiftState;
begin
  // Strg allein und Alt allein gehören hier dem Feld, nicht den Aktionen der IDE. Strg+Alt (AltGr) bleibt
  // frei für Zeichen wie @ oder €, Strg mit Pfeil-, Pos1-, Ende-, Rück- und Entf-Taste für das Feld.
  mShift := KeyDataToShiftState(Message.KeyData);
  Result := False;
  if (ssCtrl in mShift) and (ssAlt in mShift) then
  begin
    Exit;
  end;
  if (ssCtrl in mShift) and not (Message.CharCode in [VK_BACK, VK_END .. VK_DOWN, VK_DELETE]) then
  begin
    Result := True;
    EditKey(Message.CharCode);
  end
  else if ssAlt in mShift then
  begin
    Result := True;
  end;
end;

procedure TAtlasCaptionEditor.MemoKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  FPassChar := False;
  case AKey of
    VK_RETURN:
      if (ssShift in AShift) and FMultiLine then
      begin
        FPassChar := True;
      end
      else
      begin
        AKey := 0;
        Finish(TAtlasCaptionEnd.Commit);
      end;
    VK_ESCAPE:
      begin
        AKey := 0;
        Finish(TAtlasCaptionEnd.Cancel);
      end;
    VK_TAB:
      begin
        AKey := 0;
        if ssShift in AShift then
        begin
          Finish(TAtlasCaptionEnd.CommitBack);
        end
        else
        begin
          Finish(TAtlasCaptionEnd.CommitNext);
        end;
      end;
  end;
end;

procedure TAtlasCaptionEditor.MemoKeyPress(Sender: TObject; var AKey: Char);
begin
  if CharInSet(AKey, [#9, #13, #27]) and not FPassChar then
  begin
    AKey := #0;
  end;
  FPassChar := False;
end;

procedure TAtlasCaptionEditor.MemoChange(Sender: TObject);
begin
  Grow;
end;

procedure TAtlasCaptionEditor.FormDeactivate(Sender: TObject);
begin
  Finish(TAtlasCaptionEnd.Commit);
end;

procedure TAtlasCaptionEditor.Finish(AEnd: TAtlasCaptionEnd);
var
  mDone: TAtlasCaptionDone;
begin
  if FDone then
  begin
    Exit;
  end;
  FDone := True;
  mDone := FOnDone;
  FOnDone := nil;
  Hide;
  if Assigned(mDone) then
  begin
    mDone(AEnd, FMemo.Text);
  end;
end;

procedure TAtlasCaptionEditor.Grow;
var
  mBitmap: TBitmap;
  mLine, mText: string;
  mWidest, mLines: Integer;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.Canvas.Font.Assign(FMemo.Font);
    mWidest := 0;
    for mLine in FMemo.Lines do
    begin
      mWidest := Max(mWidest, mBitmap.Canvas.TextWidth(mLine));
    end;
    // Lines lässt die leere Zeile nach einem Umbruch am Ende weg, dort steht aber die Einfügemarke.
    mText := FMemo.Text;
    mLines := 1 + mText.CountChar(#10);
    ClientWidth := FLogic.Tool.InlineCaption.EditorWidth(FMinWidth, mWidest, MulDiv(cPadding, CurrentPPI, 96) +
      ScaleValue(2 * cBorder));
    ClientHeight := Max(FMinHeight, mLines * mBitmap.Canvas.TextHeight('Ag') +
      ScaleValue(2 * cBorder + 2));
  finally
    mBitmap.Free;
  end;
end;

procedure TAtlasCaptionEditor.EditKey(AKey: Word);
begin
  case AKey of
    Ord('A'):
      FMemo.SelectAll;
    Ord('C'):
      FMemo.CopyToClipboard;
    Ord('X'):
      FMemo.CutToClipboard;
    Ord('V'):
      FMemo.PasteFromClipboard;
    Ord('Z'):
      FMemo.Undo;
    Ord('H'):
      Finish(TAtlasCaptionEnd.Toggle);
  end;
end;

procedure TAtlasCaptionEditor.Open(const AScreen: TRect; AFont: TFont; AAlignment: TAlignment; const AText: string;
  AMultiLine: Boolean; const AOnDone: TAtlasCaptionDone);
var
  mBorder: Integer;
begin
  FOnDone := AOnDone;
  FDone := False;
  FPassChar := False;
  FMultiLine := AMultiLine;
  UseFont(AFont);
  FMemo.Alignment := AAlignment;
  FMemo.OnChange := nil;
  FMemo.Text := AText;
  FMemo.OnChange := MemoChange;
  // Der Rand (Padding) ist skaliert; das Feld liegt um ihn versetzt über dem Steuerelement.
  mBorder := ScaleValue(cBorder);
  FMinWidth := AScreen.Width + 2 * mBorder;
  FMinHeight := AScreen.Height + 2 * mBorder;
  SetBounds(AScreen.Left - mBorder, AScreen.Top - mBorder, FMinWidth, FMinHeight);
  Grow;
  Show;
  FMemo.SetFocus;
  FMemo.SelectAll;
end;

end.
