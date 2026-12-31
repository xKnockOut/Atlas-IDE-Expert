/// <summary>Listen des Dialogs „Atlas-Regellücken“ (VCL, im Code gebaut): Compilercodes, Stellen des gewählten Codes
/// und Quellzeile der gewählten Stelle.</summary>
/// <remarks>
/// Mittelteil des Dialogs „Atlas-Regellücken“ (#3933), reine VCL. Gruppen je Compilercode (Fehler fett in der
/// Fehlerfarbe, Warnungen in der Warnfarbe), darunter die Stellen der gewählten Gruppe und die Quellzeile mit
/// markiertem Namen. Die Höhen rechnet TAtlasRuleGapLayout; unter der Mindestgröße rollt der Inhalt. Eine neue Liste
/// behält die Auswahl; fehlt die gewählte Zeile, gilt ihre Nachbarin. Springen und Entfernen meldet die Fläche nur
/// (Events); ausführen lässt es der Dialog.</remarks>
unit Atlas.IDE.Build.RuleGaps.Hosting.Lists;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Build.RuleGaps.Contract;

type
  /// <summary>Steuerelemente der Fläche; der Dialog und Tests lesen sie hier.</summary>
  TAtlasRuleGapListControls = record
    Groups: TAtlasListView;
    Sites: TAtlasListView;
    Snippet: TMemo;
  end;

  /// <summary>Was die Fläche meldet; alle gesetzt.</summary>
  TAtlasRuleGapListEvents = record
    /// <summary>Andere Gruppe oder Stelle gewählt.</summary>
    Changed: TProc;
    /// <summary>Enter oder Doppelklick in den Stellen.</summary>
    Jump: TProc;
    /// <summary>Entf: True in den Gruppen (der ganze Code), False in den Stellen.</summary>
    Remove: TProc<Boolean>;
  end;

  TAtlasRuleGapLists = class(TScrollBox)
  private
    FView: TAtlasRuleGapListControls;
    FEvents: TAtlasRuleGapListEvents;
    FLogic: IAtlasRuleGapLogic;
    FList: TAtlasRuleGapList;
    /// <summary>Rollender Inhalt; nie niedriger als die Mindesthöhen.</summary>
    FContent: TPanel;
    FSitesPanel: TPanel;
    /// <summary>Gewünschte Höhe der Stellenliste in logischen Pixeln; der Teiler ändert sie.</summary>
    FSitesHeight: Integer;
    FArranging: Boolean;
    FFilling: Boolean;
    /// <summary>Gruppenliste mit ihren Spalten anlegen.</summary>
    procedure BuildGroups;
    /// <summary>Überschrift „Stellen“ und Stellenliste anlegen.</summary>
    procedure BuildSites;
    /// <summary>Quellzeile unter den Stellen anlegen.</summary>
    procedure BuildSnippet;
    /// <summary>Höhen der drei Flächen neu verteilen.</summary>
    procedure Arrange;
    /// <summary>Teiler gezogen: neue Höhe der Stellenliste merken.</summary>
    procedure SplitterMoved(Sender: TObject);
    /// <summary>Gruppenliste neu aufbauen, eine Zeile je Code.</summary>
    procedure FillGroups;
    /// <summary>Stellen der gewählten Gruppe.</summary>
    procedure FillSites;
    /// <summary>Quellzeile der gewählten Stelle, mit dem Namen aus der Meldung markiert.</summary>
    procedure ShowSnippet;
    /// <summary>Gewählte Gruppe und danach ihre Nachbarn, die nächsten zuerst; leer ohne Auswahl.</summary>
    function NearbyGroups: TArray<TAtlasRuleGapGroup>;
    /// <summary>Gewählte Stelle und danach ihre Nachbarn, die nächsten zuerst; leer ohne Auswahl.</summary>
    function NearbySites: TArray<TAtlasRuleGapSite>;
    /// <summary>Andere Gruppe gewählt oder abgewählt: ihre Stellen zeigen.</summary>
    procedure GroupSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Andere Stelle gewählt oder abgewählt: ihre Quellzeile zeigen.</summary>
    procedure SiteSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
    /// <summary>Entf in den Gruppen entfernt den ganzen Code.</summary>
    procedure GroupKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Enter in den Stellen springt, Entf entfernt die Stelle.</summary>
    procedure SiteKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
    /// <summary>Doppelklick springt zur Stelle wie Enter.</summary>
    procedure SiteDoubleClick(Sender: TObject);
    /// <summary>Farbe und Schrift einer Gruppenzeile nach der Schwere des Codes.</summary>
    procedure DrawGroup(Sender: TCustomListView; AItem: TListItem; AState: TCustomDrawState;
      var ADefaultDraw: Boolean);
    /// <summary>Die übrigen Spalten einer Gruppenzeile wie die erste.</summary>
    procedure DrawGroupCell(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer; AState: TCustomDrawState;
      var ADefaultDraw: Boolean);
  protected
    /// <summary>Verteilt die Höhen bei neuer Größe neu.</summary>
    procedure Resize; override;
  public
    /// <summary>Leere Fläche, die AParent füllt; ALogic nennt den Teil der Quellzeile zum Markieren.</summary>
    constructor CreateLists(AOwner: TComponent; AParent: TWinControl; const ALogic: IAtlasRuleGapLogic;
      const AEvents: TAtlasRuleGapListEvents);
    /// <summary>Zeigt AList; Gruppe und Stelle bleiben gewählt. Ist eine davon weg, folgt ihre nächste Nachbarin, ohne
    /// Auswahl die erste Zeile.</summary>
    procedure ShowList(const AList: TAtlasRuleGapList);
    /// <summary>Gruppe AIndex wählen; die Stellen darunter folgen.</summary>
    procedure SelectGroup(AIndex: Integer);
    /// <summary>Stelle AIndex der gewählten Gruppe wählen.</summary>
    procedure SelectSite(AIndex: Integer);
    /// <summary>Gewählte Gruppe; False ohne.</summary>
    function SelectedGroup(out AGroup: TAtlasRuleGapGroup): Boolean;
    /// <summary>Gewählte Stelle; False ohne.</summary>
    function SelectedSite(out ASite: TAtlasRuleGapSite): Boolean;
    /// <summary>Steuerelemente der Fläche.</summary>
    property View: TAtlasRuleGapListControls read FView;
    /// <summary>Gezeigte Lücken.</summary>
    property List: TAtlasRuleGapList read FList;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Build.RuleGaps.Hosting.Layout,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

