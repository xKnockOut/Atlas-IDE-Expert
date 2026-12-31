/// <summary>Dialog der Server-Einstellungen für eine Ebene, aufgebaut aus dem JSON-Schema.</summary>
/// <remarks>
/// Dialog der Server-Einstellungen (#227) für eine Ebene: atlas.json des
/// Projekts oder die globale Datei %APPDATA%\Atlas\settings.json. Seiten und
/// Bedienelemente entstehen aus dem JSON-Schema (TAtlasSettingsSchema), die
/// Werte aus TAtlasSettingsModel. Jede Einstellung hat genau einen Ort (x-scope
/// im Schema): Der Aufrufer reicht nur die Felder dieser Datei herein, im
/// Projekt ohne globale Ebene. Je Einstellung steht, ob sie gesetzt ist oder der
/// Standard gilt; „Auf Standard zurücksetzen“ entfernt den Schlüssel.
/// Eigene Bedienelemente, wo Text, Zahl, Auswahl und Liste nicht reichen:
///   - Auswahl aus Werten, die die IDE-Schicht liefert (OnChoices): installierte
///     Delphi-Versionen, Konfigurationen und Plattformen der .dproj, Profile.
///   - Textfelder mit Beispielen im Schema als Auswahl mit freier Eingabe.
///   - Dateiauswahl für x-control „Datei wählen“ (logFile, traceFile).
///   - "rules": Den Regel-Editor (#909) mit einem Knoten je Regelgruppe liefert
///     das Modul Prüfregeln als abgeleitete Dialogklasse (IAtlasSettingsDialogProvider,
///     #1755). Ohne Modul steht "rules" als JSON-Text da wie die übrigen Werte.
///   - Übrige Werte (profiles, overrides, dfmPropertyRules, profile als Objekt)
///     als JSON-Text.
/// SelectField zeigt eine Einstellung (Suche über die Optionen): ihre Seite, beim Aktivieren ins Bild gerollt.
/// Vor dem Schließen mit OK prüft OnValidate den neuen Text (beim Server, sonst
/// nur die Syntax). Geschrieben wird nicht hier: Der Aufrufer schreibt
/// Model.ResultText.</remarks>
unit Atlas.Vcl.Options.FileDialog;

