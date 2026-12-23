/// <summary>Vorschlagsliste unter dem Eingabefeld für Abfragen (#2438).</summary>
/// <remarks>
/// Die Liste liegt auf dem Formular, nicht im Feld oder seiner Leiste: Dort
/// schnitte sie der Rand ab. Eine Kachel der Willkommensseite hat keines (#3091,
/// nur ParentWindow): Dort liegt die Liste auf der Kachel. Sie nimmt keinen Fokus
/// an, außer man klickt sie an; dann übernimmt der Besitzer die Zeile. Angelegt wird sie beim ersten Zeigen und
/// folgt dem Feld auf ein anderes Formular (Andocken). Das Formular kann sie
/// vor dem Feld freigeben: Der Besitzer meldet das über Removed. Rollt die Seite
/// mit dem Feld weiter oder ändert sich das Fenster, erfährt das Feld davon
/// nichts; solange die Liste offen ist, sieht deshalb ein Zeitgeber nach und
/// schließt sie.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.List;

interface

uses
  System.Types,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

type
  /// <summary>Zeile AIndex soll übernommen werden.</summary>
  TAtlasQueryListAccept = procedure(AIndex: Integer) of object;

  /// <summary>Zeigt Vorschläge unter einem Feld; links das Wort, rechts gedämpft die Erklärung.</summary>
  TAtlasQueryList = class
  private
    /// <summary>Feld, unter dem die Liste steht.</summary>
    FField: TWinControl;
    /// <summary>Liste auf dem Formular; nil bis zum ersten Zeigen.</summary>
    FBox: TAtlasListBox;
    /// <summary>Sieht nach, ob das Feld noch an seiner Stelle steht; an, solange die Liste zu sehen ist; nil bis zum
    /// ersten Zeigen.</summary>
    FWatch: TTimer;
    /// <summary>Stelle des Felds auf der Fläche der Liste beim letzten Zeigen.</summary>
    FPlace: TPoint;
    /// <summary>Gezeigte Vorschläge; leer = Liste zu.</summary>
    FItems: TArray<TAtlasQuerySuggestion>;
    /// <summary>Gewählte Zeile; -1 ohne.</summary>
    FSelected: Integer;
    /// <summary>Übernimmt eine angeklickte Zeile.</summary>
    FOnAccept: TAtlasQueryListAccept;
    /// <summary>Klick auf eine Zeile.</summary>
    procedure BoxClick(Sender: TObject);
    /// <summary>Der Fokus verlässt die Liste (Klick auf die Bildlaufleiste, dann woandershin).</summary>
    procedure BoxExit(Sender: TObject);
    /// <summary>Zeichnet eine Zeile in den Farben des Themas.</summary>
    procedure BoxDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
    /// <summary>Liste auf AHost anlegen bzw. dorthin setzen, Zeilenhöhe nach der Schrift.</summary>
    procedure NeedBox(AHost: TWinControl);
    /// <summary>Zeilen eintragen und die erste wählen.</summary>
    procedure FillBox;
    /// <summary>Linke obere Ecke des Felds auf AHost.</summary>
    function FieldPlace(AHost: TWinControl): TPoint;
    /// <summary>Hat auf AHost ohne Formular weder das Feld noch die Liste den Fokus? Dort meldet niemand, dass er
    /// ging.</summary>
    function FocusGone(AHost: TWinControl): Boolean;
    /// <summary>Schließt die Liste, wenn das Feld nicht mehr dort steht, wo sie aufging, oder der Fokus weg ist.
    /// </summary>
    procedure WatchTimer(Sender: TObject);
    /// <summary>Lage unter bzw. über dem Feld, linker Rand bei AX (im Feld).</summary>
    procedure PlaceBox(AHost: TWinControl; AX: Integer);
  public
    /// <summary>Liste zum Feld AField; AOnAccept übernimmt eine angeklickte Zeile.</summary>
    constructor Create(AField: TWinControl; const AOnAccept: TAtlasQueryListAccept);
    /// <summary>Löst die Ereignisse der Liste; sie selbst gehört dem Feld.</summary>
    destructor Destroy; override;
    /// <summary>Zeigt AItems ab der Stelle AX des Felds; ohne Vorschläge wie Hide. Gewählt ist die erste Zeile,
    /// nach Pfeiltasten weiter der gewählte Vorschlag, wenn es ihn noch gibt. Hat keine Zeile Platz, bleibt sie zu:
    /// Eine unsichtbare Liste nähme dem Feld die Tasten.</summary>
    procedure Show(const AItems: TArray<TAtlasQuerySuggestion>; AX: Integer);
    /// <summary>Schließt die Liste.</summary>
    procedure Hide;
    /// <summary>Bewegt die Auswahl nach AAction.</summary>
    procedure Move(AAction: TAtlasQueryKey);
    /// <summary>AComponent wird freigegeben: Ist es die Liste, nicht mehr anfassen.</summary>
    procedure Removed(AComponent: TComponent);
    /// <summary>Ist AWindow das Fenster der Liste?</summary>
    function IsBox(AWindow: HWND): Boolean;
    /// <summary>Hat die Liste den Fokus (Klick)?</summary>
    function HasFocus: Boolean;
    /// <summary>Ist die Liste offen?</summary>
    function Shown: Boolean;
    /// <summary>Gewählte Zeile; -1 ohne.</summary>
    property Selected: Integer read FSelected;
  end;

