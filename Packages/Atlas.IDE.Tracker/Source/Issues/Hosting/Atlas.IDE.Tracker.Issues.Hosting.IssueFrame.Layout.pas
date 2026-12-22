/// <summary>Ablage des Inhalts im Bildlauf des Fensters „Atlas-Issue“: Teile untereinander, in einer Fläche oder
/// Karte.</summary>
/// <remarks>
/// Ablage des Inhalts im Bildlauf des Fensters „Atlas-Issue“ (#1264): Teile stehen untereinander in der Reihenfolge,
/// in der sie angelegt werden, in einer Ablagefläche (TAtlasIssueStack) im Bildlauf oder in einer Karte (Kopf,
/// Kommentar). Die Fläche legt selbst ab statt über alTop, damit nichts überlappt, wenn Teile ihre Höhe erst beim
/// Ausrichten aus der Breite rechnen (Fenstergröße, DPI). Grundbausteine:
/// Abschnittsüberschrift mit Linie, umbrechender Text, gedämpfte Zeile, Verweis in Akzentfarbe, Liste und Knopf.
/// Klicks gehen an AOnClick, der Tag ist cAtlasIssuePartTag + Ord(TAtlasIssuePart). Clear gibt alles wieder frei.
/// LockButton und LockLink sperren Knopf bzw. Verweis mit Grund (#2437) an Ort und Stelle: Ihr Klick kann noch laufen.
/// Welche Abschnitte ein Issue hat, baut Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Sections.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Layout;

interface

uses
  Vcl.ExtCtrls,
  System.Classes,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.IDE.Tracker.Issues.Hosting.IssueBoxes,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types;