// Aufbau in einer Vorfahrenkette, je Ebene eine Aufgabe: Rahmen mit Knöpfen
// und Hinweis (TAtlasSettingsDialogFrame), Seitenbaum und Navigation
// (TAtlasSettingsDialogPages), Felder einer Seite und ihre Prüfung
// (TAtlasSettingsDialogFields), Dialog mit Katalog (TAtlasProjectSettingsDialog,
// Grundlage des Regel-Editors im Modul Prüfregeln).

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Dialogs,
  Vcl.Graphics,
  Atlas.Plugin.Settings.Layers,
  Atlas.Plugin.Settings.Choices,
  Atlas.Plugin.Settings.Validation,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Auswahl für ein Feld (Pfad); leer = keine eigene Auswahl.</summary>
  TAtlasSettingChoicesFunc = reference to function(const APath: string): TArray<TAtlasSettingChoice>;
  /// <summary>Prüft AText; AChecked = False, wenn nur die Syntax geprüft werden konnte.</summary>
  TAtlasSettingsCheckFunc = reference to function(const AText: string; out AChecked: Boolean)
    : TArray<TAtlasSettingIssue>;

  /// <summary>Rahmen des Dialogs: Titel, Knöpfe unten, Hinweis oben und die Fläche für die Felder.</summary>
  TAtlasSettingsDialogFrame = class(TAtlasDialog)
  private
    FOnOpenFile: TProc;
    FBuildHint: string;
    FServerChecks: Boolean;
    /// <summary>Legt die Knopfleiste zur Datei AFileName an.</summary>
    procedure CreateButtons(const AFileName: string);
    /// <summary>Legt die Hinweise oben an.</summary>
    procedure CreateHint;
    /// <summary>Schreibt die Hinweise nach Auswahl in der IDE und Prüfung ohne Server.</summary>
    procedure UpdateHint;
    /// <summary>Knopf: schließt den Dialog und öffnet die Datei.</summary>
    procedure OpenClick(Sender: TObject);
    /// <summary>Knopf OK: schließt nur, wenn die Eingaben gültig sind.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Schreibzugriff auf den Hinweis zur Auswahl in der IDE.</summary>
    procedure SetBuildHint(const AValue: string);
    /// <summary>Schreibzugriff: ob der Server die Eingaben prüft.</summary>
    procedure SetServerChecks(AValue: Boolean);
  protected
    FModel: TAtlasSettingsModel;
    FBox: TScrollBox;
    FHint: TLabel;
    /// <summary>AModel bleibt beim Aufrufer. AFileName: bearbeitete Datei für die Anzeige.</summary>
    constructor CreateFrame(AOwner: TComponent; AModel: TAtlasSettingsModel; const AFileName: string);
    /// <summary>Fläche der Felder; nach dem Seitenbaum anlegen.</summary>
    procedure CreateBox;
    /// <summary>Höhe des Hinweises zur neuen Breite: Ein umbrechendes Label rechnet sie nur beim Setzen des
    /// Textes, vor dem Anzeigen war es noch schmal und hinterließ einen hohen leeren Streifen.</summary>
    procedure Resize; override;
  public
    /// <summary>Prüfen wie bei OK; True, wenn gespeichert werden darf.</summary>
    function Validate: Boolean; virtual; abstract;
    /// <summary>Modell der Einstellungen.</summary>
    property Model: TAtlasSettingsModel read FModel;
    /// <summary>Hinweise oben.</summary>
    property HintLabel: TLabel read FHint;
    /// <summary>Öffnet die Datei im Editor.</summary>
    property OnOpenFile: TProc read FOnOpenFile write FOnOpenFile;
    /// <summary>Hinweis auf eine Auswahl von Konfiguration und Plattform in der IDE (selectBuild); '' ohne.</summary>
    property BuildHint: string read FBuildHint write SetBuildHint;
    /// <summary>Der Server prüft beim Speichern; sonst steht oben ein Hinweis.</summary>
    property ServerChecks: Boolean read FServerChecks write SetServerChecks;
  end;

  /// <summary>Seitenbaum: ein Knoten je Seite, unter der Seite mit "rules" einer je Regelgruppe (RuleGroups).
  /// </summary>
  TAtlasSettingsDialogPages = class(TAtlasSettingsDialogFrame)
  private
    FSelecting: Boolean;
    /// <summary>Legt den Baum der Seiten an.</summary>
    procedure CreateTree;
    /// <summary>Hängt unter die Seite APage je Gruppe der Prüfregeln einen Knoten.</summary>
    procedure AddGroupNodes(APage: Integer);
    /// <summary>Anderer Knoten gewählt: zeigt seine Seite oder Gruppe.</summary>
    procedure PageTreeChange(Sender: TObject; Node: TTreeNode);
  protected
    FPages: TArray<string>;
    FPageTree: TTreeView;
    /// <summary>Knoten je Seite (Index wie FPages) und je Regelgruppe (Index wie FGroups).</summary>
    FPageNodes: TArray<TTreeNode>;
    FGroups: TArray<string>;
    FGroupNodes: TArray<TTreeNode>;
    /// <summary>Gezeigt: Seite FCurrentPage oder Gruppe FCurrentGroup (Index), das andere -1.</summary>
    FCurrentPage: Integer;
    FCurrentGroup: Integer;
    /// <summary>Feld "rules"; -1 ohne.</summary>
    FRuleIndex: Integer;
    /// <summary>Dialog über AModel zur Datei AFileName mit Baum der Seiten.</summary>
    constructor CreatePages(AOwner: TComponent; AModel: TAtlasSettingsModel; const AFileName: string);
    /// <summary>Seite mit dem Feld "rules"; -1 ohne.</summary>
    function RulePage: Integer;
    /// <summary>Wählt ANode und baut die Seite auch dann neu, wenn er schon gewählt war.</summary>
    procedure SelectNode(ANode: TTreeNode);
    /// <summary>Zeigt die gewählte Gruppe oder Seite.</summary>
    procedure ShowCurrent;
    /// <summary>Zeigt die Seite APage.</summary>
    procedure ShowPage(APage: Integer); virtual; abstract;
    /// <summary>Zeigt die Gruppe AGroup.</summary>
    procedure ShowGroup(AGroup: Integer); virtual; abstract;
    /// <summary>Regelgruppen für die Knoten unter der Seite mit "rules"; ohne Regel-Editor keine. Wird schon im
    /// Konstruktor gefragt.</summary>
    function RuleGroups: TArray<string>; virtual;
    /// <summary>Beschriftung des Knotens der Regelgruppe AGroup.</summary>
    function RuleGroupCaption(const AGroup: string): string; virtual;
  public
    /// <summary>Seite mit diesem Namen zeigen; False ohne sie.</summary>
    function SelectPage(const APage: string): Boolean;
    /// <summary>Knoten der Regelgruppe AGroup; nil ohne.</summary>
    function GroupNode(const AGroup: string): TTreeNode;
    /// <summary>Namen der Seiten.</summary>
    property Pages: TArray<string> read FPages;
    /// <summary>Baum der Seiten.</summary>
    property PageTree: TTreeView read FPageTree;
  end;

  /// <summary>Feld, das SelectField ins Bild rollen will.</summary>
  TAtlasSettingsFieldReveal = record
    /// <summary>Index des Felds; -1 = keins.</summary>
    Index: Integer;
    /// <summary>Oberkante des Felds, sobald seine Seite gebaut ist; sonst -1.</summary>
    Top: Integer;
  end;

  /// <summary>Felder einer Seite mit Zustand und „Auf Standard zurücksetzen“ und ihre Prüfung vor OK.</summary>
  TAtlasSettingsDialogFields = class(TAtlasSettingsDialogPages)
  private
    FReveal: TAtlasSettingsFieldReveal;
    FOnChoices: TAtlasSettingChoicesFunc;
    FOnValidate: TAtlasSettingsCheckFunc;
    /// <summary>Fehler in der Eingabe des Felds AIndex; leer, wenn sie passt.</summary>
    function RawProblem(AIndex: Integer): string;
    /// <summary>True, wenn alle Eingaben passen; sonst Meldung.</summary>
    function RawValid: Boolean;
    /// <summary>True, wenn der Server die geänderten Werte annimmt oder nicht gefragt wird.</summary>
    function ServerAccepts: Boolean;
    /// <summary>Kästchen geklickt: Wert setzen.</summary>
    procedure CheckClick(Sender: TObject);
    /// <summary>Text geändert: Wert setzen, wenn er passt.</summary>
    procedure EditChange(Sender: TObject);
    /// <summary>Auswahl geändert: Wert setzen.</summary>
    procedure ComboChange(Sender: TObject);
    /// <summary>Text einer Auswahl mit freier Eingabe geändert: Wert setzen.</summary>
    procedure TextComboChange(Sender: TObject);
    /// <summary>Liste geändert: Wert aus den Zeilen setzen.</summary>
    procedure MemoChange(Sender: TObject);
    /// <summary>JSON geändert: Wert setzen, wenn er gültig ist.</summary>
    procedure JsonChange(Sender: TObject);
    /// <summary>Knopf zum Durchsuchen: Datei im Dialog wählen.</summary>
    procedure BrowseClick(Sender: TObject);
    /// <summary>Knopf: setzt den Wert zurück und baut die Seite danach neu.</summary>
    procedure ResetClick(Sender: TObject);
    /// <summary>Schreibzugriff auf ProjectHint; zeigt die Seite neu.</summary>
    procedure SetProjectHint(const AValue: string);
    /// <summary>Schreibzugriff auf OnChoices; zeigt die Seite neu.</summary>
    procedure SetOnChoices(const AValue: TAtlasSettingChoicesFunc);
    /// <summary>Feld FReveal ins Bild rollen, sobald Seite und Fenster da sind.</summary>
    procedure RevealField;
  protected
    // Getippter Text der Zahlen- und JSON-Felder; ungültige Eingaben verhindern OK.
    FRaw: TArray<string>;
    FRawValid: TArray<Boolean>;
    FStates: TArray<TLabel>;
    FResets: TArray<TButton>;
    FFileEdits: TArray<TEdit>;
    FTextChoices: TArray<TArray<TAtlasSettingChoice>>;
    FProjectHint: string;
    /// <summary>Dialog über AModel zur Datei AFileName mit den Feldern.</summary>
    constructor CreateFields(AOwner: TComponent; AModel: TAtlasSettingsModel; const AFileName: string);
    /// <summary>Auswahlwerte des Felds AIndex.</summary>
    function ChoicesOf(AIndex: Integer): TArray<TAtlasSettingChoice>;
    /// <summary>Neuer umbrechender Text AText bei ATop.</summary>
    function AddLabel(const AText: string; ATop: Integer): TLabel;
    /// <summary>Leert die Fläche der Felder.</summary>
    procedure ClearBox; virtual;
    procedure ShowPage(APage: Integer); override;
    /// <summary>Zeigt die Herkunft des Werts von Feld AIndex.</summary>
    procedure UpdateState(AIndex: Integer);
    procedure Activate; override;
    /// <summary>Wert von AIndex auf den Standard zurücksetzen.</summary>
    procedure ResetValue(AIndex: Integer); virtual;
    /// <summary>"rules" mit eigenem Editor (Modul Prüfregeln); sonst als JSON-Text.</summary>
    function HasRuleEditor: Boolean; virtual;
    /// <summary>Regeltabelle ab ATop, mit AGroup nur diese Gruppe; liefert die Oberkante darunter. Nur mit
    /// HasRuleEditor.</summary>
    function AddRuleTable(ATop: Integer; const AGroup: string): Integer; virtual;
  public
    /// <summary>Text des Zustands eines Felds auf der gezeigten Seite; '' wenn nicht gezeigt.</summary>
    function StateText(const APath: string): string;
    /// <summary>Seite der Einstellung APath zeigen und das Feld ins Bild rollen (ohne Fenster beim Aktivieren); ein
    /// Glied eines Objekts, das als Ganzes bearbeitet wird, zeigt das Objekt. False ohne das Feld.</summary>
    function SelectField(const APath: string): Boolean;
    function Validate: Boolean; override;
    /// <summary>Auswahl aus Werten der IDE-Schicht. Die gezeigte Seite baut der Dialog dafür neu auf: Die erste
    /// entsteht schon im Konstruktor.</summary>
    property OnChoices: TAtlasSettingChoicesFunc read FOnChoices write SetOnChoices;
    /// <summary>Prüft die Eingaben beim Server.</summary>
    property OnValidate: TAtlasSettingsCheckFunc read FOnValidate write FOnValidate;
    /// <summary>Aktives Projekt für den Hinweis beim Feld "project"; '' ohne.</summary>
    property ProjectHint: string read FProjectHint write SetProjectHint;
  end;

  /// <summary>Dialog über eine Einstellungsdatei mit dem Katalog des Servers. Der Regel-Editor (#909) für "rules"
  /// kommt aus dem Modul Prüfregeln als abgeleitete Klasse (#1755).</summary>
  TAtlasProjectSettingsDialog = class(TAtlasSettingsDialogFields)
  protected
    FCatalog: TJSONValue;
    procedure ShowGroup(AGroup: Integer); override;
    /// <summary>Nach dem Aufbau, bevor die erste Seite erscheint: Werte der Ableitung lesen.</summary>
    procedure ValuesReady; virtual;
  public
    /// <summary>AModel bleibt beim Aufrufer. AFileName: bearbeitete Datei für die Anzeige.</summary>
    constructor CreateDialog(AOwner: TComponent; AModel: TAtlasSettingsModel; const AFileName: string); virtual;
    /// <summary>Knoten der Gruppe der Regel zeigen und die Regel markieren („Regel einstellen…“, #909); False
    /// ohne Regel-Editor, ohne Katalog, ohne "rules" oder ohne die Regel.</summary>
    function SelectRule(const AId: string): Boolean; virtual;
    /// <summary>Antwort von atlas.server.settingsCatalog für die Regeltabelle; bleibt beim Aufrufer.</summary>
    property Catalog: TJSONValue read FCatalog write FCatalog;
  end;

  TAtlasProjectSettingsDialogClass = class of TAtlasProjectSettingsDialog;

