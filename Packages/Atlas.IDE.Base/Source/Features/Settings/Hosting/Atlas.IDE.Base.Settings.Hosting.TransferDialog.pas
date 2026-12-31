/// <summary>Dialoge zum Exportieren und Importieren der Einstellungen und zur Wahl eines Profils.</summary>
/// <remarks>
/// Dialoge zum Exportieren und Importieren der Einstellungen (#723), ohne Open
/// Tools API und ohne Dateizugriff (den macht die IDE-Schicht). Schlicht wie
/// die übrigen Atlas-Dialoge:
/// - Export: Bereiche zum Ankreuzen, Umgang mit Zugangsdaten, kurzer Hinweis,
///   „Speichern…“ und „Abbrechen“.
/// - Import: Name und Beschreibung der Datei, „Zusammenführen“ oder
///   „Ersetzen“, Bereiche, Liste „Einstellung | Bereich | Aktuell | Neu |
///   Hinweis“ mit Kontrollkästchen je Schlüssel (nur neue Werte und
///   Zurücksetzen lassen sich wählen), Zahl der gewählten Werte, „Übernehmen“.
///   Moduswechsel und Bereiche rechnen die Vorschau über OnPreview neu.
/// - Profil: Liste der eingebauten Profile mit Beschreibung.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.TransferDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Settings.Catalog,
  Atlas.IDE.Base.Framework.SettingsTools.Shared,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasImportPreviewFunc = reference to function(AMode: TAtlasImportMode;
    const AAreas: TArray<string>): TAtlasImportPreview;

  TAtlasExportDialog = class(TAtlasDialog)
  private
    FAreas: TArray<TCheckBox>;
    FAreaIds: TArray<string>;
    FSecrets: TRadioGroup;
    FSave: TButton;
    FCancel: TButton;
    /// <summary>Bereich angekreuzt: Speichern nur mit mindestens einem Bereich.</summary>
    procedure AreaClick(Sender: TObject);
  public
    /// <summary>Dialog über ACatalog mit dem Umgang ASecrets mit Geheimnissen.</summary>
    constructor CreateDialog(AOwner: TComponent; ACatalog: TAtlasSettingsCatalog; ASecrets: TAtlasSecretMode);
    /// <summary>Gewählte Optionen.</summary>
    function Options: TAtlasExportOptions;
    /// <summary>Modal fragen; True nach „Speichern…“.</summary>
    class function Execute(ACatalog: TAtlasSettingsCatalog; var AOptions: TAtlasExportOptions;
      const APrepare: TProc<TForm>): Boolean; static;
    /// <summary>Knopf zum Speichern.</summary>
    property SaveButton: TButton read FSave;
    /// <summary>Umgang mit Geheimnissen.</summary>
    property Secrets: TRadioGroup read FSecrets;
  end;

  TAtlasImportDialog = class(TAtlasDialog)
  private
    FCatalog: TAtlasSettingsCatalog;
    FPreview: TAtlasImportPreview;
    FOnPreview: TAtlasImportPreviewFunc;
    FInfo: TLabel;
    FMode: TRadioGroup;
    FAreaBoxes: TArray<TCheckBox>;
    FAreaIds: TArray<string>;
    FList: TListView;
    FCount: TLabel;
    FApply: TButton;
    FCancel: TButton;
    FFilled: Boolean;
    /// <summary>Auswahl geändert: Vorschau neu rechnen.</summary>
    procedure Recalculate(Sender: TObject);
    /// <summary>Liste geändert: Haken abgleichen.</summary>
    procedure ListChanged(Sender: TObject);
    /// <summary>Taste in der Liste losgelassen: Haken abgleichen.</summary>
    procedure ListKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Zählt gewählte Zeilen und gibt den Knopf frei.</summary>
    procedure SyncChecks;
    /// <summary>Text des Werts AJson von AItem; leer heißt Vorgabe.</summary>
    function ValueText(const AItem: TAtlasImportItem; const AJson: string): string;
    /// <summary>Hinweis zum Stand von AItem.</summary>
    function NoteText(const AItem: TAtlasImportItem): string;
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog über ACatalog zur Datei AFileName.</summary>
    constructor CreateDialog(AOwner: TComponent; ACatalog: TAtlasSettingsCatalog; const AFileName: string;
      const APreview: TAtlasImportPreview; const AOnPreview: TAtlasImportPreviewFunc);
    /// <summary>Liste aus der Vorschau füllen (braucht ein Fenster).</summary>
    procedure Fill;
    /// <summary>Vorschau mit der Auswahl der Liste.</summary>
    function Result_: TAtlasImportPreview;
    /// <summary>Modal zeigen; True nach „Übernehmen“, APreview enthält dann die Auswahl.</summary>
    class function Execute(ACatalog: TAtlasSettingsCatalog; const AFileName: string;
      var APreview: TAtlasImportPreview; const AOnPreview: TAtlasImportPreviewFunc;
      const APrepare: TProc<TForm>): Boolean; static;
    /// <summary>Liste der Werte.</summary>
    property List: TListView read FList;
    /// <summary>Art des Imports.</summary>
    property Mode: TRadioGroup read FMode;
    /// <summary>Zahl der gewählten Werte.</summary>
    property CountLabel: TLabel read FCount;
    /// <summary>Knopf zum Übernehmen.</summary>
    property ApplyButton: TButton read FApply;
  end;

  TAtlasProfileDialog = class(TAtlasDialog)
  private
    FList: TListBox;
    FDescription: TLabel;
    FNames: TArray<string>;
    FDescriptions: TArray<string>;
    FLoad: TButton;
    FCancel: TButton;
    /// <summary>Zeile gewählt: Beschreibung zeigen.</summary>
    procedure ListClick(Sender: TObject);
    /// <summary>Doppelklick: wählt das Profil.</summary>
    procedure ListDblClick(Sender: TObject);
  protected
    procedure DoShow; override;
  public
    /// <summary>Dialog mit den Profilen ANames und ihren Beschreibungen ADescriptions.</summary>
    constructor CreateDialog(AOwner: TComponent; const ANames, ADescriptions: TArray<string>);
    /// <summary>Modal wählen; True mit AIndex des Profils.</summary>
    class function Choose(const ANames, ADescriptions: TArray<string>; out AIndex: Integer;
      const APrepare: TProc<TForm>): Boolean; static;
    /// <summary>Liste der Profile.</summary>
    property List: TListBox read FList;
  end;