type
  /// <summary>Legt die Teile des Inhalts in ABox ab; sie gehören AOwner.</summary>
  TAtlasIssueLayout = class
  private
    FOwner: TComponent;
    FBox: TScrollBox;
    FOnClick: TNotifyEvent;
    FColors: TAtlasColors;
    FMono: TFont;
    /// <summary>Ablagefläche im Bildlauf, oben in voller Breite.</summary>
    FStack: TAtlasIssueStack;
    /// <summary>Alle Teile direkt in der Ablagefläche (für Clear); Teile in Karten gibt ihre Karte frei.</summary>
    FControls: TList<TControl>;
    /// <summary>Behälter für Place: nil = Ablagefläche, sonst eine Karte.</summary>
    FTarget: TAtlasIssueCard;
    /// <summary>Sperrt Knöpfe des Inhalts mit Schloss und Grund (#2437).</summary>
    FControlLocks: TAtlasControlLocks;
    /// <summary>Oberkante von AControl im Inhalt des Bildlaufs (unabhängig von der Bildlaufposition).</summary>
    function ContentTop(AControl: TControl): Integer;
    /// <summary>Breite des Knopfs AButton nach seiner Beschriftung, mindestens AMinWidth (bei 96 dpi).</summary>
    procedure FitButton(AButton: TButton; AMinWidth: Integer);
  public
    /// <summary>Ablage im Bildlauf ABox; Teile gehören AOwner, Klicks gehen an AOnClick.</summary>
    constructor Create(AOwner: TComponent; ABox: TScrollBox; AOnClick: TNotifyEvent);
    destructor Destroy; override;
    /// <summary>Alle Teile freigeben; die nächste Ablage beginnt oben.</summary>
    procedure Clear;
    /// <summary>AControl unter die bisherigen Teile legen, in die offene Karte oder in den Bildlauf.</summary>
    procedure Place(AControl: TControl);
    /// <summary>Farben für Inhalt an der Stelle von Place: in einer Karte deren Fläche statt Surface.</summary>
    function ContentColors: TAtlasColors;
    /// <summary>Neue Karte; Place legt danach in ihr ab, bis EndCard. AFillAlpha: Deckkraft der Schrift über der
    /// Fläche.</summary>
    function BeginCard(AFillAlpha: Double): TAtlasIssueCard;
    /// <summary>Karte schließen: Weitere Teile kommen wieder in die Fläche.</summary>
    procedure EndCard;
    /// <summary>Überschrift eines Abschnitts mit Linie.</summary>
    procedure AddSection(const ACaption: string);
    /// <summary>Text ACaption anlegen, auf Wunsch fett.</summary>
    function AddText(const ACaption: string; ABold: Boolean): TLabel;
    /// <summary>Gedämpfte Zeile (Hinweis).</summary>
    procedure AddMuted(const ACaption: string; ABold: Boolean);
    /// <summary>Unterstrichener Verweis in Akzentfarbe.</summary>
    function AddLinkText(const ACaption: string; APart: TAtlasIssuePart): TLabel;
    /// <summary>Liste mit Spaltenköpfen; Höhe setzt der Aufrufer (RowsHeight).</summary>
    function AddList(const AColumns: TArray<string>; APart: TAtlasIssuePart): TListView;
    /// <summary>Knopf links in AParent hinter den bisherigen.</summary>
    function AddButton(AParent: TWinControl; AText: TAtlasIssueTextId; AMinWidth: Integer;
      APart: TAtlasIssuePart): TButton;
    /// <summary>Knopf AButton aus AddButton (nil: nichts) mit AReason sperren, bei '' freigeben; AMinWidth wie dort.
    /// </summary>
    procedure LockButton(AButton: TButton; AMinWidth: Integer; const AReason: string);
    /// <summary>Verweis ALabel aus AddLinkText (nil: nichts) mit AReason sperren: Schloss, gedämpft, Tooltip; bei ''
    /// wieder wie angelegt.</summary>
    procedure LockLink(ALabel: TLabel; const AReason: string);
    /// <summary>AValue (bei 96 dpi) in der DPI des Bildlaufs.</summary>
    function Scaled(AValue: Integer): Integer;
    /// <summary>Höhe für ARows Zeilen einer Liste oder eines Baums.</summary>
    function RowsHeight(ARows: Integer): Integer;
    /// <summary>Bildlauf so, dass AControl (bzw. seine Karte) oben steht.</summary>
    procedure ScrollTo(AControl: TControl);
    /// <summary>Bildlauf so, dass AControl oben am Innenabstand des Bildlaufs steht.</summary>
    procedure ScrollToControl(AControl: TControl);
    /// <summary>Ablage aussetzen, solange viele Teile entstehen; EndUpdate legt einmal ab.</summary>
    procedure BeginUpdate;
    /// <summary>Änderungen abschließen und ausrichten.</summary>
    procedure EndUpdate;
    /// <summary>Besitzer der Teile.</summary>
    property Owner: TComponent read FOwner;
    /// <summary>Bildlauf.</summary>
    property Box: TScrollBox read FBox;
    /// <summary>Ablagefläche.</summary>
    property Stack: TAtlasIssueStack read FStack;
    /// <summary>Klick auf einen Teil.</summary>
    property OnClick: TNotifyEvent read FOnClick;
    /// <summary>Farben.</summary>
    property Colors: TAtlasColors read FColors write FColors;
    /// <summary>Editorschrift für Code (Vorgabe Consolas).</summary>
    property Mono: TFont read FMono;
  end;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  System.SysUtils,
  System.Math,
  System.UITypes,
  Winapi.Windows,
  Atlas.Plugin.Style.Color,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Forms.Dialog;

const
  /// <summary>Zeilenhöhe von Listen und Bäumen und Rand eines Knopfs neben seinem Text bei 96 dpi.</summary>
  cRowHeight = 20;
  cButtonPadding = 24;
  /// <summary>Left je vorhandenem Knopf: alLeft reiht nach Left.</summary>
  cButtonStep = 200;
  cMonoSize = 10;

{ TAtlasIssueLayout }

constructor TAtlasIssueLayout.Create(AOwner: TComponent; ABox: TScrollBox; AOnClick: TNotifyEvent);
begin
  inherited Create;
  FOwner := AOwner;
  FBox := ABox;
  FOnClick := AOnClick;
  FColors := TAtlasColors.Light;
  FMono := TFont.Create;
  FMono.Name := 'Consolas';
  FMono.Size := cMonoSize;
  FControls := TList<TControl>.Create;
  FControlLocks := TAtlasControlLocks.Create(nil);
  FStack := TAtlasIssueStack.Create(AOwner);
  // Unter allem, was schon im Bildlauf steht (Hinweis ohne Issue): alTop ordnet nach Top.
  FStack.Top := ABox.Height;
  FStack.Align := alTop;
  FStack.Parent := ABox;
