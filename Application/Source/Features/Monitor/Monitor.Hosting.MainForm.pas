/// <summary>Hauptfenster von AtlasMonitor mit den Reitern „Prüfen“, „Server“, „KI-Assistenten“ und „Bericht“ und Symbol
/// im Infobereich.</summary>
/// <remarks>
/// Hosted-Feature Monitor: Fenster mit dem Reiter „Prüfen“ (Läufe ohne IDE über mehrere
/// Ziele, Monitor.Hosting.CheckPage), dem Reiter „Server“ (alle laufenden Atlas-Server aus ihren Statusdateien,
/// Übersicht mit Speicher gesamt und Stand je Server wie auf der Statusseite, #1902, Einzelheiten, Beenden mit
/// Warnung bei laufendem Profil-Lauf, Protokoll öffnen), dem Reiter „KI-Assistenten“ (Aufrufstatistik der
/// MCP-Prozesse, Monitor.Hosting.AssistantsPage, #2611) und Symbol im Infobereich mit Zustandspunkt (ruht, arbeitet,
/// hängt) und Kontextmenü. Die Liste kommt alle 2 s neu aus TServerStatusFile.List; Regeln und Texte stehen in
/// Atlas.Common.Monitor.*, Systemzugriffe in TMonitorSystem. Mit Symbol im Infobereich schließt das Kreuz nur das
/// Fenster (Knopf in der Taskleiste nur bei offenem oder minimiertem Fenster); „Beenden“ beendet das Programm. Ohne
/// Symbol beendet das Schließen das Programm.</remarks>
unit Monitor.Hosting.MainForm;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Atlas.Common.Diagnostics.StatusFile,
  Atlas.Common.Monitor.Servers,
  Atlas.Common.Monitor.Settings,
  Monitor.Hosting.AssistantsPage,
  Monitor.Hosting.CheckPage;