const
  cSnippetFont = 'Consolas';
  cSnippetFontSize = 9;
  /// <summary>Zeitpunkt so, dass die Spalte als Text sortiert.</summary>
  cTimeFormat = 'yyyy-mm-dd hh:nn';

/// <summary>Schwere nach dem ersten Buchstaben des Codes: E und F Fehler, W Warnung, sonst Hinweis.</summary>
function KindOf(const ACode: string): TAtlasSignalKind;
begin
  Result := TAtlasSignalKind.Info;
  if ACode.StartsWith('E', True) or ACode.StartsWith('F', True) then
  begin
    Result := TAtlasSignalKind.Error;
  end
  else if ACode.StartsWith('W', True) then
  begin
    Result := TAtlasSignalKind.Warn;
  end;
end;

/// <summary>Liste mit den gemeinsamen Eigenschaften in AParent.</summary>
function NewList(AOwner: TComponent; AParent: TWinControl): TAtlasListView;
begin
  Result := TAtlasListView.Create(AOwner);
  Result.Sortable := True;
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.Align := alClient;
  Result.Parent := AParent;
  Result.HandleNeeded;
end;

/// <summary>Fläche ohne Rahmen in AParent.</summary>
function NewPanel(AOwner: TComponent; AParent: TWinControl; AAlign: TAlign; AHeight: Integer): TPanel;
begin
  Result := TPanel.Create(AOwner);
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.Height := AHeight;
  Result.Align := AAlign;
  Result.Parent := AParent;
end;

