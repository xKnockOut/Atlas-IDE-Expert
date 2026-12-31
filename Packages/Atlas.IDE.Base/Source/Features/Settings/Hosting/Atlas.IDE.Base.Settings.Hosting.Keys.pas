/// <summary>Seite „Tastenkonflikte“ unter Tools › Optionen: je Taste von Atlas Funktion, Taste, Vorrang und
/// Stand.</summary>
/// <remarks>
/// Seite „Tastenkonflikte“ unter Tools › Optionen › Drittanbieter › Atlas (#494). Je Taste von Atlas (Befehlspalette,
/// Syntaxprüfung, Vervollständigung, Parameter-Hint, Schnellschalter #604, Diagnosemodus) eine Zeile: Funktion, Taste
/// als Text wie im Menü, die Wahl „Atlas verwenden“, „anderer Belegung überlassen“ oder „andere Taste für Atlas“ und
/// darunter, wer die Taste sonst belegt. Wer eine Taste belegt, fragt die IDE-Schicht über OwnerOf ab; die Seite selbst
/// kennt die Open Tools API nicht. Darunter die erkannten Erweiterungen mit eigener Vervollständigung. Ganz unten die
/// Schalter der Tastenkürzel-Übersicht (#520): Menüeintrag und Befehl, die Prüfung beim Start und die Tasten für
/// Befehle der IDE (#3759). Reine VCL, im Code aufgebaut wie Atlas.IDE.Base.Settings.Hosting.Page.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.Keys;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Commands.KeyConflicts,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Options.ChoiceBox;

type
  /// <summary>Wer belegt die Taste außer Atlas? '' wenn frei.</summary>
  TAtlasKeyOwnerFunc = reference to function(AShortCut: Word): string;

  TAtlasKeysPage = class(TFrame)
  private type
    TRow = record
      Key: TEdit;
      Choice: TAtlasChoiceBox;
      Status: TLabel;
    end;
  private
    FEntries: TArray<TAtlasKeyEntry>;
    FRows: TArray<TRow>;
    FForeign: TLabel;
    FOverview: TCheckBox;
    FStartupCheck: TCheckBox;
    FAssignIdeCommands: TCheckBox;
    FIntro: TLabel;
    FOwnerOf: TAtlasKeyOwnerFunc;
    FNextTop: Integer;
    FUpdating: Boolean;
    /// <summary>Zeile der Höhe AHeight in logischen Pixeln (96 dpi).</summary>
    function AddPanel(AHeight: Integer): TPanel;
    /// <summary>Beschriftung in AParent an ALeft, ATop (logische Pixel, 96 dpi).</summary>
    function AddLabel(AParent: TWinControl; const ACaption: string; ALeft, ATop: Integer): TLabel;
    /// <summary>Neues Kästchen ACaption oben auf der Seite.</summary>
    function AddCheck(const ACaption: string): TCheckBox;
    /// <summary>Legt die Zeile AIndex mit Beschriftung, Tastenfeld, Auswahl und Statuszeile an.</summary>
    procedure AddRow(AIndex: Integer);
    /// <summary>Taste geändert: übernimmt sie in den Eintrag der Zeile.</summary>
    procedure KeyChange(Sender: TObject);
    /// <summary>Vorrang geändert: übernimmt ihn in den Eintrag der Zeile.</summary>
    procedure ChoiceChange(Sender: TObject);
    /// <summary>Schreibt die Statuszeile der Zeile AIndex: ungültige Taste oder fremde Belegung.</summary>
    procedure UpdateRow(AIndex: Integer);
    /// <summary>Schreibzugriff auf OwnerOf; frischt alle Zeilen auf.</summary>
    procedure SetOwnerOf(const AValue: TAtlasKeyOwnerFunc);
    /// <summary>Beschriftung der Funktion AFunc.</summary>
    class function FunctionCaption(AFunc: TAtlasKeyFunction): string; static;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Lädt die Tasten aus ASettings.</summary>
    procedure LoadFrom(const ASettings: TAtlasPluginSettings);
    /// <summary>Schreibt die Tasten und Schalter nach ASettings.</summary>
    procedure SaveTo(var ASettings: TAtlasPluginSettings);
    /// <summary>Text der Statuszeile für AEntry bei fremder Belegung AOwner.</summary>
    class function StatusText(const AEntry: TAtlasKeyEntry; const AOwner: string): string; static;
    /// <summary>Erkannte Erweiterungen mit eigener Vervollständigung (#494).</summary>
    procedure ShowForeignCompletions(const ANames: TArray<string>);
    /// <summary>Sagt, wem eine Taste außerhalb von Atlas gehört.</summary>
    property OwnerOf: TAtlasKeyOwnerFunc read FOwnerOf write SetOwnerOf;
    /// <summary>Tastenfeld der Zeile AIndex (für Tests).</summary>
    [TestSeam]
    function KeyEdit(AIndex: Integer): TEdit;
    /// <summary>Auswahl des Vorrangs in Zeile AIndex (für Tests).</summary>
    [TestSeam]
    function ChoiceBox(AIndex: Integer): TAtlasChoiceBox;
    /// <summary>Statuszeile der Zeile AIndex (für Tests).</summary>
    [TestSeam]
    function StatusLabel(AIndex: Integer): TLabel;
    /// <summary>Hinweis auf erkannte Erweiterungen mit eigener Vervollständigung (für Tests).</summary>
    [TestSeam]
    function ForeignLabel: TLabel;
    /// <summary>Schalter der Tastenkürzel-Übersicht (#520, für Tests).</summary>
    [TestSeam]
    property OverviewBox: TCheckBox read FOverview;
    /// <summary>Schalter der Prüfung beim Start (für Tests).</summary>
    [TestSeam]
    property StartupCheckBox: TCheckBox read FStartupCheck;
    /// <summary>Schalter „Tasten für Befehle der IDE zuweisen“ (#3759, für Tests).</summary>
    [TestSeam]
    property AssignIdeCommandsBox: TCheckBox read FAssignIdeCommands;
  end;

