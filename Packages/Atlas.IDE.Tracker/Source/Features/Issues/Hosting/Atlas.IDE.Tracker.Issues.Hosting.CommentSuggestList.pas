/// <summary>Vorschlagsliste des Kommentarfelds: Zeilen mit Text, bei Personen mit Bild bzw. Initialen davor.
/// </summary>
/// <remarks>
/// Liste an der Schreibmarke des Kommentarfelds (#1278, #2455), reine VCL ohne Open Tools API:
///   (AB) @anna · Anna Berger
///   (AK) @andreas · Andreas Koch
/// - Zeilen zu Personen zeichnet die Liste selbst, den Kreis davor TAtlasAvatarPainter. Issues und, bei
///   ausgeschalteten Bildern (issues.avatars), auch Personen stehen in einer gewöhnlichen Liste, die Windows zeichnet.
///   Welche der beiden gilt, entscheidet jedes ShowRows neu.
/// - Der Text steht auch neben einem Bild in Items, damit Vorleseprogramme ihn finden.
/// - Trifft ein Bild ein, zeichnet die Liste nur neu; Auswahl und Bildlauf bleiben. Schaltet jemand die Bilder um,
///   meldet sie OnSwitched: Mit den Zeilen ändert sich ihre Höhe, und die Lage kennt nur der Besitzer.
/// Was die Zeilen bedeuten und was eine Wahl bewirkt, weiß TAtlasCommentSuggest.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentSuggestList;

interface

uses
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Vorschläge zum Wort an der Schreibmarke.</summary>
  TAtlasCommentSuggestList = class(TAtlasListBox)
  public const
    /// <summary>Durchmesser des Bilds bei 96 dpi.</summary>
    cMarkSize = 20;
  private
    /// <summary>Person je Zeile; leer in der gewöhnlichen Liste.</summary>
    FPeople: TArray<TAtlasTrackerUser>;
    /// <summary>Personenbilder waren beim letzten ShowRows eingeschaltet.</summary>
    FPicturesOn: Boolean;
    /// <summary>Siehe OnSwitched.</summary>
    FOnSwitched: TNotifyEvent;
    /// <summary>Bilder eingetroffen oder umgeschaltet: neu zeichnen bzw. OnSwitched rufen.</summary>
    procedure PicturesChanged;
    /// <summary>Höhe einer Zeile mit Bild.</summary>
    function RowHeight: Integer;
    /// <summary>Zeile Index zeichnen (OnDrawItem).</summary>
    procedure DrawListItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
  public
    /// <summary>Leere Liste; AOwner gibt sie frei.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeilen ARows zeigen, gewählt ist ASelected. APeople: Person je Zeile, leer bei Issues. Die Liste liegt
    /// schon auf einem Fenster; danach gilt ItemHeight.</summary>
    procedure ShowRows(const ARows: TArray<string>; const APeople: TArray<TAtlasTrackerUser>; ASelected: Integer);
    /// <summary>Zeile AIndex mit Bild und Text in ARect zeichnen; ohne diese Zeile nur die Fläche.</summary>
    procedure DrawRow(ACanvas: TCanvas; const ARect: TRect; AIndex: Integer; ASelected: Boolean);
    /// <summary>Quadrat für das Bild in der Zeile ARow.</summary>
    function MarkArea(const ARow: TRect): TRect;
    /// <summary>Platz für den Text neben dem Bild in der Zeile ARow.</summary>
    function TextArea(const ARow: TRect): TRect;
    /// <summary>Personenbilder sind seit ShowRows ein- bzw. ausgeschaltet worden, und die Liste ist zu sehen: Der
    /// Besitzer zeigt die Zeilen neu.</summary>
    property OnSwitched: TNotifyEvent read FOnSwitched write FOnSwitched;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars;

const
  /// <summary>Maße bei 96 dpi: Abstand vom Rand der Zeile und zwischen Bild und Text.</summary>
  cMarkGap = 4;
  /// <summary>Abstand über und unter dem Bild.</summary>
  cRowPadding = 2;

{ TAtlasCommentSuggestList }

constructor TAtlasCommentSuggestList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := False;
  OnDrawItem := DrawListItem;
  TAtlasAvatarPainter.Listen(Self, PicturesChanged);
end;

procedure TAtlasCommentSuggestList.PicturesChanged;
begin
  if Visible and (FPicturesOn <> TAtlasAvatarPainter.Enabled) and Assigned(FOnSwitched) then
  begin
    FOnSwitched(Self);
  end
  else
  begin
    Invalidate;
  end;
end;

function TAtlasCommentSuggestList.RowHeight: Integer;
begin
  Canvas.Font := Font;
  Result := Max(Canvas.TextHeight('Wg'), ScaleValue(cMarkSize)) + 2 * ScaleValue(cRowPadding);
end;

procedure TAtlasCommentSuggestList.ShowRows(const ARows: TArray<string>; const APeople: TArray<TAtlasTrackerUser>;
  ASelected: Integer);
var
  mRow: string;
begin
  FPeople := nil;
  FPicturesOn := TAtlasAvatarPainter.Enabled;
  if FPicturesOn then
  begin
    FPeople := APeople;
  end;
  // Vor den Zeilen: Mit dem Stil legt die VCL das Fenster der Liste neu an.
  if Length(FPeople) > 0 then
  begin
    Style := lbOwnerDrawFixed;
    ItemHeight := RowHeight;
  end
  else
  begin
    Style := lbStandard;
  end;
  Items.BeginUpdate;
  try
    Items.Clear;
    for mRow in ARows do
    begin
      Items.Add(mRow);
    end;
  finally
    Items.EndUpdate;
  end;
  ItemIndex := ASelected;
end;

function TAtlasCommentSuggestList.MarkArea(const ARow: TRect): TRect;
var
  mSize: Integer;
begin
  mSize := ScaleValue(cMarkSize);
  Result.Left := ARow.Left + ScaleValue(cMarkGap);
  Result.Top := ARow.Top + (ARow.Height - mSize) div 2;
  Result.Right := Result.Left + mSize;
  Result.Bottom := Result.Top + mSize;
end;

function TAtlasCommentSuggestList.TextArea(const ARow: TRect): TRect;
begin
  Result := ARow;
  Result.Left := MarkArea(ARow).Right + ScaleValue(cMarkGap);
  Result.Right := ARow.Right - ScaleValue(cMarkGap);
end;

procedure TAtlasCommentSuggestList.DrawRow(ACanvas: TCanvas; const ARect: TRect; AIndex: Integer;
  ASelected: Boolean);
var
  mText: string;
  mArea: TRect;
begin
  TAtlasUiTheme.RowColors(ACanvas, Self, ASelected, False);
  ACanvas.FillRect(ARect);
  if (AIndex < 0) or (AIndex > High(FPeople)) or (AIndex >= Items.Count) then
  begin
    Exit;
  end;
  TAtlasAvatarPainter.Paint(ACanvas, MarkArea(ARect), FPeople[AIndex], TAtlasUiTheme.Colors);
  mText := Items[AIndex];
  mArea := TextArea(ARect);
  ACanvas.Brush.Style := bsClear;
  DrawText(ACanvas.Handle, PChar(mText), Length(mText), mArea, DT_LEFT or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX or DT_END_ELLIPSIS);
  ACanvas.Brush.Style := bsSolid;
end;

procedure TAtlasCommentSuggestList.DrawListItem(Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState);
begin
  DrawRow(Canvas, Rect, Index, odSelected in State);
end;

end.