/// <summary>APixels (Gerätepixel) von AControl in logischen Pixeln.</summary>
function LogicalOf(AControl: TControl; APixels: Integer): Integer;
begin
  Result := MulDiv(APixels, 96, AControl.CurrentPPI);
end;

/// <summary>Stelle ASite als „Datei, Zeile“; ohne Zeile nur die Datei.</summary>
function PlaceOf(const ASite: TAtlasRuleGapSite): string;
begin
  Result := ExtractFileName(ASite.FileName);
  if ASite.Line > 0 then
  begin
    Result := TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Place, [Result, ASite.Line]);
  end;
end;

/// <summary>Datenzeilen von AList in der gezeigten Reihenfolge: die gewählte, die danach, dann die davor (die nächste
/// zuerst); leer ohne Auswahl.</summary>
function RowsFromSelection(AList: TAtlasListView): TArray<Integer>;
var
  mSelected, mCount, mIndex: Integer;
begin
  Result := nil;
  if AList.Selected = nil then
  begin
    Exit;
  end;
  mSelected := AList.Selected.Index;
  mCount := AList.Items.Count;
  SetLength(Result, mCount);
  for mIndex := mSelected to mCount - 1 do
  begin
    Result[mIndex - mSelected] := AList.RowOf(AList.Items[mIndex]);
  end;
  for mIndex := 0 to mSelected - 1 do
  begin
    Result[mCount - 1 - mIndex] := AList.RowOf(AList.Items[mIndex]);
  end;
end;

/// <summary>Zeile der ersten Gruppe aus AWanted, die AList noch hat; sonst 0.</summary>
function GroupIndexOf(const AList: TAtlasRuleGapList; const AWanted: TArray<TAtlasRuleGapGroup>): Integer;
var
  mWanted: TAtlasRuleGapGroup;
  mIndex: Integer;
begin
  Result := 0;
  for mWanted in AWanted do
  begin
    for mIndex := 0 to High(AList.Groups) do
    begin
      if AList.Groups[mIndex].Code = mWanted.Code then
      begin
        Exit(mIndex);
      end;
    end;
  end;
end;

/// <summary>Zeile der ersten Stelle aus AWanted, die AGroup noch hat; sonst 0.</summary>
function SiteIndexOf(const AGroup: TAtlasRuleGapGroup; const AWanted: TArray<TAtlasRuleGapSite>): Integer;
var
  mWanted: TAtlasRuleGapSite;
  mIndex: Integer;
begin
  Result := 0;
  for mWanted in AWanted do
  begin
    for mIndex := 0 to High(AGroup.Sites) do
    begin
      if TPathKeys.Same(AGroup.Sites[mIndex].FileName, mWanted.FileName) and
        (AGroup.Sites[mIndex].Line = mWanted.Line) then
      begin
        Exit(mIndex);
      end;
    end;
  end;
end;

{ TAtlasRuleGapLists }

constructor TAtlasRuleGapLists.CreateLists(AOwner: TComponent; AParent: TWinControl; const ALogic: IAtlasRuleGapLogic;
  const AEvents: TAtlasRuleGapListEvents);
begin
  inherited Create(AOwner);
  FLogic := ALogic;
  FEvents := AEvents;
  FSitesHeight := TAtlasRuleGapLayout.cSites;
  BorderStyle := bsNone;
  Align := alClient;
  Parent := AParent;
  BuildGroups;
  BuildSnippet;
  BuildSites;
  Arrange;
end;

procedure TAtlasRuleGapLists.BuildGroups;
begin
  FContent := NewPanel(Self, Self, alNone, Height);
  FView.Groups := NewList(Self, FContent);
  FView.Groups.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnCode), TAtlasRuleGapLayout.cCodeColumn);
  FView.Groups.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnCount), TAtlasRuleGapLayout.cCountColumn,
    taRightJustify);
  FView.Groups.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnLast), TAtlasRuleGapLayout.cLastColumn);
  FView.Groups.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnDelphi),
    TAtlasRuleGapLayout.cDelphiColumn);
  FView.Groups.FillColumn(FView.Groups.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnExample),
    TAtlasRuleGapLayout.cMinExampleColumn).Index, TAtlasRuleGapLayout.cMinExampleColumn);
  FView.Groups.OnSelectItem := GroupSelected;
  FView.Groups.OnKeyDown := GroupKeyDown;
  FView.Groups.OnCustomDrawItem := DrawGroup;
  FView.Groups.OnCustomDrawSubItem := DrawGroupCell;
