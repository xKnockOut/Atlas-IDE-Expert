/// <summary>Abschnitt „Versionen“ im Fenster „Atlas-Board“: klappbarer Kopf, rollende Zeilen, feste Befehle.</summary>
/// <remarks>
///   ▾ Versionen
///   v2.2.0   ██████████▓▓▓▒   12 offen · 2 blockiert   23.12.    rollt ab vier Zeilen
///   v2.3.0   ███▓▓▓▓▓▓▓▓▓▓▒   57 offen · 2 blockiert   28.02.
///   v2.2.0 als veröffentlicht markieren …    12 offene Issues verschieben …    bleibt stehen
/// Zugeklappt nur der Kopf mit der nächsten Version: „▸ Versionen · v2.2.0: 12 offen“. Zeilen und Befehle zeichnet und
/// bedient TAtlasTrackerVersionRowsView, je eine Fläche für den rollenden und den festen Teil. Der Abschnitt nimmt
/// höchstens cRoomPercent der Fensterhöhe; der Frame nennt sie über FitTo, nachdem er ausgerichtet hat (während des
/// Ausrichtens ginge eine neue Höhe verloren).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.VersionsPanel;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Tracker.Issues.Contract.VersionsView,
  Atlas.IDE.Tracker.Issues.Hosting.VersionRows;

