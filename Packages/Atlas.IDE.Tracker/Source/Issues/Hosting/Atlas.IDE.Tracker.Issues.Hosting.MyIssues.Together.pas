/// <summary>Zeile „Filter“ und „Sortierung“ von „Alle zusammen“ in „Meine Issues“ (#2645), reine VCL.</summary>
/// <remarks>
/// Zeile unter der Klappliste „Tracker-Projekt“, nur bei „Alle zusammen“ sichtbar:
///   Filter: offen · mir zugewiesen ▾                 Sortierung: zuletzt geändert ▾
/// Das Filtermenü schaltet „Nur offene“ und „Mir zugewiesen“ und wählt ein Label aus denen der Liste; „Mir
/// zugewiesen“ ist gesperrt, solange keine Verbindung den eigenen Anmeldenamen kennt. Beides gilt sofort und fragt
/// keinen Tracker. Stand und Labels kommen aus der Ansicht (TAtlasIssuesView.Together), die Wahl geht über
/// AOnChange an die Quelle.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Together;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

type
  /// <summary>Neue Sortierung AOrder und neue Filter AFilter.</summary>
  TAtlasIssuesTogetherChange = reference to procedure(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);

  /// <summary>Zeile mit den Menüs „Filter“ und „Sortierung“.</summary>
  TAtlasIssuesTogetherBar = class
  private
    FBar: TPanel;
    FFilterLabel: TLabel;
    FOrderLabel: TLabel;
    FFilterMenu: TPopupMenu;
    FOrderMenu: TPopupMenu;
    FTogether: TAtlasIssuesTogether;
    /// <summary>Die Zeilen zeigen Stimmen: das Sortiermenü bietet sie an (#2457).</summary>
    FOffersVotes: Boolean;
    /// <summary>Labels im Menü „Filter“ (Tag = Index). Eigene Liste: Eine Antwort kann FTogether ändern, während das
    /// Menü offen ist.</summary>
    FMenuLabels: TArray<string>;
    FOnChange: TAtlasIssuesTogetherChange;
    /// <summary>Beschriftung mit Klick AClick an der Seite AAlign anlegen.</summary>
    function AddLabel(AAlign: TAlign; AHint: TAtlasMyIssuesTextId; const AClick: TNotifyEvent): TLabel;
    /// <summary>Eintrag ACaption mit Klick AClick und Kennzahl ATag in AMenu anlegen.</summary>
    function AddItem(AMenu: TPopupMenu; const ACaption: string; ATag: Integer; const AClick: TNotifyEvent): TMenuItem;
    /// <summary>Klick auf „Filter“: Menü öffnen.</summary>
    procedure FilterLabelClick(Sender: TObject);
    /// <summary>Klick auf „Sortierung“: Menü öffnen.</summary>
    procedure OrderLabelClick(Sender: TObject);
    /// <summary>„Nur offene“ umschalten.</summary>
    procedure OpenClick(Sender: TObject);
    /// <summary>„Mir zugewiesen“ umschalten.</summary>
    procedure MineClick(Sender: TObject);
    /// <summary>Label gewählt (Tag = Index in FMenuLabels, -1 = alle).</summary>
    procedure LabelNameClick(Sender: TObject);
    /// <summary>Labels der gezeigten Issues, dazu das gewählte, auch wenn es keines mehr trägt.</summary>
    function LabelsOffered: TArray<string>;
    /// <summary>Labels ans Menü „Filter“ anhängen; ohne Labels nichts.</summary>
    procedure AddLabelItems;
    /// <summary>Sortierung gewählt (Tag = Wert).</summary>
    procedure OrderClick(Sender: TObject);
    /// <summary>Sortierung AOrder und Filter AFilter melden.</summary>
    procedure Change(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
  public
    /// <summary>Zeile in AParent unter den schon vorhandenen Zeilen; AOwner gibt Zeile und Menüs frei.</summary>
    constructor Create(AOwner: TComponent; AParent: TWinControl; const AOnChange: TAtlasIssuesTogetherChange);
    /// <summary>Sichtbarkeit und Beschriftung nach AView, unter der Zeile AAbove; AMeasure: die Beschriftungen haben
    /// ein Fenster.</summary>
    procedure Update(const AView: TAtlasIssuesView; AAbove: TControl; AMeasure: Boolean);
    /// <summary>Filtermenü füllen (auch für Tests).</summary>
    procedure FillFilter;
    /// <summary>Sortiermenü füllen (auch für Tests); „Stimmen“ nur, wenn die Zeilen sie zeigen.</summary>
    procedure FillOrder;
    /// <summary>„Filter: offen · mir zugewiesen“; ohne Filter „Filter: alle“.</summary>
    class function FilterCaption(const AFilter: TAtlasMergeFilter): string; static;
    /// <summary>„Sortierung: zuletzt geändert“.</summary>
    class function OrderCaption(AOrder: TAtlasMergeOrder): string; static;
    /// <summary>Die Zeile.</summary>
    property Bar: TPanel read FBar;
    /// <summary>Beschriftung „Filter“.</summary>
    property FilterLabel: TLabel read FFilterLabel;
    /// <summary>Beschriftung „Sortierung“.</summary>
    property OrderLabel: TLabel read FOrderLabel;
    /// <summary>Menü „Filter“.</summary>
    property FilterMenu: TPopupMenu read FFilterMenu;
    /// <summary>Menü „Sortierung“.</summary>
    property OrderMenu: TPopupMenu read FOrderMenu;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Graphics,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service;

const
  cBarHeight = 22;
  cMargin = 4;
  cMarginRight = 6;
  cAllLabels = -1;
  cMenuLine = '-';
  cSeparator = ' · ';
  cDropMark = ' ' + #$25BE;
  cOrderTexts: array[TAtlasMergeOrder] of TAtlasMyIssuesTextId = (TAtlasMyIssuesTextId.IssuesTogetherOrderUpdated,
    TAtlasMyIssuesTextId.IssuesTogetherOrderState, TAtlasMyIssuesTextId.IssuesTogetherOrderSource,
    TAtlasMyIssuesTextId.IssuesTogetherOrderVotes);

{ TAtlasIssuesTogetherBar }

constructor TAtlasIssuesTogetherBar.Create(AOwner: TComponent; AParent: TWinControl;
  const AOnChange: TAtlasIssuesTogetherChange);
begin
  inherited Create;
  FOnChange := AOnChange;
  FBar := TPanel.Create(AOwner);
  FBar.Parent := AParent;
  FBar.Align := alTop;
  FBar.BevelOuter := bvNone;
  FBar.ShowCaption := False;
  FBar.ParentBackground := True;
  FBar.Height := AParent.ScaleValue(cBarHeight);
  FBar.Visible := False;
  FFilterMenu := TPopupMenu.Create(AOwner);
  FOrderMenu := TPopupMenu.Create(AOwner);
  FFilterLabel := AddLabel(alLeft, TAtlasMyIssuesTextId.IssuesTogetherFilterHint, FilterLabelClick);
  FOrderLabel := AddLabel(alRight, TAtlasMyIssuesTextId.IssuesTogetherOrderHint, OrderLabelClick);
end;

function TAtlasIssuesTogetherBar.AddLabel(AAlign: TAlign; AHint: TAtlasMyIssuesTextId;
  const AClick: TNotifyEvent): TLabel;
begin
  Result := TLabel.Create(FBar.Owner);
  Result.Parent := FBar;
  Result.Align := AAlign;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, cMargin, cMargin, cMarginRight, 0);
  // Labels aus dem Tracker können ein „&“ tragen.
  Result.ShowAccelChar := False;
  Result.Cursor := crHandPoint;
  Result.ShowHint := True;
  Result.Hint := TAtlasMyIssuesStrings.Text(AHint);
  TAtlasUiTheme.UseFontColor(Result, clHotLight);
  Result.OnClick := AClick;
