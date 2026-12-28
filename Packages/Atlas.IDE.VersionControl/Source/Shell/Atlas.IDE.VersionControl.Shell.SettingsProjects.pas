/// <summary>Tabellen „Projekte“ (vcs.projects) und „Server“ der Seite Versionsverwaltung.</summary>
/// <remarks>
/// Versionsverwaltung: Tabellen „Projekte“ (#1286, vcs.projects) und „Server“ (#1287). Die
/// Zeilen liest und schreibt der Teil selbst (eigene Zeilen mit dem Schlüssel vcs.projects).</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsProjects;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.Plugin.Projects.VersionControl,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.VersionControl.Shell.SettingsPart,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>„Hinzufügen …“ der Tabelle Projekte der Versionsverwaltung (#1286): .dproj bzw. .groupproj (AFolder
  /// False) oder Ordner wählen; False bei Abbruch.</summary>
  TAtlasProjectBrowseEvent = reference to function(AFolder: Boolean; out APath: string): Boolean;

type
  /// <summary>Tabelle „Server“ (#1287): AFolder prüfen; das Ergebnis meldet VcsServerDone.</summary>
  TAtlasVcsServerCheckEvent = reference to procedure(const AFolder: string);
  /// <summary>„Anmelden …“ für ACheck; True, wenn die Konsole offen ist (nach dem Schließen prüft der Aufrufer
  /// erneut und meldet VcsServerDone).</summary>
  TAtlasVcsServerLoginEvent = reference to function(const AFolder: string; const ACheck: TAtlasVcsServerCheck):
    Boolean;
  /// <summary>Zeile der Tabelle „Server“: Projekt (Anzeige), Ordner und letzter Zustand.</summary>
  TAtlasVcsServerRow = record
    Name: string;
    Folder: string;
    Check: TAtlasVcsServerCheck;
    Checking: Boolean;
  end;

