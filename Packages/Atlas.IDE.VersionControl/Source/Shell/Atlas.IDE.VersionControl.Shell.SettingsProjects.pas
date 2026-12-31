/// <summary>Tabelle „Projekte“ (vcs.projects) der Seite Versionsverwaltung.</summary>
/// <remarks>
/// Art und Hauptbranch je Projekt, Projektgruppe oder Ordner (#1286). Die Zeilen liest und schreibt der Teil selbst
/// (eigene Zeilen mit dem Schlüssel vcs.projects); was gespeichert wird und welcher Hauptbranch gilt, entscheidet
/// IAtlasVcsSettingsTables. „Aktuelles Projekt“ und „Hinzufügen …“ stehen in Shell.SettingsProjectAdd, die Tabelle
/// „Server“ in Shell.SettingsServers.</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsProjects;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.Plugin.Projects.VersionControl,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.VersionControl.Repository.Contract.SettingsTables,
  Atlas.IDE.VersionControl.Shell.SettingsPart;

type
  /// <summary>Versionsverwaltung: Tabelle „Projekte“ (#1286, vcs.projects).</summary>
  TAtlasSettingsVcsProjectsPart = class(TAtlasVcsSettingsPart)
  public const
    cProjectsKey = 'vcs.projects';
  private
    FTables: IAtlasVcsSettingsTables;
    // Art und Hauptbranch je Projekt (#1286): Tabelle wie die Zuordnung auf der Seite Issue-Tracker.
    FVcsProjectList: TListView;
    FVcsProjectMatch: TEdit;
    FVcsProjectProvider: TAtlasChoiceBox;
    FVcsProjectMainBranch: TEdit;
    FVcsProjectNote: TLabel;
    FVcsProjectRemove: TButton;
    /// <summary>Persönliche Zeilen, wie die Seite sie zeigt; gespeichert werden die mit Pfad.</summary>
    FVcsProjects: TArray<TAtlasVcsProjectMapping>;
    /// <summary>Aktives Projekt, geöffnete .groupproj und Zeile aus der .atlas (beim Aufbau der Tabelle).</summary>
    FVcsContext: TAtlasVcsProjectContext;
    FVcsProjectSelected: Integer;
    FVcsProjectFilling: Boolean;
    FOnVcsContext: TFunc<TAtlasVcsProjectContext>;
    /// <summary>Tabelle Projekte (#1286): Art und Hauptbranch je .dproj, .groupproj oder Ordner.</summary>
    procedure AddVcsProjectsSection;
    /// <summary>Ist eine persönliche Zeile gewählt? Zeilen aus der Teamdatei sind schreibgeschützt.</summary>
    function VcsProjectEditable: Boolean;
    /// <summary>Spalten der Zeile AIndex neu schreiben (Pfad, Art, Hauptbranch oder „raten“, Quelle).</summary>
    procedure VcsProjectShowItem(AIndex: Integer);
    /// <summary>Felder unter der Tabelle aus der gewählten Zeile füllen und nur für persönliche Zeilen
    /// freigeben.</summary>
    procedure VcsProjectFillFields;
    /// <summary>Hinweis unter den Feldern für AMapping: schreibgeschützt (Teamdatei), von der .atlas überdeckt oder
    /// leer.</summary>
    procedure VcsProjectNoteFor(const AMapping: TAtlasVcsProjectMapping);
    /// <summary>Zeile gewählt: merkt sie und füllt die Felder.</summary>
    procedure VcsProjectSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Zeichnet eine von der .atlas überdeckte persönliche Zeile grau in den Farben des Stils.</summary>
    procedure VcsProjectDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Pfad geändert: übernimmt ihn in die gewählte Zeile; ein Pfad hat höchstens eine persönliche
    /// Zeile.</summary>
    procedure VcsProjectMatchChange(Sender: TObject);
    /// <summary>Art geändert: übernimmt sie in die gewählte Zeile.</summary>
    procedure VcsProjectProviderChange(Sender: TObject);
    /// <summary>Hauptbranch geändert: übernimmt ihn in die gewählte Zeile; mit Leerraum nur ein Hinweis.</summary>
    procedure VcsProjectMainBranchChange(Sender: TObject);
    /// <summary>Entfernt die gewählte persönliche Zeile und baut die Tabelle neu.</summary>
    procedure VcsProjectRemoveClick(Sender: TObject);
  public
    /// <summary>Teil mit den Regeln der Tabellen ATables.</summary>
    constructor Create(const ATables: IAtlasVcsSettingsTables);
    procedure Build; override;
    /// <summary>Zeile für AMatch anlegen (Art AProvider) bzw. wählen.</summary>
    procedure VcsProjectAdd(const AMatch, AProvider: string);
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>Alle Zeilen der Tabelle: persönliche, dann die aus der Teamdatei.</summary>
    function VcsProjectRows: TArray<TAtlasVcsProjectMapping>;
    procedure WindowReady; override;
    /// <summary>Tabelle Projekte der Versionsverwaltung neu aufbauen; ohne Fenster folgt es in CreateWnd.
    /// </summary>
    procedure RefreshVcsProjects;
    /// <summary>Tabelle Projekte (#1286): aktives Projekt, geöffnete .groupproj und Zeile aus der .atlas; nil =
    /// ohne Projekt.</summary>
    property OnVcsContext: TFunc<TAtlasVcsProjectContext> read FOnVcsContext write FOnVcsContext;
    /// <summary>Zum Testen: Art und Hauptbranch je Projekt (#1286).</summary>
    property VcsProjectList: TListView read FVcsProjectList;
    /// <summary>Feld „Gilt für“ (Pfad der Zeile).</summary>
    property VcsProjectMatch: TEdit read FVcsProjectMatch;
    /// <summary>Auswahl der Art der Zeile.</summary>
    property VcsProjectProvider: TAtlasChoiceBox read FVcsProjectProvider;
    /// <summary>Feld „Hauptbranch“ der Zeile ('' = raten).</summary>
    property VcsProjectMainBranch: TEdit read FVcsProjectMainBranch;
    /// <summary>Hinweis unter den Feldern.</summary>
    property VcsProjectNote: TLabel read FVcsProjectNote;
    /// <summary>Knopf „Entfernen“.</summary>
    property VcsProjectRemove: TButton read FVcsProjectRemove;
    /// <summary>Persönliche Zeilen, wie die Seite sie gerade zeigt.</summary>
    property VcsProjects: TArray<TAtlasVcsProjectMapping> read FVcsProjects;
    /// <summary>Aktives Projekt, geöffnete .groupproj und Zeilen aus der .atlas beim letzten Aufbau der
    /// Tabelle.</summary>
    property VcsContext: TAtlasVcsProjectContext read FVcsContext;
  end;