implementation

uses
  Atlas.Plugin.Settings.Schema,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  System.Math,
  System.StrUtils,
  Atlas.Plugin.Settings.JsonText,
  Atlas.Plugin.Settings.PageNames,
  Atlas.Plugin.Localization.Strings,
  Atlas.Vcl.Options.Texts,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Text.Json;

const
  // Breite der Knöpfe OK und Abbrechen.
  cDialogButtonWidth = 90;

const
  cGap = 8;
  cControlWidth = 320;
  // Einrückung der Zeilen der Seite (logische Pixel).
  cIndent = 2 * cGap;
  cRulesPath = 'rules';
  /// <summary>Data der Gruppenknoten ab hier; darunter der Index der Seite.</summary>
  cGroupBase = 10000;
  /// <summary>Anfangsgröße des Dialogs (logische Pixel).</summary>
  cDialogWidth = 960;
  cDialogHeight = 660;
  /// <summary>Knöpfe der Leiste unten: Oberkante und Höhe; Leiste: Höhe.</summary>
  cButtonTop = 8;
  cButtonHeight = 28;
  cBottomHeight = 44;
  /// <summary>Name der Datei in der Leiste unten: rechts neben „Datei öffnen“ (Breite cOpenFileWidth).</summary>
  cFileLabelLeft = 170;
  cFileLabelTop = 14;
  cOpenFileWidth = 150;
  /// <summary>Breite des Baums der Seiten links.</summary>
  cPageTreeWidth = 190;
  /// <summary>Zeile einer Einstellung: Höhe einer Textzeile, Breite des Namens und Abstand darunter, Abstand unter
  /// einem Hinweis.</summary>
  cLineHeight = 16;
  cHeaderWidth = 400;
  cHeaderStep = 20;
  cNoteGap = 4;
  /// <summary>Höhe eines Eingabefelds und der Knöpfe daneben.</summary>
  cControlHeight = 24;
  /// <summary>JSON-Feld: Höhe und Platz rechts daneben für Zustand und „Zurücksetzen“.</summary>
  cJsonHeight = 120;
  cJsonRightReserve = 300;
  /// <summary>Feld für Listen (eine Zeile je Eintrag): Höhe.</summary>
  cListMemoHeight = 72;
  /// <summary>Knopf „…“ neben einem Dateipfad: Breite und Lücke zum Feld.</summary>
  cBrowseWidth = 30;
  cBrowseGap = 4;
  /// <summary>Zustand neben dem Feld: Breite und Versatz nach unten (auf Höhe des Textes im Feld).</summary>
  cStateWidth = 150;
  cStateOffset = 4;
  /// <summary>Breite des Knopfs „Zurücksetzen“.</summary>
  cResetWidth = 140;
  /// <summary>Höchstlänge geerbter und vorgegebener Werte im Zustand.</summary>
  cValuePreviewLength = 60;
  /// <summary>Ränder einer Zeile im Kasten zusammen: links 2 cGap, rechts 3 cGap (Platz für die Bildlaufleiste).
  /// </summary>
  cRowMargins = 5 * cGap;

/// <summary>Gültiger JSON-Wert (auch Zahl oder String)?</summary>
function IsJsonValue(const AText: string): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(TAtlasJsonText.StripComments(AText));
  Result := mValue <> nil;
  mValue.Free;
end;

function IsEnglish: Boolean;
begin
  Result := TAtlasStrings.Language = TAtlasLanguage.English;
end;

function DialogTitle(AGlobal: Boolean): string;
begin
  if AGlobal then
  begin
    Result := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.GlobalTitle);
  end
  else
  begin
    Result := TAtlasStrings.Text(TAtlasTextId.ProjectSettingsTitle);
  end;
end;

function OpenFileCaption(AGlobal: Boolean): string;
begin
  if AGlobal then
  begin
    Result := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.OpenGlobalFile);
  end
  else
  begin
    Result := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.OpenProjectFile);
  end;
end;

function NewButton(AParent: TWinControl; const ACaption: string; ALeft, AWidth: Integer): TButton;
begin
  Result := TButton.Create(AParent.Owner);
  Result.Parent := AParent;
  Result.SetBounds(ALeft, Result.ScaleValue(cButtonTop), AWidth, Result.ScaleValue(cButtonHeight));
  Result.Caption := ACaption;
end;

/// <summary>Strings eines JSON-Arrays als Zeilen in ALines; anderes bleibt weg.</summary>
procedure AddJsonStrings(ALines: TStrings; const AJson: string);
var
  mValue: TJSONValue;
  mItem: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mValue) do
    begin
      if mItem is TJSONString then
      begin
        ALines.Add(TJSONString(mItem).Value);
      end;
    end;
  finally
    mValue.Free;
  end;
