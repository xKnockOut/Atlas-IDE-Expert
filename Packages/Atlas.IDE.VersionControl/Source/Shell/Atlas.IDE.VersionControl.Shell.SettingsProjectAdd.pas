/// <summary>Knöpfe „Aktuelles Projekt“ und „Hinzufügen …“ der Tabelle „Projekte“ auf der Seite
/// Versionsverwaltung.</summary>
/// <remarks>
/// „Hinzufügen …“ klappt Projektdatei oder Ordner auf (#1286). Die neue Zeile legt der Teil mit der Tabelle an
/// (Shell.SettingsProjects); ihre Art schlägt IAtlasVcsSettingsTables vor.</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsProjectAdd;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Menus,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Repository.Contract.SettingsTables,
  Atlas.IDE.VersionControl.Shell.SettingsPart,
  Atlas.IDE.VersionControl.Shell.SettingsProjects;

type
  /// <summary>„Hinzufügen …“ der Tabelle Projekte der Versionsverwaltung (#1286): .dproj bzw. .groupproj (AFolder
  /// False) oder Ordner wählen; False bei Abbruch.</summary>
  TAtlasProjectBrowseEvent = reference to function(AFolder: Boolean; out APath: string): Boolean;

  /// <summary>Knöpfe „Aktuelles Projekt“ und „Hinzufügen …“ der Tabelle Projekte der Versionsverwaltung (#1286).
  /// </summary>
  TAtlasSettingsVcsProjectAddPart = class(TAtlasVcsSettingsPart)
  public const
    /// <summary>Breite der Knöpfe „Aktuelles Projekt“ und „Hinzufügen …“ (logische Pixel, 96 dpi).</summary>
    cAddCurrentWidth = 180;
    cAddWidth = 110;
    /// <summary>Platz beider Knöpfe mit den Lücken dahinter; dort beginnt der nächste Knopf der Zeile.</summary>
    cButtonsWidth = cAddCurrentWidth + cAddWidth + cVcsButtonGap + cVcsButtonGap;
  private
    FTables: IAtlasVcsSettingsTables;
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
    /// <summary>Teil mit den Regeln der Tabellen ATables.</summary>
    constructor Create(const ATables: IAtlasVcsSettingsTables);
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

implementation

uses
  System.SysUtils,
  Vcl.Dialogs,
  Atlas.Text.ProjectMatching,
  Atlas.IDE.VersionControl.Shell.SettingsProject;

{ TAtlasSettingsVcsProjectAddPart }

constructor TAtlasSettingsVcsProjectAddPart.Create(const ATables: IAtlasVcsSettingsTables);
begin
  inherited Create;
  FTables := ATables;
end;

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
  mProjectFile, mMatch, mProvider: string;
begin
  Projects.RefreshVcsProjects;
  mProjectFile := Projects.VcsContext.ProjectFile;
  if mProjectFile = '' then
  begin
    Projects.VcsProjectNote.Caption := TAtlasStrings.Text(TAtlasTextId.SettingsIssuesProjectNoProject);
    Exit;
  end;
  // Die geöffnete .groupproj, sonst die aktive .dproj; Art vorbelegt mit der erkannten Arbeitskopie.
  mMatch := TAtlasProjectMatching.CurrentMatch(mProjectFile, Projects.VcsContext.GroupFile);
  mProvider := FTables.ProviderFor(mProjectFile, FPage.Part<TAtlasSettingsVcsProjectPart>.VcsDetectedProject,
    FPage.Part<TAtlasSettingsVcsProjectPart>.VcsDetectedKind);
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
  FAddCurrent := AddRowButton(APanel, 0, cAddCurrentWidth, TAtlasTextId.SettingsIssuesProjectAddCurrent,
    AddCurrentClick);
  FAdd := AddRowButton(APanel, cAddCurrentWidth + cVcsButtonGap, cAddWidth, TAtlasTextId.SettingsIssuesProjectAdd,
    AddClick);
  FAddMenu := TPopupMenu.Create(FPage);
  AddMenuItem(TAtlasTextId.SettingsIssuesProjectAddFile, AddFileClick);
  AddMenuItem(TAtlasTextId.SettingsIssuesProjectAddFolder, AddFolderClick);
end;

procedure TAtlasSettingsVcsProjectAddPart.AllowCurrent(AValue: Boolean);
begin
  Allow(FAddCurrent, AValue);
end;

end.