end;

function TAtlasIssuesTogetherBar.AddItem(AMenu: TPopupMenu; const ACaption: string; ATag: Integer;
  const AClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  Result.OnClick := AClick;
  AMenu.Items.Add(Result);
end;

procedure TAtlasIssuesTogetherBar.FilterLabelClick(Sender: TObject);
begin
  FillFilter;
  TAtlasMenus.PopupBelow(FFilterMenu, FFilterLabel);
end;

procedure TAtlasIssuesTogetherBar.OrderLabelClick(Sender: TObject);
begin
  FillOrder;
  TAtlasMenus.PopupBelow(FOrderMenu, FOrderLabel);
end;

procedure TAtlasIssuesTogetherBar.Change(AOrder: TAtlasMergeOrder; const AFilter: TAtlasMergeFilter);
begin
  if Assigned(FOnChange) then
  begin
    FOnChange(AOrder, AFilter);
  end;
end;

procedure TAtlasIssuesTogetherBar.OpenClick(Sender: TObject);
var
  mFilter: TAtlasMergeFilter;
begin
  mFilter := FTogether.Filter;
  mFilter.OpenOnly := not mFilter.OpenOnly;
  Change(FTogether.Order, mFilter);
end;

procedure TAtlasIssuesTogetherBar.MineClick(Sender: TObject);
var
  mFilter: TAtlasMergeFilter;
begin
  mFilter := FTogether.Filter;
  mFilter.MineOnly := not mFilter.MineOnly;
  Change(FTogether.Order, mFilter);
end;

procedure TAtlasIssuesTogetherBar.LabelNameClick(Sender: TObject);
var
  mFilter: TAtlasMergeFilter;
  mIndex: Integer;
begin
  mFilter := FTogether.Filter;
  mFilter.LabelName := '';
  mIndex := TMenuItem(Sender).Tag;
  if (mIndex >= 0) and (mIndex <= High(FMenuLabels)) then
  begin
    mFilter.LabelName := FMenuLabels[mIndex];
  end;
  Change(FTogether.Order, mFilter);
end;

procedure TAtlasIssuesTogetherBar.OrderClick(Sender: TObject);
begin
  Change(TAtlasMergeOrder(TMenuItem(Sender).Tag), FTogether.Filter);
end;

procedure TAtlasIssuesTogetherBar.Update(const AView: TAtlasIssuesView; AAbove: TControl; AMeasure: Boolean);
begin
  FTogether := AView.Together;
  FOffersVotes := AView.OffersVotes;
  FBar.Visible := FTogether.Active;
  if FTogether.Active then
  begin
    // Beim Einblenden ordnet die VCL nach Top: unter die Klapplisten.
    FBar.Top := AAbove.Top + AAbove.Height;
  end;
  // Die Beschriftungen messen ihren Text: erst mit Fenster.
  if FTogether.Active and AMeasure then
  begin
    FFilterLabel.Caption := FilterCaption(FTogether.Filter) + cDropMark;
    FOrderLabel.Caption := OrderCaption(FTogether.Order) + cDropMark;
  end;
end;

procedure TAtlasIssuesTogetherBar.FillFilter;
var
  mItem: TMenuItem;
  mMine: TAtlasMyIssuesTextId;
begin
  FFilterMenu.Items.Clear;
  mItem := AddItem(FFilterMenu, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesTogetherItemOpen), 0, OpenClick);
  mItem.Checked := FTogether.Filter.OpenOnly;
  mMine := TAtlasMyIssuesTextId.IssuesTogetherItemMine;
  if not FTogether.KnowsMe then
  begin
    mMine := TAtlasMyIssuesTextId.IssuesTogetherItemMineUnknown;
  end;
  mItem := AddItem(FFilterMenu, TAtlasMyIssuesStrings.Text(mMine), 0, MineClick);
  mItem.Checked := FTogether.Filter.MineOnly;
  mItem.Enabled := FTogether.KnowsMe or FTogether.Filter.MineOnly;
  AddLabelItems;