implementation

uses
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.Plugin.Commands.KeyCaptions,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets,
  Atlas.Vcl.Theme.Service;

{$R *.dfm}

const
  cKeyLeft = 150;
  cChoiceLeft = 290;
  /// <summary>Anfangsgröße der Seite (logische Pixel); die IDE passt sie an ihren Bereich an.</summary>
  cPageSize = 480;
  /// <summary>Kopfzeile der Tabelle: Höhe und Oberkante der Spaltentitel.</summary>
  cHeaderHeight = 20;
  cHeaderTop = 2;
  /// <summary>Zeile je Funktion: Höhe für zwei Zeilen (Feld und Status darunter), Oberkante der Beschriftung, der
  /// Statuszeile und Breiten der Felder.</summary>
  cRowHeight = 46;
  cRowCaptionTop = 5;
  cRowStatusTop = 27;
  cKeyWidth = 130;
  cChoiceWidth = 180;

{ TAtlasKeysPage }

constructor TAtlasKeysPage.Create(AOwner: TComponent);
var
  mTitle: TLabel;
  mPanel: TPanel;
  mIndex: Integer;
begin
  inherited Create(AOwner);
  Name := 'AtlasKeysPage';
  Width := ScaleValue(cPageSize);
  Height := ScaleValue(cPageSize);
  FNextTop := 0;
  mTitle := TLabel.Create(Self);
  mTitle.Parent := Self;
  mTitle.Align := alTop;
  mTitle.AlignWithMargins := True;
  mTitle.Caption := TAtlasStrings.Text(TAtlasTextId.KeysTitle);
  mTitle.Font.Style := [fsBold];
  mTitle.Top := FNextTop;
  Inc(FNextTop, 100);
  FIntro := TAtlasWrapLabel.Create(Self);
  FIntro.Parent := Self;
  FIntro.Align := alTop;
  FIntro.AlignWithMargins := True;
  FIntro.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysIntro);
  FIntro.Top := FNextTop;
  Inc(FNextTop, 100);
  mPanel := AddPanel(cHeaderHeight);
  AddLabel(mPanel, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysHeaderFunction), 0,
    cHeaderTop).Font.Style := [fsBold];
  AddLabel(mPanel, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysHeaderKey), cKeyLeft,
    cHeaderTop).Font.Style := [fsBold];
  AddLabel(mPanel, TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysHeaderChoice), cChoiceLeft,
    cHeaderTop).Font.Style := [fsBold];
  FEntries := TAtlasKeyEntry.FromSettings(TAtlasPluginSettings.Defaults);
  SetLength(FRows, Length(FEntries));
  for mIndex := 0 to High(FEntries) do
  begin
    AddRow(mIndex);
  end;
  FForeign := TAtlasWrapLabel.Create(Self);
  FForeign.Parent := Self;
  FForeign.Align := alTop;
  FForeign.AlignWithMargins := True;
  FForeign.Top := FNextTop;
  Inc(FNextTop, 100);
  ShowForeignCompletions(nil);
  // Tastenkürzel-Übersicht (#520).
  FOverview := AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsKeyOverview));
  FStartupCheck := AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsKeyStartupCheck));
  FAssignIdeCommands := AddCheck(TAtlasSettingsStrings.Text(TAtlasSettingsTextId.SettingsAssignIdeCommands));