type
  /// <summary>Versionsverwaltung: Tabellen „Projekte“ (#1286) und „Server“ (#1287).</summary>
  TAtlasSettingsVcsProjectsPart = class(TAtlasVcsSettingsPart)
  public const
    cProjectsKey = 'vcs.projects';
  private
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
    /// <summary>Zeile für AMatch anlegen (Art AProvider) bzw. wählen.</summary>
    procedure VcsProjectAdd(const AMatch, AProvider: string);
  public
    procedure Build; override;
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

  /// <summary>Knöpfe „Aktuelles Projekt“ und „Hinzufügen …“ der Tabelle Projekte der Versionsverwaltung (#1286).
  /// </summary>
  TAtlasSettingsVcsProjectAddPart = class(TAtlasVcsSettingsPart)
  private
    FOnBrowseProject: TAtlasProjectBrowseEvent;
    FAddCurrent: TButton;
    FAdd: TButton;
    FAddMenu: TPopupMenu;
    /// <summary>Teil mit der Tabelle Projekte im selben Abschnitt.</summary>
    function Projects: TAtlasSettingsVcsProjectsPart;
    /// <summary>Eintrag mit dem Text AId und Klick AClick im Menü von „Hinzufügen …“.</summary>
    procedure AddMenuItem(AId: TAtlasTextId; AClick: TNotifyEvent);
    /// <summary>„Hinzufügen …“ ohne OnBrowseProject: Datei- bzw. Ordnerauswahl von Windows.</summary>
    function BrowseProject(AFolder: Boolean; out APath: string): Boolean;
    /// <summary>„Aktuelles Projekt“: Zeile für die geöffnete Gruppe bzw. das aktive Projekt, Art aus der erkannten
    /// Arbeitskopie.</summary>
    procedure AddCurrentClick(Sender: TObject);
    /// <summary>„Hinzufügen …“: klappt das Menü unter dem Knopf auf.</summary>
    procedure AddClick(Sender: TObject);
    /// <summary>„Projektdatei …“: Zeile für die gewählte Datei mit Art „auto“.</summary>
    procedure AddFileClick(Sender: TObject);
    /// <summary>„Ordner …“: Zeile für den gewählten Ordner mit Art „auto“.</summary>
    procedure AddFolderClick(Sender: TObject);
  public
    /// <summary>Knöpfe links in der Zeile APanel; „Hinzufügen …“ klappt Projektdatei oder Ordner auf (z. B. ein
    /// Paketordner aus SVN-Externals).</summary>
    procedure AddButtons(APanel: TWinControl);
    /// <summary>„Aktuelles Projekt“ nur mit aktivem Projekt.</summary>
    procedure AllowCurrent(AValue: Boolean);
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>„Hinzufügen …“ der Projekttabellen (#1261, #1286); nil = Datei- bzw. Ordnerauswahl von Windows.
    /// </summary>
    property OnBrowseProject: TAtlasProjectBrowseEvent read FOnBrowseProject write FOnBrowseProject;
    /// <summary>Zum Testen.</summary>
    property AddCurrentButton: TButton read FAddCurrent;
    /// <summary>Menü von „Hinzufügen …“ (Projektdatei oder Ordner).</summary>
    property AddMenu: TPopupMenu read FAddMenu;
  end;

  TAtlasSettingsVcsServersPart = class(TAtlasVcsSettingsPart)
  private
    // Serverzugang (#1287): Zeilen aus aktuellem Projekt und Tabelle Projekte, Zustand nur aus der Sitzung.
    FVcsServerList: TListView;
    FVcsServerCheck: TButton;
    FVcsServerCheckAll: TButton;
    FVcsServerLogin: TButton;
    FVcsServerNote: TLabel;
    FVcsServerRows: TArray<TAtlasVcsServerRow>;
    FVcsServerSelected: Integer;
    /// <summary>Ordner aus „prüfen …“ der Willkommensseite, der nicht in der Tabelle Projekte steht.</summary>
    FVcsServerExtra: string;
    FOnVcsServerState: TFunc<string, TAtlasVcsServerCheck>;
    FOnVcsServerCheck: TAtlasVcsServerCheckEvent;
    FOnVcsServerLogin: TAtlasVcsServerLoginEvent;
    /// <summary>Tabelle „Server“ (#1287).</summary>
    procedure AddVcsServersSection;
    /// <summary>Zeile für AFolder, je Ordner einmal; Zustand aus OnVcsServerState.</summary>
    procedure AddServerRow(const AName, AFolder: string);
    /// <summary>Zeilen sammeln: aktuelles Projekt, Zeilen der Tabelle Projekte und der Ordner aus „prüfen …“, je Ordner
    /// einmal.</summary>
    procedure CollectServerRows;
    /// <summary>Tabelle aus den Zeilen füllen und die Auswahl wiederherstellen; ohne Fenster nichts.</summary>
    procedure FillServerList;
    /// <summary>Spalten der Zeile AIndex neu schreiben (Projekt, Server, Zustand).</summary>
    procedure VcsServerShowItem(AIndex: Integer);
    /// <summary>Knöpfe Prüfen, Alle prüfen und Anmelden nach Auswahl, Zustand und gesetzten Ereignissen
    /// freigeben.</summary>
    procedure VcsServerFillButtons;
    /// <summary>Prüfung der Zeile AIndex starten, wenn sie nicht schon läuft (OnVcsServerCheck).</summary>
    procedure VcsServerStart(AIndex: Integer);
    /// <summary>Zeile gewählt: merkt sie und frischt die Knöpfe auf.</summary>
    procedure VcsServerSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>„Prüfen“: prüft die gewählte Zeile.</summary>
    procedure VcsServerCheckClick(Sender: TObject);
    /// <summary>„Alle prüfen“: prüft jede Zeile.</summary>
    procedure VcsServerCheckAllClick(Sender: TObject);
    /// <summary>„Anmelden …“: öffnet die Konsole für die gewählte Zeile und zeigt sie als „wird geprüft …“ bis zum
    /// Ergebnis.</summary>
    procedure VcsServerLoginClick(Sender: TObject);
  public
    procedure Build; override;
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>Tabelle „Server“ (#1287): Zeile je Projekt (aktuelles Projekt, Zeilen der Tabelle Projekte), je
    /// Ordner einmal; Zustand aus OnVcsServerState. Ohne Fenster folgt es in CreateWnd.</summary>
    procedure RefreshVcsServers;
    /// <summary>„Anmeldung am Server nötig – prüfen …“ (#1287): Zeile für AFolder zeigen (auch ohne Zeile in der
    /// Tabelle Projekte), wählen und prüfen.</summary>
    procedure RevealVcsServer(const AFolder: string);
    /// <summary>Ergebnis einer Prüfung für AFolder zeigen.</summary>
    procedure VcsServerDone(const AFolder: string; const ACheck: TAtlasVcsServerCheck);
    /// <summary>Spalte Zustand: „nicht geprüft“, „wird geprüft …“, „erreichbar · geprüft 14:05“, „Anmeldung nötig“ …
    /// </summary>
    class function VcsServerStateText(const ACheck: TAtlasVcsServerCheck; AChecking: Boolean): string; static;
    /// <summary>Letztes Ergebnis je Ordner aus dieser Sitzung; nil = „nicht geprüft“.</summary>
    property OnVcsServerState: TFunc<string, TAtlasVcsServerCheck> read FOnVcsServerState write FOnVcsServerState;
    /// <summary>„Prüfen“ im Hintergrund; nil = Knöpfe gesperrt.</summary>
    property OnVcsServerCheck: TAtlasVcsServerCheckEvent read FOnVcsServerCheck write FOnVcsServerCheck;
    /// <summary>„Anmelden …“ für eine Zeile; nil = Knopf gesperrt.</summary>
    property OnVcsServerLogin: TAtlasVcsServerLoginEvent read FOnVcsServerLogin write FOnVcsServerLogin;
    /// <summary>Zum Testen: Serverzugang (#1287).</summary>
    property VcsServerList: TListView read FVcsServerList;
    /// <summary>Knopf „Prüfen“.</summary>
    property VcsServerCheck: TButton read FVcsServerCheck;
    /// <summary>Knopf „Alle prüfen“.</summary>
    property VcsServerCheckAll: TButton read FVcsServerCheckAll;
    /// <summary>Knopf „Anmelden …“.</summary>
    property VcsServerLogin: TButton read FVcsServerLogin;
    /// <summary>Hinweis unter der Tabelle (etwa nach dem Öffnen der Anmeldekonsole).</summary>
    property VcsServerNote: TLabel read FVcsServerNote;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.IDE.VersionControl.Shell.Texts,
  Atlas.IDE.VersionControl.Branching.Hosting.Texts,
  System.Math,
  System.StrUtils,
  Vcl.Graphics,
  Vcl.Dialogs,
  Atlas.Text.ProjectMatching,
  Atlas.IDE.VersionControl.Shell.SettingsKind,
  Atlas.IDE.VersionControl.Shell.SettingsProject,
  Atlas.Vcl.Theme.Service,
  Atlas.VersionControl.Repository.ServerCheck;

const
  /// <summary>Spalten, Felder und Knöpfe der Tabellen Projekte und Server der Versionsverwaltung (#1286, #1287).
  /// </summary>
  cVcsMatchColumn = 230;
  cVcsKindColumn = 90;
  cVcsBranchColumn = 100;
  cVcsSourceColumn = 150;
  cVcsWideField = 376;
  cVcsField = 180;
  cVcsAddCurrentWidth = 180;
  cVcsAddWidth = 110;
  cVcsRemoveWidth = 100;
  cVcsServerProjectColumn = 170;
  cVcsServerServerColumn = 200;
  cVcsServerStateColumn = 180;
  cVcsCheckWidth = 100;
  cVcsCheckAllWidth = 110;
  /// <summary>Höhe der Liste der Projekte bzw. der Server.</summary>
  cVcsProjectListHeight = 110;
  cVcsServerListHeight = 96;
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

/// <summary>Gespeicherte Zeilen: mit Pfad, je Pfad die erste.</summary>
function VcsProjectsJson(const AProjects: TArray<TAtlasVcsProjectMapping>): string;
var
  mKept: TArray<TAtlasVcsProjectMapping>;
  mMapping: TAtlasVcsProjectMapping;
begin
  mKept := nil;
  for mMapping in AProjects do
  begin
    if (mMapping.Match <> '') and (TAtlasVcsProjects.IndexOfMatch(mKept, mMapping.Match) < 0) then
    begin
      mKept := mKept + [mMapping];
    end;
  end;
  Result := TAtlasVcsProjects.ToJson(mKept);
end;

{ TAtlasSettingsVcsProjectsPart }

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
    AValues.WriteString(cProjectsKey, VcsProjectsJson(FVcsProjects));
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
  FVcsProjectRemove := AddRowButton(mPanel, cVcsAddCurrentWidth + cVcsAddWidth + cVcsButtonGap + cVcsButtonGap,
    cVcsRemoveWidth, TAtlasTextId.SettingsIssuesConnectionRemove, VcsProjectRemoveClick);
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
  mIndex: Integer;
begin
  if FVcsProjectFilling or not VcsProjectEditable then
  begin
    Exit;
  end;
  mBranch := Trim(FVcsProjectMainBranch.Text);
  // Wie der Server (vcs.projects[].mainBranch): ein Branchname ohne Leerraum.
  for mIndex := 1 to Length(mBranch) do
  begin
    if CharInSet(mBranch[mIndex], [' ', #9]) then
    begin
      FVcsProjectNote.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProjectsBranchInvalid);
      Exit;
    end;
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

{ TAtlasSettingsVcsProjectAddPart }

procedure TAtlasSettingsVcsProjectAddPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    FAddCurrent := nil;
    FAdd := nil;
    FAddMenu := nil;
  end;
end;

function TAtlasSettingsVcsProjectAddPart.Projects: TAtlasSettingsVcsProjectsPart;
begin
  Result := FPage.Part<TAtlasSettingsVcsProjectsPart>;
end;

procedure TAtlasSettingsVcsProjectAddPart.AddMenuItem(AId: TAtlasTextId; AClick: TNotifyEvent);
var
  mItem: TMenuItem;
begin
  mItem := TMenuItem.Create(FPage);
  mItem.Caption := TAtlasStrings.Text(AId);
  mItem.OnClick := AClick;
  FAddMenu.Items.Add(mItem);
end;

function TAtlasSettingsVcsProjectAddPart.BrowseProject(AFolder: Boolean; out APath: string): Boolean;
var
  mFolder: TFileOpenDialog;
  mFile: TOpenDialog;
begin
  APath := '';
  if Assigned(FOnBrowseProject) then
  begin
    Exit(FOnBrowseProject(AFolder, APath));
  end;
  if AFolder then
  begin
    mFolder := TFileOpenDialog.Create(nil);
    try
      mFolder.Options := mFolder.Options + [fdoPickFolders, fdoPathMustExist];
      Result := mFolder.Execute;
      if Result then
      begin
        APath := mFolder.FileName;
      end;
    finally
      mFolder.Free;
    end;
    Exit;
  end;
  mFile := TOpenDialog.Create(nil);
  try
    mFile.Filter := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectFileFilter);
    mFile.Options := mFile.Options + [ofFileMustExist];
    Result := mFile.Execute;
    if Result then
    begin
      APath := mFile.FileName;
    end;
  finally
    mFile.Free;
  end;
end;

procedure TAtlasSettingsVcsProjectAddPart.AddCurrentClick(Sender: TObject);
var
  mMatch, mProvider: string;
begin
  Projects.RefreshVcsProjects;
  if Projects.FVcsContext.ProjectFile = '' then
  begin
    Projects.FVcsProjectNote.Caption := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectNoProject);
    Exit;
  end;
  // Die geöffnete .groupproj, sonst die aktive .dproj; Art vorbelegt mit der erkannten Arbeitskopie.
  mMatch := TAtlasProjectMatching.CurrentMatch(Projects.FVcsContext.ProjectFile, Projects.FVcsContext.GroupFile);
  mProvider := 'auto';
  if TPathKeys.Same(FPage.Part<TAtlasSettingsVcsProjectPart>.VcsDetectedProject, Projects.FVcsContext.ProjectFile) then
    case FPage.Part<TAtlasSettingsVcsProjectPart>.VcsDetectedKind of
      TAtlasVcsKind.Git:
        mProvider := 'git';
      TAtlasVcsKind.Svn:
        mProvider := 'svn';
      TAtlasVcsKind.None: ;
    end;
  Projects.VcsProjectAdd(mMatch, mProvider);
end;

procedure TAtlasSettingsVcsProjectAddPart.AddClick(Sender: TObject);
begin
  // Unter dem Knopf aufklappen.
  FAddMenu.Popup(FAdd.ClientOrigin.X, FAdd.ClientOrigin.Y + FAdd.Height);
end;

procedure TAtlasSettingsVcsProjectAddPart.AddFileClick(Sender: TObject);
var
  mPath: string;
begin
  if BrowseProject(False, mPath) then
  begin
    Projects.VcsProjectAdd(mPath, 'auto');
  end;
end;

procedure TAtlasSettingsVcsProjectAddPart.AddFolderClick(Sender: TObject);
var
  mPath: string;
begin
  if BrowseProject(True, mPath) then
  begin
    Projects.VcsProjectAdd(mPath, 'auto');
  end;
end;

procedure TAtlasSettingsVcsProjectAddPart.AddButtons(APanel: TWinControl);
begin
  FAddCurrent := AddRowButton(APanel, 0, cVcsAddCurrentWidth, TAtlasTextId.SettingsIssuesProjectAddCurrent,
    AddCurrentClick);
  FAdd := AddRowButton(APanel, cVcsAddCurrentWidth + cVcsButtonGap, cVcsAddWidth, TAtlasTextId.SettingsIssuesProjectAdd,
    AddClick);
  FAddMenu := TPopupMenu.Create(FPage);
  AddMenuItem(TAtlasTextId.SettingsIssuesProjectAddFile, AddFileClick);
  AddMenuItem(TAtlasTextId.SettingsIssuesProjectAddFolder, AddFolderClick);
end;

procedure TAtlasSettingsVcsProjectAddPart.AllowCurrent(AValue: Boolean);
begin
  Allow(FAddCurrent, AValue);
end;

{ TAtlasSettingsVcsServersPart }

procedure TAtlasSettingsVcsServersPart.Build;
begin
  AddVcsServersSection;
end;

procedure TAtlasSettingsVcsServersPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    FVcsServerList := nil;
    FVcsServerCheck := nil;
    FVcsServerCheckAll := nil;
    FVcsServerLogin := nil;
    FVcsServerNote := nil;
  end;
end;

procedure TAtlasSettingsVcsServersPart.AddVcsServersSection;
var
  mPanel: TWinControl;
  mHint: TLabel;
begin
  FVcsServerSelected := -1;
  AddTitle(TAtlasVcsShellTextId.SettingsVcsServers);
  mPanel := AddPanel(cVcsServerListHeight);
  FreeAndNil(FVcsServerList);
  FVcsServerList := TAtlasListView.Create(FPage);
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über TAtlasListRows.RowIndexOf bzw. FindRow.
  TAtlasListView.MakeSortable(FVcsServerList);
  FVcsServerList.Parent := mPanel;
  FVcsServerList.Align := alClient;
  FVcsServerList.ViewStyle := vsReport;
  FVcsServerList.ReadOnly := True;
  FVcsServerList.RowSelect := True;
  FVcsServerList.HideSelection := False;
  FVcsServerList.OnSelectItem := VcsServerSelectItem;
  AddListColumn(FVcsServerList, TAtlasVcsShellTextId.SettingsVcsServerProject,
    cVcsServerProjectColumn);
  AddListColumn(FVcsServerList, TAtlasVcsShellTextId.SettingsVcsServerServer, cVcsServerServerColumn);
  AddListColumn(FVcsServerList, TAtlasVcsShellTextId.SettingsVcsServerState, cVcsServerStateColumn);
  mPanel := AddPanel(cButtonRowHeight);
  FVcsServerCheck := AddRowButton(mPanel, 0, cVcsCheckWidth, TAtlasVcsShellTextId.SettingsVcsServerCheck,
    VcsServerCheckClick);
  FVcsServerCheckAll := AddRowButton(mPanel, cVcsCheckWidth + cVcsButtonGap, cVcsCheckAllWidth,
    TAtlasVcsShellTextId.SettingsVcsServerCheckAll, VcsServerCheckAllClick);
  FVcsServerLogin := AddRowButton(mPanel, cVcsCheckWidth + cVcsCheckAllWidth + cVcsButtonGap + cVcsButtonGap,
    cVcsCheckAllWidth, TAtlasVcsShellTextId.SettingsVcsServerLogin, VcsServerLoginClick);
  Attach(mPanel, FVcsServerList);
  mPanel := AddPanel(cStateRowHeight);
  FVcsServerNote := TLabel.Create(FPage);
  FVcsServerNote.Parent := mPanel;
  FVcsServerNote.Left := 0;
  FVcsServerNote.Top := 1;
  Attach(mPanel, FVcsServerList);
  mHint := AddNote(cLongNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServersHint));
  Attach(mHint.Parent, FVcsServerList);