implementation

uses
  System.Math,
  System.StrUtils,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.VersionControl.Shell.SettingsKind,
  Atlas.IDE.VersionControl.Shell.SettingsProjectAdd,
  Atlas.IDE.VersionControl.Shell.SettingsServers,
  Atlas.IDE.VersionControl.Shell.Texts;

const
  /// <summary>Spalten, Felder und Knopf der Tabelle.</summary>
  cVcsMatchColumn = 230;
  cVcsKindColumn = 90;
  cVcsBranchColumn = 100;
  cVcsSourceColumn = 150;
  cVcsWideField = 376;
  cVcsField = 180;
  cVcsRemoveWidth = 100;
  /// <summary>Höhe der Liste der Projekte.</summary>
  cVcsProjectListHeight = 110;
  /// <summary>Gespeicherte Werte der Art in der Reihenfolge der Auswahl.</summary>
  cProviderValues: array[0..3] of string = ('auto', 'git', 'svn', 'off');

/// <summary>Überdeckt die .atlas die persönliche Zeile AMapping (dann wirkt sie nicht)?</summary>
function VcsProjectCovered(const AContext: TAtlasVcsProjectContext; const AMapping: TAtlasVcsProjectMapping): Boolean;
begin
  Result := TAtlasVcsProjects.Covered(AMapping, AContext.HasTeam, AContext.ProjectFile,
    AContext.GroupFile);