type
{$SCOPEDENUMS ON}
  /// <summary>Auf- oder zugeklappt. Auto: zugeklappt nur in einem niedrigen Fenster; Open und Folded sind die Wahl des
  /// Benutzers.</summary>
  TAtlasTrackerVersionsFold = (Auto, Open, Folded);
{$SCOPEDENUMS OFF}

  /// <summary>Rollende Fläche der Zeilen. Sie rollt nicht, wenn die Zeilen den Fokus bekommen: Die Fläche ist höher
  /// als ihr Ausschnitt und spränge unter der gedrückten Maus an den Anfang.</summary>
  TAtlasTrackerVersionsScroll = class(TScrollBox)
  protected
    procedure AutoScrollInView(AControl: TControl); override;
  end;

  /// <summary>Abschnitt „Versionen“.</summary>
  TAtlasTrackerVersionsPanel = class(TCustomPanel)
  public const
    /// <summary>So viele Versionen zeigt der Abschnitt, rollbar.</summary>
    cMaxRows = 8;
    /// <summary>So viele davon ohne Rollen.</summary>
    cVisibleRows = 4;
    /// <summary>Anteil an der Fensterhöhe, den der Abschnitt höchstens nimmt.</summary>
    cRoomPercent = 40;
    /// <summary>Unter dieser Fensterhöhe (logische Pixel) startet der Abschnitt zugeklappt.</summary>
    cFoldBelow = 260;
    /// <summary>Kennung in „Leiste anpassen“.</summary>
    cBarId = 'versions';
  private
    class var FFold: TAtlasTrackerVersionsFold;
  private
    FHead: TLabel;
    FScroll: TAtlasTrackerVersionsScroll;
    FRows: TAtlasTrackerVersionRowsView;
    FCommands: TAtlasTrackerVersionRowsView;
    /// <summary>„Leiste anpassen“ des Fensters: entscheidet, ob der Abschnitt zu sehen ist.</summary>
    FBars: TAtlasBarCustomizer;
    /// <summary>Höhe des Fensters in Pixeln.</summary>
    FRoom: Integer;
    /// <summary>Die Quelle weiß von der laufenden Anzeige.</summary>
    FAnnounced: Boolean;
    /// <summary>Kopf: Klick klappt.</summary>
    procedure AddHead;
    /// <summary>Feste Befehle unten, darüber die rollenden Zeilen.</summary>
    procedure AddRows;
    /// <summary>Quelle beider Flächen.</summary>
    function GetSource: IAtlasTrackerVersionsSource;
    /// <summary>Quelle AValue zeigen; nil leert den Abschnitt.</summary>
    procedure SetSource(const AValue: IAtlasTrackerVersionsSource);
    /// <summary>Beschriftung des Kopfs.</summary>
    function HeadText: string;
    /// <summary>Höhe der rollenden Fläche: vier Zeilen, höchstens der Anteil am Fenster, mindestens eine.</summary>
    function ListHeight: Integer;
    /// <summary>Höhe der Zeilen in der rollenden Fläche.</summary>
    procedure FitRows;
    /// <summary>Klappt um und merkt die Wahl.</summary>
    procedure HeadClick(Sender: TObject);
    /// <summary>Auswahl in den Zeilen: Befehle nachführen, Zeile in Sicht rollen.</summary>
    procedure RowSelected(Sender: TObject);
  protected
    procedure CreateWnd; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>In ABars anmelden, dem „Leiste anpassen“ des Fensters. Ab dann zeigt und verbirgt nur ABars den
    /// Abschnitt: Er käme sonst an der falschen Stelle wieder.</summary>
    procedure JoinBars(ABars: TAtlasBarCustomizer);
    /// <summary>Nach neuem Stand, neuer Wahl in „Leiste anpassen“ oder mit dem Fenster des Parents: zeigen oder
    /// verbergen, Höhe setzen und der Quelle melden, ob der Abschnitt zu sehen ist. Nur nach JoinBars.</summary>
    procedure Arrange;
    /// <summary>Der Parent ist erschienen oder verschwunden: der Quelle melden, ob der Abschnitt zu sehen ist. Nur nach
    /// JoinBars.</summary>
    procedure ParentShowing;
    /// <summary>Stand der Quelle neu lesen.</summary>
    procedure UpdateContent;
    /// <summary>Gibt es etwas zu zeigen? Ohne Tracker, Versionsfeld oder Versionen bleibt das Board, wie es
    /// ist.</summary>
    function HasContent: Boolean;
    /// <summary>Höhe für ein Fenster von ARoom Pixeln Höhe setzen.</summary>
    procedure FitTo(ARoom: Integer);
    /// <summary>Nur der Kopf ist zu sehen.</summary>
    function Folded: Boolean;
    /// <summary>AVisible: Der Benutzer kann den Abschnitt sehen bzw. sähe ihn, sobald es etwas zu zeigen gibt. Meldet
    /// das der Quelle einmal je Anzeige (Shown), damit sie lädt; zugeklappt nur, solange noch kein Stand da
    /// ist.</summary>
    procedure Announce(AVisible: Boolean);
    /// <summary>Farben des Fensters.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Quelle des Abschnitts.</summary>
    property Source: IAtlasTrackerVersionsSource read GetSource write SetSource;
    /// <summary>Kopf.</summary>
    property Head: TLabel read FHead;
    /// <summary>Rollende Fläche.</summary>
    property Scroll: TAtlasTrackerVersionsScroll read FScroll;
    /// <summary>Zeilen.</summary>
    property Rows: TAtlasTrackerVersionRowsView read FRows;
    /// <summary>Befehle und Stand.</summary>
    property Commands: TAtlasTrackerVersionRowsView read FCommands;
    /// <summary>Wahl des Benutzers, bis die IDE endet; wirkt mit dem nächsten FitTo.</summary>
    class property Fold: TAtlasTrackerVersionsFold read FFold write FFold;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cPercent = 100;
  /// <summary>Höhe des Kopfs und sein Abstand links und rechts in logischen Pixeln.</summary>
  cHeadHeight = 22;
  cHeadInset = 8;
  cOpenMark = '▾ ';
  cFoldedMark = '▸ ';
  /// <summary>Zugeklappt: „Versionen · v2.2.0: 12 offen“.</summary>
  cHeadSeparator = ' · ';
  cHeadColon = ': ';

{ TAtlasTrackerVersionsScroll }

procedure TAtlasTrackerVersionsScroll.AutoScrollInView(AControl: TControl);
begin
  // Absichtlich ohne inherited: In Sicht rollt der Abschnitt nur die gewählte Zeile.
end;

{ TAtlasTrackerVersionsPanel }

constructor TAtlasTrackerVersionsPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  AddHead;
  AddRows;
  SetColors(TAtlasColors.Light);
end;

procedure TAtlasTrackerVersionsPanel.AddHead;
begin
  FHead := TLabel.Create(Self);
  FHead.AutoSize := False;
  FHead.Height := ScaleValue(cHeadHeight);
  FHead.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FHead, cHeadInset, 0, cHeadInset, 0);
  FHead.Align := alTop;
  FHead.Layout := tlCenter;
  FHead.EllipsisPosition := epEndEllipsis;
  FHead.ShowAccelChar := False;
  FHead.Font.Style := [fsBold];
  FHead.Cursor := crHandPoint;
  FHead.Hint := TAtlasVersionStrings.Text(TAtlasVersionTextId.HintFold);
  FHead.ShowHint := True;
  FHead.OnClick := HeadClick;
  FHead.Parent := Self;
