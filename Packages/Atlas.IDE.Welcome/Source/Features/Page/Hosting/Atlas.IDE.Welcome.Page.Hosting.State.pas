/// <summary>Zustandskachel „Atlas“: Zeilen mit Ampelpunkt, Text und Zusatz sowie die Knöpfe darunter.</summary>
/// <remarks>
/// Zustandskachel „Atlas“ der Willkommensseite (#754), ohne Open Tools API:
///   ● Server läuft                                   seit 19:02
///   ● Update 1.0.1 bereit                       installiert 1.0.0
///   ● Index: 1284 Units                           indiziert 18:40
///   ● Einrichtung: 5 von 6 erledigt
///   ● Diagnosemodus aus
///   [Server neu starten] [Einstellungen] [Log-Ordner öffnen] [Jetzt aktualisieren]
/// Je Zeile Ampelpunkt, Text und Zusatz rechts, selbst gezeichnet; der Tooltip
/// zeigt den vollen Text der Zeile im Statusfeld (#591). Zeilen mit Aktion
/// (Einrichtung öffnet die Prüfliste, Diagnosemodus das Diagnosefenster,
/// Update die Änderungen) sind anklickbar. „Jetzt aktualisieren“ erscheint
/// nur, wenn ein Update bereitsteht. Fehlt eine Zeile im Statusfeld, steht
/// hier eine neutrale Ersatzzeile (z. B. „Diagnosemodus aus“).
/// Daten und Aktionen kommen über IAtlasStateSource aus der IDE-Schicht;
/// Klicks gehen über die Nachrichtenschleife. Neu gezeichnet wird bei einer
/// Zustandsänderung (UpdateContent → Invalidate), nie per Zeitgeber.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.State;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type

  TAtlasWelcomeStateFrame = class(TAtlasWelcomeSectionFrame)
  public const
    cRowHeight = 22;
    cIndent = 8;
    cDotSize = 10;
    cButtonHeight = 24;
    cButtonGap = 6;
    cButtonPadding = 16;
  private
    FRules: IAtlasWelcomeStatusRules;
    FSource: IAtlasStateSource;
    FBox: TAtlasWelcomeCanvas;
    FBar: TPanel;
    FButtons: array[TAtlasStateButton] of TButton;
    FRows: TAtlasStateRows;
    FHintRow: Integer;
    FBarRows: Integer;
    /// <summary>Setzt die Quelle der Zeilen und füllt die Kachel neu.</summary>
    procedure SetSource(const AValue: IAtlasStateSource);
    /// <summary>Zeichnet alle Zeilen in den Farben des IDE-Themas.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Zeichnet die Zeile AIndex: Ampelpunkt, Text und Zusatz rechts bis ARight.</summary>
    procedure PaintRow(ACanvas: TCanvas; AIndex, ARight: Integer; ATextColor, AMutedColor: TColor);
    /// <summary>Maus über der Kachel: Zeiger und Tooltip nachführen.</summary>
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    /// <summary>Klick auf eine Zeile mit Aktion.</summary>
    procedure BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Klick auf einen der Knöpfe.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Leiste geändert: Knöpfe neu verteilen; bei anderer Reihenzahl die Höhe anpassen.</summary>
    procedure BarResize(Sender: TObject);
    /// <summary>Knöpfe von links nach rechts, bei zu wenig Breite in weiteren Reihen; Zahl der Reihen.</summary>
    function LayoutButtons: Integer;
    /// <summary>Obere Kante der Zeile ARow.</summary>
    function RowTop(ARow: Integer): Integer;
    /// <summary>Höhe der Leiste mit den Knöpfen.</summary>
    function BarHeight: Integer;
  protected
    function BodyHeight: Integer; override;
  public
    /// <summary>Leerer Bereich; die Ansicht entscheidet und formatiert nach ARules.</summary>
    constructor Create(AOwner: TComponent; const ARules: IAtlasWelcomeStatusRules); reintroduce;
    procedure UpdateContent; override;
    /// <summary>Zeile an Y (Koordinaten der Zeichenfläche); -1 = keine.</summary>
    function HitTest(AY: Integer): Integer;
    /// <summary>Klick auf eine Zeile wie mit der Maus (auch für Tests); nur Zeilen mit Aktion.</summary>
    procedure ClickRow(ARow: Integer);
    /// <summary>Klick auf einen Knopf wie mit der Maus (auch für Tests).</summary>
    procedure ClickButton(AButton: TAtlasStateButton);
    /// <summary>Text einer Zeile; Ersatztext, wenn die Zeile im Statusfeld fehlt.</summary>
    class function RowText(const ARow: TAtlasStateRow): string; static;
    /// <summary>Zusatz rechts; bei der Ersatzzeile „Diagnosemodus“ leer.</summary>
    class function DetailText(const ARow: TAtlasStateRow): string; static;
    /// <summary>Farbe des Ampelpunkts zum Zustand AState.</summary>
    class function DotColor(AState: TAtlasStatusState): TColor; static;
    /// <summary>Text des Knopfs AButton.</summary>
    class function ButtonCaption(AButton: TAtlasStateButton): string; static;
    /// <summary>Knopf (für Tests).</summary>
    [TestSeam]
    function Button(AButton: TAtlasStateButton): TButton;
    /// <summary>Quelle der Zeilen.</summary>
    property Source: IAtlasStateSource read FSource write SetSource;
    /// <summary>Gezeigte Zeilen.</summary>
    property Rows: TAtlasStateRows read FRows;
  end;

