unit Atlas.IDE.Search.Find.Hosting.BarArrange;

// Lage der Suchleiste im Editor (#3552), reine VCL: Die Gruppen der Suchzeile (Suchfeld, Optionen, Bereich, Knöpfe)
// stehen nebeneinander, bis eine nicht mehr passt; dann beginnt sie eine neue Zeile (Rechnung über
// IAtlasFindLogic.BarPlaces). Zwischen Gruppen einer Zeile steht ein Trennstrich, Schließen immer oben rechts.
// Neu umgebrochen wird, wenn die Suchzeile breiter oder schmaler wird oder eine Gruppe ihre Elemente neu ausrichtet
// (eines sichtbar geworden, Zähler mit neuem Text); die Leiste setzt danach ihre Höhe (OnChanged).
// Außerdem der rote Rahmen des Suchfelds: bei ungültigem Ausdruck und ohne Treffer („0 von 0“).

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.IDE.Search.Find.Hosting.BarParts;

type
  TAtlasSearchBarArrange = class(TComponent)
  private
    FParts: TAtlasSearchBarParts;
    FScale: TFunc<Integer, Integer>;
    FOnChanged: TProc;
    FArranging: Boolean;
    FNoHits: Boolean;
    FTextError: Boolean;
    FLaidWidth: Integer;
    procedure Realigned(Sender: TObject);
  public
    /// <summary>Lage der Teile AParts in der Leiste AOwner; AScale skaliert nach ihrer DPI, AOnChanged lässt sie
    /// neu umbrechen und die Höhe setzen.</summary>
    constructor Create(AOwner: TComponent; const AParts: TAtlasSearchBarParts; const AScale: TFunc<Integer, Integer>;
      const AOnChanged: TProc); reintroduce;
    /// <summary>Löst die Ereignisse an Gruppen und Suchzeile.</summary>
    destructor Destroy; override;
    /// <summary>Gruppen der Suchzeile umbrechen, Trennstriche und Schließen setzen; liefert die Zahl der Zeilen.
    /// </summary>
    function SearchRowLines: Integer;
    /// <summary>Breiten nach dem Text: Umschalter mit Kurztext, Knöpfe mit Text (ACanvas mit der Schrift der Leiste).
    /// </summary>
    procedure FitWidths(ACanvas: TCanvas);
    /// <summary>Ungültiger Ausdruck: Suchfeld rot umrandet (auch ohne Treffer).</summary>
    procedure MarkText(AError: Boolean);
    /// <summary>Keine Treffer: Suchfeld rot umrandet wie bei einem ungültigen Ausdruck.</summary>
    procedure SetNoHits(AValue: Boolean);
    /// <summary>Rahmen eines Felds rot (Fehler) oder wie der Hintergrund der Leiste.</summary>
    class procedure MarkFrame(AFrame: TPanel; ABad: Boolean); static;
    /// <summary>Rahmen eines Felds einmal für MarkFrame einrichten (eigene Farbe, ohne Stil).</summary>
    class procedure PrepareFrame(AFrame: TPanel); static;
    /// <summary>Umbruch läuft: neue Breiten der Gruppen lösen keinen zweiten aus.</summary>
    property Arranging: Boolean read FArranging write FArranging;
    /// <summary>Breite der Leiste beim letzten Umbruch; Resize bricht nur bei neuer Breite um.</summary>
    property LaidWidth: Integer read FLaidWidth write FLaidWidth;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Themes,
  Atlas.Vcl.Controls.ToggleButton,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Services;

/// <summary>Innenbreite von ARow. ClientWidth fragt immer das Fenster ab (GetClientRect über Handle) und legt es
/// an; vor dem Einhängen der Leiste (Aufbau im Konstruktor) gibt es keins: dann die Breite (Zeile ohne Rand).
/// </summary>
function RowWidth(ARow: TWinControl): Integer;
var
  mBar: TWinControl;
begin
  // Die Suchzeile ist alTop: so breit wie die Leiste. Ihre eigene Breite ist beim ersten Einhängen noch alt
  // (die VCL richtet sie erst aus, während die Leiste schon umbricht), daher die Leiste fragen.
  mBar := ARow;
  if (ARow.Align = alTop) and (ARow.Parent <> nil) then
  begin
    mBar := ARow.Parent;
  end;
  if mBar.HandleAllocated then
  begin
    Result := mBar.ClientWidth;
  end
  else
  begin
    Result := mBar.Width;
  end;
end;

{ TAtlasSearchBarArrange }

constructor TAtlasSearchBarArrange.Create(AOwner: TComponent; const AParts: TAtlasSearchBarParts;
  const AScale: TFunc<Integer, Integer>; const AOnChanged: TProc);
var
  mKind: TAtlasSearchBarGroupKind;
begin
  inherited Create(AOwner);
  FParts := AParts;
  FScale := AScale;
  FOnChanged := AOnChanged;
  for mKind := Low(TAtlasSearchBarGroupKind) to High(TAtlasSearchBarGroupKind) do
  begin
    FParts.Groups[mKind].OnRealigned := Realigned;
  end;
  FParts.SearchRow.OnResize := Realigned;
end;

destructor TAtlasSearchBarArrange.Destroy;
var
  mKind: TAtlasSearchBarGroupKind;
begin
  for mKind := Low(TAtlasSearchBarGroupKind) to High(TAtlasSearchBarGroupKind) do
  begin
    FParts.Groups[mKind].OnRealigned := nil;
  end;
  FParts.SearchRow.OnResize := nil;
  FOnChanged := nil;
  inherited Destroy;
end;

procedure TAtlasSearchBarArrange.Realigned(Sender: TObject);
begin
  if not FArranging and Assigned(FOnChanged) then
  begin
    FOnChanged();
  end;
