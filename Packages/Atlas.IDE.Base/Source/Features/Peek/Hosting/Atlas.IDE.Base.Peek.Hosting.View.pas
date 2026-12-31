/// <summary>Fenster für Definition und Referenzen einblenden: Kopfzeile, Liste der Fundstellen und Code.</summary>
/// <remarks>
/// Fenster für Definition und Referenzen einblenden (#505), nur VCL:
/// - Nimmt dem Editor nie den Fokus (TAtlasPopupWindow, #410); Tasten kommen
///   über den Tastatur-Hook aus Atlas.IDE.Base.Peek.Hosting.Commands.
/// - Kopfzeile mit Titel und Tastenhinweis, bei mehreren Zielen links eine
///   Liste (Datei:Zeile, darunter der Auszug), rechts der Ausschnitt mit
///   Zeilennummern, Syntaxfarben, Editorschrift und Zoom (#445); die Zeilen
///   zeichnet TAtlasPeekPainter, gemeinsam mit dem Gegenstück (#2564).
/// - Klick in die Liste wählt, Doppelklick öffnet (OnOpen).</remarks>
unit Atlas.IDE.Base.Peek.Hosting.View;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Atlas.Plugin.Style.Syntax,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.Vcl.Popup.Window;

type
  TAtlasPeekWindow = class(TAtlasPopupWindow)
  private
    FView: TAtlasPeekView;
    FTokens: TArray<TAtlasTokens>;
    FTokensOf: Integer;
    FOnOpen: TNotifyEvent;
    /// <summary>Höhe einer Codezeile.</summary>
    function RowHeight: Integer;
    /// <summary>Höhe der Kopfzeile.</summary>
    function HeaderHeight: Integer;
    /// <summary>Breite der Liste der Fundstellen; 0 bei nur einer Fundstelle.</summary>
    function ListWidth: Integer;
    /// <summary>Höhe eines Eintrags der Liste: zwei Textzeilen.</summary>
    function EntryHeight: Integer;
    /// <summary>Oberkante der Liste unter dem Kopf.</summary>
    function ListTop: Integer;
    /// <summary>Oberster gezeigter Eintrag der Liste; Zeichnen und Maus rechnen damit.</summary>
    function TopEntry: Integer;
    /// <summary>Fläche des Codes rechts neben der Liste.</summary>
    function CodeRect: TRect;
    /// <summary>Setzt die Zahl der Zeilen einer Seite nach der Höhe der Codefläche.</summary>
    procedure UpdatePage;
    /// <summary>Färbt die Zeilen der gewählten Fundstelle ein, falls noch nicht geschehen.</summary>
    procedure PrepareTokens;
    /// <summary>Zeichnet die Kopfzeile mit Titel und Tastenhinweis.</summary>
    procedure PaintHeader;
    /// <summary>Zeichnet die Liste der Fundstellen; bei nur einer nichts.</summary>
    procedure PaintList;
    /// <summary>Zeichnet die Codezeilen der gewählten Fundstelle.</summary>
    procedure PaintCode;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Übernimmt AView (gibt das vorige frei) und zeigt es an ABounds (Bildschirm).</summary>
    procedure ShowView(AView: TAtlasPeekView; const ABounds: TRect);
    /// <summary>Schließt und gibt den Zustand frei.</summary>
    procedure Dismiss;
    /// <summary>Höhe des Fensters für ALines Codezeilen in der aktuellen Schrift.</summary>
    function HeightForLines(ALines: Integer): Integer;
    /// <summary>Nach einer Änderung an View (Auswahl, Scrollen) neu zeichnen.</summary>
    procedure ViewChanged;
    /// <summary>Eintrag der Liste an der Stelle (Client); -1 außerhalb.</summary>
    function EntryAt(const APoint: TPoint): Integer;
    /// <summary>Gezeigte Ansicht.</summary>
    property View: TAtlasPeekView read FView;
    /// <summary>Doppelklick in Liste oder Ausschnitt: die gewählte Stelle öffnen.</summary>
    property OnOpen: TNotifyEvent read FOnOpen write FOnOpen;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Peek.Hosting.Strings,
  Atlas.IDE.Base.Peek.Hosting.Painter,
  Atlas.Vcl.Popup.Accessibility;

const
  cPad = 8;
  cListMax = 300;
  /// <summary>Die Liste nimmt höchstens diesen Teil der Breite.</summary>
  cListShare = 3;
  /// <summary>Maße bei 96 dpi: Innenrand des Kopfs, Innenrand und Versatz eines Eintrags.</summary>
  cHeaderPad = 5;
  cEntryPad = 8;
  cEntryTop = 4;

