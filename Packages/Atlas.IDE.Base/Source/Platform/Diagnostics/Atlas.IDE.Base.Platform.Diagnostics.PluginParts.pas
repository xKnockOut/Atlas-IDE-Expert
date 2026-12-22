/// <summary>Teile des Diagnose-Fensters: Reiterleiste, Belegungsleiste, Tabellenseite und Kontextmenü.</summary>
/// <remarks>
/// Teile des Diagnose-Fensters, reine VCL:
/// - TAtlasDiagnosticTabs: gezeichnete Reiterleiste (braucht vor dem Zeigen
///   kein Fenster, anders als TTabControl.Tabs). Ist das Fenster schmaler als
///   die Reiter zusammen, stehen sie in mehreren Zeilen, damit jeder zu
///   erreichen bleibt.
/// - TAtlasDiagnosticBar: Belegung des Hauptthreads (Verlauf der letzten 60 s
///   und Mittel), Schwelle, Anhalten/Weiter, Zurücksetzen, Bericht kopieren und
///   ein kurzer Hinweis. Passen Angaben und Knöpfe nicht nebeneinander (das
///   Fenster in seiner Startgröße), stehen die Knöpfe in einer zweiten Zeile,
///   statt über Verlauf und Schwelle zu liegen.
/// - TAtlasTablePage: eine Seite mit Kopfzeile und Tabelle (Server,
///   Hintergrund, Hänger), auf Wunsch mit einem Knopf unter der Tabelle
///   („Auswerten“ auf dem Reiter Hänger, #3636).
/// - TAtlasFeatureMenu: Kontextmenü der Funktionen (nur diese zeigen, alle
///   zeigen, bis zum Neustart ausschalten, Zeile kopieren).</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PluginParts;

interface

uses
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.IDE.Base.Platform.Diagnostics.Grid,
  Atlas.Plugin.Diagnostics.Strings;

