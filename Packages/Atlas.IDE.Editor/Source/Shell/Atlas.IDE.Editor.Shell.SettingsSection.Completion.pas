unit Atlas.IDE.Editor.Shell.SettingsSection.Completion;

// Reiter „Vervollständigung“ des Moduls Editor im Optionsdialog: Zeilen und Breite der Liste, Detailpanel,
// Filter-Chips, Lernen, Listenmodus (#497), Vorschau, gelernte Vorschläge (#1890), „Verlauf zurücksetzen“ (#418)
// und angeheftete Favoriten (#458) mit Liste. Die Einstellungen liest nur die Vervollständigung des Moduls; fehlt
// das Modul, fehlt der Reiter, die Werte bleiben gespeichert (#1455).
// Listenbreiten (completion.listWidth, .panelWidth) zieht man an der Liste selbst; der Reiter setzt sie nur auf
// „automatisch“ bzw. zurück. Favoriten und Verlauf liegen in Dateien neben den Einstellungen und wirken sofort,
// nicht erst mit OK.

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Completion.Favorites,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Core.SettingsSection;

type
  /// <summary>Reiter „Vervollständigung“ (#2929): Werte der Liste, Favoriten, Verlauf.</summary>
  TAtlasEditorCompletionSection = class(TAtlasSettingsSection)
  public const
    cOwnerId = 'atlas.editor';
    /// <summary>Bereich completion (x-area): eigener Reiter mit der Beschriftung des Katalogs.</summary>
    cAreaId = 'completion';
    cListWidthKey = 'completion.listWidth';
    cPanelWidthKey = 'completion.panelWidth';
  private
    /// <summary>Besitzer der eigenen Elemente in den Zeilen der Seite; frei in Close.</summary>
    FOwner: TComponent;
    FRows: TEdit;
    FAutoWidth: TCheckBox;
    FFavorites: TCheckBox;
    FListMode: TAtlasChoiceBox;
    FListScope: TAtlasChoiceBox;
    FResetHistory: TButton;
    FResetWidths: TButton;
    FFavoritesList: TListBox;
    FFavoritesRemove: TButton;
    FFavoritesRemoveAll: TButton;
    /// <summary>Schlüssel je Zeile der Favoritenliste.</summary>
    FFavoriteKeys: TArray<string>;
    /// <summary>Breiten der Liste (gezogen bzw. zurückgesetzt), gespeichert mit OK.</summary>
    FListWidth: Integer;
    FPanelWidth: Integer;
    FOnFavorites: TFunc<TArray<TAtlasFavorite>>;
    FOnRemoveFavorites: TProc<TArray<string>>;
    FOnResetHistory: TProc;
    procedure AddRowsUpDown;
    procedure BuildList;
    procedure BuildSuggestions;
    procedure BuildButtons;
    procedure BuildFavorites;
    procedure AutoWidthClick(Sender: TObject);
    procedure ResetHistoryClick(Sender: TObject);
    procedure ResetWidthsClick(Sender: TObject);
    procedure FavoritesRemoveClick(Sender: TObject);
    procedure FavoritesRemoveAllClick(Sender: TObject);
    procedure ShowAutoWidth;
  protected
    procedure BuildRows; override;
  public
    /// <summary>Favoriten aus TAtlasIdeFavorites, Verlauf über TAtlasIdeHistory; Tests ersetzen beides.</summary>
    constructor Create; override;
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure WindowReady; override;
    procedure Close; override;
    /// <summary>Liste der angehefteten Favoriten neu lesen (#458).</summary>
    procedure RefreshFavorites;
    /// <summary>Angeheftete Favoriten für die Liste; nil = keine Liste.</summary>
    property OnFavorites: TFunc<TArray<TAtlasFavorite>> read FOnFavorites write FOnFavorites;
    /// <summary>Favoriten mit diesen Schlüsseln lösen („Entfernen“, „Alle entfernen“), sofort.</summary>
    property OnRemoveFavorites: TProc<TArray<string>> read FOnRemoveFavorites write FOnRemoveFavorites;
    /// <summary>„Verlauf zurücksetzen“ der lernenden Gewichtung (#418), sofort.</summary>
    property OnResetHistory: TProc read FOnResetHistory write FOnResetHistory;
    /// <summary>Zum Testen.</summary>
    property AutoWidth: TCheckBox read FAutoWidth;
    property FavoritesCheck: TCheckBox read FFavorites;
    property FavoritesList: TListBox read FFavoritesList;
    property FavoritesRemove: TButton read FFavoritesRemove;
    property FavoritesRemoveAll: TButton read FFavoritesRemoveAll;
    property ResetHistoryButton: TButton read FResetHistory;
    property ListModeChoice: TAtlasChoiceBox read FListMode;
    property ListScopeChoice: TAtlasChoiceBox read FListScope;
    property ListWidth: Integer read FListWidth;
    property PanelWidth: Integer read FPanelWidth;
  end;