implementation

uses
  Vcl.Graphics,
  Vcl.Menus,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Theme.Scaling;

const
  // Breiten der Dialoge Export, Import und Profil.
  cExportWidth = 460;
  cImportWidth = 760;
  cProfileWidth = 420;
  // Vorläufige Lage; die Ausrichtung ordnet die Teile danach in dieser Reihenfolge an.
  cAreasTop = 1000;
  cSecretsTop = 3000;
  cModeTop = 1000;
  // Breiten der Spalten Schlüssel, aktueller Wert, neuer Wert und Hinweis in der Importliste.
  cKeyWidth = 220;
  cValueWidth = 110;
  cNoteWidth = 180;

const
  cGap = 8;
  /// <summary>Knopf: Platz links und rechts neben der Beschriftung zusammen.</summary>
  cButtonTextPadding = 32;
  /// <summary>Höhe einer Auswahl mit zwei Einträgen.</summary>
  cChoiceHeight = 64;
  /// <summary>Vorläufige Lage der Kästchen je Bereich: unter den übrigen Teilen oben.</summary>
  cAreaBoxesTop = 2000;
  /// <summary>Breite eines Kästchens je Bereich (drei Spalten).</summary>
  cAreaBoxWidth = 140;
  /// <summary>Feste Höhe der Inhalte der Dialoge Export, Import und Profil.</summary>
  cExportHeight = 360;
  cImportHeight = 520;
  cProfileHeight = 240;
  /// <summary>Höhe der Beschreibung des gewählten Profils (drei Zeilen).</summary>
  cProfileDescriptionHeight = 48;

function NewButton(AOwner: TForm; AParent: TWinControl; const ACaption: string): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  AOwner.Canvas.Font := AOwner.Font;
  Result.Width := AOwner.Canvas.TextWidth(ACaption) + AOwner.ScaleValue(cButtonTextPadding);
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, 0, 0, cGap, cGap div 2);
end;

function NewButtons(AOwner: TForm): TFlowPanel;
begin
  Result := TFlowPanel.Create(AOwner);
  Result.Parent := AOwner;
  Result.Align := alBottom;
  Result.AutoSize := True;
  Result.BevelOuter := bvNone;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(Result, cGap);
end;

function HasArea(const AAreas: TArray<string>; const AArea: string): Boolean;
var
  mArea: string;
begin
  Result := False;
  for mArea in AAreas do
  begin
    if SameText(mArea, AArea) then
    begin
      Exit(True);
    end;
  end;
end;