type
{$SCOPEDENUMS ON}
  /// <summary>Reiter des Diagnose-Fensters in ihrer Reihenfolge.</summary>
  TAtlasDiagnosticPage = (MainThread, Modules, Server, Background, Hangs, Completion, Stability);
{$SCOPEDENUMS OFF}

  TAtlasDiagnosticTabs = class(TPaintBox)
  private
    FRects: array[TAtlasDiagnosticPage] of TRect;
    FActive: TAtlasDiagnosticPage;
    FColors: TAtlasColors;
    FOnChange: TNotifyEvent;
    /// <summary>Setzt den aktiven Reiter und zeichnet neu.</summary>
    procedure SetActive(AValue: TAtlasDiagnosticPage);
    /// <summary>Setzt die Farben und zeichnet neu.</summary>
    procedure SetColors(const AValue: TAtlasColors);
    /// <summary>Verteilt die Reiter auf so viele Zeilen wie nötig und setzt die Höhe der Leiste danach.</summary>
    procedure Arrange;
    /// <summary>Schrift geändert: Reiter neu verteilen.</summary>
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
  protected
    /// <summary>Verteilt die Reiter bei jeder neuen Breite.</summary>
    procedure Resize; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Beschriftung des Reiters APage.</summary>
    class function Caption(APage: TAtlasDiagnosticPage): string; static;
    /// <summary>Fläche des Reiters APage in der Leiste.</summary>
    function TabRect(APage: TAtlasDiagnosticPage): TRect;
    /// <summary>Reiter an der Stelle AX, AY; False daneben.</summary>
    function PageAt(AX, AY: Integer; out APage: TAtlasDiagnosticPage): Boolean;
    /// <summary>Aktiver Reiter.</summary>
    property Active: TAtlasDiagnosticPage read FActive write SetActive;
    /// <summary>Farben der Reiterleiste.</summary>
    property Colors: TAtlasColors read FColors write SetColors;
    /// <summary>Nach einem Klick auf einen anderen Reiter.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  /// <summary>Verlauf der Belegung: immer 60 Sekunden breit, neueste rechts; 0 % unten, 100 % oben.</summary>
  TAtlasBusySpark = class(TPaintBox)
  private
    FColors: TAtlasColors;
    FValues: TArray<Double>;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Belegung je Sekunde in Prozent, älteste zuerst.</summary>
    procedure SetValues(const AValues: TArray<Double>);
    /// <summary>Setzt die Farben und zeichnet neu.</summary>
    procedure SetColors(const AColors: TAtlasColors);
  end;

  TAtlasDiagnosticBar = class(TPanel)
  private
    FButtons: TPanel;
    FSpark: TAtlasBusySpark;
    FBusy: TLabel;
    FThreshold: TLabel;
    FPause: TButton;
    FReset: TButton;
    FCopy: TButton;
    FNote: TLabel;
    FPaused: Boolean;
    FOnPause: TProc<Boolean>;
    FOnReset: TProc;
    FOnCopy: TProc;
    FArranging: Boolean;
    /// <summary>Breite der Knöpfe nebeneinander; in der zweiten Zeile ist FButtons so breit wie die Leiste.</summary>
    FButtonsWidth: Integer;
    /// <summary>Neuer Knopf mit dem Text AId rechts in der Knopfleiste, der AClick auslöst.</summary>
    function NewButton(AId: TAtlasDiagnosticsTextId; AClick: TNotifyEvent): TButton;
    /// <summary>Neue Beschriftung links in der Leiste.</summary>
    function NewLabel: TLabel;
    /// <summary>Höhe einer Zeile der Leiste.</summary>
    function RowHeight: Integer;
    /// <summary>Breite der Angaben links; ein leerer Hinweis braucht keinen Platz.</summary>
    function InfoWidth: Integer;
    /// <summary>Ordnet Angaben und Knöpfe in einer oder zwei Zeilen an.</summary>
    procedure Arrange;
    /// <summary>Knopf zum Anhalten bzw. Weitermachen: reicht den neuen Zustand an OnPause.</summary>
    procedure PauseClick(Sender: TObject);
    /// <summary>Knopf zum Zurücksetzen: löst OnReset aus.</summary>
    procedure ResetClick(Sender: TObject);
    /// <summary>Knopf zum Kopieren: löst OnCopy aus.</summary>
    procedure CopyClick(Sender: TObject);
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Angaben links und Knöpfe rechts passen nicht in eine Zeile: Knöpfe darunter.</summary>
    class function NeedsTwoRows(AInfoWidth, AButtonsWidth, AClientWidth: Integer): Boolean; static;
    /// <summary>Zeigt Belegung, Verlauf und Zustand aus ASnapshot.</summary>
    procedure SetSnapshot(const ASnapshot: TAtlasPluginSnapshot);
    /// <summary>Setzt die Farben des Verlaufs.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Zeigt den Hinweis AText und ordnet neu an.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Belegung des Hauptthreads.</summary>
    property Busy: TLabel read FBusy;
    /// <summary>Schwelle für langsame Aufrufe.</summary>
    property Threshold: TLabel read FThreshold;
    /// <summary>Hinweis neben den Angaben.</summary>
    property Note: TLabel read FNote;
    /// <summary>Verlauf der Belegung.</summary>
    property Spark: TAtlasBusySpark read FSpark;
    /// <summary>Knöpfe Anhalten, Zurücksetzen, Bericht kopieren; rechts bzw. (schmal) in der zweiten Zeile.</summary>
    property Buttons: TPanel read FButtons;
    /// <summary>Knopf zum Anhalten bzw. Weitermachen.</summary>
    property PauseButton: TButton read FPause;
    /// <summary>Knopf zum Zurücksetzen.</summary>
    property ResetButton: TButton read FReset;
    /// <summary>Knopf zum Kopieren.</summary>
    property CopyButton: TButton read FCopy;
    /// <summary>Anhalten (True) bzw. Weiter (False).</summary>
    property OnPause: TProc<Boolean> read FOnPause write FOnPause;
    /// <summary>Knopf zum Zurücksetzen geklickt.</summary>
    property OnReset: TProc read FOnReset write FOnReset;
    /// <summary>Knopf zum Kopieren geklickt.</summary>
    property OnCopy: TProc read FOnCopy write FOnCopy;
  end;

  TAtlasTablePage = class(TPanel)
  private
    FHeader: TLabel;
    FGrid: TAtlasDiagnosticGrid;
    FFooter: TPanel;
    FFooterButton: TButton;
  public
    /// <summary>AWithHeader: Zeile über der Tabelle (Arbeiter, Zahl der Hänger).</summary>
    constructor CreatePage(AOwner: TComponent; AWithHeader: Boolean);
    /// <summary>Leiste unter der Tabelle mit einem Knopf ACaption links; liefert den Knopf.</summary>
    function AddFooterButton(const ACaption: string; AWidth96: Integer): TButton;
    /// <summary>Zeile über der Tabelle; nil ohne.</summary>
    property Header: TLabel read FHeader;
    /// <summary>Tabelle der Seite.</summary>
    property Grid: TAtlasDiagnosticGrid read FGrid;
    /// <summary>Leiste unter der Tabelle; nil ohne AddFooterButton.</summary>
    property Footer: TPanel read FFooter;
    /// <summary>Knopf der Leiste unter der Tabelle; nil ohne.</summary>
    property FooterButton: TButton read FFooterButton;
  end;

  TAtlasFeatureMenu = class(TPopupMenu)
  private
    FOnly: TMenuItem;
    FAll: TMenuItem;
    FDisable: TMenuItem;
    FCopyRow: TMenuItem;
    /// <summary>Neuer Eintrag am Ende des Menüs.</summary>
    function NewItem: TMenuItem;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Beschriftung und Sichtbarkeit für die gewählte Funktion AName ('' = keine gewählt).</summary>
    procedure Prepare(const AName: string; AFiltered: Boolean);
    /// <summary>Eintrag, der nur die gewählte Funktion zeigt.</summary>
    property OnlyItem: TMenuItem read FOnly;
    /// <summary>Eintrag, der wieder alle Funktionen zeigt.</summary>
    property AllItem: TMenuItem read FAll;
    /// <summary>Eintrag, der die gewählte Funktion ausschaltet.</summary>
    property DisableItem: TMenuItem read FDisable;
    /// <summary>Eintrag „Zeile kopieren“.</summary>
    property CopyRowItem: TMenuItem read FCopyRow;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.GridLayout,
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service;

