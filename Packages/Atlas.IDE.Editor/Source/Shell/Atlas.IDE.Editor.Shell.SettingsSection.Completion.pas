/// <summary>Reiter „Vervollständigung“ des Moduls Editor im Optionsdialog.</summary>
/// <remarks>
/// Zeilen und Breite der Liste, Detailpanel, Filter-Chips, Lernen, Listenmodus (#497), Vorschau, gelernte Vorschläge
/// (#1890), „Verlauf zurücksetzen“ (#418) und angeheftete Favoriten (#458) mit Liste. Die Einstellungen liest nur die
/// Vervollständigung des Moduls; fehlt das Modul, fehlt der Reiter, die Werte bleiben gespeichert (#1455).
/// Listenbreiten (completion.listWidth, .panelWidth) zieht man an der Liste selbst; der Reiter setzt sie nur auf
/// „automatisch“ bzw. zurück. Favoriten und Verlauf liegen in Dateien neben den Einstellungen und wirken sofort, nicht
/// erst mit OK.</remarks>
unit Atlas.IDE.Editor.Shell.SettingsSection.Completion;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Completion.Favorites,
  Atlas.Plugin.Completion.History,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Base.Core.SettingsSection;

type
  /// <summary>Liste der angehefteten Favoriten (#458) mit „Entfernen“ und „Alle entfernen“ im Reiter
  /// „Vervollständigung“; wirkt sofort, nicht erst mit OK.</summary>
  TAtlasEditorFavoriteRows = class
  private
    FHost: IAtlasSettingsSectionHost;
    FList: TListBox;
    FRemove: TButton;
    FRemoveAll: TButton;
    /// <summary>Schlüssel je Zeile der Liste.</summary>
    FKeys: TArray<string>;
    FOnFavorites: TFunc<TArray<TAtlasFavorite>>;
    FOnRemove: TProc<TArray<string>>;
    /// <summary>Gewählte Favoriten entfernen.</summary>
    procedure RemoveClick(Sender: TObject);
    /// <summary>Alle Favoriten entfernen.</summary>
    procedure RemoveAllClick(Sender: TObject);
  public
    /// <summary>Favoriten aus AFavorites lesen und dort lösen.</summary>
    procedure Use(const AFavorites: IAtlasIdeFavorites);
    /// <summary>Liste und Knöpfe in AHost anlegen (Elemente gehören AOwner); gesperrt, wenn ASwitch aus ist.
    /// </summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost; AOwner: TComponent; ASwitch: TComponent);
    /// <summary>Liste neu lesen; ohne Fenster füllt sie der nächste Aufruf mit Fenster.</summary>
    procedure Refresh;
    /// <summary>Elemente vergessen; danach greift nichts mehr auf die Seite zu.</summary>
    procedure Close;
    /// <summary>Angeheftete Favoriten für die Liste; nil = keine Liste.</summary>
    property OnFavorites: TFunc<TArray<TAtlasFavorite>> read FOnFavorites write FOnFavorites;
    /// <summary>Favoriten mit diesen Schlüsseln lösen, sofort.</summary>
    property OnRemove: TProc<TArray<string>> read FOnRemove write FOnRemove;
    /// <summary>Liste der Favoriten (zum Testen).</summary>
    [TestSeam]
    property List: TListBox read FList;
    /// <summary>Knopf „Entfernen“.</summary>
    [TestSeam]
    property Remove: TButton read FRemove;
    /// <summary>Knopf „Alle entfernen“.</summary>
    [TestSeam]
    property RemoveAll: TButton read FRemoveAll;
  end;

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
    FFavoriteRows: TAtlasEditorFavoriteRows;
    /// <summary>Breiten der Liste (gezogen bzw. zurückgesetzt), gespeichert mit OK.</summary>
    FListWidth: Integer;
    FPanelWidth: Integer;
    FOnResetHistory: TProc;
    /// <summary>Pfeile neben der Zahl der Zeilen; das Feld bleibt an completion.visibleRows gebunden.</summary>
    procedure AddRowsUpDown;
    /// <summary>Liste: Zeilen, Breite, Detailpanel, Filter-Chips, Lernen, Favoriten, Listenmodus und
    /// Vorschau.</summary>
    procedure BuildList;
    /// <summary>Gelernte Vorschläge: Schalter, Pause, Mindestanteil und Mindestzahl.</summary>
    procedure BuildSuggestions;
    /// <summary>Knöpfe „Verlauf zurücksetzen“ und „Breiten zurücksetzen“.</summary>
    procedure BuildButtons;
    /// <summary>Liste der Favoriten unter ihrer Überschrift.</summary>
    procedure BuildFavorites;
    /// <summary>„Automatische Breite“ umgeschaltet: gezogene Breite vergessen bzw. die letzte oder die Vorgabe
    /// nehmen.</summary>
    procedure AutoWidthClick(Sender: TObject);
    /// <summary>„Verlauf zurücksetzen“: Verlauf löschen und den Knopf sperren.</summary>
    procedure ResetHistoryClick(Sender: TObject);
    /// <summary>„Breiten zurücksetzen“: Vorgaben für Liste und Detailpanel.</summary>
    procedure ResetWidthsClick(Sender: TObject);
    /// <summary>Häkchen „Automatische Breite“ nach der Breite setzen, ohne den Klick auszulösen.</summary>
    procedure ShowAutoWidth;
  protected
    procedure BuildRows; override;
  public
    /// <summary>Abschnitt ohne Favoriten und Verlauf; Sections setzt beide.</summary>
    constructor Create; override;
    destructor Destroy; override;
    /// <summary>Legt je Aufruf einen neuen Abschnitt an, der AHistory zurücksetzt und AFavorites zeigt.</summary>
    class function Sections(const AHistory: TFunc<IAtlasIdeHistory>;
      const AFavorites: TFunc<IAtlasIdeFavorites>): TFunc<IAtlasSettingsSection>; static;
    function OwnerId: string; override;
    function AreaId: string; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure WindowReady; override;
    procedure Close; override;
    /// <summary>Liste der angehefteten Favoriten (#458).</summary>
    property Favorites: TAtlasEditorFavoriteRows read FFavoriteRows;
    /// <summary>„Verlauf zurücksetzen“ der lernenden Gewichtung (#418), sofort.</summary>
    property OnResetHistory: TProc read FOnResetHistory write FOnResetHistory;
    /// <summary>Häkchen für die automatische Breite (zum Testen).</summary>
    [TestSeam]
    property AutoWidth: TCheckBox read FAutoWidth;
    /// <summary>Häkchen für Favoriten.</summary>
    [TestSeam]
    property FavoritesCheck: TCheckBox read FFavorites;
    /// <summary>Knopf „Verlauf zurücksetzen“.</summary>
    [TestSeam]
    property ResetHistoryButton: TButton read FResetHistory;
    /// <summary>Auswahl des Listenmodus.</summary>
    [TestSeam]
    property ListModeChoice: TAtlasChoiceBox read FListMode;
    /// <summary>Auswahl des Bereichs des Listenmodus.</summary>
    [TestSeam]
    property ListScopeChoice: TAtlasChoiceBox read FListScope;
    /// <summary>Breite der Liste; 0 = automatisch.</summary>
    property ListWidth: Integer read FListWidth;
    /// <summary>Breite des Detailpanels.</summary>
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
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Options.RowButton,
  Atlas.IDE.Editor.Completion.Hosting.Settings,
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