function English: Boolean;
begin
  Result := TAtlasStrings.Language = TAtlasLanguage.English;
end;

/// <summary>Beschriftung oben im Dialog; ATop ordnet sie unter die vorigen.</summary>
function NewTopLabel(AOwner: TForm; const ACaption: string; ATop: Integer): TLabel;
begin
  Result := TAtlasWrapLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, cGap, cGap, cGap, 0);
  Result.Top := ATop;
  Result.Caption := ACaption;
end;

/// <summary>Hinweistext oben im Dialog: umgebrochen, ohne Tastenkürzel.</summary>
function NewInfoLabel(AOwner: TForm; const ACaption: string): TLabel;
begin
  Result := NewTopLabel(AOwner, ACaption, 0);
  Result.ShowAccelChar := False;
end;

/// <summary>Auswahl mit zwei Einträgen oben im Dialog.</summary>
function NewChoice(AOwner: TForm; const ACaption: string; ATop: Integer;
  const AItems: TArray<string>): TRadioGroup;
var
  mItem: string;
begin
  Result := TRadioGroup.Create(AOwner);
  Result.Parent := AOwner;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Result, cGap, cGap, cGap, 0);
  Result.Top := ATop;
  Result.Height := AOwner.ScaleValue(cChoiceHeight);
  Result.Caption := ACaption;
  Result.Items.BeginUpdate;
  try
    for mItem in AItems do
    begin
      Result.Items.Add(mItem);
    end;
  finally
    Result.Items.EndUpdate;
  end;
end;

/// <summary>Kontrollkästchen je Bereich des Katalogs in einer Leiste oben im Dialog; angekreuzt sind alle (AAll)
/// oder die in AChecked. AIds bekommt die Bereiche in derselben Reihenfolge.</summary>
function NewAreaBoxes(AOwner: TForm; ACatalog: TAtlasSettingsCatalog; const AChecked: TArray<string>;
  AAll: Boolean; const AOnClick: TNotifyEvent; out AIds: TArray<string>): TArray<TCheckBox>;
var
  mPanel: TFlowPanel;
  mArea: TAtlasCatalogArea;
  mBox: TCheckBox;
begin
  Result := nil;
  AIds := nil;
  mPanel := TFlowPanel.Create(AOwner);
  mPanel.Parent := AOwner;
  mPanel.Align := alTop;
  mPanel.AutoSize := True;
  mPanel.BevelOuter := bvNone;
  mPanel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(mPanel, cGap, cGap div 2, cGap, 0);
  mPanel.Top := mPanel.ScaleValue(cAreaBoxesTop);
  for mArea in ACatalog.Areas do
  begin
    mBox := TCheckBox.Create(AOwner);
    mBox.Parent := mPanel;
    mBox.Width := AOwner.ScaleValue(cAreaBoxWidth);
    mBox.Caption := ACatalog.AreaCaption(mArea.Id, English);
    mBox.Checked := AAll or HasArea(AChecked, mArea.Id);
    mBox.OnClick := AOnClick;
    Result := Result + [mBox];
    AIds := AIds + [mArea.Id];
  end;
end;

/// <summary>Knopf ADefault („Speichern…“, „Übernehmen“) und „Abbrechen“ unten im Dialog; ACancel bekommt den
/// zweiten Knopf, Ergebnis ist die Leiste.</summary>
function NewDialogButtons(AOwner: TForm; const ACaption: string; out ADefault, ACancel: TButton): TFlowPanel;
begin
  Result := NewButtons(AOwner);
  ADefault := NewButton(AOwner, Result, ACaption);
  ADefault.ModalResult := mrOk;
  ADefault.Default := True;
  ACancel := NewButton(AOwner, Result, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDialogCancel));
  ACancel.ModalResult := mrCancel;
  ACancel.Cancel := True;
end;

/// <summary>Name und Beschreibung der Datei (Profile) in der Sprache der Oberfläche, Hinweis auf eine neuere
/// Version.</summary>
function ImportInfo(const APreview: TAtlasImportPreview): string;
begin
  Result := APreview.Source.Name;
  if English and (APreview.Source.NameEn <> '') then
  begin
    Result := APreview.Source.NameEn;
  end;
  if English and (APreview.Source.DescriptionEn <> '') then
  begin
    Result := Trim(Result + sLineBreak + APreview.Source.DescriptionEn);
  end
  else if APreview.Source.Description <> '' then
  begin
    Result := Trim(Result + sLineBreak + APreview.Source.Description);
  end;
  if APreview.Newer then
  begin
    Result := Trim(Result + sLineBreak + TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsImportNewer,
      [APreview.Source.AtlasVersion]));
  end;
