/// <summary>Reiter „Robustheit“: Einfrier-Wächter (#501), Blockierschutz und Sicherung (#493).</summary>
unit Atlas.IDE.Base.Settings.Hosting.Page.Robustness;

interface

uses
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Robustheit“: Einfrier-Wächter (#501), Blockierschutz und Sicherung (#493).</summary>
  TAtlasSettingsRobustnessPart = class(TAtlasSettingsPagePart)
  private
    FFuseList: TListBox;
    FFuseEnableSelected: TButton;
    FFuseEnableAll: TButton;
    FHangTest: TButton;
    FHangTestRow: TWinControl;
    /// <summary>Knopf: löst einen Testhänger aus.</summary>
    procedure HangTestClick(Sender: TObject);
    /// <summary>Diagnosemodus umgeschaltet: Zeile des Testhängers zeigen oder verbergen.</summary>
    procedure DiagnosticModeClick(Sender: TObject);
    /// <summary>Knopf: schaltet die gewählten Features der Sicherung wieder ein.</summary>
    procedure FuseEnableSelectedClick(Sender: TObject);
    /// <summary>Knopf: schaltet alle Features der Sicherung wieder ein.</summary>
    procedure FuseEnableAllClick(Sender: TObject);
    /// <summary>Baut den Abschnitt der Sicherung mit Liste und Knöpfen.</summary>
    procedure AddFuseSection;
  public
    /// <summary>Baut den Reiter.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure WindowReady; override;
    /// <summary>Liste der abgeschalteten Features und Quellen neu lesen (#493).</summary>
    procedure RefreshFuse;
    /// <summary>Liste der abgeschalteten Features und Quellen (für Tests).</summary>
    [TestSeam]
    property FuseList: TListBox read FFuseList;
    /// <summary>Knopf, der die gewählten Features wieder einschaltet (für Tests).</summary>
    [TestSeam]
    property FuseEnableSelected: TButton read FFuseEnableSelected;
    /// <summary>Knopf, der alle Features wieder einschaltet (für Tests).</summary>
    [TestSeam]
    property FuseEnableAll: TButton read FFuseEnableAll;
    /// <summary>Zeile mit „Wächter testen“; nur im Diagnosemodus sichtbar (für Tests).</summary>
    [TestSeam]
    property HangTestRow: TWinControl read FHangTestRow;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.IDE.Base.Settings.Hosting.Page.General,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets;

const
  /// <summary>Höhe der Liste abgeschalteter Funktionen (etwa vier Einträge).</summary>
  cFuseListHeight = 64;

{ TAtlasSettingsRobustnessPart }

procedure TAtlasSettingsRobustnessPart.Load(const ASettings: TAtlasPluginSettings);
begin
  // Checked löst OnClick nur bei einer Änderung aus.
  FHangTestRow.Visible := ASettings.DiagnosticMode;
  RefreshFuse;
end;

procedure TAtlasSettingsRobustnessPart.WindowReady;
begin
  // Die Liste der Sicherung braucht ein Fenster; vorher bleibt sie leer.
  RefreshFuse;
end;

procedure TAtlasSettingsRobustnessPart.HangTestClick(Sender: TObject);
begin
  TAtlasActivity.HangTest;
end;

procedure TAtlasSettingsRobustnessPart.DiagnosticModeClick(Sender: TObject);
begin
  FHangTestRow.Visible := FPage.Part<TAtlasSettingsGeneralPart>.DiagnosticMode.Checked;
end;

procedure TAtlasSettingsRobustnessPart.FuseEnableSelectedClick(Sender: TObject);
var
  mIndex: Integer;
  mTag: NativeInt;
begin
  for mIndex := 0 to FFuseList.Items.Count - 1 do
  begin
    if FFuseList.Selected[mIndex] then
    begin
      mTag := NativeInt(FFuseList.Items.Objects[mIndex]);
      if mTag > 0 then
      begin
        TAtlasGuard.Enable(TAtlasFeature(mTag - 1));
      end
      else
      begin
        TAtlasGuard.EnableProvider(FFuseList.Items[mIndex]);
      end;
    end;
  end;
  RefreshFuse;
end;

procedure TAtlasSettingsRobustnessPart.FuseEnableAllClick(Sender: TObject);
begin
  TAtlasGuard.EnableAll;
  RefreshFuse;
end;

procedure TAtlasSettingsRobustnessPart.AddFuseSection;
var
  mPanel: TWinControl;
begin
  AddTitle(TAtlasSettingsTextId.SettingsFuseTitle);
  mPanel := AddPanel(cFuseListHeight);
  FFuseList := TAtlasListBox.Create(FPage);
  FFuseList.Parent := mPanel;
  FFuseList.Align := alClient;
  FFuseList.MultiSelect := True;
  mPanel := AddPanel(cButtonRowHeight);
  FFuseEnableSelected := AddColumnButton(mPanel, 0,
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsFuseEnableSelected), FuseEnableSelectedClick);
  FFuseEnableAll := AddColumnButton(mPanel, 1, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsFuseEnableAll),
    FuseEnableAllClick);
