/// <summary>Übertragen der Einstellungen: Export, Import, Profile und Zurücksetzen in einer Leiste unten.</summary>
/// <remarks>
/// Übertragen der Einstellungen (#723): Export, Import, Profile, Zurücksetzen; Leiste unten über die ganze Seite.
/// </remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Transfer;

interface

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Import (#723): AProfile True = erst ein eingebautes Profil wählen. True, wenn AResult gilt (die
  /// IDE hat schon gespeichert).</summary>
  TAtlasSettingsImportEvent = reference to function(const ACurrent: TAtlasPluginSettings; AProfile: Boolean;
    out AResult: TAtlasPluginSettings): Boolean;
  /// <summary>„Alles zurücksetzen“ (#723) mit Rückfrage; True, wenn AResult gilt.</summary>
  TAtlasSettingsResetEvent = reference to function(const ACurrent: TAtlasPluginSettings;
    out AResult: TAtlasPluginSettings): Boolean;

type
  /// <summary>Übertragen der Einstellungen (#723): Export, Import, Profile, Zurücksetzen; Leiste unten über die ganze
  /// Seite.</summary>
  TAtlasSettingsTransferPart = class(TAtlasSettingsPagePart)
  private
    // Einstellungen übertragen (#723): Schalter, Knöpfe unten, Punkte an geänderten Werten.
    FSettingsExportImport: TCheckBox;
    FSettingsMarkModified: TCheckBox;
    FSettingsExportSecrets: TAtlasChoiceBox;
    FTransferBar: TWinControl;
    FExportButton: TButton;
    FImportButton: TButton;
    FProfileButton: TButton;
    FResetPageButton: TButton;
    FResetAllButton: TButton;
    FOnExportSettings: TProc<TAtlasPluginSettings>;
    FOnImportSettings: TAtlasSettingsImportEvent;
    FOnResetAllSettings: TAtlasSettingsResetEvent;
    /// <summary>Baut die Leiste mit den Knöpfen.</summary>
    procedure AddTransferSection;
    /// <summary>Knopf: setzt die gezeigte Seite zurück.</summary>
    procedure ResetPageClick(Sender: TObject);
    /// <summary>Knopf: exportiert die aktuellen Einstellungen.</summary>
    procedure ExportClick(Sender: TObject);
    /// <summary>Knopf: importiert Einstellungen und lädt sie in die Seite.</summary>
    procedure ImportClick(Sender: TObject);
    /// <summary>Knopf: importiert ein Profil und lädt es in die Seite.</summary>
    procedure ProfileClick(Sender: TObject);
    /// <summary>Knopf: setzt alle Einstellungen zurück und lädt sie in die Seite.</summary>
    procedure ResetAllClick(Sender: TObject);
  public
    /// <summary>Baut den Abschnitt.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
    /// <summary>Zeigt die Leiste und die Punkte geänderter Werte nach den Schaltern.</summary>
    procedure ShowModified;
    /// <summary>„Exportieren…“ mit den Werten der Seite (#723).</summary>
    property OnExportSettings: TProc<TAtlasPluginSettings> read FOnExportSettings write FOnExportSettings;
    /// <summary>„Importieren…“ und „Profil laden…“ (#723).</summary>
    property OnImportSettings: TAtlasSettingsImportEvent read FOnImportSettings write FOnImportSettings;
    /// <summary>„Alles zurücksetzen…“ (#723).</summary>
    property OnResetAllSettings: TAtlasSettingsResetEvent read FOnResetAllSettings write FOnResetAllSettings;
    /// <summary>Leiste mit den Knöpfen.</summary>
    property TransferBar: TWinControl read FTransferBar;
    /// <summary>Schalter für Export und Import.</summary>
    property SettingsExportImportCheck: TCheckBox read FSettingsExportImport;
    /// <summary>Schalter für die Punkte an geänderten Werten.</summary>
    property SettingsMarkModifiedCheck: TCheckBox read FSettingsMarkModified;
    /// <summary>Umgang mit Geheimnissen beim Export.</summary>
    property SettingsExportSecretsChoice: TAtlasChoiceBox read FSettingsExportSecrets;
    /// <summary>Knopf zum Exportieren.</summary>
    property ExportButton: TButton read FExportButton;
    /// <summary>Knopf zum Importieren.</summary>
    property ImportButton: TButton read FImportButton;
    /// <summary>Knopf zum Zurücksetzen aller Einstellungen.</summary>
    property ResetAllButton: TButton read FResetAllButton;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.IDE.Base.Framework.SettingsTools.Transfer;

const
  // Lage der Knöpfe in der Leiste: erste Zeile Export, Import, Profil; zweite Zeile Zurücksetzen.
  cRow1 = 4;
  cButtonWidth = 120;
  cImportLeft = 126;
  cProfileLeft = 252;
  cResetWidth = 150;
  cResetAllLeft = 156;

{ TAtlasSettingsTransferPart }

procedure TAtlasSettingsTransferPart.Load(const ASettings: TAtlasPluginSettings);
begin
  FSettingsExportSecrets.Choice := Ord(ASettings.SettingsExportSecrets = 'placeholder');
end;

procedure TAtlasSettingsTransferPart.Save(var ASettings: TAtlasPluginSettings);
begin
  ASettings.SettingsExportSecrets := 'omit';
  if FSettingsExportSecrets.Choice = 1 then
  begin
    ASettings.SettingsExportSecrets := 'placeholder';
  end;
end;

procedure TAtlasSettingsTransferPart.BindMarks;
begin
  FPage.Marks.Bind(FSettingsExportSecrets, ['SettingsExportSecrets']);
end;

procedure TAtlasSettingsTransferPart.AddTransferSection;
const
  cBarHeight = 66;
  cButtonHeight = 25;
  cRow2 = 34;

  function AddButton(const ACaption: string; ALeft, ATop, AWidth: Integer; const AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(FPage);
    Result.Parent := FTransferBar;
    Result.Caption := ACaption;
    Result.SetBounds(ALeft, ATop, AWidth, cButtonHeight);
    Result.OnClick := AClick;
  end;

begin
  AddTitle(TAtlasSettingsTextId.SettingsTransferTitle);
  FSettingsExportImport := BindCheck('SettingsExportImport',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportImport)));
  FSettingsMarkModified := BindCheck('SettingsMarkModified',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsMarkModified)));
  // Suche über die Einstellungen (#1884).
  BindCheck('SettingsSearch', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSearchEnabled)));
  BindCheck('SettingsBackupBeforeImport',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBackupBeforeImport)));
  FSettingsExportSecrets := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSecrets),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSecretsOmit),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSecretsPlaceholder)]);
  // Knöpfe unten über die ganze Seite; ohne settings.exportImport ausgeblendet (RefreshMarks).
  FTransferBar := TAtlasSettingsRow.Create(FPage);
  FTransferBar.Parent := FPage;
  FTransferBar.Align := alBottom;
  FTransferBar.AlignWithMargins := True;
  FTransferBar.Height := cBarHeight;
  FExportButton := AddButton(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportButton), 0, cRow1,
    cButtonWidth, ExportClick);
  FImportButton := AddButton(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportButton), cImportLeft, cRow1,
    cButtonWidth, ImportClick);
  FProfileButton := AddButton(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProfileButton), cProfileLeft,
    cRow1, cButtonWidth, ProfileClick);
  FResetPageButton := AddButton(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsResetPageButton), 0, cRow2,
    cResetWidth, ResetPageClick);
  FResetAllButton := AddButton(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsResetAllButton), cResetAllLeft,
    cRow2, cResetWidth, ResetAllClick);