end;

/// <summary>Spalte Quelle: aus der .atlas, überdeckt oder persönlich.</summary>
function VcsProjectSourceText(const AContext: TAtlasVcsProjectContext;
  const AMapping: TAtlasVcsProjectMapping): string;
begin
  if AMapping.Team then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectTeam);
  end
  else if VcsProjectCovered(AContext, AMapping) then
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectCovered);
  end
  else
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectPersonal);
  end;
end;

{ TAtlasSettingsVcsProjectsPart }

constructor TAtlasSettingsVcsProjectsPart.Create(const ATables: IAtlasVcsSettingsTables);
begin
  inherited Create;
  FTables := ATables;
end;

procedure TAtlasSettingsVcsProjectsPart.Build;
begin
  AddVcsProjectsSection;
end;

procedure TAtlasSettingsVcsProjectsPart.Load(const AValues: IAtlasSettingsValues);
begin
  FVcsProjects := TAtlasVcsProjects.Read(AValues.ReadString(cProjectsKey));
  FVcsProjectSelected := -1;
  if Length(FVcsProjects) > 0 then
  begin
    FVcsProjectSelected := 0;
  end;
  RefreshVcsProjects;
end;

procedure TAtlasSettingsVcsProjectsPart.Save(const AValues: IAtlasSettingsValues);
begin
  if FVcsProjectList <> nil then
  begin
    AValues.WriteString(cProjectsKey, FTables.ProjectsJson(FVcsProjects));
  end;
end;

procedure TAtlasSettingsVcsProjectsPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    FVcsProjectList := nil;
    FVcsProjectMatch := nil;
    FVcsProjectProvider := nil;
    FVcsProjectMainBranch := nil;
    FVcsProjectNote := nil;
    FVcsProjectRemove := nil;
  end;
end;

procedure TAtlasSettingsVcsProjectsPart.WindowReady;
begin
  RefreshVcsProjects;
end;

procedure TAtlasSettingsVcsProjectsPart.AddVcsProjectsSection;
var
  mPanel: TWinControl;
  mHint: TLabel;