end;

procedure TAtlasSettingsVcsServersPart.AddServerRow(const AName, AFolder: string);
var
  mRow: TAtlasVcsServerRow;
begin
  if AFolder = '' then
  begin
    Exit;
  end;
  for mRow in FVcsServerRows do
  begin
    if TPathKeys.Same(mRow.Folder, AFolder) then
    begin
      Exit;
    end;
  end;
  mRow.Name := AName;
  mRow.Folder := AFolder;
  mRow.Check := TAtlasVcsServerCheck.Empty;
  if Assigned(FOnVcsServerState) then
  begin
    mRow.Check := FOnVcsServerState(AFolder);
  end;
  mRow.Checking := False;
  FVcsServerRows := FVcsServerRows + [mRow];
end;

/// <summary>Laufende Prüfungen aus AOld bleiben in ARows sichtbar.</summary>
procedure KeepChecking(var ARows: TArray<TAtlasVcsServerRow>; const AOld: TArray<TAtlasVcsServerRow>);
var
  mIndex: Integer;
  mOldRow: TAtlasVcsServerRow;
begin
  for mIndex := 0 to High(ARows) do
  begin
    for mOldRow in AOld do
    begin
      if mOldRow.Checking and TPathKeys.Same(mOldRow.Folder, ARows[mIndex].Folder) then
      begin
        ARows[mIndex].Checking := True;
      end;
    end;
  end;