end;

{ TAtlasExportDialog }

constructor TAtlasExportDialog.CreateDialog(AOwner: TComponent; ACatalog: TAtlasSettingsCatalog;
  ASecrets: TAtlasSecretMode);
var
  mTitle: TLabel;
begin
  inherited CreateDialog(AOwner, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportTitle), cExportWidth);
  NewDialogButtons(Self, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSave), FSave, FCancel);
  NewInfoLabel(Self, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportInfo));
  mTitle := NewTopLabel(Self, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportAreas), cAreasTop);
  mTitle.Font.Style := [fsBold];
  FAreas := NewAreaBoxes(Self, ACatalog, nil, True, AreaClick, FAreaIds);
  FSecrets := NewChoice(Self, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSecrets), cSecretsTop,
    [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSecretsOmit),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsExportSecretsPlaceholder)]);
  FSecrets.ItemIndex := Ord(ASecrets);
  FSecrets.Columns := 2;
  // Feste Höhe: vier Zeilen Bereiche bei 11 Bereichen und drei Spalten.
  ClientHeight := ScaleValue(cExportHeight);
end;

procedure TAtlasExportDialog.AreaClick(Sender: TObject);
var
  mBox: TCheckBox;
begin
  FSave.Enabled := False;
  for mBox in FAreas do
  begin
    if mBox.Checked then
    begin
      FSave.Enabled := True;
    end;
  end;
end;

function TAtlasExportDialog.Options: TAtlasExportOptions;
var
  mIndex: Integer;
  mAreas: TArray<string>;
  mSecrets: TAtlasSecretMode;
begin
  mAreas := nil;
  for mIndex := 0 to High(FAreas) do
  begin
    if FAreas[mIndex].Checked then
    begin
      mAreas := mAreas + [FAreaIds[mIndex]];
    end;
  end;
  mSecrets := smOmit;
  if FSecrets.ItemIndex = 1 then
  begin
    mSecrets := smPlaceholder;
  end;
  Result := TAtlasExportOptions.Create(mAreas, mSecrets);
end;

class function TAtlasExportDialog.Execute(ACatalog: TAtlasSettingsCatalog; var AOptions: TAtlasExportOptions;
  const APrepare: TProc<TForm>): Boolean;
var
  mDialog: TAtlasExportDialog;
begin
  mDialog := TAtlasExportDialog.CreateDialog(nil, ACatalog, AOptions.Secrets);
  try
    if Assigned(APrepare) then
    begin
      APrepare(mDialog);
    end;
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AOptions := mDialog.Options;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasImportDialog }

constructor TAtlasImportDialog.CreateDialog(AOwner: TComponent; ACatalog: TAtlasSettingsCatalog;
  const AFileName: string; const APreview: TAtlasImportPreview; const AOnPreview: TAtlasImportPreviewFunc);
var
  mButtons: TFlowPanel;
begin
  inherited CreateDialog(AOwner,
    TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsImportTitle, [ExtractFileName(AFileName)]), cImportWidth);
  FCatalog := ACatalog;
  FPreview := APreview;
  FOnPreview := AOnPreview;
  mButtons := NewDialogButtons(Self, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportApply), FApply,
    FCancel);
  FCount := TLabel.Create(Self);
  FCount.Parent := mButtons;
  FCount.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FCount, cGap, cGap div 2, 0, 0);
  FInfo := NewInfoLabel(Self, ImportInfo(APreview));
  FInfo.Visible := FInfo.Caption <> '';
  FMode := NewChoice(Self, '', cModeTop, [TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportMerge),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportReplace)]);
  FMode.ItemIndex := Ord(APreview.Mode);
  FMode.OnClick := Recalculate;
  FAreaBoxes := NewAreaBoxes(Self, ACatalog, APreview.Areas, False, Recalculate, FAreaIds);
  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cGap, cGap, cGap, 0);
  FList.ViewStyle := vsReport;
  FList.Checkboxes := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  // Klick auf den Spaltenkopf sortiert (#3878); die Zeilen tragen ihren Eintrag in Data.
  TAtlasListView.MakeSortable(FList);
  FList.OnClick := ListChanged;
  FList.OnKeyUp := ListKeyUp;
  TAtlasListView.AddColumnTo(FList, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportColKey), cKeyWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportColArea), 100);
  TAtlasListView.AddColumnTo(FList, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportColCurrent),
    cValueWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportColNew), cValueWidth);
  TAtlasListView.AddColumnTo(FList, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportColNote), cNoteWidth);

  ClientHeight := ScaleValue(cImportHeight);