end;

function HasError(const AIssues: TArray<TAtlasSettingIssue>): Boolean;
var
  mIssue: TAtlasSettingIssue;
begin
  Result := False;
  for mIssue in AIssues do
  begin
    if mIssue.Error then
    begin
      Result := True;
    end;
  end;
end;

{ TAtlasSettingsDialogFrame }

constructor TAtlasSettingsDialogFrame.CreateFrame(AOwner: TComponent; AModel: TAtlasSettingsModel;
  const AFileName: string);
begin
  inherited CreateDialog(AOwner, '', 0);
  FModel := AModel;
  Caption := DialogTitle(FModel.Global);
  BorderStyle := bsSizeable;
  Width := ScaleValue(cDialogWidth);
  Height := ScaleValue(cDialogHeight);
  FServerChecks := True;
  CreateButtons(AFileName);
  CreateHint;
end;

procedure TAtlasSettingsDialogFrame.SetBuildHint(const AValue: string);
begin
  FBuildHint := AValue;
  UpdateHint;
end;

procedure TAtlasSettingsDialogFrame.SetServerChecks(AValue: Boolean);
begin
  FServerChecks := AValue;
  UpdateHint;
end;

procedure TAtlasSettingsDialogFrame.Resize;
begin
  inherited Resize;
  if (FHint <> nil) and FHint.Visible then
  begin
    FHint.AutoSize := False;
    FHint.AutoSize := True;
  end;
end;

procedure TAtlasSettingsDialogFrame.CreateButtons(const AFileName: string);
var
  mBottom: TPanel;
  mButton: TButton;
  mFileLabel: TLabel;
begin
  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := mBottom.ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  mFileLabel := TLabel.Create(Self);
  mFileLabel.Parent := mBottom;
  mFileLabel.Left := mFileLabel.ScaleValue(cFileLabelLeft);
  mFileLabel.Top := mFileLabel.ScaleValue(cFileLabelTop);
  mFileLabel.Caption := TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.FileName, [AFileName]);
  mButton := NewButton(mBottom, OpenFileCaption(FModel.Global), ScaleValue(cGap), ScaleValue(cOpenFileWidth));
  mButton.OnClick := OpenClick;
  mButton := NewButton(mBottom, TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.Ok),
    mBottom.Width - 2 * ScaleValue(cDialogButtonWidth + cGap),
    ScaleValue(cDialogButtonWidth));
  mButton.Anchors := [akTop, akRight];
  mButton.Default := True;
  mButton.OnClick := OkClick;
  mButton := NewButton(mBottom, TAtlasStrings.Text(TAtlasTextId.ProjectSettingsCancel),
    mBottom.Width - ScaleValue(cDialogButtonWidth + cGap),
    ScaleValue(cDialogButtonWidth));
  mButton.Anchors := [akTop, akRight];
  mButton.Cancel := True;
  mButton.ModalResult := mrCancel;
end;

procedure TAtlasSettingsDialogFrame.CreateHint;
begin
  // Hinweise oben: Auswahl in der IDE (selectBuild) und Prüfung ohne Server.
  FHint := TAtlasWrapLabel.Create(Self);
  FHint.Parent := Self;
  FHint.Align := alTop;
  FHint.AlignWithMargins := True;
  TAtlasUiTheme.UseFontColor(FHint, clGrayText);
  FHint.Visible := False;
end;

procedure TAtlasSettingsDialogFrame.UpdateHint;
var
  mLines: TArray<string>;
begin
  mLines := nil;
  if FBuildHint <> '' then
  begin
    mLines := mLines + [FBuildHint];
  end;
  if not FServerChecks then
  begin
    mLines := mLines + [TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.SyntaxOnly)];
  end;
  FHint.Caption := string.Join(sLineBreak, mLines);
  FHint.Visible := Length(mLines) > 0;
end;

procedure TAtlasSettingsDialogFrame.OpenClick(Sender: TObject);
begin
  if Assigned(FOnOpenFile) then
  begin
    ModalResult := mrCancel;
    FOnOpenFile();
  end;
end;

procedure TAtlasSettingsDialogFrame.OkClick(Sender: TObject);
begin
  if Validate then
  begin
    ModalResult := mrOk;
  end;
end;

procedure TAtlasSettingsDialogFrame.CreateBox;
begin
  FBox := TScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.BorderStyle := bsNone;
  FBox.VertScrollBar.Tracking := True;
end;

{ TAtlasSettingsDialogPages }

constructor TAtlasSettingsDialogPages.CreatePages(AOwner: TComponent; AModel: TAtlasSettingsModel;
  const AFileName: string);
begin
  inherited CreateFrame(AOwner, AModel, AFileName);
  FCurrentPage := -1;
  FCurrentGroup := -1;
  FRuleIndex := FModel.IndexOf(cRulesPath);
  CreateTree;
  CreateBox;
end;

procedure TAtlasSettingsDialogPages.CreateTree;
var
  mIndex: Integer;
begin
  FPageTree := TTreeView.Create(Self);
  FPageTree.Parent := Self;
  FPageTree.Align := alLeft;
  FPageTree.Width := FPageTree.ScaleValue(cPageTreeWidth);
  FPageTree.ReadOnly := True;
  FPageTree.HideSelection := False;
  FPageTree.ShowLines := False;
  FPageTree.RowSelect := True;
  FPageTree.OnChange := PageTreeChange;
  FPages := TAtlasSettingsSchema.Pages(FModel.AllFields);
  SetLength(FPageNodes, Length(FPages));
  FPageTree.Items.BeginUpdate;
  try
    for mIndex := 0 to High(FPages) do
    begin
      FPageNodes[mIndex] := FPageTree.Items.Add(nil, TAtlasSettingsPageNames.Caption(FPages[mIndex], IsEnglish));
      FPageNodes[mIndex].Data := Pointer(NativeInt(mIndex));
    end;
    AddGroupNodes(RulePage);
  finally
    FPageTree.Items.EndUpdate;
  end;
end;

procedure TAtlasSettingsDialogPages.AddGroupNodes(APage: Integer);
var
  mGroup: string;
  mNode: TTreeNode;
begin
  // Prüfregeln (#909): unter der Seite mit "rules" je Gruppe ein Knoten mit Hauptschalter und Tabelle.
  if APage < 0 then
  begin
    Exit;
  end;
  for mGroup in RuleGroups do
  begin
    mNode := FPageTree.Items.AddChild(FPageNodes[APage], RuleGroupCaption(mGroup));
    mNode.Data := Pointer(NativeInt(cGroupBase + Length(FGroups)));
    FGroups := FGroups + [mGroup];
    FGroupNodes := FGroupNodes + [mNode];
  end;
  FPageNodes[APage].Expand(False);
end;

procedure TAtlasSettingsDialogPages.PageTreeChange(Sender: TObject; Node: TTreeNode);
var
  mTag: NativeInt;