end;

procedure TAtlasSettingsTransferPart.ResetPageClick(Sender: TObject);
begin
  FPage.ResetPage;
end;

procedure TAtlasSettingsTransferPart.ExportClick(Sender: TObject);
begin
  if Assigned(FOnExportSettings) then
  begin
    FOnExportSettings(FPage.CurrentSettings);
  end;
end;

procedure TAtlasSettingsTransferPart.ImportClick(Sender: TObject);
var
  mImported: TAtlasPluginSettings;
begin
  if Assigned(FOnImportSettings) and FOnImportSettings(FPage.CurrentSettings, False, mImported) then
  begin
    FPage.LoadFrom(mImported);
  end;
end;

procedure TAtlasSettingsTransferPart.ProfileClick(Sender: TObject);
var
  mImported: TAtlasPluginSettings;
begin
  if Assigned(FOnImportSettings) and FOnImportSettings(FPage.CurrentSettings, True, mImported) then
  begin
    FPage.LoadFrom(mImported);
  end;
end;

procedure TAtlasSettingsTransferPart.ResetAllClick(Sender: TObject);
var
  mReset: TAtlasPluginSettings;
begin
  if Assigned(FOnResetAllSettings) and FOnResetAllSettings(FPage.CurrentSettings, mReset) then
  begin
    FPage.LoadFrom(mReset);
  end;
end;

procedure TAtlasSettingsTransferPart.Build;
begin
  // Einstellungen exportieren, importieren und zurücksetzen (#723).
  AddTransferSection;
end;

procedure TAtlasSettingsTransferPart.ShowModified;
var
  mModified: TArray<string>;
begin
  FTransferBar.Visible := FSettingsExportImport.Checked;
  mModified := nil;
  if FSettingsMarkModified.Checked then
  begin
    mModified := TAtlasSettingsTransfer.ModifiedNames(FPage.Catalog, FPage.CurrentSettings);
  end;
  FPage.Marks.Show(mModified, FSettingsMarkModified.Checked);
end;

end.