end;

procedure TAtlasSettingsVcsServersPart.CollectServerRows;
var
  mProjects: TAtlasSettingsVcsProjectsPart;
  mContext: TAtlasVcsProjectContext;
  mMapping: TAtlasVcsProjectMapping;
begin
  FVcsServerRows := nil;
  mProjects := FPage.Part<TAtlasSettingsVcsProjectsPart>;
  mContext := mProjects.VcsContext;
  // Erst das aktuelle Projekt, dann die Zeilen der Tabelle Projekte; .dproj und .groupproj gelten für ihren Ordner.
  if mContext.ProjectFile <> '' then
  begin
    AddServerRow(ExtractFileName(TAtlasProjectMatching.CurrentMatch(mContext.ProjectFile, mContext.GroupFile)),
      ExtractFileDir(mContext.ProjectFile));
  end;
  for mMapping in mProjects.VcsProjectRows do
  begin
    if TAtlasProjectMatching.KindOf(mMapping.Match) = TAtlasProjectMatch.Folder then
    begin
      AddServerRow(ExtractFileName(ExcludeTrailingPathDelimiter(mMapping.Match)),
        ExcludeTrailingPathDelimiter(mMapping.Match));
    end
    else
    begin
      AddServerRow(ExtractFileName(mMapping.Match), ExtractFileDir(mMapping.Match));
    end;
  end;
  if FVcsServerExtra <> '' then
  begin
    AddServerRow(ExtractFileName(FVcsServerExtra), FVcsServerExtra);
  end;