begin
  if FSelecting or (Node = nil) or (FBox = nil) then
  begin
    Exit;
  end;
  mTag := NativeInt(Node.Data);
  if mTag >= cGroupBase then
  begin
    ShowGroup(mTag - cGroupBase);
  end
  else
  begin
    ShowPage(mTag);
  end;
end;

function TAtlasSettingsDialogPages.RulePage: Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  if FRuleIndex < 0 then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FPages) do
  begin
    if SameText(FPages[mIndex], FModel.Fields[FRuleIndex].Page) then
    begin
      Result := mIndex;
    end;
  end;
end;

procedure TAtlasSettingsDialogPages.SelectNode(ANode: TTreeNode);
begin
  // Auch ein schon gewählter Knoten baut neu auf; OnChange käme dann nicht.
  FSelecting := True;
  try
    FPageTree.Selected := ANode;
  finally
    FSelecting := False;
  end;
  PageTreeChange(FPageTree, ANode);
end;

procedure TAtlasSettingsDialogPages.ShowCurrent;
begin
  if FCurrentGroup >= 0 then
  begin
    ShowGroup(FCurrentGroup);
  end
  else if FCurrentPage >= 0 then
  begin
    ShowPage(FCurrentPage);
  end;
end;

function TAtlasSettingsDialogPages.RuleGroups: TArray<string>;
begin
  Result := nil;
end;

function TAtlasSettingsDialogPages.RuleGroupCaption(const AGroup: string): string;
begin
  Result := AGroup;
end;

function TAtlasSettingsDialogPages.SelectPage(const APage: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FPages) do
  begin
    if SameText(FPages[mIndex], APage) then
    begin
      SelectNode(FPageNodes[mIndex]);
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasSettingsDialogPages.GroupNode(const AGroup: string): TTreeNode;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FGroups) do
  begin
    if SameText(FGroups[mIndex], AGroup) then
    begin
      Exit(FGroupNodes[mIndex]);
    end;
  end;
  Result := nil;
end;

{ TSettingsFieldRow }

type
  /// <summary>Baut die Zeile eines Felds auf der Seite: Name, Hinweise, Bedienelement, Zustand und
  /// Zurücksetzen.</summary>
  TSettingsFieldRow = record
    Dialog: TAtlasSettingsDialogFields;
    Box: TScrollBox;
    Index: Integer;
    Field: TAtlasSettingField;
    Top: Integer;
    Width_: Integer;
    Control: TControl;
    /// <summary>AValue (logische Pixel) in Gerätepixeln der Seite; Top und Width_ sind Gerätepixel.</summary>
    function Px(AValue: Integer): Integer;
    procedure Header;
    procedure Note(const AText: string; AGray: Boolean);
    procedure Notes;
    procedure JsonMemo;
    function NewCheck: TControl;
    function NewEdit: TEdit;
    function TextCombo(const AChoices: TArray<TAtlasSettingChoice>): TControl;
    procedure FileButton(AEdit: TEdit);
    procedure TextControl;
    function ChoiceCombo: TControl;
    function ListMemo: TControl;
    procedure ValueControl;
    procedure StateAndReset;
    /// <summary>Baut die Zeile ab ATop und liefert die Oberkante der nächsten.</summary>
    function Build(ADialog: TAtlasSettingsDialogFields; AIndex, ATop: Integer): Integer;
  end;

{ TSettingsFieldRow }

function TSettingsFieldRow.Px(AValue: Integer): Integer;
begin
  Result := Box.ScaleValue(AValue);
end;

procedure TSettingsFieldRow.Header;
var
  mName: TLabel;
begin
  mName := TLabel.Create(Box);
  mName.Parent := Box;
  mName.SetBounds(Px(cIndent), Top, Px(cHeaderWidth), Px(cLineHeight));
  mName.Font.Style := [fsBold];
  mName.Caption := Field.Path;
  if Field.Experimental then
  begin
    mName.Caption := mName.Caption + '  [' + TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.Experimental) +
      ']';
  end;
  Inc(Top, Px(cHeaderStep));
end;

procedure TSettingsFieldRow.Note(const AText: string; AGray: Boolean);
var
  mNote: TLabel;
begin
  mNote := Dialog.AddLabel(AText, Top);
  if AGray then
  begin
    TAtlasUiTheme.UseFontColor(mNote, clGrayText);
  end;
  Inc(Top, mNote.Height + Px(cNoteGap));
end;

procedure TSettingsFieldRow.Notes;
begin
  if Field.DescriptionFor(IsEnglish) <> '' then
  begin
    Note(Field.DescriptionFor(IsEnglish), False);
  end;
  if Field.Restart then
  begin
    Note(TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.Restart), True);
  end;
  if (Field.Path = 'project') and (Dialog.FProjectHint <> '') then
  begin
    Note(TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.ActiveProject, [Dialog.FProjectHint]), True);
  end;
end;

procedure TSettingsFieldRow.JsonMemo;
var
  mMemo: TMemo;
begin
  // JSON-Text für alles, was mehr als ein einfacher Wert ist.
  Note(TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.JsonHint), True);
  mMemo := TMemo.Create(Box);
  mMemo.Parent := Box;
  mMemo.Height := mMemo.ScaleValue(cJsonHeight);
  mMemo.ScrollBars := ssBoth;
  mMemo.WordWrap := False;
  mMemo.Font.Name := 'Consolas';
  mMemo.Text := Dialog.FRaw[Index];
  mMemo.OnChange := Dialog.JsonChange;
  Control := mMemo;
  Width_ := Max(Px(cControlWidth), Box.ClientWidth - Px(cRowMargins + cJsonRightReserve));
end;

function TSettingsFieldRow.NewCheck: TControl;
var
  mCheck: TCheckBox;
begin
  mCheck := TCheckBox.Create(Box);
  mCheck.Parent := Box;
  mCheck.Caption := Field.Path;
  mCheck.Checked := Dialog.FModel.Effective(Index) = 'true';
  mCheck.OnClick := Dialog.CheckClick;
  Result := mCheck;
end;

function TSettingsFieldRow.NewEdit: TEdit;
begin
  Result := TEdit.Create(Box);
  Result.Parent := Box;
  if Dialog.FModel.Current(Index) <> '' then
  begin
    Result.Text := Dialog.FRaw[Index];
  end
  else
  begin
    Result.TextHint := TAtlasSettingsSchema.Display(Dialog.FModel.Fallback(Index));
  end;
  Result.OnChange := Dialog.EditChange;
end;

function TSettingsFieldRow.TextCombo(const AChoices: TArray<TAtlasSettingChoice>): TControl;
var
  mCombo: TComboBox;
  mChoice: Integer;