{ TAtlasPeekWindow }

constructor TAtlasPeekWindow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTokensOf := -1;
  SetAccessible(cUiaToolTipControlType, TAtlasStrings.Text(TAtlasTextId.PeekDefinitionCommand));
end;

destructor TAtlasPeekWindow.Destroy;
begin
  FreeAndNil(FView);
  inherited Destroy;
end;

procedure TAtlasPeekWindow.Paint;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Surface);
  Canvas.FillRect(ClientRect);
  PaintHeader;
  PaintList;
  PaintCode;
  PaintBorder;
end;

procedure TAtlasPeekWindow.Resize;
begin
  inherited;
  UpdatePage;
end;

procedure TAtlasPeekWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mIndex: Integer;
begin
  inherited;
  if Button <> mbLeft then
  begin
    Exit;
  end;
  mIndex := EntryAt(Point(X, Y));
  if (mIndex >= 0) and (mIndex <> FView.Selected) then
  begin
    FView.Select(mIndex);
    ViewChanged;
  end;
end;

procedure TAtlasPeekWindow.DblClick;
begin
  inherited;
  if Assigned(FOnOpen) and (FView <> nil) and (FView.Count > 0) then
  begin
    FOnOpen(Self);
  end;
end;

function TAtlasPeekWindow.RowHeight: Integer;
begin
  Result := TAtlasPeekPainter.Create(Canvas, Colors, Font, UIFont, PPI).RowHeight;
end;

function TAtlasPeekWindow.HeaderHeight: Integer;
begin
  Canvas.Font.Assign(UIFont);
  Result := Canvas.TextHeight('Wg') + Scale(2 * cHeaderPad);
end;

function TAtlasPeekWindow.ListWidth: Integer;
begin
  Result := 0;
  if (FView <> nil) and (FView.Count > 1) then
  begin
    Result := Min(Scale(cListMax), ClientWidth div cListShare);
  end;
end;

function TAtlasPeekWindow.EntryHeight: Integer;
begin
  Canvas.Font.Assign(UIFont);
  Result := 2 * Canvas.TextHeight('Wg') + Scale(cEntryPad);
end;

function TAtlasPeekWindow.CodeRect: TRect;
begin
  Result := Rect(ListWidth + 1, HeaderHeight + 1, ClientWidth - 1, ClientHeight - 1);
end;

procedure TAtlasPeekWindow.UpdatePage;
begin
  if FView = nil then
  begin
    Exit;
  end;
  FView.PageRows := Max(1, CodeRect.Height div Max(1, RowHeight));
end;

procedure TAtlasPeekWindow.PrepareTokens;
begin
  if (FView = nil) or (FView.Count = 0) or (FTokensOf = FView.Selected) then
  begin
    Exit;
  end;
  FTokens := TAtlasPeekPainter.Tokens(FView.Current.Rows);
  FTokensOf := FView.Selected;
end;

procedure TAtlasPeekWindow.PaintHeader;
var
  mArea: TRect;
  mKeysHint: string;
  mHintWidth: Integer;