implementation

uses
  System.Math,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service;

const
  /// <summary>Abstand der Blicke auf die Stelle des Felds in Millisekunden.</summary>
  cWatchMs = 100;
  /// <summary>Breite der Liste bei 96 dpi.</summary>
  cWidth96 = 360;
  /// <summary>Abstand des Textes vom Rand und Luft über und unter einer Zeile bei 96 dpi.</summary>
  cPadding96 = 4;
  /// <summary>Abstand zwischen Wort und Erklärung bei 96 dpi.</summary>
  cGap96 = 12;
  /// <summary>Rand der Liste oben und unten zusammen, in Pixeln.</summary>
  cBorder = 4;
  /// <summary>Punkt je Zoll.</summary>
  cPointsPerInch = 72;

/// <summary>Zeile des Vorschlags AOption in AItems; die erste, wenn er fehlt.</summary>
function RowOf(const AItems: TArray<TAtlasQuerySuggestion>; const AOption: string): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := High(AItems) downto 0 do
  begin
    if AItems[mIndex].Option = AOption then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Fläche für die Liste zu AField: sein Formular, in einer Kachel ohne Formular ihr äußerstes Steuerelement;
/// nil, solange es nirgends liegt.</summary>
function HostOf(AField: TWinControl): TWinControl;
begin
  Result := GetParentForm(AField);
  if Result = nil then
  begin
    Result := AField.Parent;
    while (Result <> nil) and (Result.Parent <> nil) do
    begin
      Result := Result.Parent;
    end;
  end;
end;

{ TAtlasQueryList }

constructor TAtlasQueryList.Create(AField: TWinControl; const AOnAccept: TAtlasQueryListAccept);
begin
  inherited Create;
  FField := AField;
  FOnAccept := AOnAccept;
  FSelected := -1;
end;

destructor TAtlasQueryList.Destroy;
begin
  FWatch.Free;
  if FBox <> nil then
  begin
    FBox.OnClick := nil;
    FBox.OnExit := nil;
    FBox.OnDrawItem := nil;
  end;
  inherited;
end;

procedure TAtlasQueryList.NeedBox(AHost: TWinControl);
begin
  if FBox = nil then
  begin
    FBox := TAtlasListBox.Create(FField);
    FBox.Visible := False;
    FBox.TabStop := False;
    FBox.OnClick := BoxClick;
    FBox.OnExit := BoxExit;
    FBox.OnDrawItem := BoxDrawItem;
  end;
  if FWatch = nil then
  begin
    FWatch := TTimer.Create(FField);
    FWatch.Interval := cWatchMs;
    FWatch.OnTimer := WatchTimer;
  end;
  if FBox.Parent <> AHost then
  begin
    FBox.Parent := AHost;
    FBox.Style := lbOwnerDrawFixed;
    TAtlasUiTheme.Apply(FBox);
  end;
  // Vor dem Füllen: Eine neue Höhe legt das Fenster der Liste neu an.
  FBox.ItemHeight := MulDiv(Abs(FBox.Font.Size), FField.CurrentPPI, cPointsPerInch) +
    2 * FField.ScaleValue(cPadding96);
end;

procedure TAtlasQueryList.FillBox;
var
  mItem: TAtlasQuerySuggestion;
begin
  FBox.Items.BeginUpdate;
  try
    FBox.Items.Clear;
    for mItem in FItems do
    begin
      FBox.Items.Add(mItem.Option);
    end;
  finally
    FBox.Items.EndUpdate;
  end;
  FBox.ItemIndex := FSelected;
end;

function TAtlasQueryList.FieldPlace(AHost: TWinControl): TPoint;
begin
  Result := AHost.ScreenToClient(FField.Parent.ClientToScreen(Point(FField.Left, FField.Top)));
end;

function TAtlasQueryList.FocusGone(AHost: TWinControl): Boolean;
begin
  Result := not (AHost is TCustomForm) and not FField.Focused and not HasFocus;
end;

procedure TAtlasQueryList.WatchTimer(Sender: TObject);
var
  mHost: TWinControl;
begin
  mHost := HostOf(FField);
  if (mHost = nil) or not FField.HandleAllocated or (FieldPlace(mHost) <> FPlace) or FocusGone(mHost) then
  begin
    Hide;
  end;
end;

procedure TAtlasQueryList.PlaceBox(AHost: TWinControl; AX: Integer);
var
  mField: TRect;
  mRows: Integer;