end;

procedure TAtlasRuleGapLists.BuildSnippet;
begin
  FView.Snippet := TMemo.Create(Self);
  FView.Snippet.Height := ScaleValue(TAtlasRuleGapLayout.cSnippet);
  FView.Snippet.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FView.Snippet, 0, TAtlasRuleGapLayout.cGap, 0, 0);
  FView.Snippet.Align := alBottom;
  FView.Snippet.Parent := FContent;
  FView.Snippet.ReadOnly := True;
  FView.Snippet.TabStop := False;
  FView.Snippet.WordWrap := False;
  FView.Snippet.HideSelection := False;
  FView.Snippet.Font.Name := cSnippetFont;
  FView.Snippet.Font.Size := cSnippetFontSize;
end;

procedure TAtlasRuleGapLists.BuildSites;
var
  mHeading: TLabel;
  mSplitter: TSplitter;
begin
  // Top 0 stellt die Fläche über die Quellzeile (alBottom ordnet nach der Lage).
  FSitesPanel := NewPanel(Self, FContent, alBottom,
    ScaleValue(TAtlasRuleGapLayout.cHeading + TAtlasRuleGapLayout.cSites));
  mHeading := TLabel.Create(Self);
  mHeading.AutoSize := False;
  mHeading.Height := ScaleValue(TAtlasRuleGapLayout.cHeading);
  mHeading.Layout := tlCenter;
  mHeading.Align := alTop;
  mHeading.Parent := FSitesPanel;
  mHeading.Caption := TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.Sites);
  FView.Sites := NewList(Self, FSitesPanel);
  FView.Sites.FillColumn(FView.Sites.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnPlace),
    TAtlasRuleGapLayout.cMinPlaceColumn).Index, TAtlasRuleGapLayout.cMinPlaceColumn);
  FView.Sites.AddColumn(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.ColumnMessage),
    TAtlasRuleGapLayout.cMessageColumn);
  FView.Sites.OnSelectItem := SiteSelected;
  FView.Sites.OnKeyDown := SiteKeyDown;
  FView.Sites.OnDblClick := SiteDoubleClick;
  mSplitter := TAtlasSplitPane.Place(Self, FContent, FSitesPanel, alBottom,
    TAtlasRuleGapLayout.cHeading + TAtlasRuleGapLayout.cMinSites, TAtlasRuleGapLayout.cSplitter);
  mSplitter.OnMoved := SplitterMoved;
end;

procedure TAtlasRuleGapLists.Resize;
begin
  inherited Resize;
  Arrange;
end;

procedure TAtlasRuleGapLists.Arrange;
var
  mHeights: TAtlasRuleGapHeights;
  mHeight: Integer;
begin
  // Beim Aufbau fehlen die Flächen noch; das Setzen der Breite unten meldet sich selbst wieder.
  if FArranging or (FView.Sites = nil) or not HandleAllocated then
  begin
    Exit;
  end;
  FArranging := True;
  try
    mHeights := TAtlasRuleGapLayout.Heights(LogicalOf(Self, Height), FSitesHeight);
    mHeight := Height;
    if mHeights.Content > LogicalOf(Self, Height) then
    begin
      mHeight := ScaleValue(mHeights.Content);
    end;
    FContent.DisableAlign;
    try
      FContent.Height := mHeight;
      FView.Snippet.Height := ScaleValue(mHeights.Snippet);
      FSitesPanel.Height := ScaleValue(mHeights.Sites + TAtlasRuleGapLayout.cHeading);
    finally
      FContent.EnableAlign;
    end;
    // Nach der Höhe: Eine Bildlaufleiste nimmt Breite weg.
    FContent.Width := ClientWidth;
  finally
    FArranging := False;
  end;
end;

