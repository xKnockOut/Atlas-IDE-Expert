/// <summary>Eigene Kachel „Issues“: Treffer einer Abfrage mit Kennung, Titel und Status.</summary>
/// <remarks>
/// Ansicht der Art Query (#3807):
///   ATL-412   Absturz beim Speichern eines Formulars      Offen
///   ATL-409   Hover zeigt falschen Typ …          In Bearbeitung
///   + 7 weitere · Klick öffnet die Vorschau
/// Kennung in der Akzentfarbe, Titel ab einer festen Spalte und gekürzt, Status gedämpft rechts. Lädt die Kachel zum
/// ersten Mal, ist sie leer oder ging es schief, steht an der Stelle der Treffer ein Text, bei einem Fehler mit
/// „Wiederholen“ und „Bearbeiten …“; frühere Treffer bleiben darunter stehen.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Query;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel;

type
  /// <summary>Treffer einer Abfrage.</summary>
  TAtlasOwnTileQueryPanel = class(TAtlasOwnTilePanel)
  public const
    /// <summary>Höhe einer Zeile (96 dpi).</summary>
    cRowHeight = 20;
    /// <summary>Abstand zwischen Kennung, Titel und Status (96 dpi).</summary>
    cColumnGap = 16;
  private
    FRules: IAtlasWelcomeContinueRules;
    FHits: TAtlasOwnTileHits;
    FItems: TArray<TAtlasIssueQueryItem>;
    FFoot: string;
    FRows: TArray<TRect>;
    FFootRect: TRect;
    FKeyWidth: Integer;
    FRetryIndex: Integer;
    /// <summary>Zeile des Treffers AItem in ARect zeichnen.</summary>
    procedure PaintItem(ACanvas: TCanvas; const ARect: TRect; const AItem: TAtlasIssueQueryItem);
  protected
    procedure ReadSource; override;
    function PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer; override;
    procedure PaintContent(ACanvas: TCanvas); override;
    function HintAt(AX, AY: Integer): string; override;
    function IsLinkAt(AX, AY: Integer): Boolean; override;
    procedure ClickAt(AX, AY: Integer); override;
    procedure ButtonPressed(AIndex: Integer); override;
  public
    function TitleNote: string; override;
    /// <summary>Regeln für das Alter der Treffer; vor Source setzen.</summary>
    property Rules: IAtlasWelcomeContinueRules read FRules write FRules;
    /// <summary>Lage der Trefferzeilen.</summary>
    property Rows: TArray<TRect> read FRows;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Der Status nimmt höchstens ein Drittel der Zeile.</summary>
  cStateShares = 3;

/// <summary>Knopf mit der Beschriftung AText, ohne Hinweis.</summary>
function PlainButton(AText: TAtlasOwnTileTextId): TAtlasOwnTileButtonInfo;
begin
  Result := Default(TAtlasOwnTileButtonInfo);
  Result.Caption := TAtlasOwnTileStrings.Text(AText);
  Result.Known := True;
end;

{ TAtlasOwnTileQueryPanel }

procedure TAtlasOwnTileQueryPanel.ReadSource;
var
  mMessage: TAtlasOwnTileMessage;
  mButtons: TArray<TAtlasOwnTileButtonInfo>;
begin
  FHits := Source.Hits;
  mMessage := TAtlasOwnTileLines.QueryMessage(Source.Tile, FHits, Source.CanEdit);
  FFoot := TAtlasOwnTileLines.FootText(FHits);
  FItems := nil;
  if TAtlasOwnTileLines.ShowsItems(FHits) then
  begin
    FItems := FHits.Items;
  end;
  mButtons := nil;
  FRetryIndex := -1;
  if mMessage.Retry then
  begin
    FRetryIndex := 0;
    mButtons := [PlainButton(TAtlasOwnTileTextId.Retry)];
  end;
  if mMessage.Edit then
  begin
    SetLength(mButtons, Length(mButtons) + 1);
    mButtons[High(mButtons)] := PlainButton(TAtlasOwnTileTextId.Edit);
  end;
  SetMessage(mMessage);
  SetButtons(mButtons);
end;