end;

procedure TAtlasKeysPage.SetOwnerOf(const AValue: TAtlasKeyOwnerFunc);
var
  mIndex: Integer;
begin
  FOwnerOf := AValue;
  for mIndex := 0 to High(FRows) do
  begin
    UpdateRow(mIndex);
  end;
end;

procedure TAtlasKeysPage.Resize;
begin
  inherited;
  // Umbrechende Beschriftungen berechnen ihre Höhe nur beim Setzen des Texts;
  // beim Erzeugen ist die Seite noch schmal, die Höhe zu groß (Lücke über der Tabelle).
  if FIntro <> nil then
  begin
    FIntro.AutoSize := False;
    FIntro.AutoSize := True;
  end;
  if FForeign <> nil then
  begin
    FForeign.AutoSize := False;
    FForeign.AutoSize := True;
  end;
end;

function TAtlasKeysPage.AddPanel(AHeight: Integer): TPanel;
begin
  Result := TAtlasSettingsPageSheets.NewTopPanel(Self, AHeight, FNextTop);
end;

function TAtlasKeysPage.AddLabel(AParent: TWinControl; const ACaption: string; ALeft, ATop: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := Result.ScaleValue(ALeft);
  Result.Top := Result.ScaleValue(ATop);
end;

function TAtlasKeysPage.AddCheck(const ACaption: string): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := Self;
  Result.Align := alTop;
  Result.AlignWithMargins := True;
  Result.Caption := ACaption;
  // alTop stapelt nach Top: jedes neue Element unter das vorige.
  Result.Top := FNextTop;
  Inc(FNextTop, 100);
end;

procedure TAtlasKeysPage.AddRow(AIndex: Integer);
var
  mPanel: TPanel;
begin
  mPanel := AddPanel(cRowHeight);
  AddLabel(mPanel, FunctionCaption(FEntries[AIndex].Func), 0, cRowCaptionTop);
  FRows[AIndex].Key := TEdit.Create(Self);
  FRows[AIndex].Key.Parent := mPanel;
  FRows[AIndex].Key.Left := FRows[AIndex].Key.ScaleValue(cKeyLeft);
  FRows[AIndex].Key.Top := 1;
  FRows[AIndex].Key.Width := FRows[AIndex].Key.ScaleValue(cKeyWidth);
  FRows[AIndex].Key.Tag := AIndex;
  // Leer bei Vervollständigung und Parameter-Hint: die Taste der IDE.
  if FEntries[AIndex].IdeKey <> 0 then
  begin
    FRows[AIndex].Key.TextHint := ShortCutToText(TShortCut(FEntries[AIndex].IdeKey));
  end;
  FRows[AIndex].Key.OnChange := KeyChange;
  FRows[AIndex].Choice := TAtlasChoiceBox.Create(Self);
  FRows[AIndex].Choice.Parent := mPanel;
  FRows[AIndex].Choice.Left := FRows[AIndex].Choice.ScaleValue(cChoiceLeft);
  FRows[AIndex].Choice.Top := 1;
  FRows[AIndex].Choice.Width := FRows[AIndex].Choice.ScaleValue(cChoiceWidth);
  FRows[AIndex].Choice.Anchors := [akLeft, akTop, akRight];
  FRows[AIndex].Choice.Tag := AIndex;
  // Reihenfolge wie TAtlasKeyChoice.
  FRows[AIndex].Choice.SetChoices([TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysChoiceAtlas),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysChoiceOther),
    TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysChoiceNewKey)]);
  FRows[AIndex].Choice.OnChange := ChoiceChange;
  FRows[AIndex].Status := AddLabel(mPanel, '', cKeyLeft, cRowStatusTop);
  TAtlasUiTheme.UseFontColor(FRows[AIndex].Status, clGrayText);