end;

procedure TAtlasSettingsRobustnessPart.Build;
var
  mPanel: TWinControl;
begin
  AddSheet(TAtlasSettingsTextId.SettingsTabRobustness);
  // Einfrier-Wächter (#501).
  BindText('HangThresholdMs', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsHangThreshold)));
  BindCheck('HangHint', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsHangHint)));
  // Hänger-Sicherung je Funktion (#4009).
  BindCheck('DiagnosticsHangGuard',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDiagnosticsHangGuard)));
  BindText('DiagnosticsHangGuardThresholdMs',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDiagnosticsHangGuardMs)));
  // Hinweis vor der Grenze für GDI- und USER-Handles (#4010).
  BindText('DiagnosticsHandleWarnPercent',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDiagnosticsHandleWarn)));
  // Blockierschutz für Datenquellen (#493).
  BindText('ProviderTimeLimitMs',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProviderTimeLimit)));
  // Statusseite der Server (#1902): steht in settings.json, der Server liest sie.
  BindText('ServerStatusPort',
    AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsServerStatusPort)));
  mPanel := AddPanel(cButtonRowHeight);
  // Künstlicher Hänger (#501) nur im Diagnosemodus (#479), nicht neben den regulären Einstellungen.
  FHangTestRow := mPanel;
  FHangTestRow.Visible := False;
  FPage.Part<TAtlasSettingsGeneralPart>.DiagnosticMode.OnClick := DiagnosticModeClick;
  FHangTest := AddColumnButton(mPanel, 0, TAtlasStrings.Text(TAtlasTextId.SettingsHangTest), HangTestClick);
  AddFuseSection;
end;

procedure TAtlasSettingsRobustnessPart.RefreshFuse;
var
  mFeature: TAtlasFeature;
  mName: string;
  mAny: Boolean;
begin
  // Ohne Fenster (IDE erzeugt die Seite vor dem Einhängen) folgt das in CreateWnd.
  if not FPage.HandleAllocated then
  begin
    Exit;
  end;
  FFuseList.Items.BeginUpdate;
  try
    FFuseList.Items.Clear;
    // Objects: Feature + 1; nil bei einer Quelle (Name im Text).
    for mFeature in TAtlasGuard.DisabledSet do
    begin
      FFuseList.Items.AddObject(TAtlasGuard.FeatureName(mFeature), TObject(NativeInt(Ord(mFeature) + 1)));
    end;
    for mName in TAtlasGuard.DisabledProviders do
    begin
      FFuseList.Items.AddObject(mName, nil);
    end;
    mAny := FFuseList.Items.Count > 0;
    if not mAny then
    begin
      FFuseList.Items.Add(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsFuseNone));
    end;
  finally
    FFuseList.Items.EndUpdate;
  end;
  Allow(FFuseList, mAny);
  Allow(FFuseEnableSelected, mAny);
  Allow(FFuseEnableAll, mAny);
end;

end.