end;

procedure TAtlasSettingsVcsServersPart.FillServerList;
var
  mIndex: Integer;
begin
  if not ListReady(FVcsServerList) then
  begin
    Exit;
  end;
  FVcsServerList.Items.BeginUpdate;
  try
    FVcsServerList.Items.Clear;
    for mIndex := 0 to High(FVcsServerRows) do
    begin
      FVcsServerList.Items.Add;
      VcsServerShowItem(mIndex);
    end;
    if FVcsServerSelected >= 0 then
    begin
      TAtlasListRows.SelectRowIn(FVcsServerList, FVcsServerSelected);
    end;
  finally
    FVcsServerList.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(FVcsServerList);
end;

procedure TAtlasSettingsVcsServersPart.VcsServerShowItem(AIndex: Integer);
var
  mItem: TListItem;
  mServer: string;
begin
  if (AIndex < 0) or (AIndex > High(FVcsServerRows)) or not ListReady(FVcsServerList) or
    (AIndex >= FVcsServerList.Items.Count) then
  begin
    Exit;
  end;
  mItem := TAtlasListRows.FindRow(FVcsServerList, AIndex);
  if mItem = nil then
  begin
    Exit;
  end;
  mItem.Caption := FVcsServerRows[AIndex].Name;
  mServer := TAtlasVcsServerChecks.ServerText(FVcsServerRows[AIndex].Check);
  if mServer = '' then
  begin
    mServer := '–';
  end;
  mItem.SubItems.Clear;
  mItem.SubItems.Add(mServer);
  mItem.SubItems.Add(VcsServerStateText(FVcsServerRows[AIndex].Check, FVcsServerRows[AIndex].Checking));