type
  /// <summary>Was der Reiter „Server“ vom Fenster braucht: dessen Befehle Protokollordner und Cache leeren, Neulesen
  /// nach dem Beenden eines Servers, Rückfrage und Hinweis.</summary>
  TMonitorServerActions = record
    OpenLogFolder: TNotifyEvent;
    ClearCache: TNotifyEvent;
    Changed: TProc;
    Confirm: TMonitorConfirm;
    Inform: TProc<string>;
  end;

  /// <summary>Reiter „Server“: Übersicht (Zahl, Speicher gesamt, schlechtester Zustand), alle laufenden Atlas-Server
  /// aus ihren Statusdateien, Einzelheiten zum gewählten, Knöpfe zum Beenden, Protokoll öffnen, Protokollordner und
  /// Cache leeren.</summary>
  TMonitorServerPage = class(TComponent)
  private
    FStatusRoot: string;
    FEntries: TArray<TServerStatusEntry>;
    FTab: TTabSheet;
    FOverview: TLabel;
    FList: TListView;
    FDetails: TMemo;
    FActions: TMonitorServerActions;
    /// <summary>Legt die Zeile mit der Übersicht über der Serverliste an.</summary>
    procedure BuildOverview;
    /// <summary>Legt die Serverliste mit den Spalten aus TMonitorServers.ColumnTitles an.</summary>
    procedure BuildList;
    /// <summary>Legt die Knöpfe unter der Serverliste an.</summary>
    procedure BuildButtons;
    /// <summary>Gewählter Server in AEntry; False ohne Auswahl.</summary>
    function SelectedEntry(out AEntry: TServerStatusEntry): Boolean;
    /// <summary>Beendet den gewählten Server nach Rückfrage (mit Warnung bei laufendem Profil-Lauf).</summary>
    procedure StopSelectedClick(ASender: TObject);
    /// <summary>Öffnet das Protokoll des gewählten Servers, ohne eigene Datei den Protokollordner.</summary>
    procedure OpenLogClick(ASender: TObject);
    /// <summary>Zeigt die Einzelheiten des neu gewählten Servers.</summary>
    procedure ListSelectItem(ASender: TObject; AItem: TListItem; ASelected: Boolean);
  public
    /// <summary>Legt den Reiter in APages an (noch verborgen, siehe Tab).</summary>
    constructor Create(AOwner: TComponent; APages: TPageControl; const AStatusRoot: string;
      const AActions: TMonitorServerActions); reintroduce;
    destructor Destroy; override;
    /// <summary>Server neu aus den Statusdateien lesen.</summary>
    procedure ReadEntries;
    /// <summary>Liste füllen (Auswahl bleibt) und Einzelheiten zeigen; erst mit Fenster.</summary>
    procedure Fill;
    /// <summary>Füllt die Einzelheiten zum gewählten Server, ohne Server bzw. Auswahl einen Hinweis.</summary>
    procedure ShowDetails;
    /// <summary>Wählt den Server mit der Prozess-ID APid und rollt zu ihm.</summary>
    procedure SelectPid(APid: Cardinal);
    /// <summary>Zuletzt gelesene Statuseinträge der laufenden Server.</summary>
    property Entries: TArray<TServerStatusEntry> read FEntries;
    /// <summary>Ohne Fenster scheitert ein sichtbarer Reiter; das Formular zeigt ihn in CreateWnd.</summary>
    property Tab: TTabSheet read FTab;
  end;

  TAtlasMonitorForm = class(TForm)
  private
    FSettings: TMonitorSettings;
    FSettingsFile: string;
    FStatusRoot: string;
    FPages: TPageControl;
    FServerPage: TMonitorServerPage;
    FAssistantPage: TMonitorAssistantPage;
    FCheckPage: TMonitorCheckPage;
    FTimer: TTimer;
    FTray: TTrayIcon;
    FTrayMenu: TPopupMenu;
    FMainMenu: TMainMenu;
    FTrayIconItem: TMenuItem;
    FAutostartItem: TMenuItem;
    FIcons: array[TMonitorHealth] of TIcon;
    FQuitting: Boolean;
    /// <summary>Windows fragt gerade, ob es beenden darf (WM_QUERYENDSESSION).</summary>
    FSessionEnding: Boolean;
    FTrayHintShown: Boolean;
    /// <summary>Legt das Hauptmenü (Datei, Einstellungen) an.</summary>
    procedure BuildMenus;
    /// <summary>Legt das Symbol im Infobereich mit Kontextmenü an.</summary>
    procedure BuildTray;
    /// <summary>Liest die Statusdateien neu und aktualisiert Symbol und, wenn sichtbar, Server- und
    /// Assistentenliste.</summary>
    procedure RefreshServers(ASender: TObject);
    /// <summary>Setzt Bild und Hinweis des Symbols im Infobereich nach dem Gesamtzustand der Server.</summary>
    procedure UpdateTray;
    /// <summary>Füllt das Kontextmenü des Symbols mit je einem Eintrag pro laufendem Server.</summary>
    procedure FillTrayMenu(ASender: TObject);
    /// <summary>Beendet nach Rückfrage alle laufenden Server.</summary>
    procedure StopAllClick(ASender: TObject);
    /// <summary>Öffnet den Protokollordner (legt ihn bei Bedarf an).</summary>
    procedure OpenLogFolderClick(ASender: TObject);
    /// <summary>Leert den Index-Cache und meldet, wie viel entfernt wurde.</summary>
    procedure ClearCacheClick(ASender: TObject);
    /// <summary>Zeigt das Fenster aus dem Infobereich.</summary>
    procedure OpenWindowClick(ASender: TObject);
    /// <summary>Zeigt das Fenster und wählt den Server des Menüeintrags.</summary>
    procedure ServerItemClick(ASender: TObject);
    /// <summary>Schaltet das Symbol im Infobereich ein oder aus und speichert die Einstellung.</summary>
    procedure ToggleTrayIconClick(ASender: TObject);
    /// <summary>Schaltet den Start mit Windows ein oder aus und speichert die Einstellung.</summary>
    procedure ToggleAutostartClick(ASender: TObject);
    /// <summary>Beendet das Programm statt es in den Infobereich zu legen.</summary>
    procedure QuitClick(ASender: TObject);
    /// <summary>Beim Beenden nach Rückfrage, solange Läufe laufen; mit Symbol im Infobereich verbirgt Schließen das
    /// Fenster nur.</summary>
    procedure FormCloseQuery(ASender: TObject; var ACanClose: Boolean);
    /// <summary>Speichert die Einstellungen samt Stand des Reiters „Prüfen“; meldet einen Fehler.</summary>
    procedure SaveSettings;
    /// <summary>Trägt den Start mit Windows ein oder aus; meldet einen Fehler.</summary>
    procedure ApplyAutostart(AEnabled: Boolean);
    /// <summary>Ja/Nein-Rückfrage mit AText; True bei Ja.</summary>
    function Confirm(const AText: string): Boolean;
    /// <summary>Hinweis AText in einem Meldungsfenster.</summary>
    procedure Inform(const AText: string);
  protected
    procedure CreateParams(var AParams: TCreateParams); override;
    procedure CreateWnd; override;
    procedure WndProc(var AMessage: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster und holt es nach vorn (Doppelklick auf das Symbol, zweiter Start).</summary>
    procedure ShowFromTray;
    /// <summary>Nachricht, mit der ein zweiter Start das Fenster des ersten zeigt.</summary>
    class function ShowMessageId: Cardinal; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Monitor.Texts,
  Atlas.Windows.Monitor.System,
  Atlas.Text.AppData;

const
  cRefreshMs = 2000;
  cButtonWidth = 170;
  cButtonGap = 8;
  cPanelHeight = 44;
  cDetailsWidth = 340;
  /// <summary>Breite der Spalten der Serverliste; Ordner und Stand brauchen mehr Platz.</summary>
  cColumnWidth = 110;
  cPlaceColumn = 1;
  cPlaceWidth = 280;
  cProgressColumn = 3;
  cProgressWidth = 200;
  // Farben des Zustandspunkts als TColor ($00BBGGRR): grau, blau, rot.
  cHealthColors: array[TMonitorHealth] of TColor = ($00808080, $00D77800, $002020D0);
  cMaskColor = clFuchsia;

var
  GShowMessage: Cardinal;

/// <summary>AValue in Pixeln bei 96 dpi, umgerechnet auf die Auflösung des Bildschirms.</summary>
function Px(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, Screen.PixelsPerInch, 96);
end;

/// <summary>Symbol für den Infobereich: Kreis in der Farbe des Zustands mit weißem „A“.</summary>
function HealthIcon(AHealth: TMonitorHealth): TIcon;
var
  mSize: Integer;
  mBitmap: TBitmap;
  mList: TImageList;
begin
  mSize := GetSystemMetrics(SM_CXSMICON);
  mBitmap := TBitmap.Create;
  mList := TImageList.CreateSize(mSize, mSize);
  try
    mBitmap.SetSize(mSize, mSize);
    mBitmap.Canvas.Brush.Color := cMaskColor;
    mBitmap.Canvas.FillRect(TRect.Create(0, 0, mSize, mSize));
    mBitmap.Canvas.Brush.Color := cHealthColors[AHealth];
    mBitmap.Canvas.Pen.Color := cHealthColors[AHealth];
    mBitmap.Canvas.Ellipse(0, 0, mSize, mSize);
    mBitmap.Canvas.Font.Color := clWhite;
    mBitmap.Canvas.Font.Style := [fsBold];
    mBitmap.Canvas.Font.Height := -(mSize * 3 div 4);
    mBitmap.Canvas.Brush.Style := bsClear;
    mBitmap.Canvas.TextOut((mSize - mBitmap.Canvas.TextWidth('A')) div 2,
      (mSize - mBitmap.Canvas.TextHeight('A')) div 2, 'A');
    mList.AddMasked(mBitmap, cMaskColor);
    Result := TIcon.Create;
    mList.GetIcon(0, Result);
  finally
    mList.Free;
    mBitmap.Free;
  end;
end;

/// <summary>Neuer Menüeintrag unter AParent.</summary>
function AddItem(AParent: TMenuItem; const ACaption: string; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(AParent);
  Result.Caption := ACaption;
  Result.OnClick := AOnClick;
  AParent.Add(Result);
end;

/// <summary>Trennstrich unter AParent.</summary>
procedure AddSeparator(AParent: TMenuItem);
begin
  AddItem(AParent, '-', nil);
end;

/// <summary>Prüft für TServerStatusFile.List, ob ein Server noch läuft.</summary>
function AliveCheck: TServerAliveFunc;
begin
  Result :=
    function(APid: Cardinal): Boolean
    begin
      Result := TMonitorSystem.IsRunning(APid);
    end;
end;

/// <summary>Protokollordner der Server unter AStatusRoot.</summary>
function LogFolder(const AStatusRoot: string): string;
begin
  Result := TPath.Combine(AStatusRoot, 'Logs');
end;

/// <summary>Hinweis von AForm als Prozedur; eigene Routine, damit die Referenz nur AForm einfängt.</summary>
function InformOf(AForm: TAtlasMonitorForm): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    begin
      AForm.Inform(AText);
    end;
end;

/// <summary>Rückfrage von AForm als Funktion; eigene Routine, damit die Referenz nur AForm einfängt.</summary>
function ConfirmOf(AForm: TAtlasMonitorForm): TMonitorConfirm;
begin
  Result :=
    function(const AText: string): Boolean
    begin
      Result := AForm.Confirm(AText);
    end;
end;

/// <summary>Befehle von AForm für den Reiter „Server“; eigene Routine, damit die Referenzen nur AForm einfangen.
/// </summary>
function ServerActionsOf(AForm: TAtlasMonitorForm): TMonitorServerActions;
begin
  Result := Default(TMonitorServerActions);
  Result.OpenLogFolder := AForm.OpenLogFolderClick;
  Result.ClearCache := AForm.ClearCacheClick;
  Result.Changed :=
    procedure
    begin
      AForm.RefreshServers(nil);
    end;
  Result.Confirm := ConfirmOf(AForm);
  Result.Inform := InformOf(AForm);
end;

/// <summary>Befehlszeile für den Start mit Windows: nur das Symbol, ohne Fenster.</summary>
function AutostartCommand: string;
begin
  Result := '"' + ParamStr(0) + '" --tray';
end;

{ TMonitorServerPage }

constructor TMonitorServerPage.Create(AOwner: TComponent; APages: TPageControl; const AStatusRoot: string;
  const AActions: TMonitorServerActions);
var
  mSplitter: TSplitter;
begin
  inherited Create(AOwner);
  FStatusRoot := AStatusRoot;
  FActions := AActions;
  FTab := TTabSheet.Create(Self);
  FTab.Caption := TMonitorTexts.Text(TMonitorText.TabServers);
  // Ohne Fenster scheitert ein sichtbarer Reiter; das Formular zeigt ihn in CreateWnd.
  FTab.TabVisible := False;
  FTab.PageControl := APages;
  BuildOverview;
  BuildButtons;
  FDetails := TMemo.Create(Self);
  FDetails.Width := Px(cDetailsWidth);
  FDetails.Align := alRight;
  FDetails.ReadOnly := True;
  FDetails.ScrollBars := ssVertical;
  FDetails.Parent := FTab;
  mSplitter := TSplitter.Create(Self);
  mSplitter.Align := alRight;
  mSplitter.Parent := FTab;
  BuildList;
end;

destructor TMonitorServerPage.Destroy;
begin
  FEntries := nil;
  inherited;
end;

procedure TMonitorServerPage.BuildOverview;
begin
  FOverview := TLabel.Create(Self);
  FOverview.Align := alTop;
  FOverview.AlignWithMargins := True;
  FOverview.Margins.SetBounds(Px(cButtonGap), Px(cButtonGap), Px(cButtonGap), Px(cButtonGap));
  // Ziele und Texte ohne Tastenkürzel: ein & bleibt sichtbar.
  FOverview.ShowAccelChar := False;
  FOverview.Parent := FTab;
end;

procedure TMonitorServerPage.BuildList;
var
  mTitle: string;
  mColumn: TListColumn;
begin
  FList := TListView.Create(Self);
  FList.Align := alClient;
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.OnSelectItem := ListSelectItem;
  for mTitle in TMonitorServers.ColumnTitles do
  begin
    mColumn := FList.Columns.Add;
    mColumn.Caption := mTitle;
    mColumn.Width := Px(cColumnWidth);
  end;
  // Ordner bzw. Ziel ist die breiteste Spalte; der Stand nennt Methode und Dauer.
  FList.Columns[cPlaceColumn].Width := Px(cPlaceWidth);
  FList.Columns[cProgressColumn].Width := Px(cProgressWidth);
  FList.Parent := FTab;
end;

procedure TMonitorServerPage.BuildButtons;
var
  mPanel: TPanel;
  mLeft: Integer;

  procedure AddButton(const ACaption: string; const AOnClick: TNotifyEvent);
  var
    mButton: TButton;
  begin
    mButton := TButton.Create(Self);
    mButton.Caption := ACaption;
    mButton.OnClick := AOnClick;
    mButton.SetBounds(mLeft, Px(cButtonGap), Px(cButtonWidth), Px(cPanelHeight - 2 * cButtonGap));
    mButton.Parent := mPanel;
    mLeft := mLeft + Px(cButtonWidth + cButtonGap);
  end;

begin
  mPanel := TPanel.Create(Self);
  // Höhe vor Align und Parent, sonst kann die VCL die Reihenfolge beim Anlegen vertauschen.
  mPanel.Height := Px(cPanelHeight);
  mPanel.Align := alBottom;
  mPanel.BevelOuter := bvNone;
  mPanel.Parent := FTab;
  mLeft := Px(cButtonGap);
  AddButton(TMonitorTexts.Text(TMonitorText.StopServer), StopSelectedClick);
  AddButton(TMonitorTexts.Text(TMonitorText.OpenLog), OpenLogClick);
  AddButton(TMonitorTexts.Text(TMonitorText.OpenLogFolder), FActions.OpenLogFolder);
  AddButton(TMonitorTexts.Text(TMonitorText.ClearCache), FActions.ClearCache);
end;

/// <summary>Prozess-ID des Servers in der Zeile AItem; Fill legt sie dort ab, die Zeilen können älter sein als die
/// gelesenen Einträge.</summary>
function PidOf(AItem: TListItem): Cardinal;
begin
  Result := Cardinal(NativeUInt(AItem.Data));
end;

function TMonitorServerPage.SelectedEntry(out AEntry: TServerStatusEntry): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TServerStatusEntry);
  mIndex := -1;
  if FList.Selected <> nil then
  begin
    mIndex := TMonitorServers.IndexOfPid(FEntries, PidOf(FList.Selected));
  end;
  Result := (mIndex >= 0) and (mIndex <= High(FEntries));
  if Result then
  begin
    AEntry := FEntries[mIndex];
  end;
end;

procedure TMonitorServerPage.StopSelectedClick(ASender: TObject);
var
  mEntry: TServerStatusEntry;
begin
  if not SelectedEntry(mEntry) then
  begin
    FActions.Inform(TMonitorTexts.Text(TMonitorText.SelectServer));
    Exit;
  end;
  if not FActions.Confirm(TMonitorTexts.Fmt(TMonitorText.ConfirmStop, [mEntry.Pid]) +
    TMonitorServers.StopWarning(TArray<TServerStatusEntry>.Create(mEntry))) then
  begin
    Exit;
  end;
  if not TMonitorSystem.TerminateServer(mEntry.Pid) then
  begin
    FActions.Inform(TMonitorTexts.Fmt(TMonitorText.StopFailed, [mEntry.Pid]));
  end;
  FActions.Changed();
end;

procedure TMonitorServerPage.OpenLogClick(ASender: TObject);
var
  mEntry: TServerStatusEntry;
begin
  // Ohne eigene Protokolldatei (Server ohne --log) der Protokollordner.
  if not SelectedEntry(mEntry) or not TMonitorSystem.OpenFile(mEntry.LogFile) then
  begin
    FActions.OpenLogFolder(ASender);
  end;
end;

procedure TMonitorServerPage.ListSelectItem(ASender: TObject; AItem: TListItem; ASelected: Boolean);
begin
  ShowDetails;
end;

procedure TMonitorServerPage.ReadEntries;
begin
  FEntries := TServerStatusFile.List(FStatusRoot, Now, AliveCheck());
end;

procedure TMonitorServerPage.Fill;
var
  mEntry: TServerStatusEntry;
  mItem: TListItem;
  mCells: TArray<string>;
  mIndex: Integer;
  mSelected: Cardinal;
begin
  mSelected := 0;
  if SelectedEntry(mEntry) then
  begin
    mSelected := mEntry.Pid;
  end;
  FOverview.Caption := TMonitorServers.Overview(FEntries, Now);
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mEntry in FEntries do
    begin
      mCells := TMonitorServers.Columns(mEntry, Now);
      mItem := FList.Items.Add;
      mItem.Caption := mCells[0];
      mItem.Data := Pointer(NativeUInt(mEntry.Pid));
      for mIndex := 1 to High(mCells) do
      begin
        mItem.SubItems.Add(mCells[mIndex]);
      end;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  SelectPid(mSelected);
  ShowDetails;
end;

procedure TMonitorServerPage.ShowDetails;
var
  mEntry: TServerStatusEntry;
begin
  if SelectedEntry(mEntry) then
  begin
    FDetails.Lines.Text := string.Join(sLineBreak, TMonitorServers.Details(mEntry, Now));
  end
  else if FEntries = nil then
  begin
    FDetails.Lines.Text := TMonitorTexts.Text(TMonitorText.NoServers);
  end
  else
  begin
    FDetails.Lines.Text := TMonitorTexts.Text(TMonitorText.SelectServer);
  end;
end;

procedure TMonitorServerPage.SelectPid(APid: Cardinal);
var
  mIndex: Integer;
begin
  for mIndex := 0 to FList.Items.Count - 1 do
  begin
    if PidOf(FList.Items[mIndex]) = APid then
    begin
      FList.Items[mIndex].Selected := True;
      FList.Items[mIndex].MakeVisible(False);
      Exit;
    end;
  end;
end;

{ TAtlasMonitorForm }

constructor TAtlasMonitorForm.Create(AOwner: TComponent);
var
  mHealth: TMonitorHealth;
begin
  inherited CreateNew(AOwner);
  Caption := TMonitorTexts.Text(TMonitorText.Caption);
  Width := Px(1180);
  Height := Px(720);
  Position := poScreenCenter;
  OnCloseQuery := FormCloseQuery;
  FStatusRoot := TIndexCacheDirectory.DefaultRoot;
  FSettingsFile := TMonitorSettings.FileIn(TAppData.Roaming);
  FSettings := TMonitorSettings.Load(FSettingsFile);
  for mHealth := Low(TMonitorHealth) to High(TMonitorHealth) do
  begin
    FIcons[mHealth] := HealthIcon(mHealth);
  end;
  BuildMenus;
  FPages := TPageControl.Create(Self);
  FPages.Align := alClient;
  FPages.Parent := Self;
  FServerPage := TMonitorServerPage.Create(Self, FPages, FStatusRoot, ServerActionsOf(Self));
  FAssistantPage := TMonitorAssistantPage.Create(Self, FPages);
  FCheckPage := TMonitorCheckPage.Create(Self, FPages, FSettings.Check, FStatusRoot, InformOf(Self), ConfirmOf(Self));
  BuildTray;
  // Die Einstellung gilt: ein fehlender oder veralteter Eintrag (Programm verschoben) wird nachgezogen.
  ApplyAutostart(FSettings.StartWithWindows);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := cRefreshMs;
  FTimer.OnTimer := RefreshServers;
  FServerPage.ReadEntries;
  UpdateTray;
end;

destructor TAtlasMonitorForm.Destroy;
var
  mHealth: TMonitorHealth;
begin
  if FTray <> nil then
  begin
    FTray.Visible := False;
  end;
  // Stand des Prüffensters für den nächsten Start; ein Fehler beim Speichern bleibt hier still.
  if FCheckPage <> nil then
  begin
    FCheckPage.CancelRuns;
    FSettings.Check := FCheckPage.State;
    FSettings.Save(FSettingsFile);
  end;
  for mHealth := Low(TMonitorHealth) to High(TMonitorHealth) do
  begin
    FreeAndNil(FIcons[mHealth]);
  end;
  inherited;
end;

procedure TAtlasMonitorForm.CreateParams(var AParams: TCreateParams);
begin
  inherited CreateParams(AParams);
  // Das Formular entsteht mit CreateNew ohne .dfm; dabei merkt sich die VCL nicht, dass es das Hauptformular wird,
  // und macht das verborgene Fenster der Anwendung zum Besitzer. Ein besessenes Fenster hat keinen Knopf in der
  // Taskleiste und fehlt bei Alt+Tab. Daher ausdrücklich ein Fenster der obersten Ebene mit eigenem Knopf; verborgen
  // (Infobereich) zeigt Windows ihn ohnehin nicht.
  AParams.ExStyle := (AParams.ExStyle or WS_EX_APPWINDOW) and not WS_EX_TOOLWINDOW;
  AParams.WndParent := 0;
end;

procedure TAtlasMonitorForm.CreateWnd;
begin
  inherited;
  if (FServerPage <> nil) and not FServerPage.Tab.TabVisible then
  begin
    FServerPage.Tab.TabVisible := True;
    FAssistantPage.Tab.TabVisible := True;
    FCheckPage.Activate;
    FPages.ActivePage := FServerPage.Tab;
  end;
end;

procedure TAtlasMonitorForm.WndProc(var AMessage: TMessage);
begin
  if (GShowMessage <> 0) and (AMessage.Msg = GShowMessage) then
  begin
    ShowFromTray;
    AMessage.Result := 1;
    Exit;
  end;
  if AMessage.Msg <> WM_QUERYENDSESSION then
  begin
    inherited WndProc(AMessage);
    Exit;
  end;
  FSessionEnding := True;
  try
    inherited WndProc(AMessage);
  finally
    FSessionEnding := False;
  end;
end;

procedure TAtlasMonitorForm.BuildMenus;
var
  mFile, mSettings: TMenuItem;
begin
  FMainMenu := TMainMenu.Create(Self);
  mFile := AddItem(FMainMenu.Items, TMonitorTexts.Text(TMonitorText.MenuFile), nil);
  AddItem(mFile, TMonitorTexts.Text(TMonitorText.OpenLogFolder), OpenLogFolderClick);
  AddItem(mFile, TMonitorTexts.Text(TMonitorText.ClearCache), ClearCacheClick);
  AddItem(mFile, TMonitorTexts.Text(TMonitorText.StopAllServers), StopAllClick);
  AddSeparator(mFile);
  AddItem(mFile, TMonitorTexts.Text(TMonitorText.ExitProgram), QuitClick);
  mSettings := AddItem(FMainMenu.Items, TMonitorTexts.Text(TMonitorText.MenuSettings), nil);
  FTrayIconItem := AddItem(mSettings, TMonitorTexts.Text(TMonitorText.TrayIcon), ToggleTrayIconClick);
  FTrayIconItem.Checked := FSettings.TrayIcon;
  FAutostartItem := AddItem(mSettings, TMonitorTexts.Text(TMonitorText.StartWithWindows), ToggleAutostartClick);
  FAutostartItem.Checked := FSettings.StartWithWindows;
  Menu := FMainMenu;
end;

procedure TAtlasMonitorForm.BuildTray;
begin
  FTrayMenu := TPopupMenu.Create(Self);
  FTrayMenu.OnPopup := FillTrayMenu;
  FTray := TTrayIcon.Create(Self);
  FTray.PopupMenu := FTrayMenu;
  FTray.OnDblClick := OpenWindowClick;
  FTray.Icon := FIcons[TMonitorHealth.Idle];
  FTray.Visible := FSettings.TrayIcon;
end;

procedure TAtlasMonitorForm.RefreshServers(ASender: TObject);
begin
  FServerPage.ReadEntries;
  UpdateTray;
  // Verborgen braucht die Liste kein Fenster; ShowFromTray füllt sie beim Zeigen.
  if Showing then
  begin
    FServerPage.Fill;
    FAssistantPage.Fill(FServerPage.Entries);
  end;
end;

procedure TAtlasMonitorForm.UpdateTray;
begin
  FTray.Icon := FIcons[TMonitorServers.Overall(FServerPage.Entries, Now)];
  FTray.Hint := TMonitorServers.Hint(FServerPage.Entries, Now);
end;

procedure TAtlasMonitorForm.FillTrayMenu(ASender: TObject);
var
  mEntry: TServerStatusEntry;
  mItem: TMenuItem;
begin
  FServerPage.ReadEntries;
  FTrayMenu.Items.Clear;
  for mEntry in FServerPage.Entries do
  begin
    mItem := AddItem(FTrayMenu.Items, TMonitorServers.MenuText(mEntry, Now), ServerItemClick);
    mItem.Tag := NativeInt(mEntry.Pid);
  end;
  if FServerPage.Entries = nil then
  begin
    AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.NoServers), nil).Enabled := False;
  end;
  AddSeparator(FTrayMenu.Items);
  mItem := AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.OpenWindow), OpenWindowClick);
  mItem.Default := True;
  AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.StopAllServers), StopAllClick).Enabled :=
    FServerPage.Entries <> nil;
  AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.ClearCache), ClearCacheClick);
  AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.OpenLogFolder), OpenLogFolderClick);
  AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.StartWithWindows), ToggleAutostartClick).Checked :=
    FSettings.StartWithWindows;
  AddSeparator(FTrayMenu.Items);
  AddItem(FTrayMenu.Items, TMonitorTexts.Text(TMonitorText.ExitProgram), QuitClick);