begin
  FVcsProjectSelected := -1;
  FVcsContext := TAtlasVcsProjectContext.Empty;
  AddTitle(TAtlasVcsShellTextId.SettingsVcsProjects);
  mPanel := AddPanel(cVcsProjectListHeight, [cProjectsKey]);
  // Die Zeilen erst mit Fenster (RefreshVcsProjects, auch aus CreateWnd).
  FreeAndNil(FVcsProjectList);
  FVcsProjectList := TAtlasListView.Create(FPage);
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über TAtlasListRows.RowIndexOf bzw. FindRow.
  TAtlasListView.MakeSortable(FVcsProjectList);
  FVcsProjectList.Parent := mPanel;
  FVcsProjectList.Align := alClient;
  FVcsProjectList.ViewStyle := vsReport;
  FVcsProjectList.ReadOnly := True;
  FVcsProjectList.RowSelect := True;
  FVcsProjectList.HideSelection := False;
  FVcsProjectList.OnSelectItem := VcsProjectSelectItem;
  FVcsProjectList.OnCustomDrawItem := VcsProjectDrawItem;
  AddListColumn(FVcsProjectList, TAtlasTextId.SettingsIssuesProjectMatch, cVcsMatchColumn);
  AddListColumn(FVcsProjectList, TAtlasVcsShellTextId.SettingsVcsProjectsKind, cVcsKindColumn);
  AddListColumn(FVcsProjectList, TAtlasVcsShellTextId.SettingsVcsProjectsMainBranch, cVcsBranchColumn);
  AddListColumn(FVcsProjectList, TAtlasTextId.SettingsIssuesProjectSource, cVcsSourceColumn);
  FVcsProjectMatch := TEdit.Create(FPage);
  FVcsProjectMatch.OnChange := VcsProjectMatchChange;
  mPanel := AddFieldRow(TAtlasTextId.SettingsIssuesProjectMatch, FVcsProjectMatch, cVcsWideField);
  FVcsProjectMatch.Anchors := [akLeft, akTop, akRight];
  Attach(mPanel, FVcsProjectList);
  // Reihenfolge wie die Werte von vcs.projects[].provider (auto, git, svn, off).
  FVcsProjectProvider := TAtlasChoiceBox.Create(FPage);
  FVcsProjectProvider.OnChange := VcsProjectProviderChange;
  Attach(AddFieldRow(TAtlasVcsShellTextId.SettingsVcsProjectsKind, FVcsProjectProvider, cVcsField), FVcsProjectList);
  FVcsProjectProvider.SetChoices(TArray<string>.Create(TAtlasSettingsVcsPart.VcsProviderCaption('auto'),
    TAtlasSettingsVcsPart.VcsProviderCaption('git'),
    TAtlasSettingsVcsPart.VcsProviderCaption('svn'), TAtlasSettingsVcsPart.VcsProviderCaption('off')));
  FVcsProjectMainBranch := TEdit.Create(FPage);
  FVcsProjectMainBranch.OnChange := VcsProjectMainBranchChange;
  Attach(AddFieldRow(TAtlasVcsShellTextId.SettingsVcsProjectsMainBranch, FVcsProjectMainBranch, cVcsField),
    FVcsProjectList);
  FVcsProjectMainBranch.TextHint := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProjectsGuess);
  // Grund, warum eine Zeile nicht greift oder nicht übernommen wird (.atlas, Pfad doppelt, Leerraum).
  mPanel := AddPanel(cStateRowHeight);
  FVcsProjectNote := TLabel.Create(FPage);
  FVcsProjectNote.Parent := mPanel;
  FVcsProjectNote.Left := FVcsProjectNote.ScaleValue(cFieldLeft);
  FVcsProjectNote.Top := 1;
  FVcsProjectNote.Font.Color := clRed;
  Attach(mPanel, FVcsProjectList);
  mPanel := AddPanel(cButtonRowHeight);
  FPage.Part<TAtlasSettingsVcsProjectAddPart>.AddButtons(mPanel);
  FVcsProjectRemove := AddRowButton(mPanel, TAtlasSettingsVcsProjectAddPart.cButtonsWidth, cVcsRemoveWidth,
    TAtlasTextId.SettingsIssuesConnectionRemove, VcsProjectRemoveClick);
  Attach(mPanel, FVcsProjectList);
  mHint := AddNote(cLongNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProjectsHint));
  Attach(mHint.Parent, FVcsProjectList);
end;

function TAtlasSettingsVcsProjectsPart.VcsProjectEditable: Boolean;
begin
  Result := (FVcsProjectSelected >= 0) and (FVcsProjectSelected < Length(FVcsProjects));
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectShowItem(AIndex: Integer);
var
  mRows: TArray<TAtlasVcsProjectMapping>;
  mItem: TListItem;
  mBranch: string;
begin
  mRows := VcsProjectRows;
  if (AIndex < 0) or (AIndex > High(mRows)) or not ListReady(FVcsProjectList) or
    (AIndex >= FVcsProjectList.Items.Count) then
  begin
    Exit;
  end;
  mItem := TAtlasListRows.FindRow(FVcsProjectList, AIndex);
  if mItem = nil then
  begin
    Exit;
  end;
  mItem.Caption := mRows[AIndex].Match;
  mBranch := mRows[AIndex].MainBranch;
  if mBranch = '' then
  begin
    mBranch := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProjectsGuess);
  end;
  mItem.SubItems.Clear;
  mItem.SubItems.Add(FPage.Part<TAtlasSettingsVcsPart>.VcsProviderCaption(mRows[AIndex].Provider));
  mItem.SubItems.Add(mBranch);
  mItem.SubItems.Add(VcsProjectSourceText(FVcsContext, mRows[AIndex]));
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectFillFields;
var
  mRows: TArray<TAtlasVcsProjectMapping>;
  mSelected, mEditable: Boolean;