end;

procedure TAtlasSettingsVcsServersPart.VcsServerFillButtons;
var
  mSelected: Boolean;
begin
  mSelected := (FVcsServerSelected >= 0) and (FVcsServerSelected <= High(FVcsServerRows));
  Allow(FVcsServerCheck, mSelected and Assigned(FOnVcsServerCheck) and
    not FVcsServerRows[Max(0, FVcsServerSelected)].Checking);
  Allow(FVcsServerCheckAll, (Length(FVcsServerRows) > 0) and Assigned(FOnVcsServerCheck));
  Allow(FVcsServerLogin, mSelected and Assigned(FOnVcsServerLogin) and
    FVcsServerRows[Max(0, FVcsServerSelected)].Check.CanLogin);
end;

procedure TAtlasSettingsVcsServersPart.VcsServerStart(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FVcsServerRows)) or not Assigned(FOnVcsServerCheck) or
    FVcsServerRows[AIndex].Checking then
  begin
    Exit;
  end;
  FVcsServerRows[AIndex].Checking := True;
  VcsServerShowItem(AIndex);
  VcsServerFillButtons;
  FOnVcsServerCheck(FVcsServerRows[AIndex].Folder);
end;

procedure TAtlasSettingsVcsServersPart.VcsServerSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if not Selected or (Item = nil) then
  begin
    Exit;
  end;
  FVcsServerSelected := TAtlasListRows.RowIndexOf(Item);
  VcsServerFillButtons;