implementation

uses
  System.Math,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Completion.Ranking,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.Plugin.Completion.History,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.IDE.Editor.Shell.Texts;

const
  /// <summary>Gezogene Breite der Liste, wenn „automatisch“ abgeschaltet wird und noch keine gezogen wurde: so viel
  /// über der kleinsten Breite.</summary>
  cManualListWidthExtra = 160;
  /// <summary>Höhe der Liste der Favoriten (etwa fünf Einträge).</summary>
  cFavoritesListHeight = 80;

function Txt(AId: TAtlasEditorTextId): string;
begin
  Result := TAtlasEditorStrings.Text(AId);
end;

/// <summary>Werte der Auswahl in der Reihenfolge von TAtlasListMode bzw. TAtlasListScope.</summary>
function ListModeValues: TArray<string>;
var
  mMode: TAtlasListMode;
begin
  Result := nil;
  for mMode := Low(TAtlasListMode) to High(TAtlasListMode) do
  begin
    Result := Result + [TAtlasListModes.cModeNames[mMode]];
  end;
end;

function ListScopeValues: TArray<string>;
var
  mScope: TAtlasListScope;
begin
  Result := nil;
  for mScope := Low(TAtlasListScope) to High(TAtlasListScope) do
  begin
    Result := Result + [TAtlasListModes.cScopeNames[mScope]];
  end;
end;

{ TAtlasEditorCompletionSection }

constructor TAtlasEditorCompletionSection.Create;
begin
  inherited Create;
  FOnFavorites :=
    function: TArray<TAtlasFavorite>
    begin
      Result := TAtlasIdeFavorites.Items;
    end;
  FOnRemoveFavorites :=
    procedure(AKeys: TArray<string>)
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          TAtlasIdeFavorites.Remove(AKeys);
        end);
    end;
  FOnResetHistory := TAtlasIdeHistory.Reset;
end;

function TAtlasEditorCompletionSection.OwnerId: string;
begin
  Result := cOwnerId;
end;

function TAtlasEditorCompletionSection.AreaId: string;
begin
  Result := cAreaId;
end;

procedure TAtlasEditorCompletionSection.AddRowsUpDown;
var
  mUpDown: TUpDown;
begin
  // Pfeile neben der Zahl der Zeilen; das Feld bleibt an completion.visibleRows gebunden.
  mUpDown := TUpDown.Create(FOwner);
  mUpDown.Parent := FRows.Parent;
  mUpDown.Min := TAtlasPluginSettings.cMinVisibleRows;
  mUpDown.Max := TAtlasPluginSettings.cMaxVisibleRows;
  mUpDown.Associate := FRows;
end;

procedure TAtlasEditorCompletionSection.BuildList;
begin
  FRows := Number('completion.visibleRows', Txt(TAtlasEditorTextId.SettingsRows));
  AddRowsUpDown;
  FAutoWidth := OwnCheck(Txt(TAtlasEditorTextId.SettingsAutoWidth),
    TArray<string>.Create(cListWidthKey, cPanelWidthKey));
  FAutoWidth.OnClick := AutoWidthClick;
  Number('completion.openDelayMs', Txt(TAtlasEditorTextId.SettingsOpenDelay));
  Switch('completion.panelCollapsed', Txt(TAtlasEditorTextId.SettingsPanelCollapsed));
  Switch('completion.selectionMarker', Txt(TAtlasEditorTextId.SettingsSelectionMarker));
  Switch('completion.filterChips', Txt(TAtlasEditorTextId.SettingsChips));
  Switch('completion.learning', Txt(TAtlasEditorTextId.SettingsLearning));
  FFavorites := Switch('completion.favorites', Txt(TAtlasEditorTextId.SettingsFavorites));
  Switch('completion.groupInherited', Txt(TAtlasEditorTextId.SettingsGroupInherited));
  Switch('completion.variantBranch', Txt(TAtlasEditorTextId.SettingsCompletionVariantBranch));
  // Nach erwartetem Typ ordnen (#3233, #3248).
  Switch('completion.expectedTypeGroups', Txt(TAtlasEditorTextId.SettingsCompletionExpectedTypeGroups));
  // Platzhalter nach "%" im Formatstring (#2579).
  Switch('completion.formatSpecifiers', Txt(TAtlasEditorTextId.SettingsFormatSpecifiers));
  FListMode := Choice('completion.listMode', Txt(TAtlasEditorTextId.SettingsListMode),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsListModeFilter),
    Txt(TAtlasEditorTextId.SettingsListModeAll), Txt(TAtlasEditorTextId.SettingsListModeRest)), ListModeValues);
  FListScope := Choice('completion.listMode.scope', Txt(TAtlasEditorTextId.SettingsListScope),
    TArray<string>.Create(Txt(TAtlasEditorTextId.SettingsListScopeMembers),
    Txt(TAtlasEditorTextId.SettingsListScopeEverywhere)), ListScopeValues);
  Switch('completion.preview', Txt(TAtlasEditorTextId.SettingsPreview));