begin
  // Auswahl mit freier Eingabe: Anzeige der Auswahl, gespeichert wird ihr JSON-Text.
  Dialog.FTextChoices[Index] := AChoices;
  mCombo := TComboBox.Create(Box);
  mCombo.Parent := Box;
  mCombo.Style := csDropDown;
  mCombo.Items.BeginUpdate;
  try
    for mChoice := 0 to High(AChoices) do
    begin
      mCombo.Items.Add(AChoices[mChoice].Caption);
    end;
  finally
    mCombo.Items.EndUpdate;
  end;
  mChoice := TAtlasSettingChoices.IndexOf(AChoices, Dialog.FModel.Current(Index));
  if mChoice >= 0 then
  begin
    mCombo.ItemIndex := mChoice;
  end
  else if Dialog.FModel.Current(Index) <> '' then
  begin
    mCombo.Text := Dialog.FRaw[Index];
  end
  else
  begin
    mCombo.TextHint := TAtlasSettingsSchema.Display(Dialog.FModel.Fallback(Index));
  end;
  mCombo.OnChange := Dialog.TextComboChange;
  Result := mCombo;
end;

procedure TSettingsFieldRow.FileButton(AEdit: TEdit);
var
  mBrowse: TButton;
begin
  Dialog.FFileEdits[Index] := AEdit;
  Width_ := Px(cControlWidth - cBrowseWidth - cBrowseGap);
  mBrowse := TButton.Create(Box);
  mBrowse.Parent := Box;
  mBrowse.SetBounds(Px(cIndent + cControlWidth - cBrowseWidth), Top, Px(cBrowseWidth), Px(cControlHeight));
  mBrowse.Caption := '…';
  mBrowse.Tag := Index;
  mBrowse.OnClick := Dialog.BrowseClick;
end;

procedure TSettingsFieldRow.TextControl;
var
  mChoices: TArray<TAtlasSettingChoice>;
  mEdit: TEdit;
begin
  mChoices := Dialog.ChoicesOf(Index);
  if Length(mChoices) > 0 then
  begin
    Control := TextCombo(mChoices);
    Exit;
  end;
  mEdit := NewEdit;
  Control := mEdit;
  if Field.PicksFile then
  begin
    FileButton(mEdit);
  end;
end;

function TSettingsFieldRow.ChoiceCombo: TControl;
var
  mCombo: TComboBox;
  mChoice: Integer;
begin
  mCombo := TComboBox.Create(Box);
  mCombo.Parent := Box;
  mCombo.Style := csDropDownList;
  for mChoice := 0 to High(Field.Choices) do
  begin
    mCombo.Items.Add(TAtlasSettingsSchema.Display(Field.Choices[mChoice]));
    if Field.Choices[mChoice] = Dialog.FModel.Effective(Index) then
    begin
      mCombo.ItemIndex := mChoice;
    end;
  end;
  mCombo.OnChange := Dialog.ComboChange;
  Result := mCombo;
end;

function TSettingsFieldRow.ListMemo: TControl;
var
  mMemo: TMemo;
begin
  mMemo := TMemo.Create(Box);
  mMemo.Parent := Box;
  mMemo.Height := mMemo.ScaleValue(cListMemoHeight);
  mMemo.ScrollBars := ssVertical;
  AddJsonStrings(mMemo.Lines, Dialog.FModel.Effective(Index));
  mMemo.OnChange := Dialog.MemoChange;
  Result := mMemo;
end;

procedure TSettingsFieldRow.ValueControl;
begin
  case Field.Kind of
    TAtlasSettingKind.Boolean_:
      Control := NewCheck;
    TAtlasSettingKind.Integer_:
      Control := NewEdit;
    TAtlasSettingKind.Text:
      TextControl;
    TAtlasSettingKind.Choice:
      Control := ChoiceCombo;
    TAtlasSettingKind.List:
      Control := ListMemo;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

procedure TSettingsFieldRow.StateAndReset;
var
  mState: TLabel;
  mReset: TButton;
begin
  mState := TLabel.Create(Box);
  mState.Parent := Box;
  if Control <> nil then
  begin
    Control.Tag := Index;
    Control.SetBounds(Px(cIndent), Top, Width_, Control.Height);
    mState.SetBounds(Px(cIndent) + Width_ + Px(cGap), Top + Px(cStateOffset), Px(cStateWidth), Px(cLineHeight));
  end
  else
  begin
    mState.SetBounds(Px(cIndent), Top, Px(cStateWidth), Px(cLineHeight));
  end;
  TAtlasUiTheme.UseFontColor(mState, clGrayText);
  Dialog.FStates[Index] := mState;
  // Eine Ebene je Datei: Ohne den Schlüssel gilt immer der Standard.
  mReset := TButton.Create(Box);
  mReset.Parent := Box;
  mReset.SetBounds(mState.Left + Px(cStateWidth + cGap), mState.Top - Px(cStateOffset), Px(cResetWidth),
    Px(cControlHeight));
  mReset.Caption := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.ResetDefault);
  mReset.Tag := Index;
  mReset.OnClick := Dialog.ResetClick;
  Dialog.FResets[Index] := mReset;
  Dialog.UpdateState(Index);
end;

function TSettingsFieldRow.Build(ADialog: TAtlasSettingsDialogFields; AIndex, ATop: Integer): Integer;
begin
  Dialog := ADialog;
  Box := ADialog.FBox;
  Index := AIndex;
  Field := ADialog.FModel.Fields[AIndex];
  Top := ATop;
  Width_ := Px(cControlWidth);
  Control := nil;
  Header;
  Notes;
  if (Index = Dialog.FRuleIndex) and Dialog.HasRuleEditor then
  begin
    // Regeltabelle aus dem Katalog; der Zustand gilt für "rules" als Ganzes.
    Top := Dialog.AddRuleTable(Top, '');
  end
  else if not Dialog.FModel.Typed(Index) then
  begin
    JsonMemo;
  end
  else
  begin
    ValueControl;
  end;
  StateAndReset;
  Result := Top + Px(cControlHeight + cIndent);
  if Control <> nil then
  begin
    Result := Top + Control.Height + Px(cIndent);
  end;
end;

{ TAtlasSettingsDialogFields }

constructor TAtlasSettingsDialogFields.CreateFields(AOwner: TComponent; AModel: TAtlasSettingsModel;
  const AFileName: string);
var
  mIndex: Integer;
begin
  // Vor dem geerbten Konstruktor: Der zeigt schon die erste Seite (ShowPage).
  FReveal.Index := -1;
  FReveal.Top := -1;
  inherited CreatePages(AOwner, AModel, AFileName);
  SetLength(FRaw, FModel.Count);
  SetLength(FRawValid, FModel.Count);
  SetLength(FStates, FModel.Count);
  SetLength(FResets, FModel.Count);
  SetLength(FFileEdits, FModel.Count);
  SetLength(FTextChoices, FModel.Count);
  for mIndex := 0 to FModel.Count - 1 do
  begin
    FRaw[mIndex] := FModel.Current(mIndex);
    if FModel.Typed(mIndex) then
    begin
      FRaw[mIndex] := TAtlasSettingsSchema.Display(FModel.Current(mIndex));
    end;
    FRawValid[mIndex] := True;
  end;
end;

procedure TAtlasSettingsDialogFields.SetProjectHint(const AValue: string);
begin
  FProjectHint := AValue;
  ShowCurrent;
end;