end;

procedure TAtlasImportDialog.DoShow;
begin
  inherited;
  if not FFilled then
  begin
    Fill;
  end;
end;

procedure TAtlasImportDialog.Recalculate(Sender: TObject);
var
  mAreas: TArray<string>;
  mIndex: Integer;
  mMode: TAtlasImportMode;
begin
  if not Assigned(FOnPreview) then
  begin
    Exit;
  end;
  mAreas := nil;
  for mIndex := 0 to High(FAreaBoxes) do
  begin
    if FAreaBoxes[mIndex].Checked then
    begin
      mAreas := mAreas + [FAreaIds[mIndex]];
    end;
  end;
  mMode := imMerge;
  if FMode.ItemIndex = 1 then
  begin
    mMode := imReplace;
  end;
  // Keine Bereiche gewählt: leere Vorschau statt „alle“.
  if Length(mAreas) = 0 then
  begin
    FPreview.Items := nil;
    FPreview.Areas := nil;
    FPreview.Mode := mMode;
  end
  else
  begin
    FPreview := FOnPreview(mMode, mAreas);
  end;
  if HandleAllocated then
  begin
    Fill;
  end;
end;

procedure TAtlasImportDialog.ListChanged(Sender: TObject);
begin
  SyncChecks;
end;

procedure TAtlasImportDialog.ListKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  SyncChecks;
end;

procedure TAtlasImportDialog.SyncChecks;
var
  mRow: TListItem;
  mIndex, mSelected, mSelectable: Integer;
begin
  mSelected := 0;
  mSelectable := 0;
  for mRow in FList.Items do
  begin
    mIndex := NativeInt(mRow.Data);
    if (mIndex < 0) or (mIndex > High(FPreview.Items)) then
    begin
      Continue;
    end;
    // Übersprungene Einträge lassen sich nicht wählen.
    if not FPreview.Items[mIndex].Selectable then
    begin
      if mRow.Checked then
      begin
        mRow.Checked := False;
      end;
      Continue;
    end;
    Inc(mSelectable);
    FPreview.Items[mIndex].Selected := mRow.Checked;
    if mRow.Checked then
    begin
      Inc(mSelected);
    end;
  end;
  FCount.Caption := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsImportCount, [mSelected, mSelectable]);
  FApply.Enabled := mSelected > 0;
end;

function TAtlasImportDialog.ValueText(const AItem: TAtlasImportItem; const AJson: string): string;
var
  mValue: Integer;
begin
  if AJson = '' then
  begin
    Exit(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportDefault));
  end;
  Result := TAtlasJsonValues.Display(AJson);
  // Tastenkürzel wie im Menü.
  if (AItem.Entry >= 0) and (FCatalog[AItem.Entry].Format = 'shortcut') and TryStrToInt(Result, mValue) then
  begin
    Result := ShortCutToText(TShortCut(mValue));
    if Result = '' then
    begin
      Result := '–';
    end;
  end;
end;

function TAtlasImportDialog.NoteText(const AItem: TAtlasImportItem): string;
begin
  case AItem.Status of
    isSame:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportSame);
    isReset:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportReset);
    isUnknown:
      if FPreview.Newer then
      begin
        Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportUnknownNewer);
      end
      else
      begin
        Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportUnknown);
      end;
    isInvalid:
      Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsImportInvalid, [string.Join('; ',
        AItem.Issues)]);
    isSecret:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportSecret);
    isSkipped:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportSkipped);
  else
    Result := '';
  end;
  if AItem.Migrated then
  begin
    Result := Trim(Result + ' ' + TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsImportMigrated,
      [AItem.SourceKey]));
  end;
  if AItem.Covered <> '' then
  begin
    Result := Trim(Result + ' ' + TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.SettingsImportCovered,
      [AItem.Covered]));
  end;
end;

procedure TAtlasImportDialog.Fill;
var
  mIndex: Integer;
  mItem: TAtlasImportItem;
  mRow: TListItem;
  mArea: string;