begin
  mArea := Rect(0, 0, ClientWidth, HeaderHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(mArea);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(0, mArea.Bottom);
  Canvas.LineTo(ClientWidth, mArea.Bottom);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(UIFont);
  mKeysHint := TAtlasPeekStrings.Text(TAtlasPeekTextId.KeysHint);
  Canvas.Font.Color := ToColor(Colors.Muted);
  mHintWidth := Canvas.TextWidth(mKeysHint);
  mArea.Inflate(-Scale(cPad), 0);
  if mHintWidth < mArea.Width div 2 then
  begin
    DrawText(Canvas.Handle, PChar(mKeysHint), Length(mKeysHint), mArea,
      DT_RIGHT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
    Dec(mArea.Right, mHintWidth + Scale(cPad));
  end;
  Canvas.Font.Color := ToColor(Colors.Text);
  Canvas.Font.Style := [fsBold];
  if FView <> nil then
  begin
    DrawText(Canvas.Handle, PChar(FView.Title), Length(FView.Title), mArea,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
  Canvas.Font.Style := [];
end;

function TAtlasPeekWindow.ListTop: Integer;
begin
  Result := HeaderHeight + 1;
end;

function TAtlasPeekWindow.TopEntry: Integer;
begin
  Result := FView.TopEntry((ClientHeight - ListTop) div EntryHeight);
end;

procedure TAtlasPeekWindow.PaintList;
var
  mWidth, mHeight, mIndex, mTop, mHalf: Integer;
  mArea, mLine: TRect;
  mEntry: TAtlasPeekEntry;
  mPlace: string;
begin
  mWidth := ListWidth;
  if mWidth = 0 then
  begin
    Exit;
  end;
  mHeight := EntryHeight;
  mArea := Rect(0, ListTop, mWidth, ClientHeight);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(Colors.Gutter);
  Canvas.FillRect(mArea);
  Canvas.Pen.Color := ToColor(Colors.Line);
  Canvas.MoveTo(mWidth, mArea.Top);
  Canvas.LineTo(mWidth, ClientHeight);
  Canvas.Font.Assign(UIFont);
  mHalf := Canvas.TextHeight('Wg');
  // Die gewählte Zeile bleibt sichtbar: bei langen Listen weiterschieben.
  mTop := TopEntry;
  for mIndex := mTop to FView.Count - 1 do
  begin
    mLine := Rect(0, mArea.Top + (mIndex - mTop) * mHeight, mWidth, mArea.Top + (mIndex - mTop + 1) * mHeight);
    if mLine.Top >= ClientHeight then
    begin
      Break;
    end;
    mEntry := FView.Entry(mIndex);
    if mIndex = FView.Selected then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := ToColor(Colors.Selection);
      Canvas.FillRect(mLine);
    end;
    Canvas.Brush.Style := bsClear;
    mLine.Inflate(-Scale(cPad), 0);
    mPlace := Format('%s:%d', [ExtractFileName(mEntry.Target.Place.FileName), mEntry.Target.Place.Line + 1]);
    Canvas.Font.Color := ToColor(Colors.Text);
    Canvas.Font.Style := [fsBold];
    mLine.Top := mLine.Top + Scale(cEntryTop);
    mLine.Bottom := mLine.Top + mHalf;
    DrawText(Canvas.Handle, PChar(mPlace), Length(mPlace), mLine,
      DT_LEFT or DT_TOP or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
    Canvas.Font.Style := [];
    Canvas.Font.Color := ToColor(Colors.Muted);
    mLine.Offset(0, mHalf);
    DrawText(Canvas.Handle, PChar(mEntry.Excerpt), Length(mEntry.Excerpt), mLine,
      DT_LEFT or DT_TOP or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
end;

procedure TAtlasPeekWindow.PaintCode;
var
  mPainter: TAtlasPeekPainter;
  mRows: TArray<TAtlasPeekRow>;
begin
  mRows := nil;
  PrepareTokens;
  if (FView <> nil) and (FView.Count > 0) then
  begin
    mRows := FView.Current.Rows;
  end;
  mPainter := TAtlasPeekPainter.Create(Canvas, Colors, Font, UIFont, PPI);
  if FView = nil then
  begin
    mPainter.PaintRows(CodeRect, nil, nil, 0, 0);
  end
  else
  begin
    mPainter.PaintRows(CodeRect, mRows, FTokens, FView.Top, FView.PageRows);
  end;
end;

procedure TAtlasPeekWindow.ShowView(AView: TAtlasPeekView; const ABounds: TRect);
begin
  if AView <> FView then
  begin
    FView.Free;
    FView := AView;
  end;
  FTokensOf := -1;
  FTokens := nil;
  ShowAt(ABounds);
  UpdatePage;
  Invalidate;
  if FView <> nil then
  begin
    Announce(FView.Title);
  end;
end;

procedure TAtlasPeekWindow.Dismiss;
begin
  HidePopup;
  FreeAndNil(FView);
  FTokens := nil;
  FTokensOf := -1;
end;

function TAtlasPeekWindow.HeightForLines(ALines: Integer): Integer;
begin
  Result := HeaderHeight + 2 + Max(1, ALines) * RowHeight;
end;

procedure TAtlasPeekWindow.ViewChanged;
begin
  UpdatePage;
  Invalidate;
  if (FView <> nil) and (FView.Count > 0) then
  begin
    Announce(ExtractFileName(FView.Current.Target.Place.FileName) + ' ' + FView.Current.Excerpt);
  end;
end;

function TAtlasPeekWindow.EntryAt(const APoint: TPoint): Integer;
begin
  Result := -1;
  if (FView = nil) or (ListWidth = 0) or (APoint.X >= ListWidth) or (APoint.Y < ListTop) then
  begin
    Exit;
  end;
  Result := TopEntry + (APoint.Y - ListTop) div EntryHeight;
  if Result >= FView.Count then
  begin
    Result := -1;
  end;
end;

end.
