/// <summary>Tabelle „Server“ der Seite Versionsverwaltung: Serverzugang je Ordner prüfen und anmelden.</summary>
/// <remarks>
/// Eine Zeile je Ordner aus aktuellem Projekt und Tabelle „Projekte“ (#1287); welche das sind, sagt
/// IAtlasVcsSettingsTables. Der Zustand kommt aus der Sitzung; geprüft und angemeldet wird nur auf Klick über die Haken
/// aus Shell.SettingsHooks.</remarks>
unit Atlas.IDE.VersionControl.Settings.Hosting.Servers;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Settings.Contract.Tables,
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

type
  /// <summary>Tabelle „Server“ (#1287): AFolder prüfen; das Ergebnis meldet VcsServerDone.</summary>
  TAtlasVcsServerCheckEvent = reference to procedure(const AFolder: string);
  /// <summary>„Anmelden …“ für ACheck; True, wenn die Konsole offen ist (nach dem Schließen prüft der Aufrufer
  /// erneut und meldet VcsServerDone).</summary>
  TAtlasVcsServerLoginEvent = reference to function(const AFolder: string; const ACheck: TAtlasVcsServerCheck):
    Boolean;

  /// <summary>Versionsverwaltung: Tabelle „Server“ (#1287) mit „Prüfen“, „Alle prüfen“ und „Anmelden …“.</summary>
  TAtlasSettingsVcsServersPart = class(TAtlasVcsSettingsPart)
  private
    FTables: IAtlasVcsSettingsTables;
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
    /// <summary>Zeilen sammeln: aktuelles Projekt, Zeilen der Tabelle Projekte und der Ordner aus „prüfen …“; laufende
    /// Prüfungen bleiben.</summary>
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
    /// <summary>Teil mit den Regeln der Tabellen ATables.</summary>
    constructor Create(const ATables: IAtlasVcsSettingsTables);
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
  System.Math,
  Vcl.Controls,
  Atlas.Text.PathKeys,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.VersionControl.Repository.ServerCheck,
  Atlas.IDE.VersionControl.Settings.Hosting.ProjectTable,
  Atlas.IDE.VersionControl.Settings.Hosting.Texts;

const
  /// <summary>Spalten und Knöpfe der Tabelle.</summary>
  cVcsServerProjectColumn = 170;
  cVcsServerServerColumn = 200;
  cVcsServerStateColumn = 180;
  cVcsCheckWidth = 100;
  cVcsCheckAllWidth = 110;
  /// <summary>Höhe der Liste der Server.</summary>
  cVcsServerListHeight = 96;

{ TAtlasSettingsVcsServersPart }

constructor TAtlasSettingsVcsServersPart.Create(const ATables: IAtlasVcsSettingsTables);
begin
  inherited Create;
  FTables := ATables;
end;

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
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsServers);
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
  AddListColumn(FVcsServerList, TAtlasVcsSettingsTextId.SettingsVcsServerProject,
    cVcsServerProjectColumn);
  AddListColumn(FVcsServerList, TAtlasVcsSettingsTextId.SettingsVcsServerServer, cVcsServerServerColumn);
  AddListColumn(FVcsServerList, TAtlasVcsSettingsTextId.SettingsVcsServerState, cVcsServerStateColumn);
  mPanel := AddPanel(cButtonRowHeight);
  FVcsServerCheck := AddRowButton(mPanel, 0, cVcsCheckWidth, TAtlasVcsSettingsTextId.SettingsVcsServerCheck,
    VcsServerCheckClick);
  FVcsServerCheckAll := AddRowButton(mPanel, cVcsCheckWidth + cVcsButtonGap, cVcsCheckAllWidth,
    TAtlasVcsSettingsTextId.SettingsVcsServerCheckAll, VcsServerCheckAllClick);
  FVcsServerLogin := AddRowButton(mPanel, cVcsCheckWidth + cVcsCheckAllWidth + cVcsButtonGap + cVcsButtonGap,
    cVcsCheckAllWidth, TAtlasVcsSettingsTextId.SettingsVcsServerLogin, VcsServerLoginClick);
  Attach(mPanel, FVcsServerList);
  mPanel := AddPanel(cStateRowHeight);
  FVcsServerNote := TLabel.Create(FPage);
  FVcsServerNote.Parent := mPanel;
  FVcsServerNote.Left := 0;
  FVcsServerNote.Top := 1;
  Attach(mPanel, FVcsServerList);
  mHint := AddNote(cLongNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServersHint));
  Attach(mHint.Parent, FVcsServerList);
end;

procedure TAtlasSettingsVcsServersPart.CollectServerRows;
var
  mProjects: TAtlasVcsProjectTablePart;
  mSources: TAtlasVcsServerSources;
  mOld: TArray<TAtlasVcsServerRow>;
begin
  mProjects := FPage.Part<TAtlasVcsProjectTablePart>;
  mSources.ProjectFile := mProjects.VcsContext.ProjectFile;
  mSources.GroupFile := mProjects.VcsContext.GroupFile;
  mSources.Projects := mProjects.VcsProjectRows;
  mSources.Extra := FVcsServerExtra;
  mOld := FVcsServerRows;
  FVcsServerRows := FTables.ServerRows(mSources, mOld, FOnVcsServerState);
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
    FVcsServerNote.Caption := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerLoginOpen);
  end
  else
  begin
    FVcsServerNote.Caption := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerLoginFailed);
  end;
  VcsServerFillButtons;
end;

procedure TAtlasSettingsVcsServersPart.RefreshVcsServers;
begin
  if FVcsServerList = nil then
  begin
    Exit;
  end;
  CollectServerRows;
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
      Host.Reveal(TAtlasVcsProjectTablePart.cProjectsKey);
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
    Exit(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerChecking));
  end;
  case ACheck.State of
    TAtlasVcsServerState.Reachable:
      Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsServerReachable,
        [FormatDateTime('hh:nn', ACheck.CheckedAt, FormatSettings)]);
    TAtlasVcsServerState.LoginNeeded:
      Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerLoginNeeded);
    TAtlasVcsServerState.Unreachable:
      Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerUnreachable);
    TAtlasVcsServerState.NoServer:
      // Ordner ohne Arbeitskopie (#3410), etwa der übergeordnete Ordner von Trunk und Branch-Ordnern.
      if ACheck.Kind = TAtlasVcsKind.None then
      begin
        Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerNoWorkingCopy);
      end
      else
      begin
        Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerNoServer);
      end;
    TAtlasVcsServerState.ToolMissing:
      Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerToolMissing);
    TAtlasVcsServerState.Failed:
      Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerFailed);
  else
    Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsServerUnknown);
  end;
end;

end.
