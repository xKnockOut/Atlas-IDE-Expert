/// <summary>Reiter „Start“: abgesicherter Start, Updates, Fehlerbericht, Rückgängig und schnelles Öffnen.</summary>
/// <remarks>
/// Reiter „Start“ (abgesicherter Start #722, Updates #495 und #1519, Fehlerbericht #108), „Rückgängig“ und
/// „Units suchen“ (hier nur schnell öffnen #503; die Units-Suche #777 baut ihr Modul als Abschnitt dazu).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Page.Startup;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Base.Settings.Hosting.Page.Host;

type
  /// <summary>Reiter „Start“ (abgesicherter Start #722, Updates #495, Fehlerbericht #108), „Rückgängig“ und „Units
  /// suchen“ (schnell öffnen #503).</summary>
  TAtlasSettingsStartupPart = class(TAtlasSettingsPagePart)
  private
    FSafeKey: TAtlasChoiceBox;
    FUndoOnConflict: TAtlasChoiceBox;
    FUndoNewFiles: TAtlasChoiceBox;
    FVersion: TLabel;
    FUpdatesInstall: TAtlasChoiceBox;
    FUpdatesChannel: TAtlasChoiceBox;
    FUpdatesNewModules: TAtlasChoiceBox;
    /// <summary>Baut den Abschnitt des abgesicherten Starts.</summary>
    procedure AddSafeSection;
    /// <summary>Baut den Abschnitt zum Zurücknehmen über mehrere Dateien.</summary>
    procedure AddUndoSection;
    /// <summary>Baut den Abschnitt zum schnellen Öffnen.</summary>
    procedure AddQuickOpenSection;
    /// <summary>Baut den Abschnitt zu Version und Updates.</summary>
    procedure AddUpdatesSection;
    /// <summary>Baut den Abschnitt des Fehlerberichts.</summary>
    procedure AddBugReportSection;
  public
    /// <summary>Baut den Reiter.</summary>
    procedure Build;
    procedure Load(const ASettings: TAtlasPluginSettings); override;
    procedure Save(var ASettings: TAtlasPluginSettings); override;
    procedure BindMarks; override;
    /// <summary>Taste für den abgesicherten Start.</summary>
    property SafeKey: TAtlasChoiceBox read FSafeKey;
    /// <summary>Verhalten beim Zurücknehmen mit Konflikt.</summary>
    property UndoOnConflict: TAtlasChoiceBox read FUndoOnConflict;
    /// <summary>Umgang mit neuen Dateien beim Zurücknehmen.</summary>
    property UndoNewFiles: TAtlasChoiceBox read FUndoNewFiles;
    /// <summary>Anzeige der Version.</summary>
    property VersionLabel: TLabel read FVersion;
    /// <summary>Art der Update-Installation.</summary>
    property UpdatesInstall: TAtlasChoiceBox read FUpdatesInstall;
  end;

implementation

uses
  System.Math,
  Vcl.Controls,
  Atlas.IDE.Base.Settings.Hosting.Bindings,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.Plugin.Localization.FoundationTexts,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Plugin.Updates.Strings,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Product.Version,
  Atlas.Plugin.Updates.Check,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Undo.Names;

const
  // Auswahllisten der Updates (#1519) in der Reihenfolge der Anzeige.
  cUpdatesInstallModes: array[0..2] of string = ('ask', 'auto', 'off');
  cUpdatesChannels: array[0..1] of string = ('stable', 'prerelease');
  cUpdatesNewModulesModes: array[0..2] of string = ('ask', 'install', 'skip');
  /// <summary>Taste für den abgesicherten Start (SafeStartupKey) in der Reihenfolge der Anzeige; unbekannt gilt die
  /// erste (wie beim Start).</summary>
  cSafeKeys: array[0..2] of string = ('shift', 'ctrl', 'none');
  /// <summary>Breite der Auswahl der Taste für den abgesicherten Start (kurze Namen).</summary>
  cSafeKeyWidth = 120;

{ TAtlasSettingsStartupPart }