const
  cTabFlags = DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_CENTER;
  // Reiter bei 96 dpi: Höhe und Innenabstand zum Text (links und rechts zusammen).
  cTabHeight = 26;
  cTabPadding = 20;
  // Abstand der Verlaufslinie zum oberen und unteren Rand.
  cSparkPadding = 2;
  // Leiste bei 96 dpi: Zeilenhöhe, Knopfbreite, Breite der Verlaufslinie und vorläufige Lage der Angaben
  // (alLeft ordnet nach Left, daher wachsende Werte).
  cBarRowHeight = 32;
  cBarButtonWidth = 110;
  cSparkWidth = 150;
  cSparkLeft = 400;
  cThresholdLeft = 600;
  cNoteLeft = 800;
  // Knöpfe rechts: Kopieren, Zurücksetzen, Anhalten.
  cBarButtonCount = 3;
  // Leiste unter einer Tabelle bei 96 dpi: Höhe, Rand und Höhe des Knopfs.
  cFooterHeight = 36;
  cFooterGap = 6;
  cFooterButtonHeight = 26;

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

{ TAtlasDiagnosticTabs }

constructor TAtlasDiagnosticTabs.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FColors := TAtlasColors.Light;
  Align := alTop;
  Height := MulDiv(cTabHeight, CurrentPPI, 96);
end;

procedure TAtlasDiagnosticTabs.Arrange;
var
  mPage: TAtlasDiagnosticPage;
  mRects: TArray<TRect>;
  mWidths: TArray<Integer>;
begin
  // Beim Aufbau hat die Leiste noch keine sinnvolle Breite; die bekommt sie von ihrem Parent.
  if Parent = nil then
  begin
    Exit;
  end;
  SetLength(mWidths, Ord(High(TAtlasDiagnosticPage)) + 1);
  for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
  begin
    mWidths[Ord(mPage)] := TAtlasDialog.TextWidth(Font, Caption(mPage)) + MulDiv(cTabPadding, CurrentPPI, 96);
  end;
  mRects := TAtlasTabLayout.Rects(mWidths, Width, MulDiv(cTabHeight, CurrentPPI, 96));
  for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
  begin
    FRects[mPage] := mRects[Ord(mPage)];
  end;
  Height := FRects[High(TAtlasDiagnosticPage)].Bottom;
  Invalidate;
