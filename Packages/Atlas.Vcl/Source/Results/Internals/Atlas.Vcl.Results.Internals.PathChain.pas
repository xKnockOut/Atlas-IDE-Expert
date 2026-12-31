/// <summary>Gezeichnete Kette eines Wegs zwischen Symbolen: Knoten als Kästen, dazwischen Pfeile mit der
/// Kantenart.</summary>
/// <remarks>
/// Gezeichnete Kette eines Wegs zwischen Symbolen (#1117), reine VCL:
/// Knoten als Kästen mit Symbol und „Unit · Datei:Zeile“, dazwischen ein Pfeil
/// nach unten mit der Kantenart („ruft auf“, „setzt um“ …) und ihrer
/// Fundstelle; nur erschlossene Kanten (#1119) gestrichelt mit
/// „[erschlossen]“. Bei mehreren gleich langen Wegen je Weg eine Überschrift,
/// bei mehrdeutiger Angabe die Treffer als Kästen. Klick wählt eine Zeile,
/// Doppelklick oder Enter springt über OnOpen zur Fundstelle, ↑/↓ wählt.
/// Die Zeilen legt TAtlasSymbolPathAnswer.Rows fest; Texte in der Sprache der
/// Oberfläche (Kantenarten auch englisch). Das Steuerelement wächst mit
/// seinem Inhalt und steht in einer TScrollBox.</remarks>
unit Atlas.Vcl.Results.Internals.PathChain;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.SymbolPath.Model,
  Atlas.Text.TestSeam;