end;

procedure TAtlasMonitorForm.StopAllClick(ASender: TObject);
var
  mEntry: TServerStatusEntry;
begin
  FServerPage.ReadEntries;
  if (FServerPage.Entries = nil) or
    not Confirm(TMonitorTexts.Fmt(TMonitorText.ConfirmStopAll, [Length(FServerPage.Entries)]) +
    TMonitorServers.StopWarning(FServerPage.Entries)) then
  begin
    Exit;
  end;
  for mEntry in FServerPage.Entries do
  begin
    if not TMonitorSystem.TerminateServer(mEntry.Pid) then
    begin
      Inform(TMonitorTexts.Fmt(TMonitorText.StopFailed, [mEntry.Pid]));
    end;
  end;
  RefreshServers(nil);
end;

procedure TAtlasMonitorForm.OpenLogFolderClick(ASender: TObject);
begin
  ForceDirectories(LogFolder(FStatusRoot));
  TMonitorSystem.OpenFile(LogFolder(FStatusRoot));
end;

procedure TAtlasMonitorForm.ClearCacheClick(ASender: TObject);
begin
  Inform(TMonitorTexts.Fmt(TMonitorText.CacheCleared, [TIndexCacheDirectory.Clear(FStatusRoot)]));
end;

procedure TAtlasMonitorForm.OpenWindowClick(ASender: TObject);
begin
  ShowFromTray;