end;

procedure TAtlasDiagnosticTabs.CMFontChanged(var Message: TMessage);
begin
  inherited;
  Arrange;
end;

procedure TAtlasDiagnosticTabs.Resize;
begin
  inherited Resize;
  Arrange;
end;

procedure TAtlasDiagnosticTabs.SetActive(AValue: TAtlasDiagnosticPage);
begin
  FActive := AValue;
  Invalidate;
end;

procedure TAtlasDiagnosticTabs.SetColors(const AValue: TAtlasColors);
begin
  FColors := AValue;
  Invalidate;
end;

procedure TAtlasDiagnosticTabs.Paint;
var
  mPage: TAtlasDiagnosticPage;
  mText: string;
  mRect: TRect;
begin
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(FColors.Gutter);
  Canvas.FillRect(ClientRect);
  for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
  begin
    mText := Caption(mPage);
    mRect := FRects[mPage];
    Canvas.Font.Color := ToColor(FColors.Muted);
    if mPage = FActive then
    begin
      Canvas.Font.Color := ToColor(FColors.Text);
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := ToColor(FColors.Accent);
      Canvas.FillRect(Rect(mRect.Left, mRect.Bottom - MulDiv(2, CurrentPPI, 96), mRect.Right, mRect.Bottom));
    end;
    Canvas.Brush.Style := bsClear;
    DrawText(Canvas.Handle, PChar(mText), Length(mText), mRect, cTabFlags);
  end;
end;

procedure TAtlasDiagnosticTabs.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  mPage: TAtlasDiagnosticPage;
begin
  inherited;
  if PageAt(X, Y, mPage) and (mPage <> FActive) then
  begin
    Active := mPage;
    if Assigned(FOnChange) then
    begin
      FOnChange(Self);
    end;
  end;
end;

class function TAtlasDiagnosticTabs.Caption(APage: TAtlasDiagnosticPage): string;
begin
  case APage of
    TAtlasDiagnosticPage.MainThread:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabMainThread);
    TAtlasDiagnosticPage.Modules:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabModules);
    TAtlasDiagnosticPage.Server:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabServer);
    TAtlasDiagnosticPage.Background:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabBackground);
    TAtlasDiagnosticPage.Hangs:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabHangs);
    TAtlasDiagnosticPage.Stability:
      Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabStability);
  else
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagTabCompletion);
  end;
end;

function TAtlasDiagnosticTabs.TabRect(APage: TAtlasDiagnosticPage): TRect;
begin
  Result := FRects[APage];
end;

function TAtlasDiagnosticTabs.PageAt(AX, AY: Integer; out APage: TAtlasDiagnosticPage): Boolean;
var
  mPage: TAtlasDiagnosticPage;
begin
  APage := FActive;
  for mPage := Low(TAtlasDiagnosticPage) to High(TAtlasDiagnosticPage) do
  begin
    if PtInRect(FRects[mPage], Point(AX, AY)) then
    begin
      APage := mPage;
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasBusySpark }

constructor TAtlasBusySpark.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FColors := TAtlasColors.Light;
end;

procedure TAtlasBusySpark.Paint;
var
  mIndex, mX, mY, mCount, mSeconds: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  mCount := Length(FValues);
  if mCount = 0 then
  begin
    Exit;
  end;
  mSeconds := TAtlasBusyMeter.cSeconds;
  Canvas.Pen.Color := ToColor(FColors.Accent);
  for mIndex := 0 to mCount - 1 do
  begin
    mX := MulDiv(mSeconds - mCount + mIndex, Width - 1, mSeconds - 1);
    mY := Height - cSparkPadding - Round(FValues[mIndex] * (Height - 2 * cSparkPadding) / 100);
    if mIndex = 0 then
    begin
      Canvas.MoveTo(mX, mY);
    end
    else
    begin
      Canvas.LineTo(mX, mY);
    end;
  end;
end;

procedure TAtlasBusySpark.SetValues(const AValues: TArray<Double>);
begin
  FValues := AValues;
  Invalidate;
