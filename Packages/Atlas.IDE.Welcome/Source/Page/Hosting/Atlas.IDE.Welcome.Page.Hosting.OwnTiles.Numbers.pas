/// <summary>Eigene Kachel „Zahlen“: Fehler, Warnungen, Tests und offene TODOs des aktiven Projekts.</summary>
/// <remarks>
/// Ansicht der Art Numbers (#3807): große Zahlen mit Beschriftung darunter, nebeneinander und umbrechend. Fehler,
/// Warnungen und bestandene Tests in der Farbe ihrer Bedeutung; eine unbekannte Zahl ist „–“ und nennt den Grund im
/// Hinweis. Ohne offenes Projekt steht dort ein Text. Den Namen des Projekts nennt der Titel der Kachel; zeigt der
/// Rahmen ihn nicht (Willkommensseite der IDE), steht er über den Zahlen.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Numbers;

interface

uses
  System.Types,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Lines,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Panel;

type
  /// <summary>Zahlen des aktiven Projekts.</summary>
  TAtlasOwnTileNumbersPanel = class(TAtlasOwnTilePanel)
  public const
    /// <summary>Abstand zweier Zahlen nebeneinander (96 dpi).</summary>
    cCellGap = 24;
  private
    FCells: TArray<TAtlasOwnTileNumberCell>;
    FRects: TArray<TRect>;
    FValueHeight: Integer;
    FNamesProject: Boolean;
    /// <summary>ACanvas auf die Schrift der großen Zahlen (ABig) bzw. der Beschriftung stellen.</summary>
    procedure UseFont(ACanvas: TCanvas; ABig: Boolean);
    /// <summary>Farbe zur Bedeutung ATone.</summary>
    function ToneColor(ATone: TAtlasOwnTileTone): TColor;
  protected
    procedure ReadSource; override;
    function PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer; override;
    procedure PaintContent(ACanvas: TCanvas); override;
    function HintAt(AX, AY: Integer): string; override;
  public
    function TitleNote: string; override;
    /// <summary>Lage der Zahlen.</summary>
    property Rects: TArray<TRect> read FRects;
    /// <summary>Name des Projekts über den Zahlen, weil ihn kein Titel nennt; gilt ab dem nächsten UpdateContent.
    /// </summary>
    property NamesProject: Boolean read FNamesProject write FNamesProject;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Layout,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.Texts,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Große Zahlen sind sieben Viertel so hoch wie der Text.</summary>
  cBigNumerator = 7;
  cBigDenominator = 4;

{ TAtlasOwnTileNumbersPanel }

procedure TAtlasOwnTileNumbersPanel.ReadSource;
var
  mNumbers: TAtlasOwnTileNumbers;
  mText: string;
begin
  mNumbers := Source.Numbers;
  FCells := TAtlasOwnTileLines.Cells(mNumbers);
  mText := '';
  if FCells = nil then
  begin
    mText := TAtlasOwnTileStrings.Text(TAtlasOwnTileTextId.NumbersNoProject);
  end
  else if FNamesProject then
  begin
    mText := mNumbers.Project;
  end;
  SetMessage(TAtlasOwnTileLines.Hint(mText));
end;

procedure TAtlasOwnTileNumbersPanel.UseFont(ACanvas: TCanvas; ABig: Boolean);
begin
  ACanvas.Font.Assign(Font);
  if ABig then
  begin
    // Aus der Höhe statt der Punktgröße: Sie ist schon skaliert.
    ACanvas.Font.Height := Font.Height * cBigNumerator div cBigDenominator;
    ACanvas.Font.Style := [fsBold];
  end;
end;

function TAtlasOwnTileNumbersPanel.ToneColor(ATone: TAtlasOwnTileTone): TColor;
begin
  case ATone of
    TAtlasOwnTileTone.Failure:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
    TAtlasOwnTileTone.Warning:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
    TAtlasOwnTileTone.Success:
      Result := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
  else
    Result := TAtlasOwnTilePaint.Plain(Self);
  end;
end;

function TAtlasOwnTileNumbersPanel.PlaceContent(ACanvas: TCanvas; ATop: Integer): Integer;
var
  mWidths: TArray<Integer>;
  mIndex, mHeight: Integer;
begin
  Result := ATop;
  FRects := nil;
  if FCells = nil then
  begin
    Exit;
  end;
  mWidths := nil;
  SetLength(mWidths, Length(FCells));
  UseFont(ACanvas, True);
  FValueHeight := ACanvas.TextHeight('0');
  for mIndex := 0 to High(FCells) do
  begin
    mWidths[mIndex] := ACanvas.TextWidth(FCells[mIndex].Value);
  end;
  UseFont(ACanvas, False);
  for mIndex := 0 to High(FCells) do
  begin
    mWidths[mIndex] := Max(mWidths[mIndex], ACanvas.TextWidth(FCells[mIndex].Caption));
  end;
  mHeight := FValueHeight + ACanvas.TextHeight('Wg');
  FRects := TAtlasOwnTileLayout.Flow(mWidths, AreaAt(ATop, mHeight, cCellGap, cGap));
  Result := TAtlasOwnTileLayout.BottomOf(FRects, ATop) + ScaleValue(cGap);
end;

procedure TAtlasOwnTileNumbersPanel.PaintContent(ACanvas: TCanvas);
var
  mIndex: Integer;
  mValue, mCaption: TRect;
begin
  for mIndex := 0 to High(FRects) do
  begin
    mValue := FRects[mIndex];
    mValue.Bottom := mValue.Top + FValueHeight;
    mCaption := FRects[mIndex];
    mCaption.Top := mValue.Bottom;
    UseFont(ACanvas, True);
    TAtlasOwnTilePaint.Line(ACanvas, mValue, FCells[mIndex].Value, ToneColor(FCells[mIndex].Tone), False);
    UseFont(ACanvas, False);
    TAtlasOwnTilePaint.Line(ACanvas, mCaption, FCells[mIndex].Caption, TAtlasOwnTilePaint.Muted(Self), False);
  end;
end;

function TAtlasOwnTileNumbersPanel.HintAt(AX, AY: Integer): string;
var
  mIndex: Integer;
begin
  mIndex := TAtlasOwnTileLayout.IndexAt(FRects, AX, AY);
  if mIndex >= 0 then
  begin
    Result := FCells[mIndex].Hint;
  end
  else
  begin
    Result := inherited HintAt(AX, AY);
  end;
end;

function TAtlasOwnTileNumbersPanel.TitleNote: string;
begin
  Result := '';
  if FCells <> nil then
  begin
    Result := TAtlasOwnTileLines.KindText(TAtlasOwnTileKind.Numbers);
  end;
end;

end.