implementation

uses
  System.UITypes,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  Vcl.Themes,
  Atlas.Plugin.Product.Version,
  Atlas.IDE.Welcome.Page.Hosting.Texts;

const
  /// <summary>Abstand zwischen dem Text und dem rechtsbündigen Zusatz (logische Pixel bei 96 dpi).</summary>
  cDetailGap = 8;

{ TAtlasWelcomeStateFrame }

constructor TAtlasWelcomeStateFrame.Create(AOwner: TComponent; const ARules: IAtlasWelcomeStatusRules);
var
  mKind: TAtlasStateButton;
begin
  inherited Create(AOwner);
  FRules := ARules;
  FHintRow := -1;
  FBarRows := 1;
  FBar := TPanel.Create(Self);
  FBar.Parent := Body;
  FBar.Align := alBottom;
  FBar.BevelOuter := bvNone;
  FBar.ParentBackground := True;
  FBar.Height := BarHeight;
  for mKind := Low(TAtlasStateButton) to High(TAtlasStateButton) do
  begin
    FButtons[mKind] := TButton.Create(Self);
    FButtons[mKind].Parent := FBar;
    FButtons[mKind].Caption := ButtonCaption(mKind);
    FButtons[mKind].Tag := Ord(mKind);
    FButtons[mKind].OnClick := ButtonClick;
    // „Jetzt aktualisieren“ nur mit Update.
    FButtons[mKind].Visible := mKind <> TAtlasStateButton.Update;
  end;
  // Erst jetzt: Die Größenänderung ordnet die Knöpfe an.
  FBar.OnResize := BarResize;
  FBox := TAtlasWelcomeCanvas.Create(Self);
  FBox.Parent := Body;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnMouseUp := BoxMouseUp;
end;

procedure TAtlasWelcomeStateFrame.SetSource(const AValue: IAtlasStateSource);
begin
  FSource := AValue;
  UpdateContent;
end;

function TAtlasWelcomeStateFrame.BodyHeight: Integer;
var
  mRows: Integer;
begin
  mRows := Max(Length(FRows), 1);
  Result := mRows * ScaleValue(cRowHeight) + ScaleValue(cIndent) + BarHeight;
end;

procedure TAtlasWelcomeStateFrame.UpdateContent;
var
  mCount: Integer;
  mKind: TAtlasStateButton;
  mWanted: array[TAtlasStateButton] of Boolean;
  mChanged: Boolean;
begin
  mCount := Length(FRows);
  FRows := nil;
  if FSource <> nil then
  begin
    FRows := FSource.Rows;
  end;
  // Knöpfe nach den Zeilen: „Jetzt aktualisieren“ nur mit Update.
  for mKind := Low(TAtlasStateButton) to High(TAtlasStateButton) do
  begin
    mWanted[mKind] := False;
  end;
  for mKind in FRules.StateButtons(FRows) do
  begin
    mWanted[mKind] := True;
  end;
  mChanged := False;
  for mKind := Low(TAtlasStateButton) to High(TAtlasStateButton) do
  begin
    if FButtons[mKind].Visible <> mWanted[mKind] then
    begin
      FButtons[mKind].Visible := mWanted[mKind];
      mChanged := True;
    end;
  end;
  if mChanged then
  begin
    BarResize(FBar);
  end;
  FHintRow := -1;
  FBox.Invalidate;
  inherited;
  if mCount <> Length(FRows) then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasWelcomeStateFrame.BoxPaint(Sender: TObject);
var
  mCanvas: TCanvas;
  mIndex: Integer;
  mTextColor, mMutedColor: TColor;