begin
  mRows := VcsProjectRows;
  mSelected := (FVcsProjectSelected >= 0) and (FVcsProjectSelected <= High(mRows));
  mEditable := VcsProjectEditable;
  FVcsProjectFilling := True;
  try
    if mSelected then
    begin
      FVcsProjectMatch.Text := mRows[FVcsProjectSelected].Match;
      FVcsProjectMainBranch.Text := mRows[FVcsProjectSelected].MainBranch;
      FVcsProjectProvider.Choice := Max(0, IndexText(mRows[FVcsProjectSelected].Provider, cProviderValues));
      VcsProjectNoteFor(mRows[FVcsProjectSelected]);
    end
    else
    begin
      FVcsProjectMatch.Text := '';
      FVcsProjectMainBranch.Text := '';
      FVcsProjectProvider.Choice := -1;
      FVcsProjectNote.Caption := '';
    end;
  finally
    FVcsProjectFilling := False;
  end;
  Allow(FVcsProjectMatch, mEditable);
  Allow(FVcsProjectProvider, mEditable);
  Allow(FVcsProjectMainBranch, mEditable);
  Allow(FVcsProjectRemove, mEditable);
  FPage.Part<TAtlasSettingsVcsProjectAddPart>.AllowCurrent(FVcsContext.ProjectFile <> '');
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectNoteFor(const AMapping: TAtlasVcsProjectMapping);
begin
  if AMapping.Team then
  begin
    FVcsProjectNote.Caption := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectReadOnly);
  end
  else if VcsProjectCovered(FVcsContext, AMapping) then
  begin
    FVcsProjectNote.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProjectsCoveredHint);
  end
  else
  begin
    FVcsProjectNote.Caption := '';
  end;
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FVcsProjectFilling or not Selected or (Item = nil) then
  begin
    Exit;
  end;
  FVcsProjectSelected := TAtlasListRows.RowIndexOf(Item);
  VcsProjectFillFields;
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectDrawItem(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mRows: TArray<TAtlasVcsProjectMapping>;
begin
  // Von der .atlas überdeckte persönliche Zeile grau.
  mRows := VcsProjectRows;
  if (Item <> nil) and (TAtlasListRows.RowIndexOf(Item) <= High(mRows)) and
    VcsProjectCovered(FVcsContext, mRows[TAtlasListRows.RowIndexOf(Item)]) then
  begin
    // Farben aus dem Stil, sonst zeichnet die Zeile weiß bzw. schwarz (clWindow, clWindowText ohne Stil).
    TAtlasUiTheme.RowColors(Sender.Canvas, Sender, Item.Selected, True);
  end;
  DefaultDraw := True;
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectMatchChange(Sender: TObject);
var
  mMatch: string;
  mOther: Integer;
begin
  if FVcsProjectFilling or not VcsProjectEditable then
  begin
    Exit;
  end;
  mMatch := Trim(FVcsProjectMatch.Text);
  // Ein Pfad hat höchstens eine persönliche Zeile.
  mOther := TAtlasVcsProjects.IndexOfMatch(FVcsProjects, mMatch);
  if (mMatch <> '') and (mOther >= 0) and (mOther <> FVcsProjectSelected) then
  begin
    FVcsProjectNote.Caption := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectMatchTaken);
    Exit;
  end;
  FVcsProjects[FVcsProjectSelected].Match := mMatch;
  VcsProjectNoteFor(FVcsProjects[FVcsProjectSelected]);
  VcsProjectShowItem(FVcsProjectSelected);
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectProviderChange(Sender: TObject);
var
  mChoice: Integer;