begin
  mRows := Min(Length(FItems), TAtlasQueryEditPlan.cVisibleRows);
  FPlace := FieldPlace(AHost);
  mField.TopLeft := FPlace;
  mField.Bottom := mField.Top + FField.Height;
  mField.Left := mField.Left + AX - FField.ScaleValue(cPadding96);
  mField.Right := mField.Left;
  FBox.BoundsRect := TAtlasQueryEditPlan.ListPlace(mField,
    TSize.Create(FField.ScaleValue(cWidth96), mRows * FBox.ItemHeight + cBorder),
    TSize.Create(AHost.ClientWidth, AHost.ClientHeight));
end;

procedure TAtlasQueryList.Show(const AItems: TArray<TAtlasQuerySuggestion>; AX: Integer);
var
  mHost: TWinControl;
begin
  if Length(AItems) = 0 then
  begin
    Hide;
    Exit;
  end;
  // Nur eine bewegte Auswahl bleibt: Sonst gilt die Reihenfolge des Trackers.
  if (FSelected > 0) and (FSelected <= High(FItems)) then
  begin
    FSelected := RowOf(AItems, FItems[FSelected].Option);
  end
  else
  begin
    FSelected := 0;
  end;
  FItems := AItems;
  mHost := HostOf(FField);
  // Ohne Fenster (Tests, Feld noch nicht gezeigt) gibt es nur die Auswahl.
  if (mHost = nil) or not mHost.HandleAllocated or not FField.HandleAllocated then
  begin
    Exit;
  end;
  NeedBox(mHost);
  FillBox;
  PlaceBox(mHost, AX);
  if FBox.Height < FBox.ItemHeight then
  begin
    Hide;
    Exit;
  end;
  FBox.Visible := True;
  FBox.BringToFront;
  FWatch.Enabled := True;
end;

procedure TAtlasQueryList.Hide;
begin
  FItems := nil;
  FSelected := -1;
  if FWatch <> nil then
  begin
    FWatch.Enabled := False;
  end;
  if FBox <> nil then
  begin
    FBox.Visible := False;
  end;
end;

procedure TAtlasQueryList.Move(AAction: TAtlasQueryKey);
begin
  FSelected := TAtlasQueryEditPlan.Moved(AAction, FSelected, Length(FItems));
  if (FBox <> nil) and FBox.Visible then
  begin
    FBox.ItemIndex := FSelected;
  end;
end;

procedure TAtlasQueryList.Removed(AComponent: TComponent);
begin
  if AComponent = FBox then
  begin
    FBox := nil;
    Hide;
  end;
end;

function TAtlasQueryList.IsBox(AWindow: HWND): Boolean;
begin
  Result := (FBox <> nil) and FBox.HandleAllocated and (FBox.Handle = AWindow);
end;

function TAtlasQueryList.HasFocus: Boolean;
var
  mForm: TCustomForm;
begin
  mForm := GetParentForm(FField);
  Result := (FBox <> nil) and (FBox.Focused or ((mForm <> nil) and (mForm.ActiveControl = FBox)));
end;

function TAtlasQueryList.Shown: Boolean;
begin
  Result := Length(FItems) > 0;
end;

procedure TAtlasQueryList.BoxClick(Sender: TObject);
begin
  if Assigned(FOnAccept) and (FBox <> nil) then
  begin
    FOnAccept(FBox.ItemIndex);
  end;
end;

procedure TAtlasQueryList.BoxExit(Sender: TObject);
begin
  Hide;
end;

procedure TAtlasQueryList.BoxDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect;
  AState: TOwnerDrawState);
var
  mCanvas: TCanvas;
  mPadding, mTop, mLeft: Integer;
begin
  mCanvas := FBox.Canvas;
  TAtlasUiTheme.RowColors(mCanvas, FBox, odSelected in AState, False);
  mCanvas.FillRect(ARect);
  if (AIndex < 0) or (AIndex > High(FItems)) then
  begin
    Exit;
  end;
  mPadding := FBox.ScaleValue(cPadding96);
  mTop := ARect.Top + (ARect.Height - mCanvas.TextHeight('Ag')) div 2;
  mCanvas.TextRect(ARect, ARect.Left + mPadding, mTop, FItems[AIndex].Option);
  if FItems[AIndex].Description <> '' then
  begin
    // Rechtsbündig, aber nie über dem Wort; was nicht passt, schneidet der Rand ab.
    mLeft := Max(ARect.Left + mPadding + mCanvas.TextWidth(FItems[AIndex].Option) + FBox.ScaleValue(cGap96),
      ARect.Right - mPadding - mCanvas.TextWidth(FItems[AIndex].Description));
    TAtlasUiTheme.RowColors(mCanvas, FBox, odSelected in AState, True);
    mCanvas.TextRect(Rect(mLeft, ARect.Top, ARect.Right, ARect.Bottom), mLeft, mTop, FItems[AIndex].Description);
  end;
end;

end.
