/// <summary>Benannte Layouts der Willkommensseite im Optionsdialog: Auswahl, Neu, Umbenennen und Löschen.</summary>
/// <remarks>
/// Benannte Layouts der Willkommensseite im Optionsdialog (#767, Modul
/// Willkommensseite, #1456). Zeile mit Auswahl des aktiven
/// Layouts und den Knöpfen „Neu …“, „Umbenennen …“ und „Löschen“; die Spalten
/// stehen als gebundene Zahl darüber. Beim Wechsel behält das bisherige Layout
/// Spalten und Sichtbarkeit der Bereiche, das neue setzt die Schalter der
/// Bereiche (Switches) und die Spalten. Sichtbar heißt bei „Neu in Atlas“: nicht
/// „aus“. Eigene Kacheln (#3807) schalten mit; ihren Stand kennt die Liste der
/// eigenen Kacheln, gefragt und gesetzt über TileHooks.
/// Gespeichert werden Layouts, aktives Layout und Spalten in Save.</remarks>
unit Atlas.IDE.Welcome.Shell.SettingsSection.Layouts;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Layouts;

type
  /// <summary>Namen erfragen (Neu, Umbenennen); False bei Abbruch.</summary>
  TAtlasWelcomeAskName = reference to function(const APrompt: string; var AName: string): Boolean;
  /// <summary>Meldung (AQuestion False) oder Rückfrage mit Ja/Nein; True = Ja bzw. gelesen.</summary>
  TAtlasWelcomeConfirm = reference to function(const AText: string; AQuestion: Boolean): Boolean;

  /// <summary>Schalter eines Bereichs der Seite unter dem Namen seiner Einstellung (z. B. WelcomePageContinue).
  /// </summary>
  TAtlasWelcomeSwitch = record
    Setting: string;
    Check: TCheckBox;
  end;

  /// <summary>Haken zur Liste der eigenen Kacheln; AId ist die Kennung einer Kachel auf der Seite.</summary>
  TAtlasWelcomeOwnTileHooks = record
    /// <summary>Ist die Kachel AId laut Liste eingeblendet?</summary>
    IsOn: TFunc<string, Boolean>;
    /// <summary>Blendet die Kachel AId in der Liste ein oder aus.</summary>
    Switch: TProc<string, Boolean>;
  end;

  TAtlasWelcomeSettingsLayouts = class
  public const
    cLayoutsKey = 'welcomePage.layouts';
    cActiveKey = 'welcomePage.activeLayout';
    cColumnsKey = 'welcomePage.columns';
  private
    FLayouts: TAtlasWelcomeLayouts;
    FHost: IAtlasSettingsSectionHost;
    FChoice: TAtlasChoiceBox;
    FNew: TButton;
    FRename: TButton;
    FDelete: TButton;
    FColumns: TCustomEdit;
    FWhatsNew: TAtlasChoiceBox;
    FSwitches: TArray<TAtlasWelcomeSwitch>;
    FOnAskName: TAtlasWelcomeAskName;
    FOnConfirm: TAtlasWelcomeConfirm;
    FTileHooks: TAtlasWelcomeOwnTileHooks;
    /// <summary>Knopf in AParent rechts neben AAfter, mit dem Abstand cButtonGap (logische Pixel).</summary>
    function AddButton(AParent: TWinControl; AOwner: TComponent; AAfter: TControl; const ACaption: string;
      AClick: TNotifyEvent): TButton;
    /// <summary>Schalter des Bereichs AId im Abschnitt; nil ohne.</summary>
    function SwitchOf(const AId: string): TCheckBox;
    /// <summary>Ist der Bereich AId laut Abschnitt sichtbar? False, wenn der Abschnitt ihn nicht kennt.</summary>
    function SectionShown(const AId: string; out AShown: Boolean): Boolean;
    /// <summary>Setzt die Sichtbarkeit des Bereichs AId im Abschnitt.</summary>
    procedure ShowSection(const AId: string; AShown: Boolean);
    /// <summary>ALayout mit der Sichtbarkeit seiner Bereiche und eigenen Kacheln laut Abschnitt.</summary>
    function WithShown(const ALayout: TAtlasWelcomeLayout): TAtlasWelcomeLayout;
    /// <summary>Übernimmt Spalten und Sichtbarkeit aus dem Abschnitt in das aktive Layout.</summary>
    procedure Keep;
    /// <summary>Zeigt die Layouts in der Auswahl; AVisibility: auch die Sichtbarkeit der Bereiche setzen.</summary>
    procedure ShowLayouts(AVisibility: Boolean);
    /// <summary>Fragt einen Layoutnamen ab; OnAskName ersetzt den Dialog.</summary>
    function AskName(var AName: string): Boolean;
    /// <summary>Zeigt AText als Frage (AQuestion) oder Hinweis; OnConfirm ersetzt den Dialog.</summary>
    function Confirm(const AText: string; AQuestion: Boolean): Boolean;
    /// <summary>Anderes Layout gewählt.</summary>
    procedure ChoiceChange(Sender: TObject);
    /// <summary>„Neu“: Namen erfragen und eine Kopie des aktiven Layouts anlegen.</summary>
    procedure NewClick(Sender: TObject);
    /// <summary>„Umbenennen“: neuen Namen erfragen und das aktive Layout umbenennen.</summary>
    procedure RenameClick(Sender: TObject);
    /// <summary>„Löschen“: nach Rückfrage das aktive Layout löschen, nicht das letzte.</summary>
    procedure DeleteClick(Sender: TObject);
  public
    /// <summary>Startet mit den vorgegebenen Layouts.</summary>
    constructor Create;
    /// <summary>Zeile der Auswahl über AHost; AOwner besitzt Auswahl und Knöpfe, AColumns ist die gebundene Zahl.
    /// ALeft ist die Lage der Auswahl in Gerätepixeln (bündig mit einem vorhandenen Feld).</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost; AOwner: TComponent; AColumns: TCustomEdit;
      ALeft: Integer);
    /// <summary>Bereichsschalter, deren Häkchen zum aktiven Layout gehören; AWhatsNew die Auswahl „Neu in Atlas“.
    /// </summary>
    procedure Track(const ASwitches: TArray<TAtlasWelcomeSwitch>; AWhatsNew: TAtlasChoiceBox);
    /// <summary>Liest Layouts und aktives Layout aus AValues.</summary>
    procedure Load(const AValues: IAtlasSettingsValues);
    /// <summary>Schreibt Layouts, aktives Layout und Spalten nach AValues.</summary>
    procedure Save(const AValues: IAtlasSettingsValues);
    /// <summary>Layout AIndex aktiv machen; das bisherige behält Spalten und Sichtbarkeit.</summary>
    procedure Select(AIndex: Integer);
    /// <summary>Löst die Verweise auf Auswahl und Knöpfe; freigeben tut sie der Abschnitt.</summary>
    procedure Close;
    /// <summary>Layouts im Abschnitt.</summary>
    property Layouts: TAtlasWelcomeLayouts read FLayouts;
    /// <summary>Auswahl des aktiven Layouts.</summary>
    property Choice: TAtlasChoiceBox read FChoice;
    /// <summary>Knopf „Neu“.</summary>
    property NewButton: TButton read FNew;
    /// <summary>Knopf „Umbenennen“.</summary>
    property RenameButton: TButton read FRename;
    /// <summary>Knopf „Löschen“.</summary>
    property DeleteButton: TButton read FDelete;
    /// <summary>Statt InputQuery (Tests).</summary>
    [TestSeam]
    property OnAskName: TAtlasWelcomeAskName read FOnAskName write FOnAskName;
    /// <summary>Statt MessageDlg (Tests).</summary>
    [TestSeam]
    property OnConfirm: TAtlasWelcomeConfirm read FOnConfirm write FOnConfirm;
    /// <summary>Haken zu den eigenen Kacheln; ohne sie behalten deren Plätze ihre Sichtbarkeit.</summary>
    property TileHooks: TAtlasWelcomeOwnTileHooks read FTileHooks write FTileHooks;
  end;