type
  TAtlasSymbolPathOpen = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  TAtlasSymbolPathChain = class(TCustomControl)
  private
    FAnswer: TAtlasSymbolPathAnswer;
    FRows: TArray<TAtlasSymbolPathRow>;
    FTops: TArray<Integer>;
    FHeights: TArray<Integer>;
    FSelected: Integer;
    FOnOpen: TAtlasSymbolPathOpen;
    /// <summary>AValue bei 96 dpi in Pixeln der Anzeige.</summary>
    function Px(AValue: Integer): Integer;
    /// <summary>Rechnet Lage und Höhe jeder Zeile.</summary>
    procedure Layout;
    /// <summary>Schreibzugriff auf Selected; außerhalb -1.</summary>
    procedure SetSelected(AValue: Integer);
    /// <summary>Springt zur gewählten Zeile.</summary>
    procedure OpenSelected;
    /// <summary>Zeichnet eine Kopfzeile AMain in ABox.</summary>
    procedure DrawHeader(const ABox: TRect; const AMain: string; const AColors: TAtlasColors);
    /// <summary>Zeichnet einen Knoten als Kasten; gewählt mit Auswahlfläche und Akzentrand.</summary>
    procedure DrawNode(const ABox: TRect; const AMain, ADetail: string; const AColors: TAtlasColors;
      ASelected: Boolean);
    /// <summary>Zeichnet einen Schritt als Pfeil nach unten; erschlossene Kanten gestrichelt.</summary>
    procedure DrawStep(const ABox: TRect; const AMain, ADetail: string; const AColors: TAtlasColors;
      AInferred, ASelected: Boolean);
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt die Antwort AAnswer und wählt die erste anspringbare Zeile.</summary>
    procedure SetAnswer(const AAnswer: TAtlasSymbolPathAnswer);
    /// <summary>Zeile unter dem Punkt (Client-Koordinaten), -1 ohne.</summary>
    function RowAt(AY: Integer): Integer;
    /// <summary>Oberkante und Höhe einer Zeile (nach Layout).</summary>
    function RowRect(AIndex: Integer): TRect;
    /// <summary>Text je Zeile wie gezeichnet, Haupt- und Nebenzeile mit „ · “ (für Tests).</summary>
    [TestSeam]
    function Lines: TArray<string>;
    /// <summary>Kantenart in der Sprache der Oberfläche: „ruft auf“, „umgesetzt von“, „verwendet
    /// (implementation)“ …; unbekannte Art: Text des Servers.</summary>
    class function StepCaption(const AStep: TAtlasSymbolPathStep): string; static;
    /// <summary>„Kunden.pas:12“ (1-basiert), '' ohne Datei.</summary>
    class function LocationText(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Hauptzeile und Nebenzeile einer Zeile.</summary>
    class procedure RowTexts(const AAnswer: TAtlasSymbolPathAnswer; const ARow: TAtlasSymbolPathRow;
      out AMain, ADetail: string); static;
    /// <summary>Statuszeile über der Kette: Schritte, Knoten und Dauer; kein Weg; Abbruch; Mehrdeutigkeit.
    /// </summary>
    class function StatusText(const AAnswer: TAtlasSymbolPathAnswer): string; static;
    /// <summary>Gezeigte Antwort.</summary>
    property Answer: TAtlasSymbolPathAnswer read FAnswer;
    /// <summary>Gezeigte Zeilen.</summary>
    property Rows: TArray<TAtlasSymbolPathRow> read FRows;
    /// <summary>Gewählte Zeile, -1 ohne.</summary>
    property Selected: Integer read FSelected write SetSelected;
    /// <summary>Springt zu einer Zeile.</summary>
    property OnOpen: TAtlasSymbolPathOpen read FOnOpen write FOnOpen;
    property Font;
    property TabStop default True;
  end;

implementation

uses
  System.UITypes,
  Winapi.Windows,
  System.Math,
  Vcl.Forms,
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.SymbolPath.Strings,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Logische Bildpunkte bei 96 dpi.</summary>
  cNodeHeight = 40;
  cStepHeight = 30;
  cHeaderHeight = 26;
  cMargin = 8;
  cArrowIndent = 24;
  /// <summary>Kasten eines Knotens: Rundung, Text oben und links; Abstand zwischen Treffern; Pfeilspitze, Text
  /// neben dem Pfeil und Abstand zur Erläuterung.</summary>
  cNodeRadius = 6;
  cNodeTextTop = 3;
  cNodeTextLeft = 8;
  cCandidateGap = 4;
  cArrowTip = 5;
  cStepTextLeft = 14;
  cDetailGap = 12;
  cDetailSeparator = ' · ';
  /// <summary>Beschriftung des Servers für „vom Typ“ (Feld, Variable → Typ).</summary>
  cServerOfType = 'vom Typ'; // german-ok: Kennung des Servers

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

/// <summary>AOn für die gewählte Zeile, sonst AOff.</summary>
function PickColor(ASelected: Boolean; AOn, AOff: TAtlasColor): TColor;
begin
  if ASelected then
  begin
    Result := ToColor(AOn);
  end
  else
  begin
    Result := ToColor(AOff);
  end;
end;

{ TAtlasSymbolPathChain }

constructor TAtlasSymbolPathChain.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  DoubleBuffered := True;
  FSelected := -1;
  Height := Px(cNodeHeight);
end;

procedure TAtlasSymbolPathChain.SetSelected(AValue: Integer);
var
  mBounds: TRect;
begin
  if (AValue < -1) or (AValue > High(FRows)) then
  begin
    AValue := -1;
  end;
  if FSelected = AValue then
  begin
    Exit;
  end;
  FSelected := AValue;
  Invalidate;
  // In der Scrollbox sichtbar halten.
  if (FSelected >= 0) and (Parent is TScrollingWinControl) then
  begin
    mBounds := RowRect(FSelected);
    if Top + mBounds.Top < 0 then
    begin
      TScrollingWinControl(Parent).VertScrollBar.Position := TScrollingWinControl(Parent).VertScrollBar.Position +
        Top + mBounds.Top;
    end
    else if Top + mBounds.Bottom > Parent.ClientHeight then
    begin
      TScrollingWinControl(Parent).VertScrollBar.Position := TScrollingWinControl(Parent).VertScrollBar.Position +
        Top + mBounds.Bottom - Parent.ClientHeight;
    end;
  end;
end;

procedure TAtlasSymbolPathChain.Paint;
var
  mColors: TAtlasColors;
  mIndex: Integer;
  mBox: TRect;
  mMain, mDetail: string;
  mRow: TAtlasSymbolPathRow;
begin
  mColors := TAtlasUiTheme.WindowColors(Self);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(mColors.Surface);
  Canvas.FillRect(ClientRect);
  Canvas.Font.Assign(Font);
  for mIndex := 0 to High(FRows) do
  begin
    mRow := FRows[mIndex];
    RowTexts(FAnswer, mRow, mMain, mDetail);
    mBox := RowRect(mIndex);
    case mRow.Kind of
      TAtlasSymbolPathRowKind.Header:
        DrawHeader(mBox, mMain, mColors);
      TAtlasSymbolPathRowKind.Node, TAtlasSymbolPathRowKind.Candidate:
        DrawNode(mBox, mMain, mDetail, mColors, mIndex = FSelected);
      TAtlasSymbolPathRowKind.Step:
        DrawStep(mBox, mMain, mDetail, mColors, mRow.Inferred, mIndex = FSelected);
    end;
  end;
  if Focused and (FSelected >= 0) then
  begin
    Canvas.DrawFocusRect(RowRect(FSelected));
  end;
end;

type
  /// <summary>Kantenart des Servers ohne Variante und ihr Text.</summary>
  TAtlasStepText = record
    Kind: string;
    Id: TAtlasSymbolPathTextId;
  end;

const
  cStepTexts: array[0..4] of TAtlasStepText = (
    (Kind: 'inherits'; Id: TAtlasSymbolPathTextId.SymbolPathEdgeInherits),
    (Kind: 'parameter'; Id: TAtlasSymbolPathTextId.SymbolPathEdgeParameter),
    (Kind: 'result'; Id: TAtlasSymbolPathTextId.SymbolPathEdgeResult),
    (Kind: 'calls'; Id: TAtlasSymbolPathTextId.SymbolPathEdgeCalls),
    (Kind: 'contains'; Id: TAtlasSymbolPathTextId.SymbolPathEdgeContains));
  cUsesTexts: array[Boolean] of TAtlasSymbolPathTextId = (TAtlasSymbolPathTextId.SymbolPathEdgeUses,
    TAtlasSymbolPathTextId.SymbolPathEdgeUsesImpl);
  cImplementsTexts: array[Boolean] of TAtlasSymbolPathTextId = (TAtlasSymbolPathTextId.SymbolPathEdgeImplements,
    TAtlasSymbolPathTextId.SymbolPathEdgeImplementedBy);
  cHasFieldTexts: array[Boolean] of TAtlasSymbolPathTextId = (TAtlasSymbolPathTextId.SymbolPathEdgeHasField,
    TAtlasSymbolPathTextId.SymbolPathEdgeOfType);

/// <summary>Text einer Kantenart ohne Variante; False bei unbekannter Art.</summary>
function SimpleStepText(const AKind: string; out AId: TAtlasSymbolPathTextId): Boolean;
var
  mEntry: TAtlasStepText;
begin
  for mEntry in cStepTexts do
  begin
    if mEntry.Kind = AKind then
    begin
      AId := mEntry.Id;
      Exit(True);
    end;
  end;
  AId := Default(TAtlasSymbolPathTextId);
  Result := False;
end;

procedure TAtlasSymbolPathChain.Resize;
begin
  inherited;
  Invalidate;
end;

function NodeDetail(const ANode: TAtlasSymbolPathNode): string;
var
  mLocation: string;
begin
  Result := '';
  if not ANode.IsUnit then
  begin
    Result := ANode.UnitName;
  end;
  mLocation := TAtlasSymbolPathChain.LocationText(ANode.FileName, ANode.Line);
  if mLocation <> '' then
  begin
    if Result <> '' then
    begin
      Result := Result + ' · ';
    end;
    Result := Result + mLocation;
  end;
  if ANode.Library_ then
  begin
    if Result <> '' then
    begin
      Result := Result + ' · ';
    end;
    Result := Result + TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathLibrary);
  end;