procedure TAtlasSettingsDialogFields.ShowPage(APage: Integer);
var
  mIndex, mTop: Integer;
  mRow: TSettingsFieldRow;
begin
  ClearBox;
  FCurrentPage := APage;
  FCurrentGroup := -1;
  mTop := FBox.ScaleValue(cGap);
  for mIndex := 0 to FModel.Count - 1 do
  begin
    if SameText(FModel.Fields[mIndex].Page, FPages[APage]) then
    begin
      if mIndex = FReveal.Index then
      begin
        FReveal.Top := mTop;
      end;
      mRow := Default(TSettingsFieldRow);
      mTop := mRow.Build(Self, mIndex, mTop);
    end;
  end;
end;

function TAtlasSettingsDialogFields.SelectField(const APath: string): Boolean;
var
  mIndex, mFound: Integer;
begin
  mFound := -1;
  for mIndex := 0 to FModel.Count - 1 do
  begin
    if SameText(FModel.Fields[mIndex].Path, APath) then
    begin
      mFound := mIndex;
      Break;
    end;
    if (mFound < 0) and StartsText(FModel.Fields[mIndex].Path + '.', APath) then
    begin
      mFound := mIndex;
    end;
  end;
  Result := mFound >= 0;
  if not Result then
  begin
    Exit;
  end;
  FReveal.Index := mFound;
  FReveal.Top := -1;
  Result := SelectPage(FModel.Fields[mFound].Page);
  if Showing then
  begin
    RevealField;
  end;
end;

procedure TAtlasSettingsDialogFields.RevealField;
begin
  if (FReveal.Index < 0) or (FReveal.Top < 0) or not FBox.HandleAllocated then
  begin
    Exit;
  end;
  FBox.VertScrollBar.Position := Max(0, FReveal.Top - FBox.ScaleValue(cGap));
  FReveal.Index := -1;
  FReveal.Top := -1;
end;

procedure TAtlasSettingsDialogFields.Activate;
begin
  inherited Activate;
  RevealField;
end;

function TAtlasSettingsDialogFields.Validate: Boolean;
begin
  Result := RawValid and ServerAccepts;
end;

function TAtlasSettingsDialogFields.RawProblem(AIndex: Integer): string;
var
  mNumber: Integer;
begin
  Result := '';
  if (FModel.Fields[AIndex].Kind = TAtlasSettingKind.Integer_) and FModel.Typed(AIndex) and (FRaw[AIndex] <> '') and
    not TryStrToInt(FRaw[AIndex], mNumber) then
  begin
    Result := TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.BadNumber, [FModel.Fields[AIndex].Path,
      FRaw[AIndex]]);
  end
  else if not FRawValid[AIndex] then
  begin
    Result := TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.JsonInvalid, [FModel.Fields[AIndex].Path]);
  end;
end;

function TAtlasSettingsDialogFields.RawValid: Boolean;
var
  mIndex: Integer;
  mProblem: string;
begin
  Result := True;
  for mIndex := 0 to FModel.Count - 1 do
  begin
    mProblem := RawProblem(mIndex);
    if mProblem <> '' then
    begin
      MessageBox(Handle, PChar(mProblem), PChar(Caption), MB_ICONWARNING or MB_OK);
      Exit(False);
    end;
  end;
end;

function TAtlasSettingsDialogFields.ServerAccepts: Boolean;
var
  mIssues: TArray<TAtlasSettingIssue>;
  mChecked: Boolean;
  mLines: string;
begin
  Result := True;
  if not FModel.Modified or not Assigned(FOnValidate) then
  begin
    Exit;
  end;
  // Derselbe Parser wie im Server; Fehler verhindern das Speichern, Hinweise fragen nach.
  mIssues := FOnValidate(FModel.ResultText, mChecked);
  if Length(mIssues) = 0 then
  begin
    Exit;
  end;
  mLines := string.Join(sLineBreak, TAtlasSettingsValidation.Lines(mIssues));
  if HasError(mIssues) then
  begin
    MessageBox(Handle,
      PChar(TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.CheckErrors) + sLineBreak + sLineBreak +
      mLines), PChar(Caption), MB_ICONWARNING or MB_OK);
    Exit(False);
  end;
  Result := MessageBox(Handle,
    PChar(TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.CheckWarnings) + sLineBreak +
    sLineBreak + mLines), PChar(Caption), MB_ICONQUESTION or MB_YESNO) = IDYES;
end;

procedure TAtlasSettingsDialogFields.CheckClick(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := TCheckBox(Sender).Tag;
  if TCheckBox(Sender).Checked then
  begin
    FModel.SetValue(mIndex, 'true');
  end
  else
  begin
    FModel.SetValue(mIndex, 'false');
  end;
  UpdateState(mIndex);
end;

procedure TAtlasSettingsDialogFields.EditChange(Sender: TObject);
var
  mIndex, mNumber: Integer;
  mText: string;
begin
  mIndex := TEdit(Sender).Tag;
  mText := Trim(TEdit(Sender).Text);
  FRaw[mIndex] := mText;
  FRawValid[mIndex] := True;
  if mText = '' then
  begin
    FModel.SetValue(mIndex, '');
  end
  else if FModel.Fields[mIndex].Kind = TAtlasSettingKind.Text then
  begin
    FModel.SetValue(mIndex, TJsonText.Quote(mText));
  end
  else if TryStrToInt(mText, mNumber) then
  begin
    FModel.SetValue(mIndex, IntToStr(mNumber));
  end
  else
  begin
    FRawValid[mIndex] := False;
  end;
  UpdateState(mIndex);
end;

procedure TAtlasSettingsDialogFields.ComboChange(Sender: TObject);
var
  mIndex: Integer;
begin
  mIndex := TComboBox(Sender).Tag;
  if TComboBox(Sender).ItemIndex >= 0 then
  begin
    FModel.SetValue(mIndex, FModel.Fields[mIndex].Choices[TComboBox(Sender).ItemIndex]);
  end;
  UpdateState(mIndex);
end;

procedure TAtlasSettingsDialogFields.TextComboChange(Sender: TObject);
var
  mIndex, mChoice: Integer;
  mText, mJson: string;
begin
  mIndex := TComboBox(Sender).Tag;
  mText := Trim(TComboBox(Sender).Text);
  FRaw[mIndex] := mText;
  mJson := '';
  if mText <> '' then
  begin
    mJson := TJsonText.Quote(mText);
  end;
  // Eine Anzeige aus der Liste speichert ihren Wert ("Delphi 12 (23.0)" → "23.0"), sonst den Text.
  for mChoice := High(FTextChoices[mIndex]) downto 0 do
  begin
    if FTextChoices[mIndex][mChoice].Caption = mText then
    begin
      mJson := FTextChoices[mIndex][mChoice].Json;
    end;
  end;
  FModel.SetValue(mIndex, mJson);
  UpdateState(mIndex);
end;

procedure TAtlasSettingsDialogFields.MemoChange(Sender: TObject);
var
  mIndex: Integer;
  mLine: string;
  mList: TJSONArray;
begin
  mIndex := TMemo(Sender).Tag;
  mList := TJSONArray.Create;
  try
    for mLine in TMemo(Sender).Lines do
    begin
      if Trim(mLine) <> '' then
      begin
        mList.Add(Trim(mLine));
      end;
    end;
    if mList.Count = 0 then
    begin
      FModel.SetValue(mIndex, '');
    end
    else
    begin
      FModel.SetValue(mIndex, mList.ToJSON);
    end;
  finally
    mList.Free;
  end;
  UpdateState(mIndex);
end;

procedure TAtlasSettingsDialogFields.JsonChange(Sender: TObject);
var
  mIndex: Integer;
  mText: string;
begin
  mIndex := TMemo(Sender).Tag;
  mText := Trim(TMemo(Sender).Text);
  FRaw[mIndex] := mText;
  FRawValid[mIndex] := (mText = '') or IsJsonValue(mText);
  if mText = '' then
  begin
    FModel.SetValue(mIndex, '');
  end
  else if FRawValid[mIndex] then
  begin
    FModel.SetValue(mIndex, mText);
  end;
  // Mit seFont übergeht der Stil Font.Color: ungültiger Text zeichnet seine Farbe selbst.
  if FRawValid[mIndex] then
  begin
    TAtlasUiTheme.UseFontColor(TMemo(Sender), clDefault);
  end
  else
  begin
    TMemo(Sender).StyleElements := TMemo(Sender).StyleElements - [seFont];
    TMemo(Sender).Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  end;
  UpdateState(mIndex);
end;

procedure TAtlasSettingsDialogFields.BrowseClick(Sender: TObject);
var
  mIndex: Integer;
  mDialog: TSaveDialog;
begin
  mIndex := TButton(Sender).Tag;
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Filter := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.FileFilter);
    mDialog.Options := mDialog.Options - [ofOverwritePrompt];
    if FRaw[mIndex] <> '' then
    begin
      mDialog.FileName := FRaw[mIndex];
    end;
    if mDialog.Execute and (FFileEdits[mIndex] <> nil) then
    begin
      FFileEdits[mIndex].Text := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasSettingsDialogFields.ResetClick(Sender: TObject);