end;

procedure TAtlasEditorCompletionSection.BuildSuggestions;
begin
  // Gelernte Vorschläge (#1890): Schattentext nach Enter aus dem eigenen Code.
  Switch('suggestions.learned', Txt(TAtlasEditorTextId.SettingsSuggestionsLearned));
  Number('suggestions.delayMs', Txt(TAtlasEditorTextId.SettingsSuggestionsDelay));
  Number('suggestions.minShare', Txt(TAtlasEditorTextId.SettingsSuggestionsMinShare));
  Number('suggestions.minCount', Txt(TAtlasEditorTextId.SettingsSuggestionsMinCount));
  Switch('suggestions.learnFromUsage', Txt(TAtlasEditorTextId.SettingsSuggestionsLearnFromUsage));
  // Absicherung nach .Create als Schattentext (#3254).
  Switch('suggestions.guard', Txt(TAtlasEditorTextId.SettingsSuggestionsGuard));
end;

procedure TAtlasEditorCompletionSection.BuildButtons;
var
  mRow: TWinControl;
begin
  mRow := Host.AddRow(cButtonRowHeight, nil) as TWinControl;
  FResetHistory := TAtlasSettingsPageSheets.NewRowButton(FOwner, mRow, 0, cRowButtonWidth,
    Txt(TAtlasEditorTextId.SettingsResetHistory), ResetHistoryClick);
  FResetWidths := TAtlasSettingsPageSheets.NewRowButton(FOwner, mRow, cRowButtonStep, cRowButtonWidth,
    Txt(TAtlasEditorTextId.SettingsResetWidths), ResetWidthsClick);
end;

procedure TAtlasEditorCompletionSection.BuildFavorites;
var
  mList, mButtons: TWinControl;
begin
  Title(Txt(TAtlasEditorTextId.SettingsFavoritesTitle));
  mList := Host.AddRow(cFavoritesListHeight, nil) as TWinControl;
  FFavoritesList := TAtlasListBox.Create(FOwner);
  FFavoritesList.Parent := mList;
  FFavoritesList.Align := alClient;
  FFavoritesList.MultiSelect := True;
  mButtons := Host.AddRow(cButtonRowHeight, nil) as TWinControl;
  FFavoritesRemove := TAtlasSettingsPageSheets.NewRowButton(FOwner, mButtons, 0, cRowButtonWidth,
    Txt(TAtlasEditorTextId.SettingsFavoritesRemove), FavoritesRemoveClick);
  FFavoritesRemoveAll := TAtlasSettingsPageSheets.NewRowButton(FOwner, mButtons, cRowButtonStep, cRowButtonWidth,
    Txt(TAtlasEditorTextId.SettingsFavoritesRemoveAll), FavoritesRemoveAllClick);
  // Liste und Knöpfe gehören zum Schalter: gesperrt, wenn er aus ist (#890).
  Host.Attach(mList, FFavorites);
  Host.Attach(mButtons, FFavorites);
end;

procedure TAtlasEditorCompletionSection.BuildRows;
begin
  FOwner := TComponent.Create(nil);
  BuildList;
  BuildSuggestions;
  BuildButtons;
  BuildFavorites;
end;

procedure TAtlasEditorCompletionSection.ShowAutoWidth;
begin
  FAutoWidth.OnClick := nil;
  FAutoWidth.Checked := FListWidth = 0;
  FAutoWidth.OnClick := AutoWidthClick;
end;

procedure TAtlasEditorCompletionSection.Load(const AValues: IAtlasSettingsValues);
begin
  inherited Load(AValues);
  if Closed then
  begin
    Exit;
  end;
  FListWidth := AValues.ReadInteger(cListWidthKey);
  FPanelWidth := AValues.ReadInteger(cPanelWidthKey);
  ShowAutoWidth;