end;

destructor TAtlasIssueLayout.Destroy;
begin
  // Die Teile gehören dem Besitzer und sind mit ihm schon frei.
  FControlLocks.Free;
  FControls.Free;
  FMono.Free;
  inherited;
end;

procedure TAtlasIssueLayout.Clear;
var
  mPart: TControl;
begin
  for mPart in FControls do
  begin
    mPart.Free;
  end;
  FControls.Clear;
  FTarget := nil;
end;

procedure TAtlasIssueLayout.BeginUpdate;
begin
  FStack.DisableAlign;
end;

procedure TAtlasIssueLayout.EndUpdate;
begin
  FStack.EnableAlign;
  // Ohne Fenster richtet EnableAlign nicht aus: Lage trotzdem stimmig halten.
  FStack.Arrange;
end;

procedure TAtlasIssueLayout.Place(AControl: TControl);
begin
  // Untereinander in der Reihenfolge des Einhängens (TAtlasIssueStack), in voller Breite.
  AControl.Align := alNone;
  AControl.AlignWithMargins := True;
  if FTarget <> nil then
  begin
    // Die Karte gibt ihre Kinder mit sich frei: nicht in FControls.
    AControl.Parent := FTarget;
    Exit;
  end;
  AControl.Parent := FStack;
  FControls.Add(AControl);
end;

function TAtlasIssueLayout.ContentColors: TAtlasColors;
begin
  Result := FColors;
  if FTarget <> nil then
  begin
    Result.Surface := FTarget.Fill;
  end;
end;

function TAtlasIssueLayout.BeginCard(AFillAlpha: Double): TAtlasIssueCard;
begin
  Result := TAtlasIssueCard.Create(FOwner);
  Place(Result);
  Result.SetColors(TAtlasColorMath.Mix(FColors.Text, FColors.Surface, AFillAlpha), FColors.Line);
  FTarget := Result;
end;

procedure TAtlasIssueLayout.EndCard;
begin
  FTarget := nil;
end;

procedure TAtlasIssueLayout.AddSection(const ACaption: string);
var
  mHead: TAtlasIssueSectionHead;
begin
  mHead := TAtlasIssueSectionHead.Create(FOwner);
  Place(mHead);
  mHead.Caption := ACaption;
  mHead.SetColors(ContentColors);
end;

function TAtlasIssueLayout.AddText(const ACaption: string; ABold: Boolean): TLabel;
begin
  Result := TAtlasWrapLabel.Create(FOwner);
  Place(Result);
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
  Result.Font.Color := TColor(FColors.Text);
  if ABold then
  begin
    Result.Font.Style := [fsBold];
  end;
end;

procedure TAtlasIssueLayout.AddMuted(const ACaption: string; ABold: Boolean);
begin
  AddText(ACaption, ABold).Font.Color := TColor(FColors.Muted);
end;

function TAtlasIssueLayout.AddLinkText(const ACaption: string; APart: TAtlasIssuePart): TLabel;
begin
  Result := AddText(ACaption, False);
  Result.Font.Color := TColor(FColors.Accent);
  Result.Font.Style := [fsUnderline];
  Result.Cursor := crHandPoint;
  Result.Tag := cAtlasIssuePartTag + Ord(APart);
  Result.OnClick := FOnClick;
end;

function TAtlasIssueLayout.AddList(const AColumns: TArray<string>; APart: TAtlasIssuePart): TListView;
var
  mCaption: string;
  mColumn: TListColumn;
begin
  Result := TAtlasListView.Create(FOwner);
  Place(Result);
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.ShowColumnHeaders := True;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über die Zeilenhilfen (RowIndexOf).
  TAtlasListView.MakeSortable(Result);
  for mCaption in AColumns do
  begin
    mColumn := Result.Columns.Add;
    mColumn.Caption := mCaption;
    mColumn.AutoSize := True;
  end;
  Result.Tag := cAtlasIssuePartTag + Ord(APart);