end;

procedure TAtlasSettingsVcsServersPart.VcsServerCheckClick(Sender: TObject);
begin
  VcsServerStart(FVcsServerSelected);
end;

procedure TAtlasSettingsVcsServersPart.VcsServerCheckAllClick(Sender: TObject);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FVcsServerRows) do
  begin
    VcsServerStart(mIndex);
  end;
end;

procedure TAtlasSettingsVcsServersPart.VcsServerLoginClick(Sender: TObject);
var
  mRow: TAtlasVcsServerRow;
begin
  if (FVcsServerSelected < 0) or (FVcsServerSelected > High(FVcsServerRows)) or not Assigned(FOnVcsServerLogin) then
  begin
    Exit;
  end;
  mRow := FVcsServerRows[FVcsServerSelected];
  if not mRow.Check.CanLogin then
  begin
    Exit;
  end;
  if FOnVcsServerLogin(mRow.Folder, mRow.Check) then
  begin
    // Nach dem Schließen der Konsole prüft der Aufrufer erneut und meldet VcsServerDone.
    FVcsServerRows[FVcsServerSelected].Checking := True;
    VcsServerShowItem(FVcsServerSelected);
    FVcsServerNote.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerLoginOpen);
  end
  else
  begin
    FVcsServerNote.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerLoginFailed);
  end;
  VcsServerFillButtons;