procedure TAtlasSettingsStartupPart.Load(const ASettings: TAtlasPluginSettings);
begin
  FSafeKey.Choice := TAtlasSettingsBindings.ChoiceOf(ASettings.SafeStartupKey, cSafeKeys);
  FUndoOnConflict.Choice := Ord(TAtlasUndoNames.ParseConflictMode(ASettings.UndoMultiFileOnConflict));
  FUndoNewFiles.Choice := Ord(TAtlasUndoNames.ParseNewFiles(ASettings.UndoMultiFileNewFiles));
  FUpdatesInstall.Choice := TAtlasSettingsBindings.ChoiceOf(ASettings.UpdatesInstall, cUpdatesInstallModes);
  FUpdatesChannel.Choice := TAtlasSettingsBindings.ChoiceOf(ASettings.UpdatesChannel, cUpdatesChannels);
  FUpdatesNewModules.Choice := TAtlasSettingsBindings.ChoiceOf(ASettings.UpdatesNewModules, cUpdatesNewModulesModes);
end;

procedure TAtlasSettingsStartupPart.Save(var ASettings: TAtlasPluginSettings);
begin
  ASettings.SafeStartupKey := cSafeKeys[EnsureRange(FSafeKey.Choice, 0, 2)];
  ASettings.UndoMultiFileOnConflict := TAtlasUndoNames.ConflictModeName(TAtlasUndoConflictMode(
    Max(0, FUndoOnConflict.Choice)));
  ASettings.UndoMultiFileNewFiles := TAtlasUndoNames.NewFilesName(TAtlasNewFilesMode(Max(0, FUndoNewFiles.Choice)));
  ASettings.UpdatesInstall := cUpdatesInstallModes[EnsureRange(FUpdatesInstall.Choice, 0, 2)];
  ASettings.UpdatesChannel := cUpdatesChannels[EnsureRange(FUpdatesChannel.Choice, 0, 1)];
  ASettings.UpdatesNewModules := cUpdatesNewModulesModes[EnsureRange(FUpdatesNewModules.Choice, 0, 2)];
end;

procedure TAtlasSettingsStartupPart.BindMarks;
begin
  FPage.Marks.Bind(FSafeKey, ['SafeStartupKey']);
  FPage.Marks.Bind(FUndoOnConflict, ['UndoMultiFileOnConflict']);
  FPage.Marks.Bind(FUndoNewFiles, ['UndoMultiFileNewFiles']);
  FPage.Marks.Bind(FUpdatesInstall, ['UpdatesInstall']);
  FPage.Marks.Bind(FUpdatesChannel, ['UpdatesChannel']);
  FPage.Marks.Bind(FUpdatesNewModules, ['UpdatesNewModules']);
end;

procedure TAtlasSettingsStartupPart.AddSafeSection;
begin
  // Abgesicherter Start nach einem Absturz (#722).
  AddTitle(TAtlasSettingsTextId.SettingsSafeTitle);
  BindCheck('SafeAskAfterCrash', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeAsk)));
  BindCheck('SafeAutoAfterRepeatedCrash', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeAuto)));
  FSafeKey := TAtlasChoiceBox.Create(FPage);
  FSafeKey.Parent := FPage.AddCaptionRow(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeKey));
  // Skaliert wie die Felder der übrigen Zeilen (AddChoice).
  FSafeKey.Left := FSafeKey.ScaleValue(cFieldLeft);
  FSafeKey.Top := 1;
  FSafeKey.Width := FSafeKey.ScaleValue(cSafeKeyWidth);
  // Reihenfolge wie cSafeKeys: Umschalt, Strg, keine.
  FSafeKey.SetChoices([TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeKeyShift),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeKeyCtrl),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeKeyNone)]);
  BindText('SafeStartupTimeoutMs', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeTimeout)));
  BindText('SafeKeepSettingsHistory', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsSafeHistory)));
end;