implementation

uses
  System.Math,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract.News,
  Atlas.IDE.Welcome.Shell.LayoutSettings,
  Atlas.IDE.Welcome.Shell.PageAccess;

const
  cRowHeight = 28;
  cButtonWidth = 96;
  cButtonGap = 6;
  cChoiceWidth = 180;
  cLabelTop = 5;

{ TAtlasWelcomeSettingsLayouts }

constructor TAtlasWelcomeSettingsLayouts.Create;
begin
  inherited Create;
  FLayouts := TAtlasWelcomeLayouts.Defaults;
end;

function TAtlasWelcomeSettingsLayouts.AddButton(AParent: TWinControl; AOwner: TComponent; AAfter: TControl;
  const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := AAfter.Left + AAfter.Width + Result.ScaleValue(cButtonGap);
  Result.Top := 0;
  Result.Width := Result.ScaleValue(cButtonWidth);
  Result.OnClick := AClick;
end;

function TAtlasWelcomeSettingsLayouts.SwitchOf(const AId: string): TCheckBox;
var
  mSetting: string;
  mSwitch: TAtlasWelcomeSwitch;
begin
  Result := nil;
  mSetting := TAtlasWelcomeCustomizing.SettingOf(AId);
  for mSwitch in FSwitches do
  begin
    if (mSetting <> '') and SameText(mSwitch.Setting, mSetting) then
    begin
      Result := mSwitch.Check;
      Break;
    end;
  end;
end;

function TAtlasWelcomeSettingsLayouts.SectionShown(const AId: string; out AShown: Boolean): Boolean;
var
  mCheck: TCheckBox;
begin
  AShown := False;
  if TAtlasOwnTiles.IsTileId(AId) then
  begin
    Result := Assigned(FTileHooks.IsOn) and Assigned(FTileHooks.Switch);
    AShown := Result and FTileHooks.IsOn(AId);
  end
  else if SameText(AId, TAtlasWelcomeIds.cNews) then
  begin
    Result := FWhatsNew <> nil;
    AShown := Result and (FWhatsNew.Choice > 0);
  end
  else
  begin
    mCheck := SwitchOf(AId);
    Result := mCheck <> nil;
    AShown := Result and mCheck.Checked;
  end;
end;

procedure TAtlasWelcomeSettingsLayouts.ShowSection(const AId: string; AShown: Boolean);
var
  mShown: Boolean;
  mCheck: TCheckBox;
begin
  if not SectionShown(AId, mShown) or (mShown = AShown) then
  begin
    Exit;
  end;
  if TAtlasOwnTiles.IsTileId(AId) then
  begin
    FTileHooks.Switch(AId, AShown);
  end
  else if SameText(AId, TAtlasWelcomeIds.cNews) then
  begin
    // Sichtbar = „nach einem Update“, unsichtbar = „aus“ (Reihenfolge wie TAtlasWhatsNewMode).
    if AShown then
    begin
      FWhatsNew.Choice := Ord(TAtlasWhatsNewMode.AfterUpdate);
    end
    else
    begin
      FWhatsNew.Choice := Ord(TAtlasWhatsNewMode.Off);
    end;
  end
  else
  begin
    mCheck := SwitchOf(AId);
    mCheck.Checked := AShown;
  end;
end;

function TAtlasWelcomeSettingsLayouts.WithShown(const ALayout: TAtlasWelcomeLayout): TAtlasWelcomeLayout;
var
  mSlot: TAtlasWelcomeSlot;
  mShown: Boolean;
begin
  Result := ALayout;
  for mSlot in ALayout.Slots do
  begin
    if SectionShown(mSlot.Id, mShown) then
    begin
      Result := TAtlasPageRules.Layouts.WithVisible(Result, mSlot.Id, mShown);
    end;
  end;
end;

procedure TAtlasWelcomeSettingsLayouts.Keep;
var
  mLayout: TAtlasWelcomeLayout;
begin
  mLayout := FLayouts.Current;
  if FColumns <> nil then
  begin
    mLayout := TAtlasPageRules.Board.WithColumns(mLayout, EnsureRange(StrToIntDef(Trim(FColumns.Text), mLayout.Columns),
      TAtlasWelcomeLayout.cMinColumns, TAtlasWelcomeLayout.cMaxColumns));
  end;
  FLayouts := FLayouts.WithCurrent(WithShown(mLayout));
end;

procedure TAtlasWelcomeSettingsLayouts.ShowLayouts(AVisibility: Boolean);
var
  mLayout: TAtlasWelcomeLayout;
  mSlot: TAtlasWelcomeSlot;
begin
  mLayout := FLayouts.Current;
  if FChoice <> nil then
  begin
    FChoice.OnChange := nil;
    try
      FChoice.SetChoices(FLayouts.Names);
      FChoice.Choice := FLayouts.Active;
    finally
      FChoice.OnChange := ChoiceChange;
    end;
  end;
  if FColumns <> nil then
  begin
    FColumns.Text := IntToStr(mLayout.Columns);
  end;
  if (FHost <> nil) and (FDelete <> nil) then
  begin
    FHost.Allow(FDelete, Length(FLayouts.Items) > 1);
  end;
  if AVisibility then
  begin
    for mSlot in mLayout.Slots do
    begin
      ShowSection(mSlot.Id, mSlot.Visible);
    end;
  end;
end;

function TAtlasWelcomeSettingsLayouts.AskName(var AName: string): Boolean;
begin
  if Assigned(FOnAskName) then
  begin
    Result := FOnAskName(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeLayoutName), AName);
  end
  else
  begin
    Result := InputQuery(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeCustomize),
      TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeArrangeLayoutName), AName);
  end;