end;

procedure TAtlasBusySpark.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Invalidate;
end;

{ TAtlasDiagnosticBar }

constructor TAtlasDiagnosticBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := True;
  Height := RowHeight;
  FButtons := TPanel.Create(Self);
  FButtons.Parent := Self;
  FButtons.BevelOuter := bvNone;
  FButtons.ParentBackground := True;
  FButtons.Align := alRight;
  // alRight von rechts nach links: Kopieren, Zurücksetzen, Anhalten.
  FCopy := NewButton(TAtlasDiagnosticsTextId.DiagnosticCopy, CopyClick);
  FReset := NewButton(TAtlasDiagnosticsTextId.DiagReset, ResetClick);
  FPause := NewButton(TAtlasDiagnosticsTextId.DiagPause, PauseClick);
  // alLeft in Reihenfolge der Left-Werte: Belegung, Verlauf, Schwelle, Hinweis.
  FBusy := NewLabel;
  FSpark := TAtlasBusySpark.Create(Self);
  FSpark.Parent := Self;
  FSpark.Align := alLeft;
  FSpark.AlignWithMargins := True;
  FSpark.Width := MulDiv(cSparkWidth, CurrentPPI, 96);
  FSpark.Left := MulDiv(cSparkLeft, CurrentPPI, 96);
  FThreshold := NewLabel;
  FThreshold.Left := MulDiv(cThresholdLeft, CurrentPPI, 96);
  FNote := NewLabel;
  FNote.Left := MulDiv(cNoteLeft, CurrentPPI, 96);
  TAtlasUiTheme.UseFontColor(FNote, clGrayText);
  FButtonsWidth := FCopy.Width + FReset.Width + FPause.Width +
    cBarButtonCount * (FCopy.Margins.Left + FCopy.Margins.Right);
  FButtons.Width := FButtonsWidth;
  Arrange;
end;

procedure TAtlasDiagnosticBar.CreateWnd;
begin
  inherited;
  Arrange;
end;

procedure TAtlasDiagnosticBar.Resize;
begin
  inherited;
  Arrange;
end;

function TAtlasDiagnosticBar.NewButton(AId: TAtlasDiagnosticsTextId; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FButtons;
  Result.Align := alRight;
  Result.AlignWithMargins := True;
  Result.Width := MulDiv(cBarButtonWidth, CurrentPPI, 96);
  Result.Caption := TAtlasDiagnosticsStrings.Text(AId);
  Result.OnClick := AClick;
end;

function TAtlasDiagnosticBar.NewLabel: TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.Align := alLeft;
  Result.AlignWithMargins := True;
  Result.ShowAccelChar := False;
  Result.Layout := tlCenter;
end;

function TAtlasDiagnosticBar.RowHeight: Integer;
begin
  Result := MulDiv(cBarRowHeight, CurrentPPI, 96);
end;

function TAtlasDiagnosticBar.InfoWidth: Integer;
var
  mControl: TControl;
begin
  Result := 0;
  for mControl in TArray<TControl>.Create(FBusy, FSpark, FThreshold, FNote) do
  begin
    // Ein leerer Hinweis braucht keinen Platz.
    if (mControl <> FNote) or (FNote.Caption <> '') then
    begin
      Inc(Result, mControl.Width + mControl.Margins.Left + mControl.Margins.Right);
    end;
  end;
end;

procedure TAtlasDiagnosticBar.Arrange;
var
  mTwoRows: Boolean;
begin
  if FArranging or (FButtons = nil) or not HandleAllocated then
  begin
    Exit;
  end;
  FArranging := True;
  try
    mTwoRows := NeedsTwoRows(InfoWidth, FButtonsWidth, ClientWidth);
    if mTwoRows then
    begin
      // Knöpfe rechtsbündig in der zweiten Zeile; die Angaben behalten die erste ganz.
      FButtons.Align := alBottom;
      FButtons.Height := RowHeight;
      Height := 2 * RowHeight;
    end
    else
    begin
      FButtons.Align := alRight;
      FButtons.Width := FButtonsWidth;
      Height := RowHeight;
    end;
  finally
    FArranging := False;
  end;
end;

procedure TAtlasDiagnosticBar.PauseClick(Sender: TObject);
begin
  if Assigned(FOnPause) then
  begin
    FOnPause(not FPaused);
  end;
end;

procedure TAtlasDiagnosticBar.ResetClick(Sender: TObject);
begin
  if Assigned(FOnReset) then
  begin
    FOnReset();
  end;
end;

procedure TAtlasDiagnosticBar.CopyClick(Sender: TObject);
begin
  if Assigned(FOnCopy) then
  begin
    FOnCopy();
  end;
end;

class function TAtlasDiagnosticBar.NeedsTwoRows(AInfoWidth, AButtonsWidth, AClientWidth: Integer): Boolean;
begin
  Result := (AClientWidth > 0) and (AInfoWidth + AButtonsWidth > AClientWidth);
end;

procedure TAtlasDiagnosticBar.SetSnapshot(const ASnapshot: TAtlasPluginSnapshot);
begin
  FSpark.SetValues(ASnapshot.Busy);
  FPaused := ASnapshot.Paused;
  FBusy.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagBusy, [Length(ASnapshot.Busy),
    TAtlasPluginRows.Percent(ASnapshot.BusyPercent)]);
  FThreshold.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagThreshold, [ASnapshot.ThresholdMs]);
  FPause.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagPause);
  if FPaused then
  begin
    FPause.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagResume);
  end;
  // Längere Angaben (Prozent, Sprache) können die zweite Zeile nötig machen.
  Arrange;