end;

procedure TAtlasSymbolPathChain.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mHit: Integer;
begin
  inherited;
  if Showing and CanFocus then
  begin
    SetFocus;
  end;
  mHit := RowAt(Y);
  if (mHit >= 0) and (FRows[mHit].Kind <> TAtlasSymbolPathRowKind.Header) then
  begin
    SetSelected(mHit);
  end;
end;

procedure TAtlasSymbolPathChain.DblClick;
begin
  inherited;
  OpenSelected;
end;

procedure TAtlasSymbolPathChain.KeyDown(var Key: Word; Shift: TShiftState);
var
  mNext: Integer;
begin
  inherited;
  case Key of
    VK_RETURN:
      begin
        OpenSelected;
        Key := 0;
      end;
    VK_DOWN, VK_UP:
      begin
        mNext := FSelected;
        repeat
          if Key = VK_DOWN then
          begin
            Inc(mNext);
          end
          else
          begin
            Dec(mNext);
          end;
        until (mNext < 0) or (mNext > High(FRows)) or (FRows[mNext].Kind <> TAtlasSymbolPathRowKind.Header);
        if (mNext >= 0) and (mNext <= High(FRows)) then
        begin
          SetSelected(mNext);
        end;
        Key := 0;
      end;
  end;
end;

procedure TAtlasSymbolPathChain.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  Layout;
end;