end;

procedure TAtlasTrackerVersionsPanel.AddRows;
begin
  FCommands := TAtlasTrackerVersionRowsView.Create(Self);
  FCommands.Part := TAtlasTrackerVersionPart.Commands;
  FCommands.Align := alBottom;
  FCommands.Parent := Self;
  FScroll := TAtlasTrackerVersionsScroll.Create(Self);
  FScroll.BorderStyle := bsNone;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.Align := alClient;
  FScroll.Parent := Self;
  FRows := TAtlasTrackerVersionRowsView.Create(Self);
  FRows.Part := TAtlasTrackerVersionPart.Rows;
  FRows.OnSelected := RowSelected;
  FRows.Align := alTop;
  FRows.Parent := FScroll;
end;

procedure TAtlasTrackerVersionsPanel.CreateWnd;
begin
  inherited CreateWnd;
  // Ab jetzt entscheidet die gemessene Textbreite, ob die Befehle nebeneinander passen.
  FitTo(FRoom);
end;

function TAtlasTrackerVersionsPanel.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if not Result and (FRows.Height > FScroll.Height) then
  begin
    FScroll.VertScrollBar.Position := FScroll.VertScrollBar.Position - WheelDelta div 2;
    Result := True;
  end;
end;

procedure TAtlasTrackerVersionsPanel.SetColors(const AColors: TAtlasColors);
var
  mSurface: TColor;
begin
  mSurface := TColor(AColors.Surface);
  // Die Farben kommen fertig vom Frame; der Stil der IDE malt nicht darüber.
  ParentBackground := False;
  StyleElements := StyleElements - [seClient];
  Color := mSurface;
  FScroll.ParentBackground := False;
  FScroll.StyleElements := FScroll.StyleElements - [seClient];
  FScroll.Color := mSurface;
  FHead.StyleElements := FHead.StyleElements - [seFont];
  FHead.Font.Color := TColor(AColors.Text);
  FRows.SetColors(AColors);
  FCommands.SetColors(AColors);
end;

function TAtlasTrackerVersionsPanel.GetSource: IAtlasTrackerVersionsSource;
begin
  Result := FRows.Source;
end;

procedure TAtlasTrackerVersionsPanel.SetSource(const AValue: IAtlasTrackerVersionsSource);
begin
  if FRows.Source <> AValue then
  begin
    FAnnounced := False;
  end;
  FRows.Source := AValue;
  FCommands.Source := AValue;
  UpdateContent;
end;

procedure TAtlasTrackerVersionsPanel.JoinBars(ABars: TAtlasBarCustomizer);
begin
  FBars := ABars;
  FBars.Add(cBarId, TAtlasVersionStrings.Text(TAtlasVersionTextId.TitleBoth), [Self]);
  FBars.SetAvailable(cBarId,
    function: Boolean
    begin
      // Zum Einordnen fragt FBars nach der inneren Höhe des Parents, und die braucht ein Fenster.
      Result := Parent.HandleAllocated and HasContent;
    end);
  FBars.AttachMenu(Self);
  FBars.OnChanged :=
    procedure
    begin
      Arrange;
    end;
end;

procedure TAtlasTrackerVersionsPanel.Arrange;
begin
  FBars.Apply;
  FitTo(Parent.Height);
  ParentShowing;
end;

procedure TAtlasTrackerVersionsPanel.ParentShowing;
begin
  // Beim Freigeben des Fensters gibt es FBars womöglich schon nicht mehr.
  if not (csDestroying in ComponentState) then
  begin
    Announce(Parent.Showing and not FBars.IsHidden(cBarId));
  end;
end;

procedure TAtlasTrackerVersionsPanel.UpdateContent;
var
  mShown: TAtlasTrackerVersionsView;
begin
  mShown := Default(TAtlasTrackerVersionsView);
  if Source <> nil then
  begin
    mShown := Source.View;
  end;
  FRows.SetView(mShown, cMaxRows);
  FCommands.SetView(mShown, cMaxRows);
  FitTo(FRoom);
end;

function TAtlasTrackerVersionsPanel.HasContent: Boolean;
begin
  Result := FRows.Shown.Rows <> nil;
end;

function TAtlasTrackerVersionsPanel.Folded: Boolean;
begin
  Result := (FFold = TAtlasTrackerVersionsFold.Folded) or
    ((FFold = TAtlasTrackerVersionsFold.Auto) and (FRoom < ScaleValue(cFoldBelow)));
end;

