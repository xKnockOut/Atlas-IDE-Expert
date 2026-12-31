/// <summary>Lage der Feldleiste im Reiter „Details“: breit rechts neben dem Inhalt, schmal unter dem Kopf.</summary>
/// <remarks>
/// Lage der Feldleiste (TAtlasIssueFieldsBar, #2434) im Reiter „Details“ des Fensters „Atlas-Issue“:
///   ab 560 logischen Pixeln           darunter
///   +-----------------+--------+      +-----------------+
///   | Kopf            | Felder |      | Kopf            |
///   | Beschreibung    |        |      | Felder | Felder |
///   | Kommentare      |        |      | Beschreibung    |
///   +-----------------+--------+      +-----------------+
/// Rechts hat die Leiste ihren eigenen Bildlauf und bleibt beim Blättern im Inhalt stehen; schmal ist sie ein Teil der
/// Ablagefläche (TAtlasIssueStack.PlaceBehind). Sie gehört diesem Objekt, nicht dem Inhalt: Dessen Neuaufbau
/// (TAtlasIssueLayout.Clear) lässt sie stehen. Danach nennt der Frame den neuen Kopf (Head), sonst stünde sie über ihm.
/// Eine neue Größe des Reiterblatts (OnResize) legt sie neu ab. Ohne Inhalt der Leiste oder ohne Enabled nimmt sie
/// keinen Platz ein.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.FieldsPlace;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.IDE.Tracker.Issues.Hosting.FieldsView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes;

type
  /// <summary>Legt die Feldleiste neben oder in den Inhalt; gehört dem Reiterblatt.</summary>
  TAtlasIssueFieldsPlace = class(TComponent)
  public const
    /// <summary>Ab dieser Breite des Reiterblatts steht die Leiste rechts, und so breit ist sie dort (96 dpi).
    /// </summary>
    cWideFrom = 560;
    cSideWidth = 240;
  private
    FSheet: TWinControl;
    /// <summary>Bildlauf mit dem Inhalt.</summary>
    FScroll: TScrollBox;
    /// <summary>Ablagefläche im Bildlauf.</summary>
    FStack: TAtlasIssueStack;
    /// <summary>Bildlauf der Leiste rechts.</summary>
    FSide: TScrollBox;
    FBar: TAtlasIssueFieldsBar;
    FHead: TControl;
    FColors: TAtlasColors;
    FEnabled: Boolean;
    FBeside: Boolean;
    /// <summary>In der Ablagefläche steht die Leiste schon hinter FHead.</summary>
    FPlaced: Boolean;
    FFitting: Boolean;
    FOnChanged: TProc;
    /// <summary>Schreibzugriff für Head.</summary>
    procedure SetHead(AValue: TControl);
    /// <summary>Schreibzugriff für Enabled.</summary>
    procedure SetEnabled(AValue: Boolean);
    /// <summary>Leiste in den Bildlauf rechts legen.</summary>
    procedure PutBeside;
    /// <summary>Leiste in den Inhalt hinter den Kopf legen.</summary>
    procedure PutBelow;
    /// <summary>Leiste in der Farbe der Fläche füllen, auf der sie steht.</summary>
    procedure ApplyFill;
    /// <summary>Inhalt der Leiste ist neu.</summary>
    procedure BarChanged(Sender: TObject);
    /// <summary>Reiterblatt hat eine neue Größe.</summary>
    procedure SheetResize(Sender: TObject);
    /// <summary>Mausrad über der Leiste rechts.</summary>
    procedure SideWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint;
      var Handled: Boolean);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    /// <summary>Leiste für das Reiterblatt ASheet, in dem AScroll den Inhalt AStack zeigt; noch verborgen. Belegt
    /// OnResize von ASheet.</summary>
    constructor Create(ASheet: TWinControl; AScroll: TScrollBox; AStack: TAtlasIssueStack); reintroduce;
    /// <summary>Ist die Breite AWidth breit genug für die Leiste rechts? AFrom: Grenze, beides in Gerätepixeln.
    /// </summary>
    class function IsWide(AWidth, AFrom: Integer): Boolean; static;
    /// <summary>Leiste zur Breite des Reiterblatts ablegen, zeigen oder verbergen.</summary>
    procedure Fit;
    /// <summary>Farben des Fensters setzen.</summary>
    procedure ApplyColors(const AColors: TAtlasColors);
    /// <summary>Leiste ist zu sehen (Inhalt und Enabled).</summary>
    function Shown: Boolean;
    /// <summary>Die Feldleiste.</summary>
    property Bar: TAtlasIssueFieldsBar read FBar;
    /// <summary>Bildlauf der Leiste rechts vom Inhalt; schmal verborgen.</summary>
    property Side: TScrollBox read FSide;
    /// <summary>Leiste steht rechts vom Inhalt.</summary>
    property Beside: Boolean read FBeside;
    /// <summary>Kopf des Issues in der Ablagefläche, unter dem die Leiste schmal steht; nil = ganz oben. Nach jedem
    /// Neuaufbau setzen; ein freigegebener Kopf ist vergessen.</summary>
    property Head: TControl read FHead write SetHead;
    /// <summary>Leiste zeigen (Vorgabe); aus nimmt sie keinen Platz ein.</summary>
    property Enabled: Boolean read FEnabled write SetEnabled;
    /// <summary>Zeilen oder Hinweis der Leiste sind neu, und sie liegt wieder an ihrem Platz: Der Inhalt darunter kann
    /// verschoben sein.</summary>
    property OnChanged: TProc read FOnChanged write FOnChanged;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Theme.Scaling;

type
  /// <summary>Zugriff auf OnResize des Reiterblatts.</summary>
  TControlAccess = class(TControl);