procedure TAtlasSettingsStartupPart.AddUndoSection;
begin
  // Atlas-Änderungen über mehrere Dateien zurücknehmen (#721).
  AddTitle(TAtlasSettingsTextId.SettingsUndoTitle);
  BindCheck('UndoMultiFile', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoEnabled)));
  BindText('UndoMultiFileDepth', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoDepth)));
  BindCheck('UndoMultiFilePersist', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoPersist)));
  BindText('UndoMultiFileMaxSizeMb', AddNumber(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoMaxSize)));
  // Reihenfolge wie TAtlasUndoConflictMode und TAtlasNewFilesMode.
  FUndoOnConflict := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoOnConflict),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoPartial),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoAbort)]);
  FUndoNewFiles := AddChoice(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoNewFiles),
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoRecycle),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoDelete),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUndoKeep)]);
end;

procedure TAtlasSettingsStartupPart.AddQuickOpenSection;
begin
  // Datei und Symbol schnell öffnen (#503); die Units-Suche baut ihr Modul als Abschnitt in diesen Reiter (#1455).
  FPage.AddTitleText(TAtlasStrings.Text(TAtlasTextId.QuickOpenTitle));
  BindCheck('QuickOpen', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsQuickOpen)));
  BindCheck('QuickOpenLibrary', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsQuickOpenLibrary)));
  // Suche nach Signatur mit fn( (#2610).
  BindCheck('QuickOpenSignatures',
    AddCheck(TAtlasFoundationStrings.Text(TAtlasFoundationTextId.SettingsQuickOpenSignatures)));
  BindKey('QuickOpenKey', AddKey(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsQuickOpenKey)));
end;

procedure TAtlasSettingsStartupPart.AddUpdatesSection;
var
  mPanel: TWinControl;
begin
  // Version und Update-Prüfung (#495).
  AddTitle(TAtlasSettingsTextId.SettingsUpdatesTitle);
  mPanel := AddPanel(cHeadingHeight);
  FVersion := TLabel.Create(FPage);
  FVersion.Parent := mPanel;
  FVersion.Caption := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsVersion, [TAtlasPluginVersion.cVersion,
    TAtlasUpdates.IdeVersion]);
  FVersion.Left := 0;
  FVersion.Top := FVersion.ScaleValue(2);
  BindCheck('UpdatesCheck', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsUpdatesCheck)));
  // Update installieren (#1519): anbieten, ohne Frage vorbereiten oder nur melden; Kanal und neue Module.
  FUpdatesInstall := AddChoice(TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesInstall),
    [TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesInstallAsk),
    TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesInstallAuto),
    TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesInstallOff)]);
  FUpdatesChannel := AddChoice(TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesChannel),
    [TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesChannelStable),
    TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesChannelPrerelease)]);
  FUpdatesNewModules := AddChoice(TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesNewModules),
    [TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesNewModulesAsk),
    TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesNewModulesInstall),
    TAtlasUpdatesStrings.Text(TAtlasUpdatesTextId.SettingsUpdatesNewModulesSkip)]);
end;

procedure TAtlasSettingsStartupPart.AddBugReportSection;
begin
  // Fehlerbericht (#108).
  AddTitle(TAtlasSettingsTextId.SettingsBugReportTitle);
  BindCheck('BugReportAnonymize',
    AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsBugReportAnonymize)));
  // Protokoll des Plugins mit Klarnamen (#1478, diagnostics.log.names); Vorgabe anonym.
  BindCheck('LogNames', AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsLogNames)));
  // Kommandozeilen-Compiler prüfen (#1822, diagnostics.editionCheck).
  BindCheck('DiagnosticsEditionCheck',
    AddCheck(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.SettingsEditionCheck)));
end;

procedure TAtlasSettingsStartupPart.Build;
begin
  // Abgesicherter Start, Updates und Fehlerbericht (#722, #495, #108).
  AddSheet(TAtlasSettingsTextId.SettingsTabStartup);
  AddSafeSection;
  AddUpdatesSection;
  AddBugReportSection;

  AddSheet(TAtlasSettingsTextId.SettingsTabUndo);
  AddUndoSection;

  AddSheet(TAtlasSettingsTextId.SettingsTabUnitSearch);
  AddQuickOpenSection;
end;

end.