{ TAtlasEditorFavoriteRows }

procedure TAtlasEditorFavoriteRows.Use(const AFavorites: IAtlasIdeFavorites);
begin
  FOnFavorites :=
    function: TArray<TAtlasFavorite>
    begin
      Result := AFavorites.Items;
    end;
  FOnRemove :=
    procedure(AKeys: TArray<string>)
    begin
      TAtlasGuard.Run(TAtlasFeature.Settings,
        procedure
        begin
          AFavorites.Remove(AKeys);
        end);
    end;
end;

procedure TAtlasEditorFavoriteRows.Build(const AHost: IAtlasSettingsSectionHost; AOwner: TComponent;
  ASwitch: TComponent);
var
  mList, mButtons: TWinControl;
begin
  FHost := AHost;
  mList := FHost.AddRow(cFavoritesListHeight, nil) as TWinControl;
  FList := TAtlasListBox.Create(AOwner);
  FList.Parent := mList;
  FList.Align := alClient;
  FList.MultiSelect := True;
  mButtons := FHost.AddRow(TAtlasSettingsRowButton.cRowHeight, nil) as TWinControl;
  FRemove := TAtlasSettingsRowButton.New(AOwner, mButtons, 0, TAtlasSettingsRowButton.cWidth,
    Txt(TAtlasEditorTextId.SettingsFavoritesRemove), RemoveClick);
  FRemoveAll := TAtlasSettingsRowButton.New(AOwner, mButtons, TAtlasSettingsRowButton.cStep,
    TAtlasSettingsRowButton.cWidth, Txt(TAtlasEditorTextId.SettingsFavoritesRemoveAll), RemoveAllClick);
  // Liste und Knöpfe gehören zum Schalter: gesperrt, wenn er aus ist (#890).
  FHost.Attach(mList, ASwitch);
  FHost.Attach(mButtons, ASwitch);
end;