const
  /// <summary>Abstände bei 96 dpi: am Rand der Leiste rechts bzw. über und unter ihr im Inhalt.</summary>
  cSidePad = 3;
  cGap = 6;
  /// <summary>Das Mausrad blättert um diesen Teil seines Ausschlags, wie im Inhalt.</summary>
  cWheelDivider = 2;

{ TAtlasIssueFieldsPlace }

constructor TAtlasIssueFieldsPlace.Create(ASheet: TWinControl; AScroll: TScrollBox; AStack: TAtlasIssueStack);
begin
  inherited Create(ASheet);
  FSheet := ASheet;
  FScroll := AScroll;
  FStack := AStack;
  // Sie gehören dem Frame und können vor diesem Objekt gehen.
  FScroll.FreeNotification(Self);
  FStack.FreeNotification(Self);
  FColors := TAtlasColors.Light;
  FEnabled := True;
  FSide := TScrollBox.Create(Self);
  FSide.Visible := False;
  FSide.Align := alRight;
  // Vor den Maßen: ScaleValue rechnet mit der Auflösung des Reiterblatts.
  FSide.Parent := FSheet;
  FSide.BorderStyle := bsNone;
  FSide.HorzScrollBar.Visible := False;
  FSide.VertScrollBar.Tracking := True;
  FSide.ParentBackground := False;
  FSide.OnMouseWheel := SideWheel;
  FSide.Width := FSide.ScaleValue(cSideWidth);
  TAtlasControlScaling.SetPadding(FSide, cSidePad, cSidePad, cSidePad, cSidePad);
  FBar := TAtlasIssueFieldsBar.Create(Self);
  FBar.Visible := False;
  FBar.AlignWithMargins := True;
  PutBeside;
  FBar.OnChanged := BarChanged;
  TControlAccess(FSheet).OnResize := SheetResize;
  ApplyColors(FColors);
end;

class function TAtlasIssueFieldsPlace.IsWide(AWidth, AFrom: Integer): Boolean;
begin
  Result := AWidth >= AFrom;
end;

procedure TAtlasIssueFieldsPlace.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if Operation = opRemove then
  begin
    if AComponent = FHead then
    begin
      FHead := nil;
    end;
    if AComponent = FStack then
    begin
      FStack := nil;
    end;
    if AComponent = FScroll then
    begin
      FScroll := nil;
    end;
    if AComponent = FBar then
    begin
      FBar := nil;
    end;
  end;
end;

procedure TAtlasIssueFieldsPlace.SetHead(AValue: TControl);
begin
  if FHead <> nil then
  begin
    FHead.RemoveFreeNotification(Self);
  end;
  FHead := AValue;
  if FHead <> nil then
  begin
    FHead.FreeNotification(Self);
  end;
  // Auch beim selben Kopf: Die Teile danach können neu sein.
  FPlaced := False;
  Fit;
end;

procedure TAtlasIssueFieldsPlace.SetEnabled(AValue: Boolean);
begin
  FEnabled := AValue;
  Fit;
end;

function TAtlasIssueFieldsPlace.Shown: Boolean;
begin
  Result := FEnabled and (FBar <> nil) and FBar.HasContent;
end;

procedure TAtlasIssueFieldsPlace.Fit;
var
  mShown: Boolean;
begin
  if FFitting or (FBar = nil) or (FStack = nil) then
  begin
    Exit;
  end;
  FFitting := True;
  try
    mShown := Shown;
    if mShown then
    begin
      if IsWide(FSheet.Width, FSheet.ScaleValue(cWideFrom)) then
      begin
        PutBeside;
      end
      else
      begin
        PutBelow;
      end;
    end;
    FBar.Visible := mShown;
    FSide.Visible := mShown and FBeside;
  finally
    FFitting := False;
  end;
end;

procedure TAtlasIssueFieldsPlace.PutBeside;
begin
  if FBar.Parent <> FSide then
  begin
    FBar.Parent := FSide;
    TAtlasControlScaling.SetMarginsAll(FBar, cSidePad);
    FBar.Align := alTop;
    FBeside := True;
    ApplyFill;
  end;
end;

procedure TAtlasIssueFieldsPlace.PutBelow;
begin
  if FBar.Parent <> FStack then
  begin
    FBar.Align := alNone;
    TAtlasControlScaling.SetMargins(FBar, 0, cGap, 0, cGap);
    FPlaced := False;
    FBeside := False;
    ApplyFill;
  end;
  if not FPlaced then
  begin
    FPlaced := True;
    FStack.PlaceBehind(FBar, FHead);
  end;
end;

procedure TAtlasIssueFieldsPlace.ApplyFill;
begin
  if FBeside then
  begin
    FBar.ApplyColors(FColors, FColors.Gutter);
  end
  else
  begin
    FBar.ApplyColors(FColors, FColors.Surface);
  end;
end;

procedure TAtlasIssueFieldsPlace.ApplyColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  FSide.Color := TColor(AColors.Gutter);
  ApplyFill;
end;

procedure TAtlasIssueFieldsPlace.BarChanged(Sender: TObject);
begin
  Fit;
  TAtlasCalls.Call(FOnChanged);
end;

procedure TAtlasIssueFieldsPlace.SheetResize(Sender: TObject);
begin
  Fit;
end;

procedure TAtlasIssueFieldsPlace.SideWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
var
  mTarget: TScrollBox;
begin
  mTarget := FSide;
  if not FSide.VertScrollBar.IsScrollBarVisible and (FScroll <> nil) then
  begin
    mTarget := FScroll;
  end;
  mTarget.VertScrollBar.Position := mTarget.VertScrollBar.Position - WheelDelta div cWheelDivider;
  Handled := True;
end;

end.