end;

procedure TAtlasMonitorForm.ServerItemClick(ASender: TObject);
begin
  ShowFromTray;
  FServerPage.SelectPid(Cardinal((ASender as TMenuItem).Tag));
  FServerPage.ShowDetails;
end;

procedure TAtlasMonitorForm.ToggleTrayIconClick(ASender: TObject);
begin
  FSettings.TrayIcon := not FSettings.TrayIcon;
  FTrayIconItem.Checked := FSettings.TrayIcon;
  FTray.Visible := FSettings.TrayIcon;
  SaveSettings;
end;

procedure TAtlasMonitorForm.ToggleAutostartClick(ASender: TObject);
begin
  FSettings.StartWithWindows := not FSettings.StartWithWindows;
  FAutostartItem.Checked := FSettings.StartWithWindows;
  ApplyAutostart(FSettings.StartWithWindows);
  SaveSettings;
end;

procedure TAtlasMonitorForm.QuitClick(ASender: TObject);
begin
  FQuitting := True;
  Close;
end;

procedure TAtlasMonitorForm.FormCloseQuery(ASender: TObject; var ACanClose: Boolean);
begin
  if FSessionEnding then
  begin
    // Abmelden und Herunterfahren nicht aufhalten, auch nicht mit einer Rückfrage.
    ACanClose := True;
    Exit;
  end;
  if FQuitting or not FSettings.TrayIcon then
  begin
    // Beim Beenden laufen keine Kindprozesse weiter; laufende Befehle erst nach Rückfrage abbrechen.
    ACanClose := not FCheckPage.Busy or Confirm(TMonitorTexts.Text(TMonitorText.ConfirmQuitRunning));
    FQuitting := FQuitting and ACanClose;
    Exit;
  end;
  // Mit Symbol im Infobereich schließt das Kreuz nur das Fenster.
  ACanClose := False;
  Hide;
  if not FTrayHintShown then
  begin
    FTrayHintShown := True;
    FTray.BalloonTitle := Caption;
    FTray.BalloonHint := TMonitorTexts.Text(TMonitorText.CloseToTray);
    FTray.ShowBalloonHint;
  end;