procedure TAtlasRuleGapLists.SplitterMoved(Sender: TObject);
begin
  FSitesHeight := Max(TAtlasRuleGapLayout.cMinSites,
    LogicalOf(Self, FSitesPanel.Height) - TAtlasRuleGapLayout.cHeading);
  Arrange;
end;

{ Inhalt }

function TAtlasRuleGapLists.NearbyGroups: TArray<TAtlasRuleGapGroup>;
var
  mRows: TArray<Integer>;
  mIndex: Integer;
begin
  mRows := RowsFromSelection(FView.Groups);
  Result := nil;
  SetLength(Result, Length(mRows));
  for mIndex := 0 to High(mRows) do
  begin
    Result[mIndex] := FList.Groups[mRows[mIndex]];
  end;
end;

function TAtlasRuleGapLists.NearbySites: TArray<TAtlasRuleGapSite>;
var
  mGroup: TAtlasRuleGapGroup;
  mRows: TArray<Integer>;
  mIndex: Integer;
begin
  Result := nil;
  if not SelectedGroup(mGroup) then
  begin
    Exit;
  end;
  mRows := RowsFromSelection(FView.Sites);
  SetLength(Result, Length(mRows));
  for mIndex := 0 to High(mRows) do
  begin
    Result[mIndex] := mGroup.Sites[mRows[mIndex]];
  end;
end;

procedure TAtlasRuleGapLists.ShowList(const AList: TAtlasRuleGapList);
var
  mGroups: TArray<TAtlasRuleGapGroup>;
  mSites: TArray<TAtlasRuleGapSite>;
  mGroup: TAtlasRuleGapGroup;
begin
  // Auswahl vor dem Neuaufbau.
  mGroups := NearbyGroups;
  mSites := NearbySites;
  FList := AList;
  FillGroups;
  SelectGroup(GroupIndexOf(FList, mGroups));
  if SelectedGroup(mGroup) then
  begin
    SelectSite(SiteIndexOf(mGroup, mSites));
  end;
end;

procedure TAtlasRuleGapLists.FillGroups;
var
  mGroup: TAtlasRuleGapGroup;
  mItem: TListItem;
  mLast: string;
begin
  FFilling := True;
  FView.Groups.Items.BeginUpdate;
  try
    FView.Groups.Items.Clear;
    for mGroup in FList.Groups do
    begin
      mLast := '';
      if mGroup.Last > 0 then
      begin
        mLast := FormatDateTime(cTimeFormat, mGroup.Last, TFormatSettings.Invariant);
      end;
      mItem := FView.Groups.Items.Add;
      mItem.Caption := mGroup.Code;
      mItem.SubItems.Add(IntToStr(mGroup.Count));
      mItem.SubItems.Add(mLast);
      mItem.SubItems.Add(mGroup.Delphi);
      mItem.SubItems.Add(mGroup.Example);
    end;
  finally
    FView.Groups.Items.EndUpdate;
    FView.Groups.Resort;
    FView.Groups.FitColumns;
    FFilling := False;
  end;
end;

procedure TAtlasRuleGapLists.FillSites;
var
  mGroup: TAtlasRuleGapGroup;
  mSite: TAtlasRuleGapSite;
  mItem: TListItem;
begin
  if not SelectedGroup(mGroup) then
  begin
    mGroup := Default(TAtlasRuleGapGroup);
  end;
  FFilling := True;
  FView.Sites.Items.BeginUpdate;
  try
    FView.Sites.Items.Clear;
    for mSite in mGroup.Sites do
    begin
      mItem := FView.Sites.Items.Add;
      mItem.Caption := PlaceOf(mSite);
      mItem.SubItems.Add(mSite.Message);
    end;
  finally
    FView.Sites.Items.EndUpdate;
    FView.Sites.Resort;
    FView.Sites.FitColumns;
    FFilling := False;
  end;
end;

procedure TAtlasRuleGapLists.ShowSnippet;
var
  mSite: TAtlasRuleGapSite;
  mStart, mLength: Integer;