end;

procedure TAtlasDiagnosticBar.SetColors(const AColors: TAtlasColors);
begin
  FSpark.SetColors(AColors);
end;

procedure TAtlasDiagnosticBar.ShowNote(const AText: string);
begin
  FNote.Caption := AText;
  Arrange;
end;

{ TAtlasTablePage }

constructor TAtlasTablePage.CreatePage(AOwner: TComponent; AWithHeader: Boolean);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := True;
  if AWithHeader then
  begin
    FHeader := TLabel.Create(Self);
    FHeader.Parent := Self;
    FHeader.Align := alTop;
    FHeader.AlignWithMargins := True;
    FHeader.ShowAccelChar := False;
  end;
  FGrid := TAtlasDiagnosticGrid.Create(Self);
  FGrid.Parent := Self;
  FGrid.Align := alClient;
  FGrid.EmptyText := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagEmpty);
end;

function TAtlasTablePage.AddFooterButton(const ACaption: string; AWidth96: Integer): TButton;
begin
  FFooter := TPanel.Create(Self);
  FFooter.Parent := Self;
  FFooter.Align := alBottom;
  FFooter.BevelOuter := bvNone;
  FFooter.ParentBackground := True;
  FFooter.ShowCaption := False;
  FFooter.Height := FFooter.ScaleValue(cFooterHeight);
  FFooterButton := TButton.Create(Self);
  FFooterButton.Parent := FFooter;
  TAtlasControlScaling.Place(FFooterButton, cFooterGap, cFooterGap, AWidth96, cFooterButtonHeight);
  FFooterButton.Caption := ACaption;
  Result := FFooterButton;
end;

{ TAtlasFeatureMenu }

constructor TAtlasFeatureMenu.Create(AOwner: TComponent);
var
  mLine: TMenuItem;
begin
  inherited Create(AOwner);
  FOnly := NewItem;
  FAll := NewItem;
  FAll.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagMenuAll);
  FDisable := NewItem;
  mLine := NewItem;
  mLine.Caption := '-';
  FCopyRow := NewItem;
  FCopyRow.Caption := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagMenuCopyRow);
  Prepare('', False);
end;

function TAtlasFeatureMenu.NewItem: TMenuItem;
begin
  Result := TMenuItem.Create(Self);
  Items.Add(Result);
end;

procedure TAtlasFeatureMenu.Prepare(const AName: string; AFiltered: Boolean);
begin
  FOnly.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagMenuOnly, [AName]);
  FOnly.Visible := AName <> '';
  FAll.Visible := AFiltered;
  FDisable.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagMenuDisable, [AName]);
  FDisable.Visible := AName <> '';
  FCopyRow.Visible := AName <> '';
end;

end.