begin
  mChoice := FVcsProjectProvider.Choice;
  if FVcsProjectFilling or not VcsProjectEditable or (mChoice < 0) or (mChoice > High(cProviderValues)) then
  begin
    Exit;
  end;
  FVcsProjects[FVcsProjectSelected].Provider := cProviderValues[mChoice];
  VcsProjectShowItem(FVcsProjectSelected);
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectMainBranchChange(Sender: TObject);
var
  mBranch: string;
begin
  if FVcsProjectFilling or not VcsProjectEditable then
  begin
    Exit;
  end;
  mBranch := Trim(FVcsProjectMainBranch.Text);
  if not FTables.BranchValid(mBranch) then
  begin
    FVcsProjectNote.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProjectsBranchInvalid);
    Exit;
  end;
  FVcsProjects[FVcsProjectSelected].MainBranch := mBranch;
  VcsProjectNoteFor(FVcsProjects[FVcsProjectSelected]);
  VcsProjectShowItem(FVcsProjectSelected);
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectRemoveClick(Sender: TObject);
begin
  if not VcsProjectEditable then
  begin
    Exit;
  end;
  Delete(FVcsProjects, FVcsProjectSelected, 1);
  if FVcsProjectSelected > High(VcsProjectRows) then
  begin
    FVcsProjectSelected := High(VcsProjectRows);
  end;
  RefreshVcsProjects;
end;

procedure TAtlasSettingsVcsProjectsPart.VcsProjectAdd(const AMatch, AProvider: string);
var
  mIndex: Integer;
begin
  if Trim(AMatch) = '' then
  begin
    Exit;
  end;
  mIndex := TAtlasVcsProjects.IndexOfMatch(FVcsProjects, AMatch);
  if mIndex < 0 then
  begin
    FVcsProjects := FVcsProjects + [TAtlasVcsProjects.Mapping(AMatch, AProvider, '')];
    mIndex := High(FVcsProjects);
  end;
  FVcsProjectSelected := mIndex;
  RefreshVcsProjects;
  if FVcsProjectMainBranch.CanFocus and FVcsProjectMainBranch.Showing then
  begin
    FVcsProjectMainBranch.SetFocus;
  end;
end;

function TAtlasSettingsVcsProjectsPart.VcsProjectRows: TArray<TAtlasVcsProjectMapping>;
begin
  Result := FVcsProjects + FVcsContext.Team;
end;

procedure TAtlasSettingsVcsProjectsPart.RefreshVcsProjects;
var
  mRows: TArray<TAtlasVcsProjectMapping>;
  mIndex: Integer;
begin
  if FVcsProjectList = nil then
  begin
    Exit;
  end;
  FVcsContext := TAtlasVcsProjectContext.Empty;
  if Assigned(FOnVcsContext) then
  begin
    FVcsContext := FOnVcsContext();
  end;
  mRows := VcsProjectRows;
  if FVcsProjectSelected > High(mRows) then
  begin
    FVcsProjectSelected := High(mRows);
  end;
  if ListReady(FVcsProjectList) then
  begin
    FVcsProjectFilling := True;
    FVcsProjectList.Items.BeginUpdate;
    try
      FVcsProjectList.Items.Clear;
      for mIndex := 0 to High(mRows) do
      begin
        FVcsProjectList.Items.Add;
        VcsProjectShowItem(mIndex);
      end;
      if FVcsProjectSelected >= 0 then
      begin
        TAtlasListRows.SelectRowIn(FVcsProjectList, FVcsProjectSelected);
      end;
    finally
      FVcsProjectList.Items.EndUpdate;
      FVcsProjectFilling := False;
    end;
    TAtlasListView.ResortList(FVcsProjectList);
  end;
  VcsProjectFillFields;
  FPage.Part<TAtlasSettingsVcsServersPart>.RefreshVcsServers;
end;

end.