function TAtlasSymbolPathChain.Px(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

procedure TAtlasSymbolPathChain.Layout;
var
  mIndex, mTop: Integer;
begin
  SetLength(FTops, Length(FRows));
  SetLength(FHeights, Length(FRows));
  mTop := Px(cMargin);
  for mIndex := 0 to High(FRows) do
  begin
    FTops[mIndex] := mTop;
    case FRows[mIndex].Kind of
      TAtlasSymbolPathRowKind.Header:
        FHeights[mIndex] := Px(cHeaderHeight);
      TAtlasSymbolPathRowKind.Step:
        FHeights[mIndex] := Px(cStepHeight);
    else
      FHeights[mIndex] := Px(cNodeHeight);
    end;
    Inc(mTop, FHeights[mIndex]);
    // Treffer stehen ohne Pfeil untereinander, mit etwas Abstand.
    if FRows[mIndex].Kind = TAtlasSymbolPathRowKind.Candidate then
    begin
      Inc(mTop, Px(cCandidateGap));
    end;
  end;
  Height := mTop + Px(cMargin);
end;

procedure TAtlasSymbolPathChain.OpenSelected;
var
  mRow: TAtlasSymbolPathRow;
begin
  if (FSelected < 0) or (FSelected > High(FRows)) then
  begin
    Exit;
  end;
  mRow := FRows[FSelected];
  if (mRow.FileName = '') or not Assigned(FOnOpen) then
  begin
    Exit;
  end;
  FOnOpen(mRow.FileName, mRow.Line, mRow.Character);
end;

procedure TAtlasSymbolPathChain.DrawHeader(const ABox: TRect; const AMain: string; const AColors: TAtlasColors);
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := ToColor(AColors.Text);
  Canvas.Font.Style := [fsBold];
  Canvas.TextOut(ABox.Left, ABox.Top + (ABox.Height - Canvas.TextHeight(AMain)) div 2, AMain);
  Canvas.Font.Style := [];
end;

procedure TAtlasSymbolPathChain.DrawNode(const ABox: TRect; const AMain, ADetail: string;
  const AColors: TAtlasColors; ASelected: Boolean);
var
  mTextTop: Integer;
begin
  // Kasten: gewählt mit Auswahlfläche und Akzentrand.
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 1;
  if ASelected then
  begin
    Canvas.Brush.Color := ToColor(AColors.Selection);
    Canvas.Pen.Color := ToColor(AColors.Accent);
  end
  else
  begin
    Canvas.Brush.Color := ToColor(AColors.Gutter);
    Canvas.Pen.Color := ToColor(AColors.Line);
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.RoundRect(ABox.Left, ABox.Top, ABox.Right, ABox.Bottom, Px(cNodeRadius), Px(cNodeRadius));
  Canvas.Brush.Style := bsClear;
  mTextTop := ABox.Top + Px(cNodeTextTop);
  Canvas.Font.Color := ToColor(AColors.Text);
  Canvas.Font.Style := [fsBold];
  Canvas.TextRect(ABox, ABox.Left + Px(cNodeTextLeft), mTextTop, AMain);
  Canvas.Font.Style := [];
  Canvas.Font.Color := ToColor(AColors.Muted);
  Canvas.TextRect(ABox, ABox.Left + Px(cNodeTextLeft), mTextTop + Canvas.TextHeight('Ag') + Px(1), ADetail);
end;

procedure TAtlasSymbolPathChain.DrawStep(const ABox: TRect; const AMain, ADetail: string;
  const AColors: TAtlasColors; AInferred, ASelected: Boolean);
var
  mX, mBottom, mTip, mTextTop: Integer;
begin
  // Pfeil nach unten links, erschlossene Kanten gestrichelt (Breite 1, sonst zeichnet GDI durchgehend).
  mX := ABox.Left + Px(cArrowIndent);
  mBottom := ABox.Bottom - Px(2);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := Max(1, Px(2));
  if AInferred then
  begin
    Canvas.Pen.Style := psDash;
    Canvas.Pen.Width := 1;
  end;
  Canvas.Pen.Color := PickColor(ASelected, AColors.Accent, AColors.Muted);
  Canvas.MoveTo(mX, ABox.Top + Px(2));
  Canvas.LineTo(mX, mBottom);
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Width := 1;
  mTip := Px(cArrowTip);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Canvas.Pen.Color;
  Canvas.Polygon([Point(mX - mTip, mBottom - mTip), Point(mX + mTip, mBottom - mTip), Point(mX, mBottom)]);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := PickColor(ASelected, AColors.Accent, AColors.Text);
  mTextTop := ABox.Top + (ABox.Height - Canvas.TextHeight(AMain)) div 2;
  Canvas.TextOut(mX + Px(cStepTextLeft), mTextTop, AMain);
  if ADetail <> '' then
  begin
    Canvas.Font.Color := ToColor(AColors.Muted);
    Canvas.TextOut(mX + Px(cStepTextLeft) + Canvas.TextWidth(AMain) + Px(cDetailGap), mTextTop, ADetail);
  end;
end;

procedure TAtlasSymbolPathChain.SetAnswer(const AAnswer: TAtlasSymbolPathAnswer);
begin
  FAnswer := AAnswer;
  FRows := FAnswer.Rows;
  FSelected := -1;
  // Erste anspringbare Zeile wählen, damit Enter gleich etwas tut.
  if Length(FRows) > 0 then
  begin
    FSelected := 0;
    if FRows[0].Kind = TAtlasSymbolPathRowKind.Header then
    begin
      FSelected := Min(1, High(FRows));
    end;
  end;
  Layout;
  Invalidate;
end;

function TAtlasSymbolPathChain.RowAt(AY: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FRows) do
  begin
    if (AY >= FTops[mIndex]) and (AY < FTops[mIndex] + FHeights[mIndex]) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasSymbolPathChain.RowRect(AIndex: Integer): TRect;
begin
  Result := TRect.Empty;
  if (AIndex >= 0) and (AIndex <= High(FRows)) then
  begin
    Result := TRect.Create(Px(cMargin), FTops[AIndex], ClientWidth - Px(cMargin), FTops[AIndex] + FHeights[AIndex]);
  end;
end;

function TAtlasSymbolPathChain.Lines: TArray<string>;
var
  mRow: TAtlasSymbolPathRow;
  mMain, mDetail: string;
begin
  Result := nil;
  for mRow in FRows do
  begin
    RowTexts(FAnswer, mRow, mMain, mDetail);
    if mDetail = '' then
    begin
      Result := Result + [mMain];
    end
    else
    begin
      Result := Result + [mMain + cDetailSeparator + mDetail];
    end;
  end;
end;

class function TAtlasSymbolPathChain.StepCaption(const AStep: TAtlasSymbolPathStep): string;
var
  mId: TAtlasSymbolPathTextId;
begin
  if AStep.Kind = 'uses' then
  begin
    Result := TAtlasSymbolPathStrings.Text(cUsesTexts[AStep.Implementation_]);
  end
  else if AStep.Kind = 'implements' then
  begin
    Result := TAtlasSymbolPathStrings.Text(cImplementsTexts[AStep.Reverse]);
  end
  else if AStep.Kind = 'hasField' then
  begin
    // Der Server unterscheidet „hat Feld“ (Typ → Typ) und „vom Typ“ (Feld, Variable → Typ).
    Result := TAtlasSymbolPathStrings.Text(cHasFieldTexts[AStep.Caption = cServerOfType]);
  end
  else if SimpleStepText(AStep.Kind, mId) then
  begin
    Result := TAtlasSymbolPathStrings.Text(mId);
  end
  else
  begin
    Result := AStep.Caption;
  end;
end;

class function TAtlasSymbolPathChain.LocationText(const AFileName: string; ALine: Integer): string;
begin
  Result := '';
  if AFileName <> '' then
  begin
    Result := Format('%s:%d', [ExtractFileName(AFileName), ALine + 1]);
  end;
end;

class procedure TAtlasSymbolPathChain.RowTexts(const AAnswer: TAtlasSymbolPathAnswer;
  const ARow: TAtlasSymbolPathRow; out AMain, ADetail: string);
var
  mNode: TAtlasSymbolPathNode;
  mStep: TAtlasSymbolPathStep;
begin
  AMain := '';
  ADetail := '';
  case ARow.Kind of
    TAtlasSymbolPathRowKind.Header:
      AMain := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathRouteHeader, [ARow.Route + 1]);
    TAtlasSymbolPathRowKind.Node:
      begin
        mNode := AAnswer.Routes[ARow.Route].Nodes[ARow.Index];
        AMain := Format('%d  %s', [ARow.Index + 1, mNode.Caption]);
        ADetail := NodeDetail(mNode);
      end;
    TAtlasSymbolPathRowKind.Step:
      begin
        mStep := AAnswer.Routes[ARow.Route].Steps[ARow.Index];
        AMain := StepCaption(mStep);
        if mStep.Inferred then
        begin
          AMain := AMain + ' [' + TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathInferred) + ']';
        end;
        ADetail := LocationText(mStep.FileName, mStep.Line);
      end;
    TAtlasSymbolPathRowKind.Candidate:
      begin
        mNode := AAnswer.Candidates[ARow.Index];
        AMain := mNode.Caption;
        ADetail := NodeDetail(mNode);
      end;
  end;