end;

function TAtlasWelcomeSettingsLayouts.Confirm(const AText: string; AQuestion: Boolean): Boolean;
begin
  if Assigned(FOnConfirm) then
  begin
    Result := FOnConfirm(AText, AQuestion);
  end
  else if AQuestion then
  begin
    Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
  end
  else
  begin
    MessageDlg(AText, mtInformation, [mbOK], 0);
    Result := True;
  end;
end;

procedure TAtlasWelcomeSettingsLayouts.ChoiceChange(Sender: TObject);
begin
  Select(FChoice.Choice);
end;

procedure TAtlasWelcomeSettingsLayouts.NewClick(Sender: TObject);
var
  mName: string;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mName := '';
  if not AskName(mName) or (Trim(mName) = '') then
  begin
    Exit;
  end;
  Keep;
  if not FLayouts.Added(Trim(mName), mLayouts) then
  begin
    Confirm(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeLayoutTaken, [Trim(mName)]), False);
    Exit;
  end;
  // Die Kopie übernimmt die Sichtbarkeit; die Häkchen bleiben.
  FLayouts := mLayouts;
  ShowLayouts(False);
end;

procedure TAtlasWelcomeSettingsLayouts.RenameClick(Sender: TObject);
var
  mName: string;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mName := FLayouts.ActiveName;
  if not AskName(mName) or (Trim(mName) = '') or (Trim(mName) = FLayouts.ActiveName) then
  begin
    Exit;
  end;
  if not FLayouts.Renamed(Trim(mName), mLayouts) then
  begin
    Confirm(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeLayoutTaken, [Trim(mName)]), False);
    Exit;
  end;
  FLayouts := mLayouts;
  ShowLayouts(False);