function TAtlasTrackerVersionsPanel.HeadText: string;
var
  mRow: TAtlasTrackerVersionRow;
begin
  Result := TAtlasTrackerVersionTexts.TitleText(FRows.Shown.Kind);
  if not Folded then
  begin
    Result := cOpenMark + Result;
    Exit;
  end;
  Result := cFoldedMark + Result;
  if HasContent then
  begin
    mRow := FRows.Shown.Rows[0];
    // Im Kopf zählt nur, was noch offen ist.
    mRow.Counts.Blocked := 0;
    Result := Result + cHeadSeparator + mRow.Name + cHeadColon +
      TAtlasTrackerVersionTexts.NumbersText(mRow.Counts, True);
  end;
end;

function TAtlasTrackerVersionsPanel.ListHeight: Integer;
var
  mRow, mRoom: Integer;
begin
  Result := FRows.HeightFor(Width);
  if not HasContent then
  begin
    Exit;
  end;
  mRow := FRows.LayoutFor(Width).Rows[0].Bounds.Height;
  mRoom := FRoom * cRoomPercent div cPercent - FHead.Height - FCommands.Height;
  Result := Min(Result, Min(cVisibleRows * mRow, Max(mRow, mRoom)));
end;

procedure TAtlasTrackerVersionsPanel.FitTo(ARoom: Integer);
var
  mHeight: Integer;
begin
  FRoom := ARoom;
  FHead.Caption := HeadText;
  FScroll.Visible := not Folded;
  FCommands.Visible := not Folded;
  mHeight := FHead.Height;
  if not Folded then
  begin
    if HandleAllocated then
    begin
      FCommands.HandleNeeded;
      FScroll.HandleNeeded;
    end;
    FCommands.Height := FCommands.HeightFor(Width);
    Inc(mHeight, ListHeight + FCommands.Height);
  end;
  Height := mHeight;
  FitRows;
end;

procedure TAtlasTrackerVersionsPanel.FitRows;
var
  mWhole: Integer;
begin
  if Folded then
  begin
    Exit;
  end;
  mWhole := FRows.HeightFor(Width);
  if (mWhole <= FScroll.Height) or not FScroll.HandleAllocated then
  begin
    // Passt alles in voller Breite, verschwindet auch ein Rollbalken, der noch dasteht.
    FRows.Height := mWhole;
    Exit;
  end;
  // Zweimal: Kommt dadurch der Rollbalken, sind die Zeilen schmaler und vielleicht zweizeilig.
  FRows.Height := FRows.HeightFor(FRows.Width);
  FRows.Height := FRows.HeightFor(FRows.Width);
end;

procedure TAtlasTrackerVersionsPanel.Announce(AVisible: Boolean);
var
  mSource: IAtlasTrackerVersionsSource;
begin
  if not AVisible then
  begin
    FAnnounced := False;
    Exit;
  end;
  if FAnnounced or (Source = nil) or (Folded and HasContent) then
  begin
    Exit;
  end;
  FAnnounced := True;
  mSource := Source;
  // Die Quelle meldet sich womöglich sofort zurück und zeigt den Abschnitt; während das Fenster erscheint, käme er zu
  // früh und bliebe unsichtbar.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tracker,
    procedure
    begin
      mSource.Shown;
    end);
end;

procedure TAtlasTrackerVersionsPanel.HeadClick(Sender: TObject);
begin
  if Folded then
  begin
    FFold := TAtlasTrackerVersionsFold.Open;
  end
  else
  begin
    FFold := TAtlasTrackerVersionsFold.Folded;
  end;
  FitTo(FRoom);
  Announce(True);
end;

procedure TAtlasTrackerVersionsPanel.RowSelected(Sender: TObject);
var
  mBounds: TRect;
  mBar: TControlScrollBar;
begin
  FCommands.Selected := FRows.Selected;
  FitTo(FRoom);
  // Die Rollposition braucht ein Fenster.
  if (FRows.Selected < 0) or not FScroll.HandleAllocated then
  begin
    Exit;
  end;
  mBounds := FRows.LayoutFor(FRows.Width).Rows[FRows.Selected].Bounds;
  mBar := FScroll.VertScrollBar;
  if mBounds.Top < mBar.Position then
  begin
    mBar.Position := mBounds.Top;
  end
  else if mBounds.Bottom > mBar.Position + FScroll.Height then
  begin
    mBar.Position := mBounds.Bottom - FScroll.Height;
  end;
end;

end.