begin
  mCanvas := FBox.Canvas;
  mCanvas.Font.Assign(Font);
  // Farben des IDE-Themas (hell oder dunkel).
  mTextColor := StyleServices(Self).GetSystemColor(clWindowText);
  mMutedColor := StyleServices(Self).GetSystemColor(clGrayText);
  for mIndex := 0 to High(FRows) do
  begin
    PaintRow(mCanvas, mIndex, FBox.Width - ScaleValue(cIndent), mTextColor, mMutedColor);
  end;
end;

procedure TAtlasWelcomeStateFrame.PaintRow(ACanvas: TCanvas; AIndex, ARight: Integer; ATextColor, AMutedColor: TColor);
var
  mLeft, mTop, mDot, mTextTop, mDetailWidth: Integer;
  mRow: TAtlasStateRow;
  mDetail: string;
  mTextRect: TRect;
  mText: string;
begin
  mRow := FRows[AIndex];
  mDot := ScaleValue(cDotSize);
  mTop := RowTop(AIndex);
  mLeft := ScaleValue(cIndent);
  mTextTop := mTop + (ScaleValue(cRowHeight) - ACanvas.TextHeight('Wg')) div 2;
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := DotColor(mRow.State);
  ACanvas.Pen.Color := ACanvas.Brush.Color;
  ACanvas.Ellipse(mLeft, mTop + (ScaleValue(cRowHeight) - mDot) div 2, mLeft + mDot,
    mTop + (ScaleValue(cRowHeight) - mDot) div 2 + mDot);
  ACanvas.Brush.Style := bsClear;
  Inc(mLeft, mDot + ScaleValue(TAtlasWelcomeRow.cDotGap));
  // Zusatz rechtsbündig in der gedämpften Farbe, Text davor gekürzt.
  mDetail := DetailText(mRow);
  mDetailWidth := 0;
  if mDetail <> '' then
  begin
    ACanvas.Font.Color := AMutedColor;
    mDetailWidth := ACanvas.TextWidth(mDetail);
    ACanvas.TextOut(ARight - mDetailWidth, mTextTop, mDetail);
    Inc(mDetailWidth, ScaleValue(cDetailGap));
  end;
  ACanvas.Font.Color := ATextColor;
  if mRow.HasAction then
  begin
    ACanvas.Font.Style := [fsUnderline];
  end
  else
  begin
    ACanvas.Font.Style := [];
  end;
  mTextRect := Rect(mLeft, mTextTop, Max(mLeft, ARight - mDetailWidth), mTextTop + ACanvas.TextHeight('Wg'));
  mText := RowText(mRow);
  ACanvas.TextRect(mTextRect, mText, [tfLeft, tfSingleLine, tfEndEllipsis, tfNoPrefix]);
  ACanvas.Font.Style := [];
end;

procedure TAtlasWelcomeStateFrame.BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mRow: Integer;
begin
  mRow := HitTest(Y);
  if (mRow >= 0) and FRows[mRow].HasAction then
  begin
    FBox.Cursor := crHandPoint;
  end
  else
  begin
    FBox.Cursor := crDefault;
  end;
  if mRow = FHintRow then
  begin
    Exit;
  end;
  FHintRow := mRow;
  if (mRow >= 0) and FRows[mRow].Present then
  begin
    FBox.Hint := FRows[mRow].Hint;
  end
  else
  begin
    FBox.Hint := '';
  end;
  Application.CancelHint;
end;

procedure TAtlasWelcomeStateFrame.BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  if Button = mbLeft then
  begin
    ClickRow(HitTest(Y));
  end;
end;

procedure TAtlasWelcomeStateFrame.ButtonClick(Sender: TObject);
begin
  ClickButton(TAtlasStateButton((Sender as TButton).Tag));
end;

procedure TAtlasWelcomeStateFrame.BarResize(Sender: TObject);
var
  mBarRows: Integer;
begin
  mBarRows := LayoutButtons;
  if mBarRows = FBarRows then
  begin
    Exit;
  end;
  // Mehr oder weniger Reihen Knöpfe: Der Frame „Atlas“ ordnet die Spalten neu.
  FBarRows := mBarRows;
  FBar.Height := BarHeight;
  HeightChanged;
end;

function TAtlasWelcomeStateFrame.LayoutButtons: Integer;
var
  mKind: TAtlasStateButton;
  mLeft, mTop, mWidth, mRight: Integer;
  mMeasure: TBitmap;