procedure TAtlasEditorFavoriteRows.Refresh;
var
  mFavorites: TArray<TAtlasFavorite>;
  mFavorite: TAtlasFavorite;
  mAny: Boolean;
begin
  // Ohne Fenster füllt WindowReady die Liste.
  if (FList = nil) or not FHost.ListReady(FList) then
  begin
    Exit;
  end;
  mFavorites := nil;
  if Assigned(FOnFavorites) then
  begin
    mFavorites := FOnFavorites();
  end;
  FKeys := nil;
  mAny := Length(mFavorites) > 0;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mFavorite in mFavorites do
    begin
      FList.Items.Add(mFavorite.DisplayName);
      FKeys := FKeys + [mFavorite.Key];
    end;
    if not mAny then
    begin
      FList.Items.Add(Txt(TAtlasEditorTextId.SettingsFavoritesNone));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  FHost.Allow(FList, mAny);
  FHost.Allow(FRemove, mAny and Assigned(FOnRemove));
  FHost.Allow(FRemoveAll, mAny and Assigned(FOnRemove));
end;

procedure TAtlasEditorFavoriteRows.RemoveClick(Sender: TObject);
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  if not Assigned(FOnRemove) then
  begin
    Exit;
  end;
  mKeys := nil;
  for mIndex := 0 to Min(FList.Items.Count, Length(FKeys)) - 1 do
  begin
    if FList.Selected[mIndex] then
    begin
      mKeys := mKeys + [FKeys[mIndex]];
    end;
  end;
  if Length(mKeys) = 0 then
  begin
    Exit;
  end;
  FOnRemove(mKeys);
  Refresh;
end;

procedure TAtlasEditorFavoriteRows.RemoveAllClick(Sender: TObject);
begin
  if not Assigned(FOnRemove) or (Length(FKeys) = 0) then
  begin
    Exit;
  end;
  FOnRemove(Copy(FKeys));
  Refresh;
end;

procedure TAtlasEditorFavoriteRows.Close;
begin
  FList := nil;
  FRemove := nil;
  FRemoveAll := nil;
  FKeys := nil;
  FHost := nil;
end;

{ TAtlasEditorCompletionSection }

constructor TAtlasEditorCompletionSection.Create;
begin
  inherited Create;
  FFavoriteRows := TAtlasEditorFavoriteRows.Create;
end;

destructor TAtlasEditorCompletionSection.Destroy;
begin
  FFavoriteRows.Free;
  inherited Destroy;
end;

class function TAtlasEditorCompletionSection.Sections(const AHistory: TFunc<IAtlasIdeHistory>;
  const AFavorites: TFunc<IAtlasIdeFavorites>): TFunc<IAtlasSettingsSection>;
begin
  Result :=
    function: IAtlasSettingsSection
    var
      mSection: TAtlasEditorCompletionSection;
      mHistory: IAtlasIdeHistory;
    begin
      mSection := TAtlasEditorCompletionSection.Create;
      Result := mSection;
      mHistory := AHistory();
      mSection.OnResetHistory :=
        procedure
        begin
          mHistory.Reset;
        end;
      mSection.Favorites.Use(AFavorites());
    end;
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
  mRow := Host.AddRow(TAtlasSettingsRowButton.cRowHeight, nil) as TWinControl;
  FResetHistory := TAtlasSettingsRowButton.New(FOwner, mRow, 0, TAtlasSettingsRowButton.cWidth,
    Txt(TAtlasEditorTextId.SettingsResetHistory), ResetHistoryClick);
  FResetWidths := TAtlasSettingsRowButton.New(FOwner, mRow, TAtlasSettingsRowButton.cStep,
    TAtlasSettingsRowButton.cWidth, Txt(TAtlasEditorTextId.SettingsResetWidths), ResetWidthsClick);
end;

procedure TAtlasEditorCompletionSection.BuildFavorites;
begin
  Title(Txt(TAtlasEditorTextId.SettingsFavoritesTitle));
  FFavoriteRows.Build(Host, FOwner, FFavorites);
end;

procedure TAtlasEditorCompletionSection.BuildRows;
begin
  FreeAndNil(FOwner);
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
    FListWidth := TAtlasCompletionListSettings.cMinListWidth + cManualListWidthExtra;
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
  FListWidth := TAtlasCompletionListSettings.Defaults.ListWidth;
  FPanelWidth := TAtlasCompletionListSettings.Defaults.PanelWidth;
  ShowAutoWidth;
  Host.Allow(FResetWidths, False);
  Host.Changed;
end;

procedure TAtlasEditorCompletionSection.WindowReady;
begin
  inherited WindowReady;
  FFavoriteRows.Refresh;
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
  FFavoriteRows.Close;
  FreeAndNil(FOwner);
  inherited Close;
end;

end.