end;

procedure TAtlasMonitorForm.SaveSettings;
begin
  FSettings.Check := FCheckPage.State;
  if not FSettings.Save(FSettingsFile) then
  begin
    Inform(TMonitorTexts.Fmt(TMonitorText.SaveFailed, [FSettingsFile]));
  end;
end;

procedure TAtlasMonitorForm.ApplyAutostart(AEnabled: Boolean);
begin
  if (AEnabled or TMonitorSystem.StartsWithWindows) and
    not TMonitorSystem.SetStartWithWindows(AEnabled, AutostartCommand) then
  begin
    Inform(TMonitorTexts.Text(TMonitorText.AutostartFailed));
  end;
end;

function TAtlasMonitorForm.Confirm(const AText: string): Boolean;
begin
  Result := Application.MessageBox(PChar(AText), PChar(Caption), MB_YESNO or MB_ICONQUESTION) = IDYES;
end;

procedure TAtlasMonitorForm.Inform(const AText: string);
begin
  Application.MessageBox(PChar(AText), PChar(Caption), MB_OK or MB_ICONINFORMATION);
end;

procedure TAtlasMonitorForm.ShowFromTray;
begin
  Show;
  if WindowState = wsMinimized then
  begin
    WindowState := wsNormal;
  end;
  Application.BringToFront;
  FServerPage.ReadEntries;
  FServerPage.Fill;
  FAssistantPage.Fill(FServerPage.Entries);
  UpdateTray;
end;

class function TAtlasMonitorForm.ShowMessageId: Cardinal;
begin
  Result := GShowMessage;
end;

initialization
  GShowMessage := RegisterWindowMessage('AtlasMonitor.Show');

end.