end;

class function TAtlasSymbolPathChain.StatusText(const AAnswer: TAtlasSymbolPathAnswer): string;
begin
  case AAnswer.Status of
    TAtlasSymbolPathStatus.Found:
      begin
        if Length(AAnswer.Routes) > 1 then
        begin
          Result := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathFoundMany, [AAnswer.StepCount,
            Length(AAnswer.Routes),
            AAnswer.Visited, AAnswer.ElapsedMs]);
        end
        else
        begin
          Result := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathFound, [AAnswer.StepCount,
            AAnswer.Visited,
            AAnswer.ElapsedMs]);
        end;
        if AAnswer.MoreRoutes then
        begin
          Result := Result + TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathMoreRoutes);
        end;
        if AAnswer.CallsIncomplete then
        begin
          Result := Result + TAtlasSymbolPathStrings.Text(TAtlasSymbolPathTextId.SymbolPathCallsIncomplete);
        end;
      end;
    TAtlasSymbolPathStatus.NoPath:
      Result := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathNoPath, [AAnswer.MaxSteps,
        AAnswer.Visited]);
    TAtlasSymbolPathStatus.Aborted:
      Result := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathAborted, [AAnswer.SearchedSteps,
        AAnswer.Visited,
        AAnswer.AbortReason]);
    TAtlasSymbolPathStatus.Ambiguous:
      Result := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathAmbiguous, [AAnswer.Subject]);
  else
    Result := TAtlasSymbolPathStrings.Fmt(TAtlasSymbolPathTextId.SymbolPathNotFound, [AAnswer.Subject]);
  end;
end;

end.