end;

procedure TAtlasKeysPage.KeyChange(Sender: TObject);
var
  mIndex: Integer;
begin
  if FUpdating then
  begin
    Exit;
  end;
  mIndex := TEdit(Sender).Tag;
  FEntries[mIndex].Key := Word(TextToShortCut(Trim(TEdit(Sender).Text)));
  UpdateRow(mIndex);
end;

procedure TAtlasKeysPage.ChoiceChange(Sender: TObject);
var
  mIndex: Integer;
  mChoice: TAtlasKeyChoice;
  mKey: TEdit;
begin
  if FUpdating or (TAtlasChoiceBox(Sender).Choice < 0) then
  begin
    Exit;
  end;
  mIndex := TAtlasChoiceBox(Sender).Tag;
  mChoice := TAtlasKeyChoice(TAtlasChoiceBox(Sender).Choice);
  FEntries[mIndex].Choose(mChoice);
  mKey := FRows[mIndex].Key;
  FUpdating := True;
  try
    // „Atlas verwenden“ ohne eigene Taste übernimmt die Taste der IDE.
    if (FEntries[mIndex].Key <> 0) and (Trim(mKey.Text) = '') then
    begin
      mKey.Text := ShortCutToText(TShortCut(FEntries[mIndex].Key));
    end;
  finally
    FUpdating := False;
  end;
  UpdateRow(mIndex);
  if (mChoice = TAtlasKeyChoice.OtherKey) and mKey.CanFocus then
  begin
    mKey.SetFocus;
    mKey.SelectAll;
  end;
end;

procedure TAtlasKeysPage.UpdateRow(AIndex: Integer);
var
  mOwner, mText: string;
  mStatus: TAtlasKeyStatus;
begin
  mText := Trim(FRows[AIndex].Key.Text);
  if (mText <> '') and (TextToShortCut(mText) = 0) then
  begin
    FRows[AIndex].Status.Caption := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.KeysInvalid, [mText]);
    Exit;
  end;
  mOwner := '';
  if Assigned(FOwnerOf) and (FEntries[AIndex].Key <> 0) then
  begin
    mOwner := FOwnerOf(FEntries[AIndex].Key);
  end;
  mStatus := FEntries[AIndex].Status(mOwner);
  FRows[AIndex].Status.Caption := StatusText(FEntries[AIndex], mOwner);
  FUpdating := True;
  try
    FRows[AIndex].Choice.Choice := Ord(FEntries[AIndex].Choice);
    // Zu entscheiden gibt es nur bei einer Belegung (bzw. bei der Taste der IDE).
    FRows[AIndex].Choice.Enabled := (mStatus <> TAtlasKeyStatus.Free) and (mStatus <> TAtlasKeyStatus.NoKey);
  finally
    FUpdating := False;
  end;