end;

function TAtlasSearchBarArrange.SearchRowLines: Integer;
var
  mKind: TAtlasSearchBarGroupKind;
  mWidths: TArray<Integer>;
  mPlaces: TArray<TAtlasSearchBarPlace>;
  mPlace: TAtlasSearchBarPlace;
  mRow: Integer;
  mSeparator: Integer;
  mInset: Integer;
  mGap: Integer;
  mLeft: Integer;
begin
  Result := 1;
  if FindLogic = nil then
  begin
    Exit;
  end;
  mRow := FScale(TAtlasSearchBarBuilder.cRowHeight);
  mSeparator := FScale(TAtlasSearchBarBuilder.cSeparatorWidth);
  mInset := FScale(TAtlasSearchBarBuilder.cSeparatorInset);
  mGap := FScale(TAtlasSearchBarBuilder.cGap);
  mWidths := nil;
  for mKind := Low(TAtlasSearchBarGroupKind) to High(TAtlasSearchBarGroupKind) do
  begin
    mWidths := mWidths + [FParts.Groups[mKind].ContentWidth];
  end;
  // Schließen steht immer oben rechts; die Gruppen teilen sich den Rest.
  mPlaces := FindLogic.BarPlaces(mWidths, RowWidth(FParts.SearchRow) - FParts.CloseButton.Width - 2 * mGap,
    mSeparator);
  for mKind := Low(TAtlasSearchBarGroupKind) to High(TAtlasSearchBarGroupKind) do
  begin
    mPlace := mPlaces[Ord(mKind)];
    // Eine leere Gruppe bleibt sichtbar, nur ohne Breite: Sonst richtet sie nicht mehr aus, wenn eines ihrer
    // Elemente sichtbar wird (Abbrechen während der Suche über Dateien), und meldete das nie.
    FParts.Separators[mKind].Visible := mPlace.Separator;
    mLeft := mPlace.Left;
    if mPlace.Separator then
    begin
      // Strich mittig im Abstand, kürzer als die Zeile.
      FParts.Separators[mKind].SetBounds(mLeft + mSeparator div 2, mPlace.Line * mRow + mInset,
        FScale(TAtlasSearchBarBuilder.cSeparatorLine), mRow - 2 * mInset);
      Inc(mLeft, mSeparator);
    end;
    if mPlace.Line >= 0 then
    begin
      FParts.Groups[mKind].SetBounds(mLeft, mPlace.Line * mRow, mWidths[Ord(mKind)], mRow);
    end
    else
    begin
      FParts.Groups[mKind].SetBounds(0, 0, 0, mRow);
    end;
    if mPlace.Line + 1 > Result then
    begin
      Result := mPlace.Line + 1;
    end;
  end;
  FParts.CloseButton.Left := RowWidth(FParts.SearchRow) - FParts.CloseButton.Width - mGap;
  FParts.SearchRow.Height := Result * mRow;
end;

procedure TAtlasSearchBarArrange.FitWidths(ACanvas: TCanvas);
var
  mToggles: TArray<TAtlasToggleButton>;
  mToggle: TAtlasToggleButton;
  mButtons: TArray<TButton>;
  mButton: TButton;
begin
  mToggles := [FParts.CaseBox, FParts.WholeBox, FParts.IdentifierBox, FParts.RegexBox, FParts.ValueBox,
    FParts.PreserveCaseBox];
  for mToggle in mToggles do
  begin
    mToggle.Width := mToggle.FitWidth(TAtlasSearchBarBuilder.cToggleRoom);
  end;
  mButtons := [FParts.SelectAllButton, FParts.ListButton, FParts.KeepButton, FParts.CancelButton,
    FParts.ReplaceOneButton, FParts.ReplaceAllButton, FParts.ChooseButton];
  for mButton in mButtons do
  begin
    mButton.Width := ACanvas.TextWidth(mButton.Caption) + FScale(TAtlasSearchBarBuilder.cButtonRoom);
  end;
end;

procedure TAtlasSearchBarArrange.MarkText(AError: Boolean);
begin
  FTextError := AError;
  MarkFrame(FParts.TextFrame, FTextError or FNoHits);
end;

procedure TAtlasSearchBarArrange.SetNoHits(AValue: Boolean);
begin
  FNoHits := AValue;
  MarkFrame(FParts.TextFrame, FTextError or FNoHits);
end;

class procedure TAtlasSearchBarArrange.PrepareFrame(AFrame: TPanel);
begin
  // Einmal beim Aufbau: Der Rahmen malt seine Farbe selbst und folgt dem Stil nicht. ParentBackground und
  // StyleElements erst beim Umfärben zu ändern, ließ das Suchfeld darin den Fokus verlieren: Sobald der Rahmen
  // rot wurde, nahm es keine Eingabe mehr an.
  AFrame.ParentBackground := False;
  AFrame.StyleElements := AFrame.StyleElements - [seClient];
  AFrame.Color := StyleServices(AFrame).GetStyleColor(scPanel);
end;

class procedure TAtlasSearchBarArrange.MarkFrame(AFrame: TPanel; ABad: Boolean);
var
  mColor: TColor;
begin
  // Nur die Farbe: kein Eigenschaftswechsel, der das Fenster neu anlegt, und nichts bei gleichem Zustand.
  if ABad then
  begin
    mColor := TAtlasSearchInfoLine.cErrorColor;
  end
  else
  begin
    mColor := StyleServices(AFrame).GetStyleColor(scPanel);
  end;
  if AFrame.Color <> mColor then
  begin
    AFrame.Color := mColor;
  end;
end;

end.