end;

procedure TAtlasWelcomeSettingsLayouts.DeleteClick(Sender: TObject);
var
  mLayouts: TAtlasWelcomeLayouts;
begin
  if (Length(FLayouts.Items) < 2) or
    not Confirm(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeArrangeDeleteConfirm, [FLayouts.ActiveName]),
    True) then
  begin
    Exit;
  end;
  if FLayouts.Deleted(mLayouts) then
  begin
    FLayouts := mLayouts;
    ShowLayouts(True);
  end;
end;

procedure TAtlasWelcomeSettingsLayouts.Build(const AHost: IAtlasSettingsSectionHost; AOwner: TComponent;
  AColumns: TCustomEdit; ALeft: Integer);
var
  mRow: TWinControl;
  mCaption: TLabel;
begin
  FHost := AHost;
  FColumns := AColumns;
  mRow := AHost.AddRow(cRowHeight, TArray<string>.Create(cActiveKey, cLayoutsKey)) as TWinControl;
  mCaption := TLabel.Create(AOwner);
  mCaption.Parent := mRow;
  mCaption.Caption := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeActiveLayout);
  mCaption.Left := 0;
  mCaption.Top := mCaption.ScaleValue(cLabelTop);
  // Ohne Fenster füllbar (TAtlasChoiceBox): Die IDE lädt die Seite, bevor sie ein übergeordnetes Fenster hat.
  FChoice := TAtlasChoiceBox.Create(AOwner);
  FChoice.Parent := mRow;
  FChoice.Left := ALeft;
  FChoice.Top := 1;
  FChoice.Width := FChoice.ScaleValue(cChoiceWidth);
  FChoice.OnChange := ChoiceChange;
  FNew := AddButton(mRow, AOwner, FChoice,
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeLayoutNew),
    NewClick);
  FRename := AddButton(mRow, AOwner, FNew,
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeLayoutRename), RenameClick);
  FDelete := AddButton(mRow, AOwner, FRename,
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeLayoutDelete), DeleteClick);
end;