begin
  Result := 1;
  mLeft := ScaleValue(cIndent);
  mTop := ScaleValue(cButtonGap);
  mRight := FBar.ClientWidth - ScaleValue(cIndent);
  // Messen auf einer Bitmap: Der Frame hat beim Anlegen noch kein Fenster.
  mMeasure := TBitmap.Create;
  try
    mMeasure.Canvas.Font.Assign(Font);
    for mKind := Low(TAtlasStateButton) to High(TAtlasStateButton) do
    begin
      if not FButtons[mKind].Visible then
      begin
        Continue;
      end;
      mWidth := mMeasure.Canvas.TextWidth(FButtons[mKind].Caption) + 2 * ScaleValue(cButtonPadding);
      // Zu schmal: nächste Reihe (nicht für den ersten Knopf einer Reihe).
      if (mLeft > ScaleValue(cIndent)) and (mRight > 0) and (mLeft + mWidth > mRight) then
      begin
        mLeft := ScaleValue(cIndent);
        Inc(mTop, ScaleValue(cButtonHeight) + ScaleValue(cButtonGap));
        Inc(Result);
      end;
      FButtons[mKind].SetBounds(mLeft, mTop, mWidth, ScaleValue(cButtonHeight));
      Inc(mLeft, mWidth + ScaleValue(cButtonGap));
    end;
  finally
    mMeasure.Free;
  end;
end;

function TAtlasWelcomeStateFrame.RowTop(ARow: Integer): Integer;
begin
  Result := ScaleValue(cIndent) div 2 + ARow * ScaleValue(cRowHeight);
end;

function TAtlasWelcomeStateFrame.BarHeight: Integer;
begin
  Result := FBarRows * (ScaleValue(cButtonHeight) + ScaleValue(cButtonGap)) + ScaleValue(cButtonGap);
end;

function TAtlasWelcomeStateFrame.HitTest(AY: Integer): Integer;
begin
  Result := -1;
  if (AY < RowTop(0)) or (Length(FRows) = 0) then
  begin
    Exit;
  end;
  Result := (AY - RowTop(0)) div ScaleValue(cRowHeight);
  if Result > High(FRows) then
  begin
    Result := -1;
  end;
end;

procedure TAtlasWelcomeStateFrame.ClickRow(ARow: Integer);
var
  mSource: IAtlasStateSource;
  mId: string;
begin
  if (FSource = nil) or (ARow < 0) or (ARow > High(FRows)) or not FRows[ARow].HasAction then
  begin
    Exit;
  end;
  mSource := FSource;
  mId := FRows[ARow].Id;
  // Die Aktion öffnet Fenster oder ändert den Zustand: nicht im eigenen Mausereignis.
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.RunRow(mId);
    end);
end;

procedure TAtlasWelcomeStateFrame.ClickButton(AButton: TAtlasStateButton);
var
  mSource: IAtlasStateSource;
begin
  if FSource = nil then
  begin
    Exit;
  end;
  mSource := FSource;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.Run(AButton);
    end);
end;

class function TAtlasWelcomeStateFrame.RowText(const ARow: TAtlasStateRow): string;
begin
  if ARow.Present and (ARow.Text <> '') then
  begin
    Exit(ARow.Text);
  end;
  case ARow.Kind of
    TAtlasStateRowKind.Server:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateServerMissing);
    TAtlasStateRowKind.Version:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeStateVersion, [TAtlasPluginVersion.cVersion]);
    TAtlasStateRowKind.Index:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateIndexMissing);
    TAtlasStateRowKind.Setup:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateSetupMissing);
  else
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateDiagnosticOff);
  end;
end;

class function TAtlasWelcomeStateFrame.DetailText(const ARow: TAtlasStateRow): string;
begin
  Result := '';
  if ARow.Present then
  begin
    Result := ARow.Detail;
  end;
end;

class function TAtlasWelcomeStateFrame.DotColor(AState: TAtlasStatusState): TColor;
begin
  // Dieselben Töne wie die Marken der Projekte (#592).
  case AState of
    TAtlasStatusState.Green:
      Result := TAtlasWelcomeMarks.cGood;
    TAtlasStatusState.Yellow:
      Result := TAtlasWelcomeMarks.cWarning;
    TAtlasStatusState.Red:
      Result := TAtlasWelcomeMarks.cError;
  else
    Result := TAtlasWelcomeMarks.cNeutral;
  end;
end;

class function TAtlasWelcomeStateFrame.ButtonCaption(AButton: TAtlasStateButton): string;
begin
  case AButton of
    TAtlasStateButton.Restart:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateRestart);
    TAtlasStateButton.Settings:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateSettings);
    TAtlasStateButton.LogFolder:
      Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateLogFolder);
  else
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeStateUpdate);
  end;
end;

function TAtlasWelcomeStateFrame.Button(AButton: TAtlasStateButton): TButton;
begin
  Result := FButtons[AButton];
end;

end.