end;

procedure TAtlasIssueLayout.FitButton(AButton: TButton; AMinWidth: Integer);
begin
  // Breite aus dem gemessenen Text in der Schrift des Knopfs: bei 150 % und anderer DPI nichts abgeschnitten.
  AButton.Width := Max(Scaled(AMinWidth), TAtlasDialog.TextWidth(AButton.Font, AButton.Caption) +
    Scaled(cButtonPadding));
end;

procedure TAtlasIssueLayout.LockButton(AButton: TButton; AMinWidth: Integer; const AReason: string);
var
  mCaption: string;
begin
  if AButton = nil then
  begin
    Exit;
  end;
  mCaption := AButton.Caption;
  FControlLocks.Apply(AButton, True, AReason);
  if AButton.Caption <> mCaption then
  begin
    FitButton(AButton, AMinWidth);
  end;
end;

procedure TAtlasIssueLayout.LockLink(ALabel: TLabel; const AReason: string);
const
  /// <summary>Schloss vor dem Text, wie LockedCaption es setzt.</summary>
  cPrefix = TAtlasControlLocks.cLock + ' ';
var
  mCaption: string;
begin
  if ALabel = nil then
  begin
    Exit;
  end;
  mCaption := ALabel.Caption;
  if mCaption.StartsWith(cPrefix) then
  begin
    mCaption := mCaption.Substring(Length(cPrefix));
  end;
  ALabel.Caption := TAtlasControlLocks.LockedCaption(mCaption, AReason);
  ALabel.Hint := AReason;
  ALabel.ShowHint := AReason <> '';
  // Nicht Enabled: Ein graues Label zeigt seinen Tooltip nicht; den Klick weist der Frame ab.
  if AReason <> '' then
  begin
    ALabel.Font.Color := TColor(FColors.Muted);
    ALabel.Cursor := crDefault;
  end
  else
  begin
    ALabel.Font.Color := TColor(FColors.Accent);
    ALabel.Cursor := crHandPoint;
  end;
end;

function TAtlasIssueLayout.AddButton(AParent: TWinControl; AText: TAtlasIssueTextId; AMinWidth: Integer;
  APart: TAtlasIssuePart): TButton;
begin
  Result := TButton.Create(FOwner);
  Result.Parent := AParent;
  Result.Align := alLeft;
  Result.AlignWithMargins := True;
  Result.Left := AParent.ControlCount * cButtonStep;
  Result.Caption := TAtlasIssueStrings.Text(AText);
  FitButton(Result, AMinWidth);
  Result.Tag := cAtlasIssuePartTag + Ord(APart);
  Result.OnClick := FOnClick;
end;

function TAtlasIssueLayout.Scaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FBox.CurrentPPI, USER_DEFAULT_SCREEN_DPI);
end;

function TAtlasIssueLayout.RowsHeight(ARows: Integer): Integer;
begin
  Result := ARows * Scaled(cRowHeight);
end;

function TAtlasIssueLayout.ContentTop(AControl: TControl): Integer;
var
  mItem: TControl;
begin
  Result := 0;
  mItem := AControl;
  while (mItem <> nil) and (mItem <> FStack) do
  begin
    Inc(Result, mItem.Top);
    mItem := mItem.Parent;
  end;
  // Top der Ablagefläche zählt ab der sichtbaren Oberkante des Bildlaufs.
  Inc(Result, FStack.Top + FBox.VertScrollBar.Position);
end;

procedure TAtlasIssueLayout.ScrollTo(AControl: TControl);
var
  mItem: TControl;
begin
  mItem := AControl;
  // Teile einer Karte: zur Karte blättern.
  while (mItem.Parent <> nil) and (mItem.Parent <> FStack) do
  begin
    mItem := mItem.Parent;
  end;
  FBox.VertScrollBar.Position := Max(0, ContentTop(mItem) - mItem.Margins.Top);
end;

procedure TAtlasIssueLayout.ScrollToControl(AControl: TControl);
begin
  FBox.VertScrollBar.Position := Max(0, ContentTop(AControl) - FBox.Padding.Top);
end;

end.