end;

procedure TAtlasSettingsVcsServersPart.RefreshVcsServers;
var
  mOld: TArray<TAtlasVcsServerRow>;
begin
  if FVcsServerList = nil then
  begin
    Exit;
  end;
  mOld := FVcsServerRows;
  CollectServerRows;
  KeepChecking(FVcsServerRows, mOld);
  if FVcsServerSelected > High(FVcsServerRows) then
  begin
    FVcsServerSelected := High(FVcsServerRows);
  end;
  if (FVcsServerSelected < 0) and (Length(FVcsServerRows) > 0) then
  begin
    FVcsServerSelected := 0;
  end;
  FillServerList;
  VcsServerFillButtons;
end;

procedure TAtlasSettingsVcsServersPart.RevealVcsServer(const AFolder: string);
var
  mIndex: Integer;
begin
  if (FVcsServerList = nil) or (Trim(AFolder) = '') then
  begin
    Exit;
  end;
  FVcsServerExtra := ExcludeTrailingPathDelimiter(Trim(AFolder));
  RefreshVcsServers;
  for mIndex := 0 to High(FVcsServerRows) do
  begin
    if TPathKeys.Same(FVcsServerRows[mIndex].Folder, FVcsServerExtra) then
    begin
      FVcsServerSelected := mIndex;
      if ListReady(FVcsServerList) and (mIndex < FVcsServerList.Items.Count) then
      begin
        TAtlasListRows.SelectRowIn(FVcsServerList, mIndex);
      end;
      Host.Reveal(TAtlasSettingsVcsProjectsPart.cProjectsKey);
      VcsServerStart(mIndex);
      Break;
    end;
  end;
end;

procedure TAtlasSettingsVcsServersPart.VcsServerDone(const AFolder: string; const ACheck: TAtlasVcsServerCheck);
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FVcsServerRows) do
  begin
    if TPathKeys.Same(FVcsServerRows[mIndex].Folder, AFolder) then
    begin
      FVcsServerRows[mIndex].Check := ACheck;
      FVcsServerRows[mIndex].Checking := False;
      VcsServerShowItem(mIndex);
    end;
  end;
  if FVcsServerNote <> nil then
  begin
    FVcsServerNote.Caption := '';
  end;
  VcsServerFillButtons;
end;

class function TAtlasSettingsVcsServersPart.VcsServerStateText(const ACheck: TAtlasVcsServerCheck;
  AChecking: Boolean): string;
begin
  if AChecking then
  begin
    Exit(TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerChecking));
  end;
  case ACheck.State of
    TAtlasVcsServerState.Reachable:
      Result := TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.SettingsVcsServerReachable,
        [FormatDateTime('hh:nn', ACheck.CheckedAt, FormatSettings)]);
    TAtlasVcsServerState.LoginNeeded:
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.SettingsVcsServerLoginNeeded);
    TAtlasVcsServerState.Unreachable:
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.SettingsVcsServerUnreachable);
    TAtlasVcsServerState.NoServer:
      // Ordner ohne Arbeitskopie (#3410), etwa der übergeordnete Ordner von Trunk und Branch-Ordnern.
      if ACheck.Kind = TAtlasVcsKind.None then
      begin
        Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerNoWorkingCopy);
      end
      else
      begin
        Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerNoServer);
      end;
    TAtlasVcsServerState.ToolMissing:
      Result := TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.SettingsVcsServerToolMissing);
    TAtlasVcsServerState.Failed:
      Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerFailed);
  else
    Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsServerUnknown);
  end;
end;

end.