procedure TAtlasWelcomeSettingsLayouts.Track(const ASwitches: TArray<TAtlasWelcomeSwitch>;
  AWhatsNew: TAtlasChoiceBox);
begin
  FSwitches := ASwitches;
  FWhatsNew := AWhatsNew;
end;

procedure TAtlasWelcomeSettingsLayouts.Load(const AValues: IAtlasSettingsValues);
var
  mLayout: TAtlasWelcomeLayout;
begin
  // Wie TAtlasWelcomeCustomizing.Load: Spalten und Sichtbarkeit des aktiven Layouts aus den Einstellungen, die
  // die Seite in die gebundenen Felder und der Abschnitt in die Liste der eigenen Kacheln schon geladen hat.
  FLayouts := TAtlasPageRules.Layouts.FromJson(AValues.ReadString(cLayoutsKey), AValues.ReadString(cActiveKey));
  mLayout := TAtlasPageRules.Board.WithColumns(WithShown(FLayouts.Current), AValues.ReadInteger(cColumnsKey));
  FLayouts := FLayouts.WithCurrent(mLayout);
  ShowLayouts(False);
end;

procedure TAtlasWelcomeSettingsLayouts.Save(const AValues: IAtlasSettingsValues);
begin
  Keep;
  AValues.WriteString(cLayoutsKey, TAtlasPageRules.Layouts.ToJson(FLayouts));
  AValues.WriteString(cActiveKey, FLayouts.ActiveName);
  AValues.WriteInteger(cColumnsKey, FLayouts.Current.Columns);
end;

procedure TAtlasWelcomeSettingsLayouts.Select(AIndex: Integer);
var
  mLayouts: TAtlasWelcomeLayouts;
begin
  if (AIndex < 0) or (AIndex > High(FLayouts.Items)) or (AIndex = FLayouts.Active) then
  begin
    Exit;
  end;
  Keep;
  if FLayouts.Activated(FLayouts.Items[AIndex].Name, mLayouts) then
  begin
    FLayouts := mLayouts;
  end;
  ShowLayouts(True);
end;

procedure TAtlasWelcomeSettingsLayouts.Close;
begin
  // Auswahl und Knöpfe gibt der Besitzer frei (der Abschnitt); hier nur die Verweise lösen.
  FHost := nil;
  FChoice := nil;
  FNew := nil;
  FRename := nil;
  FDelete := nil;
  FColumns := nil;
  FWhatsNew := nil;
  FSwitches := nil;
  FOnAskName := nil;
  FOnConfirm := nil;
  FTileHooks := Default(TAtlasWelcomeOwnTileHooks);
end;

end.