begin
  if not SelectedSite(mSite) then
  begin
    FView.Snippet.Text := '';
    Exit;
  end;
  FView.Snippet.Text := mSite.Snippet;
  FLogic.Mark(mSite, mStart, mLength);
  FView.Snippet.SelStart := mStart;
  FView.Snippet.SelLength := mLength;
end;

{ Auswahl }

function TAtlasRuleGapLists.SelectedGroup(out AGroup: TAtlasRuleGapGroup): Boolean;
var
  mRow: Integer;
begin
  mRow := FView.Groups.SelectedRow;
  Result := (mRow >= 0) and (mRow <= High(FList.Groups));
  if Result then
  begin
    AGroup := FList.Groups[mRow];
  end;
end;

function TAtlasRuleGapLists.SelectedSite(out ASite: TAtlasRuleGapSite): Boolean;
var
  mGroup: TAtlasRuleGapGroup;
  mRow: Integer;
begin
  mRow := FView.Sites.SelectedRow;
  Result := SelectedGroup(mGroup) and (mRow >= 0) and (mRow <= High(mGroup.Sites));
  if Result then
  begin
    ASite := mGroup.Sites[mRow];
  end;
end;

procedure TAtlasRuleGapLists.SelectGroup(AIndex: Integer);
begin
  FFilling := True;
  try
    FView.Groups.SelectDataRow(AIndex);
  finally
    FFilling := False;
  end;
  FillSites;
  SelectSite(0);
end;

procedure TAtlasRuleGapLists.SelectSite(AIndex: Integer);
begin
  FFilling := True;
  try
    FView.Sites.SelectDataRow(AIndex);
  finally
    FFilling := False;
  end;
  ShowSnippet;
  FEvents.Changed();
end;

procedure TAtlasRuleGapLists.GroupSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  // Auch das Abwählen (Klick neben die Zeilen): Die Knöpfe des Dialogs gelten der Auswahl.
  if not FFilling then
  begin
    FillSites;
    SelectSite(0);
  end;
end;

procedure TAtlasRuleGapLists.SiteSelected(Sender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  if not FFilling then
  begin
    ShowSnippet;
    FEvents.Changed();
  end;
end;

{ Darstellung und Tastatur }

procedure TAtlasRuleGapLists.DrawGroup(Sender: TCustomListView; AItem: TListItem; AState: TCustomDrawState;
  var ADefaultDraw: Boolean);
var
  mKind: TAtlasSignalKind;
begin
  ADefaultDraw := True;
  TAtlasUiTheme.RowColors(Sender.Canvas, Sender, AItem.Selected, False);
  mKind := KindOf(AItem.Caption);
  Sender.Canvas.Font.Style := [];
  if mKind = TAtlasSignalKind.Error then
  begin
    Sender.Canvas.Font.Style := [TFontStyle.fsBold];
  end;
  if not AItem.Selected and (mKind <> TAtlasSignalKind.Info) then
  begin
    Sender.Canvas.Font.Color := TAtlasUiTheme.TextColor(mKind);
  end;
end;

procedure TAtlasRuleGapLists.DrawGroupCell(Sender: TCustomListView; AItem: TListItem; ASubItem: Integer;
  AState: TCustomDrawState; var ADefaultDraw: Boolean);
begin
  DrawGroup(Sender, AItem, AState, ADefaultDraw);
end;

procedure TAtlasRuleGapLists.GroupKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  if (AKey = VK_DELETE) and (AShift = []) then
  begin
    AKey := 0;
    FEvents.Remove(True);
  end;
end;

procedure TAtlasRuleGapLists.SiteKeyDown(Sender: TObject; var AKey: Word; AShift: TShiftState);
begin
  if AShift <> [] then
  begin
    Exit;
  end;
  case AKey of
    VK_RETURN:
      begin
        AKey := 0;
        FEvents.Jump();
      end;
    VK_DELETE:
      begin
        AKey := 0;
        FEvents.Remove(False);
      end;
  end;
end;

procedure TAtlasRuleGapLists.SiteDoubleClick(Sender: TObject);
begin
  FEvents.Jump();
end;

end.
