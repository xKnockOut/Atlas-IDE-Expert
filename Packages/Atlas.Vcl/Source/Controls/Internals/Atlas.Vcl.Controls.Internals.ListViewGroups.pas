/// <summary>Zeichnet die Gruppenköpfe von TAtlasListView in Grund- und Textfarbe des Themas statt in der dunkelblauen
/// Systemfarbe.</summary>
/// <remarks>
/// Gruppenköpfe der Atlas-Liste (GroupView): Windows malt sie in seiner
/// Systemfarbe (dunkelblau) ohne den IDE-Stil, auf dunklem Grund kaum lesbar.
/// TAtlasListView bittet beim Zeichnen um die Gruppen (LVCDI_GROUP) und lässt
/// Kopf und Trennlinie hier in Grund und Schrift der Liste malen (Palette
/// ForWindow). Ausgelagert, damit TAtlasListView klein bleibt (metric-class-size).</remarks>
unit Atlas.Vcl.Controls.Internals.ListViewGroups;

interface

uses
  Winapi.CommCtrl,
  Winapi.Messages,
  System.UITypes,
  Vcl.ComCtrls;

type
  /// <summary>Ergebnis von TAtlasListGroups.PrePaint: weiterreichen, erledigt (Kopf gezeichnet) oder
  /// weiterreichen und danach die Einzelmeldungen anfordern.</summary>
  TAtlasGroupDraw = (gdPass, gdDone, gdNotifyItems);

  /// <summary>Farben eines Gruppenkopfs: Grund, Text und Trennlinie.</summary>
  TAtlasGroupHeaderColors = record
    Back: TColor;
    Text: TColor;
    Line: TColor;
  end;

  /// <summary>Farben, Text und Zeichnen der Gruppenköpfe einer TListView.</summary>
  TAtlasListGroups = class
  public
    /// <summary>Farben des Gruppenkopfs auf dem Grund ABack mit der Schrift AText (beide RGB): Text in der
    /// Schrift der Liste, Linie aus der Palette.</summary>
    class function HeaderColors(ABack, AText: TColor): TAtlasGroupHeaderColors; static;
    /// <summary>Überschrift der Gruppe mit der Kennung AGroupId in AList; '' ohne.</summary>
    class function HeaderText(AList: TListView; AGroupId: Integer): string; static;
    /// <summary>Kopf der Gruppe aus ADraw in AList selbst zeichnen (Text fett, danach eine Linie).</summary>
    class procedure PaintHeader(AList: TListView; const ADraw: TNMLVCustomDraw); static;
    /// <summary>NM_CUSTOMDRAW von AList in AMessage vor dem Zeichnen: Gruppenkopf selbst malen (gdDone),
    /// für die Vorstufe die Einzelmeldungen anfordern (gdNotifyItems), sonst gdPass.</summary>
    class function PrePaint(AList: TListView; var AMessage: TMessage): TAtlasGroupDraw; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  System.Classes, // Inline-Funktion TCollection.GetCount (H2443)
  System.Math,
  Vcl.Controls, // CN_NOTIFY
  Vcl.Graphics,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Einzug des Gruppenkopfs und Abstand zwischen Text und Linie, logische Pixel.</summary>
  cGroupIndent96 = 8;

{ TAtlasListGroups }

class function TAtlasListGroups.HeaderColors(ABack, AText: TColor): TAtlasGroupHeaderColors;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.ForWindow(TAtlasColor(ColorToRGB(ABack)), TAtlasColor(ColorToRGB(AText)));
  Result.Back := TColor(mColors.Surface);
  Result.Text := TColor(mColors.Text);
  Result.Line := TColor(mColors.Line);
end;

class function TAtlasListGroups.HeaderText(AList: TListView; AGroupId: Integer): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to AList.Groups.Count - 1 do
  begin
    if AList.Groups[mIndex].GroupID = AGroupId then
    begin
      Exit(AList.Groups[mIndex].Header);
    end;
  end;
end;

class procedure TAtlasListGroups.PaintHeader(AList: TListView; const ADraw: TNMLVCustomDraw);
var
  mCanvas: TCanvas;
  mColors: TAtlasGroupHeaderColors;
  mRect, mTextRect: TRect;
  mText: string;
  mIndent, mMiddle: Integer;
begin
  mRect := ADraw.rcText;
  if ListView_GetGroupRect(AList.Handle, Integer(ADraw.nmcd.dwItemSpec), LVGGR_HEADER, mRect) = 0 then
  begin
    mRect := ADraw.rcText;
  end;
  mColors := HeaderColors(TAtlasUiTheme.SystemColor(AList, AList.Color),
    TAtlasUiTheme.SystemColor(AList, AList.Font.Color));
  mText := HeaderText(AList, Integer(ADraw.nmcd.dwItemSpec));
  mIndent := TAtlasScaling.ToDevice(cGroupIndent96, AList.CurrentPPI);
  mCanvas := TCanvas.Create;
  try
    mCanvas.Handle := ADraw.nmcd.hdc;
    mCanvas.Brush.Style := bsSolid;
    mCanvas.Brush.Color := mColors.Back;
    mCanvas.FillRect(mRect);
    mCanvas.Font := AList.Font;
    mCanvas.Font.Style := [fsBold];
    mCanvas.Font.Color := mColors.Text;
    mCanvas.Brush.Style := bsClear;
    mTextRect := mRect;
    mTextRect.Left := mRect.Left + mIndent;
    mTextRect.Right := Min(mRect.Right, mTextRect.Left + mCanvas.TextWidth(mText));
    DrawText(mCanvas.Handle, PChar(mText), Length(mText), mTextRect,
      DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
    mMiddle := (mRect.Top + mRect.Bottom) div 2;
    if mTextRect.Right + 2 * mIndent < mRect.Right - mIndent then
    begin
      mCanvas.Pen.Color := mColors.Line;
      mCanvas.MoveTo(mTextRect.Right + mIndent, mMiddle);
      mCanvas.LineTo(mRect.Right - mIndent, mMiddle);
    end;
  finally
    mCanvas.Handle := 0;
    mCanvas.Free;
  end;
end;

class function TAtlasListGroups.PrePaint(AList: TListView; var AMessage: TMessage): TAtlasGroupDraw;
var
  mDraw: PNMLVCustomDraw;
begin
  // Gruppenköpfe selbst zeichnen: Windows nimmt dafür die Systemfarbe statt des IDE-Stils.
  Result := gdPass;
  if (AMessage.Msg <> CN_NOTIFY) or not AList.GroupView or (PNMHdr(AMessage.LParam)^.code <> NM_CUSTOMDRAW) then
  begin
    Exit;
  end;
  mDraw := PNMLVCustomDraw(AMessage.LParam);
  if mDraw^.nmcd.dwDrawStage <> CDDS_PREPAINT then
  begin
    Exit;
  end;
  if mDraw^.dwItemType <> LVCDI_GROUP then
  begin
    // Die Gruppen meldet die Liste nur, wenn auch die Einträge gemeldet werden.
    Result := gdNotifyItems;
    Exit;
  end;
  PaintHeader(AList, mDraw^);
  AMessage.Result := CDRF_SKIPDEFAULT;
  Result := gdDone;
end;

end.