end;

function TAtlasIssuesTogetherBar.LabelsOffered: TArray<string>;
var
  mLabel: string;
begin
  Result := Copy(FTogether.Labels);
  if FTogether.Filter.LabelName = '' then
  begin
    Exit;
  end;
  for mLabel in Result do
  begin
    if SameText(mLabel, FTogether.Filter.LabelName) then
    begin
      Exit;
    end;
  end;
  Result := Result + [FTogether.Filter.LabelName];
end;

procedure TAtlasIssuesTogetherBar.AddLabelItems;
var
  mItem: TMenuItem;
  mIndex: Integer;
begin
  FMenuLabels := LabelsOffered;
  if Length(FMenuLabels) = 0 then
  begin
    Exit;
  end;
  AddItem(FFilterMenu, cMenuLine, 0, nil);
  mItem := AddItem(FFilterMenu, TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesTogetherAllLabels), cAllLabels,
    LabelNameClick);
  mItem.RadioItem := True;
  mItem.Checked := FTogether.Filter.LabelName = '';
  for mIndex := 0 to High(FMenuLabels) do
  begin
    mItem := AddItem(FFilterMenu, FMenuLabels[mIndex].Replace('&', '&&'), mIndex, LabelNameClick);
    mItem.RadioItem := True;
    mItem.Checked := SameText(FMenuLabels[mIndex], FTogether.Filter.LabelName);
  end;
end;

procedure TAtlasIssuesTogetherBar.FillOrder;
var
  mOrder: TAtlasMergeOrder;
  mItem: TMenuItem;
begin
  FOrderMenu.Items.Clear;
  for mOrder := Low(TAtlasMergeOrder) to High(TAtlasMergeOrder) do
  begin
    // Nicht nach etwas ordnen, das die Zeilen nicht zeigen (issues.reactions aus).
    if (mOrder <> TAtlasMergeOrder.Votes) or FOffersVotes then
    begin
      mItem := AddItem(FOrderMenu, TAtlasMyIssuesStrings.Text(cOrderTexts[mOrder]), Ord(mOrder), OrderClick);
      mItem.RadioItem := True;
      mItem.Checked := mOrder = FTogether.Order;
    end;
  end;
end;

class function TAtlasIssuesTogetherBar.FilterCaption(const AFilter: TAtlasMergeFilter): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if AFilter.OpenOnly then
  begin
    mParts := mParts + [TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesTogetherOpen)];
  end;
  if AFilter.MineOnly then
  begin
    mParts := mParts + [TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesTogetherMine)];
  end;
  if AFilter.LabelName <> '' then
  begin
    mParts := mParts + [AFilter.LabelName];
  end;
  if Length(mParts) = 0 then
  begin
    mParts := mParts + [TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.IssuesTogetherFilterNone)];
  end;
  Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.IssuesTogetherFilter, [string.Join(cSeparator, mParts)]);
end;

class function TAtlasIssuesTogetherBar.OrderCaption(AOrder: TAtlasMergeOrder): string;
begin
  Result := TAtlasMyIssuesStrings.Fmt(TAtlasMyIssuesTextId.IssuesTogetherOrder,
    [TAtlasMyIssuesStrings.Text(cOrderTexts[AOrder])]);
end;

end.