begin
  FFilled := True;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mIndex := 0 to High(FPreview.Items) do
    begin
      mItem := FPreview.Items[mIndex];
      mRow := FList.Items.Add;
      mRow.Caption := mItem.Key;
      mArea := '';
      if mItem.Area <> '' then
      begin
        mArea := FCatalog.AreaCaption(mItem.Area, English);
      end;
      mRow.SubItems.Add(mArea);
      mRow.SubItems.Add(ValueText(mItem, mItem.CurrentJson));
      if mItem.Selectable then
      begin
        mRow.SubItems.Add(ValueText(mItem, mItem.NewJson));
      end
      else
      begin
        mRow.SubItems.Add(TAtlasJsonValues.Display(mItem.NewJson));
      end;
      mRow.SubItems.Add(NoteText(mItem));
      mRow.Data := Pointer(NativeInt(mIndex));
      mRow.Checked := mItem.Selected and mItem.Selectable;
    end;
  finally
    FList.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(FList);
  SyncChecks;
end;

function TAtlasImportDialog.Result_: TAtlasImportPreview;
begin
  if FFilled then
  begin
    SyncChecks;
  end;
  Result := FPreview;
end;

class function TAtlasImportDialog.Execute(ACatalog: TAtlasSettingsCatalog; const AFileName: string;
  var APreview: TAtlasImportPreview; const AOnPreview: TAtlasImportPreviewFunc; const APrepare: TProc<TForm>): Boolean;
var
  mDialog: TAtlasImportDialog;
begin
  mDialog := TAtlasImportDialog.CreateDialog(nil, ACatalog, AFileName, APreview, AOnPreview);
  try
    if Assigned(APrepare) then
    begin
      APrepare(mDialog);
    end;
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      APreview := mDialog.Result_;
    end;
  finally
    mDialog.Free;
  end;
end;

{ TAtlasProfileDialog }

constructor TAtlasProfileDialog.CreateDialog(AOwner: TComponent; const ANames, ADescriptions: TArray<string>);
var
  mButtons: TFlowPanel;
begin
  inherited CreateDialog(AOwner, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsProfileTitle), cProfileWidth);
  FDescriptions := ADescriptions;
  mButtons := NewButtons(Self);
  FLoad := NewButton(Self, mButtons, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsImportButton));
  FLoad.ModalResult := mrOk;
  FLoad.Default := True;
  FCancel := NewButton(Self, mButtons, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsDialogCancel));
  FCancel.ModalResult := mrCancel;
  FCancel.Cancel := True;
  FDescription := TAtlasWrapLabel.Create(Self);
  FDescription.Parent := Self;
  FDescription.Align := alBottom;
  FDescription.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FDescription, cGap, cGap, cGap, 0);
  FDescription.ShowAccelChar := False;
  FDescription.AutoSize := False;
  FDescription.Height := ScaleValue(cProfileDescriptionHeight);
  FList := TAtlasListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FList, cGap, cGap, cGap, 0);
  FList.OnClick := ListClick;
  FList.OnDblClick := ListDblClick;
  ClientHeight := ScaleValue(cProfileHeight);
  // Einträge erst mit Fenster (DoShow); die Namen bis dahin merken.
  FNames := ANames;
end;

procedure TAtlasProfileDialog.DoShow;
var
  mName: string;
begin
  inherited;
  if FList.Items.Count = 0 then
  begin
    for mName in FNames do
    begin
      FList.Items.Add(mName);
    end;
    if FList.Items.Count > 0 then
    begin
      FList.ItemIndex := 0;
    end;
    ListClick(nil);
  end;
end;

procedure TAtlasProfileDialog.ListClick(Sender: TObject);
begin
  FDescription.Caption := '';
  if (FList.ItemIndex >= 0) and (FList.ItemIndex <= High(FDescriptions)) then
  begin
    FDescription.Caption := FDescriptions[FList.ItemIndex];
  end;
  FLoad.Enabled := FList.ItemIndex >= 0;
end;

procedure TAtlasProfileDialog.ListDblClick(Sender: TObject);
begin
  if FList.ItemIndex >= 0 then
  begin
    ModalResult := mrOk;
  end;
end;

class function TAtlasProfileDialog.Choose(const ANames, ADescriptions: TArray<string>; out AIndex: Integer;
  const APrepare: TProc<TForm>): Boolean;
var
  mDialog: TAtlasProfileDialog;
begin
  AIndex := -1;
  mDialog := TAtlasProfileDialog.CreateDialog(nil, ANames, ADescriptions);
  try
    if Assigned(APrepare) then
    begin
      APrepare(mDialog);
    end;
    Result := (mDialog.ShowModal = mrOk) and (mDialog.List.ItemIndex >= 0);
    if Result then
    begin
      AIndex := mDialog.List.ItemIndex;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