end;

procedure TAtlasEditorCompletionSection.Save(const AValues: IAtlasSettingsValues);
begin
  inherited Save(AValues);
  if Closed then
  begin
    Exit;
  end;
  AValues.WriteInteger(cListWidthKey, FListWidth);
  AValues.WriteInteger(cPanelWidthKey, FPanelWidth);
end;

procedure TAtlasEditorCompletionSection.AutoWidthClick(Sender: TObject);
begin
  // Automatisch: gezogene Breite vergessen; aus: die zuletzt gezogene bzw. die Vorgabe.
  if FAutoWidth.Checked then
  begin
    FListWidth := 0;
  end
  else if FListWidth = 0 then
  begin
    FListWidth := TAtlasPluginSettings.cMinListWidth + cManualListWidthExtra;
  end;
  Host.Changed;
end;

procedure TAtlasEditorCompletionSection.ResetHistoryClick(Sender: TObject);
begin
  if Assigned(FOnResetHistory) then
  begin
    FOnResetHistory();
  end;
  Host.Allow(FResetHistory, False);
end;

procedure TAtlasEditorCompletionSection.ResetWidthsClick(Sender: TObject);
begin
  FListWidth := TAtlasPluginSettings.Defaults.ListWidth;
  FPanelWidth := TAtlasPluginSettings.Defaults.PanelWidth;
  ShowAutoWidth;
  Host.Allow(FResetWidths, False);
  Host.Changed;
end;

procedure TAtlasEditorCompletionSection.WindowReady;
begin
  inherited WindowReady;
  RefreshFavorites;
end;

procedure TAtlasEditorCompletionSection.RefreshFavorites;
var
  mFavorites: TArray<TAtlasFavorite>;
  mFavorite: TAtlasFavorite;
  mAny: Boolean;
begin
  // Ohne Fenster füllt WindowReady die Liste.
  if Closed or (FFavoritesList = nil) or not Host.ListReady(FFavoritesList) then
  begin
    Exit;
  end;
  mFavorites := nil;
  if Assigned(FOnFavorites) then
  begin
    mFavorites := FOnFavorites();
  end;
  FFavoriteKeys := nil;
  mAny := Length(mFavorites) > 0;
  FFavoritesList.Items.BeginUpdate;
  try
    FFavoritesList.Items.Clear;
    for mFavorite in mFavorites do
    begin
      FFavoritesList.Items.Add(mFavorite.DisplayName);
      FFavoriteKeys := FFavoriteKeys + [mFavorite.Key];
    end;
    if not mAny then
    begin
      FFavoritesList.Items.Add(Txt(TAtlasEditorTextId.SettingsFavoritesNone));
    end;
  finally
    FFavoritesList.Items.EndUpdate;
  end;
  Host.Allow(FFavoritesList, mAny);
  Host.Allow(FFavoritesRemove, mAny and Assigned(FOnRemoveFavorites));
  Host.Allow(FFavoritesRemoveAll, mAny and Assigned(FOnRemoveFavorites));
end;

procedure TAtlasEditorCompletionSection.FavoritesRemoveClick(Sender: TObject);
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  if not Assigned(FOnRemoveFavorites) then
  begin
    Exit;
  end;
  mKeys := nil;
  for mIndex := 0 to Min(FFavoritesList.Items.Count, Length(FFavoriteKeys)) - 1 do
  begin
    if FFavoritesList.Selected[mIndex] then
    begin
      mKeys := mKeys + [FFavoriteKeys[mIndex]];
    end;
  end;
  if Length(mKeys) = 0 then
  begin
    Exit;
  end;
  FOnRemoveFavorites(mKeys);
  RefreshFavorites;
end;

procedure TAtlasEditorCompletionSection.FavoritesRemoveAllClick(Sender: TObject);
begin
  if not Assigned(FOnRemoveFavorites) or (Length(FFavoriteKeys) = 0) then
  begin
    Exit;
  end;
  FOnRemoveFavorites(Copy(FFavoriteKeys));
  RefreshFavorites;
end;

procedure TAtlasEditorCompletionSection.Close;
begin
  FRows := nil;
  FAutoWidth := nil;
  FFavorites := nil;
  FListMode := nil;
  FListScope := nil;
  FResetHistory := nil;
  FResetWidths := nil;
  FFavoritesList := nil;
  FFavoritesRemove := nil;
  FFavoritesRemoveAll := nil;
  FFavoriteKeys := nil;
  FreeAndNil(FOwner);
  inherited Close;
end;

end.