end;

class function TAtlasKeysPage.FunctionCaption(AFunc: TAtlasKeyFunction): string;
begin
  case AFunc of
    TAtlasKeyFunction.Palette:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsPaletteKey);
    TAtlasKeyFunction.Check:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsCheckKey);
    TAtlasKeyFunction.Completion:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsCompletionKey);
    TAtlasKeyFunction.Signature:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsSignatureKey);
    TAtlasKeyFunction.QuickToggle:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsQuickToggleKey);
    TAtlasKeyFunction.DiagnosticMode:
      Result := TAtlasStrings.Text(TAtlasTextId.SettingsDiagnosticModeKey);
  else
    // Die übrigen Funktionen (#520) stehen nur in der Übersicht, nicht auf dieser Seite.
    Result := TAtlasKeyCaptions.FunctionCaption(AFunc);
  end;
end;

procedure TAtlasKeysPage.LoadFrom(const ASettings: TAtlasPluginSettings);
var
  mIndex: Integer;
begin
  FEntries := TAtlasKeyEntry.FromSettings(ASettings);
  FUpdating := True;
  try
    for mIndex := 0 to High(FRows) do
    begin
      if FEntries[mIndex].Key = 0 then
      begin
        FRows[mIndex].Key.Text := '';
      end
      else
      begin
        FRows[mIndex].Key.Text := ShortCutToText(TShortCut(FEntries[mIndex].Key));
      end;
    end;
  finally
    FUpdating := False;
  end;
  for mIndex := 0 to High(FRows) do
  begin
    UpdateRow(mIndex);
  end;
  FOverview.Checked := ASettings.KeyOverview;
  FStartupCheck.Checked := ASettings.KeyStartupCheck;
  FAssignIdeCommands.Checked := ASettings.AssignIdeCommands;
end;

procedure TAtlasKeysPage.SaveTo(var ASettings: TAtlasPluginSettings);
begin
  TAtlasKeyEntry.ToSettings(FEntries, ASettings);
  ASettings.KeyOverview := FOverview.Checked;
  ASettings.KeyStartupCheck := FStartupCheck.Checked;
  ASettings.AssignIdeCommands := FAssignIdeCommands.Checked;
  ASettings.Normalize;
end;

class function TAtlasKeysPage.StatusText(const AEntry: TAtlasKeyEntry; const AOwner: string): string;
begin
  case AEntry.Status(AOwner) of
    TAtlasKeyStatus.NoKey:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysStatusNone);
    TAtlasKeyStatus.IdeKey:
      Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.KeysStatusIdeKey,
        [ShortCutToText(TShortCut(AEntry.IdeKey))]);
    TAtlasKeyStatus.Free:
      Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysStatusFree);
    TAtlasKeyStatus.AtlasWins:
      Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.KeysStatusAtlasWins, [AOwner]);
  else
    Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.KeysStatusLeft, [AOwner]);
  end;
end;

procedure TAtlasKeysPage.ShowForeignCompletions(const ANames: TArray<string>);
begin
  if Length(ANames) = 0 then
  begin
    FForeign.Caption := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.KeysForeignNone);
  end
  else
  begin
    FForeign.Caption := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.KeysForeign, [string.Join(', ', ANames)]);
  end;
end;

function TAtlasKeysPage.KeyEdit(AIndex: Integer): TEdit;
begin
  Result := FRows[AIndex].Key;
end;

function TAtlasKeysPage.ChoiceBox(AIndex: Integer): TAtlasChoiceBox;
begin
  Result := FRows[AIndex].Choice;
end;

function TAtlasKeysPage.StatusLabel(AIndex: Integer): TLabel;
begin
  Result := FRows[AIndex].Status;
end;

function TAtlasKeysPage.ForeignLabel: TLabel;
begin
  Result := FForeign;
end;

end.