function TAtlasOwnTileQueryPanel.PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer;
var
  mItem: TAtlasIssueQueryItem;
  mWidest: Integer;
begin
  Result := ATop;
  FRows := nil;
  FFootRect := TRect.Empty;
  if FItems = nil then
  begin
    Exit;
  end;
  mWidest := 0;
  for mItem in FItems do
  begin
    mWidest := Max(mWidest, ACanvas.TextWidth(mItem.Key));
  end;
  FKeyWidth := TAtlasOwnTileLayout.KeyWidth(mWidest, Width - 2 * ScaleValue(cIndent));
  FRows := TAtlasOwnTileLayout.Rows(Length(FItems), AreaAt(ATop, ScaleValue(cRowHeight), 0, 0));
  FFootRect := FRows[High(FRows)];
  FFootRect.Offset(0, ScaleValue(cRowHeight));
  Result := FFootRect.Bottom + ScaleValue(cGap) div 2;
end;

procedure TAtlasOwnTileQueryPanel.PaintContent(ACanvas: TCanvas);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FRows) do
  begin
    PaintItem(ACanvas, FRows[mIndex], FItems[mIndex]);
  end;
  TAtlasOwnTilePaint.Line(ACanvas, FFootRect, FFoot, TAtlasOwnTilePaint.Muted(Self), False);
end;

procedure TAtlasOwnTileQueryPanel.PaintItem(ACanvas: TCanvas; const ARect: TRect; const AItem: TAtlasIssueQueryItem);
var
  mKey, mTitle, mState: TRect;
begin
  mKey := ARect;
  mKey.Right := ARect.Left + FKeyWidth;
  mState := ARect;
  // Auch ein langer Status lässt dem Titel den größeren Teil.
  mState.Left := ARect.Right - Min(ACanvas.TextWidth(AItem.State), ARect.Width div cStateShares);
  mTitle := ARect;
  mTitle.Left := mKey.Right + ScaleValue(cColumnGap);
  mTitle.Right := Max(mTitle.Left, mState.Left - ScaleValue(cColumnGap));
  TAtlasOwnTilePaint.Line(ACanvas, mKey, AItem.Key, TColor(TAtlasUiTheme.WindowColors(Self).Accent), False);
  TAtlasOwnTilePaint.Line(ACanvas, mTitle, AItem.Title, TAtlasOwnTilePaint.Plain(Self), False);
  TAtlasOwnTilePaint.Line(ACanvas, mState, AItem.State, TAtlasOwnTilePaint.Muted(Self), True);
end;

function TAtlasOwnTileQueryPanel.HintAt(AX, AY: Integer): string;
var
  mIndex: Integer;
begin
  mIndex := TAtlasOwnTileLayout.IndexAt(FRows, AX, AY);
  if mIndex < 0 then
  begin
    Exit(inherited HintAt(AX, AY));
  end;
  Result := FItems[mIndex].Key + ' ' + FItems[mIndex].Title;
  if FItems[mIndex].State <> '' then
  begin
    Result := Result + TAtlasOwnTileLines.cSeparator + FItems[mIndex].State;
  end;
end;

function TAtlasOwnTileQueryPanel.IsLinkAt(AX, AY: Integer): Boolean;
begin
  Result := TAtlasOwnTileLayout.IndexAt(FRows, AX, AY) >= 0;
end;

procedure TAtlasOwnTileQueryPanel.ClickAt(AX, AY: Integer);
var
  mIndex: Integer;
begin
  mIndex := TAtlasOwnTileLayout.IndexAt(FRows, AX, AY);
  if mIndex >= 0 then
  begin
    Source.OpenIssue(FItems[mIndex].Key);
  end;
end;

procedure TAtlasOwnTileQueryPanel.ButtonPressed(AIndex: Integer);
begin
  if AIndex = FRetryIndex then
  begin
    Source.Refresh;
  end
  else
  begin
    Source.Edit;
  end;
end;

function TAtlasOwnTileQueryPanel.TitleNote: string;
begin
  Result := '';
  if Source <> nil then
  begin
    Result := TAtlasOwnTileLines.QueryNote(FHits, Source.NowUtc, FRules);
  end;
end;

end.