begin
  ResetValue(TButton(Sender).Tag);
  // Nicht im Klick des Knopfs neu aufbauen: ShowPage gibt ihn frei.
  TAtlasMainThread.ForceQueue(TAtlasFeature.Settings,
    procedure
    begin
      ShowCurrent;
    end);
end;

procedure TAtlasSettingsDialogFields.SetOnChoices(const AValue: TAtlasSettingChoicesFunc);
begin
  FOnChoices := AValue;
  ShowCurrent;
end;

function TAtlasSettingsDialogFields.ChoicesOf(AIndex: Integer): TArray<TAtlasSettingChoice>;
begin
  Result := nil;
  if Assigned(FOnChoices) then
  begin
    Result := FOnChoices(FModel.Fields[AIndex].Path);
  end;
  // Beispiele aus dem Schema als Vorschläge (encoding, config …), wenn die IDE nichts liefert.
  if (Length(Result) = 0) and (FModel.Fields[AIndex].Kind = TAtlasSettingKind.Text) then
  begin
    Result := TAtlasSettingChoices.FromTexts(FModel.Fields[AIndex].Examples);
  end;
end;

function TAtlasSettingsDialogFields.AddLabel(const AText: string; ATop: Integer): TLabel;
begin
  Result := TAtlasWrapLabel.Create(FBox);
  Result.Parent := FBox;
  Result.AutoSize := True;
  Result.SetBounds(FBox.ScaleValue(cIndent), ATop, FBox.ClientWidth - FBox.ScaleValue(cRowMargins),
    FBox.ScaleValue(cLineHeight));
  Result.Caption := AText;
end;

procedure TAtlasSettingsDialogFields.ClearBox;
var
  mIndex: Integer;
begin
  FBox.VertScrollBar.Position := 0;
  while FBox.ControlCount > 0 do
  begin
    FBox.Controls[0].Free;
  end;
  for mIndex := 0 to High(FStates) do
  begin
    FStates[mIndex] := nil;
    FResets[mIndex] := nil;
    FFileEdits[mIndex] := nil;
  end;
end;

procedure TAtlasSettingsDialogFields.UpdateState(AIndex: Integer);
var
  mText: string;
begin
  if FStates[AIndex] = nil then
  begin
    Exit;
  end;
  case FModel.Origin(AIndex) of
    TAtlasSettingOrigin.Project:
      mText := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.FromProject);
    TAtlasSettingOrigin.Global:
      if FModel.Global then
      begin
        mText := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.FromGlobal);
      end
      else
      begin
        mText := TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.InheritedValue,
          [Copy(TAtlasSettingsSchema.Display(FModel.Inherited_(AIndex)), 1, cValuePreviewLength)]);
      end;
  else
    if FModel.Fields[AIndex].DefaultJson <> '' then
    begin
      mText := TAtlasFileDialogStrings.Fmt(TAtlasFileDialogTextId.DefaultValue,
        [Copy(TAtlasSettingsSchema.Display(FModel.Fields[AIndex].DefaultJson), 1, cValuePreviewLength)]);
    end
    else
    begin
      mText := TAtlasFileDialogStrings.Text(TAtlasFileDialogTextId.DefaultNone);
    end;
  end;
  FStates[AIndex].Caption := mText;
  if FResets[AIndex] <> nil then
  begin
    FResets[AIndex].Enabled := FModel.Current(AIndex) <> '';
  end;
end;

procedure TAtlasSettingsDialogFields.ResetValue(AIndex: Integer);
begin
  FModel.Reset(AIndex);
  FRaw[AIndex] := '';
  FRawValid[AIndex] := True;
end;

function TAtlasSettingsDialogFields.HasRuleEditor: Boolean;
begin
  Result := False;
end;

function TAtlasSettingsDialogFields.AddRuleTable(ATop: Integer; const AGroup: string): Integer;
begin
  Result := ATop;
end;

function TAtlasSettingsDialogFields.StateText(const APath: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := FModel.IndexOf(APath);
  if (mIndex >= 0) and (FStates[mIndex] <> nil) then
  begin
    Result := FStates[mIndex].Caption;
  end;
end;

{ TAtlasProjectSettingsDialog }

constructor TAtlasProjectSettingsDialog.CreateDialog(AOwner: TComponent; AModel: TAtlasSettingsModel;
  const AFileName: string);
begin
  inherited CreateFields(AOwner, AModel, AFileName);
  ValuesReady;
  if Length(FPageNodes) > 0 then
  begin
    SelectNode(FPageNodes[0]);
  end;
end;

procedure TAtlasProjectSettingsDialog.ShowGroup(AGroup: Integer);
begin
  // Ohne Regel-Editor gibt es keine Gruppenknoten.
end;

procedure TAtlasProjectSettingsDialog.ValuesReady;
begin
  // Ohne Regel-Editor nichts zu lesen.
end;

function TAtlasProjectSettingsDialog.SelectRule(const AId: string): Boolean;
begin
  Result := False;
end;

end.
