/// <summary>Regel-Editor der Seite „Prüfregeln“: Suche, Gruppe, Tabelle der Regeln und Einzelheiten der markierten
/// Regel.</summary>
/// <remarks>
/// Regel-Editor der Seite „Prüfregeln“ (#909): ersetzt die frühere Regeltabelle
/// des Projektdialogs und steht in Tools › Optionen › Atlas › Prüfregeln im
/// Hauptknoten (alle Regeln mit Suche) und in je einem Knoten pro Gruppe.
///   - Oben die Suche über Name, ID und Kategorie (nur ohne feste Gruppe) und die
///     Auswahl der Gruppe, darunter der Hauptschalter „Regeln der Gruppe … prüfen“
///     ("group:&lt;gruppe&gt;": "off"). Aus sperrt die Tabelle und alle Felder. In der
///     Gruppe „Compiler vorab“ darunter „Regeln der Stufe T prüfen“ (#1024,
///     "group:compiler": {"typeLevel": "off"}).
///   - Tabelle: Schalter an/aus, Regel-ID, Name, Kategorie bzw. Gruppe,
///     Schweregrad, Ausnahmen. Werte der anderen Ebene stehen als „(global: …)“.
///   - Unter der Tabelle die markierte Regel: Name, Marke „Experimentell“ (#834),
///     Katalogtext, Schweregrad (Vorgabe, Error, Warnung, Info, Hinweis, aus),
///     Ausnahmen ("exclude"), Optionen nach Typ (Zahl, Schalter, Text, Liste,
///     JSON, Tabelle von Objekten #1133) und die Beispiele falsch und richtig.
///   - Neben dem Schweregrad „Folgen prüfen …“ (#2602), sobald PreviewButton.OnPreview gesetzt ist: Der Editor
///     meldet die Regel und ihren Eintrag, wie er nach dem Einschalten unter "rules" stünde; Probelauf und Dialog
///     liegen beim Besitzer. EnableRule schaltet die Regel danach ein.
///   - Unter der Beschreibung der Hinweis „Widerspruch mit einer Einstellung“ (#2612), wenn der Besitzer über
///     ConflictBar.Finder einen Widerspruch der markierten Regel meldet (TAtlasRulesConflictBar). „setzen“ und
///     „Ignorieren“ bearbeitet der Besitzer über ConflictBar.OnSetValue/OnIgnore; SetRuleOption gleicht eine Option an.
/// Reine VCL; die Logik der Tabelle kommt über IAtlasRuleTable (Table). Der Editor kennt weder Dateien
/// noch Server: Er bekommt den Katalog und den Wert von "rules" und meldet
/// Änderungen über OnChange; RulesJson ist der neue Wert. Tabelle und Auswahl-
/// listen brauchen ein Fenster und werden erst mit Handle gefüllt (CreateWnd).
/// Aufbau als Klassenkette: TAtlasRulesLayout (Stapeln, Höhe) → TAtlasRulesTable
/// (Suche, Gruppe, Hauptschalter, Tabelle) → TAtlasRulesDetailsView (markierte
/// Regel, Optionen, Beispiele) → TAtlasRulesEditor (Zustand, Ereignisse).</remarks>
unit Atlas.IDE.Rules.RuleEditor.Hosting.Editor;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Math,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Vcl.ExtCtrls,
  Vcl.Grids,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Hosting.Conflict;

type
  /// <summary>„Folgen prüfen …“ der Regel ARuleId (#2602): AEntryJson ist ihr Eintrag unter "rules" wie nach dem
  /// Einschalten (JSON-Text, '' = ohne Eintrag).</summary>
  TAtlasRulePreviewEvent = procedure(Sender: TObject; const ARuleId, AEntryJson: string) of object;

  /// <summary>Knopf „Folgen prüfen …“: sichtbar, solange OnPreview gesetzt ist.</summary>
  TAtlasRulesPreviewButton = class(TButton)
  private
    FOnPreview: TAtlasRulePreviewEvent;
    /// <summary>Ereignis setzen; der Knopf ist nur mit Ereignis sichtbar.</summary>
    procedure SetOnPreview(const AValue: TAtlasRulePreviewEvent);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>„Folgen prüfen“ gedrückt; ohne Ereignis ist der Knopf verborgen.</summary>
    property OnPreview: TAtlasRulePreviewEvent read FOnPreview write SetOnPreview;
  end;

  /// <summary>Behälter ohne Rahmen und Beschriftung (Zeilen und Bereiche des Editors).</summary>
  TAtlasRulesBox = class(TCustomPanel)
  public
    constructor Create(AOwner: TComponent); override;
  end;

  /// <summary>Stapelt die Steuerelemente des Editors von oben nach unten und hält die Höhe am Inhalt.</summary>
  TAtlasRulesLayout = class(TCustomPanel)
  private
    FNextTop: Integer;
    /// <summary>Alle über Stack gestapelten Steuerelemente in Aufbaureihenfolge (#1296).</summary>
    FStacked: TArray<TControl>;
  protected
    /// <summary>Bereich der markierten Regel; legt TAtlasRulesDetailsView an.</summary>
    FDetails: TAtlasRulesBox;
    /// <summary>Beschriftung mit ACaption in AParent anlegen und einreihen.</summary>
    function AddLabel(AParent: TWinControl; const ACaption: string): TLabel;
    /// <summary>Schreibgeschütztes Feld in fester Schrift in AParent anlegen und einreihen.</summary>
    function AddMemo(AParent: TWinControl): TMemo;
    /// <summary>Höhe nach Zeilenzahl, damit das Beispiel ganz zu sehen ist.</summary>
    procedure FitMemo(AMemo: TMemo);
    /// <summary>AControl oben in AParent unter die bisherigen (alTop ordnet nach Top).</summary>
    procedure Stack(AParent: TWinControl; AControl: TControl);
    /// <summary>Steuerelemente in Aufbaureihenfolge neu durchnummerieren, damit eingeblendete an ihrem Platz
    /// bleiben.</summary>
    procedure Restack;
    /// <summary>AutoSize regelt nur die Höhe; die Breite gibt der Behälter vor (Align oder SetBounds mit
    /// Anker). Sonst schrumpft der Editor ohne Align auf die Breite eines leeren Panels, weil alle Kinder alTop
    /// sind (Projektdialog). Die angefragte Breite bleibt: CheckNewSize fragt mit der neuen Breite, die alte
    /// (Width) hielt jedes SetBounds auf den 185 Pixeln eines frischen Panels.</summary>
    function CanAutoSize(var NewWidth, NewHeight: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Bereich der Einzelheiten.</summary>
    property Details: TAtlasRulesBox read FDetails;
  end;

  /// <summary>Oberer Teil: Suche, Gruppenauswahl, Hauptschalter, Stufe T, Stand und Tabelle der Regeln.</summary>
  TAtlasRulesTable = class(TAtlasRulesLayout)
  private
    FTable: IAtlasRuleTable;
    FTopBar: TAtlasRulesBox;
    FSearchBar: TAtlasFilterBar;
    FSearch: TEdit;
    FGroupChoice: TComboBox;
    FMaster: TCheckBox;
    FTypeLevel: TCheckBox;
    FStatus: TLabel;
    FList: TListView;
  protected
    FFixedGroup: string;
    /// <summary>Felder werden gerade gefüllt: Änderungen nicht zurückschreiben.</summary>
    FFilling: Boolean;
    /// <summary>Feste Gruppe oder die gewählte; '' = alle.</summary>
    function Group: string;
    /// <summary>Feste Gruppe setzen: ohne Suche und Gruppenauswahl, die Spalte zeigt die Kategorie.</summary>
    procedure ShowFixedGroup(const AValue: string);
    /// <summary>Hauptschalter und Stufe T nach der Gruppe und dem Wert von "rules".</summary>
    procedure ShowMaster(const ARulesJson: string);
    /// <summary>Stand über der Tabelle; '' blendet ihn aus.</summary>
    procedure ShowStatus(const AText: string);
    /// <summary>Auswahl der Gruppe einmal mit „Alle Gruppen“ und den Gruppen füllen.</summary>
    procedure FillGroups;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Suchfeld.</summary>
    property Search: TEdit read FSearch;
    /// <summary>Auswahl der Gruppe.</summary>
    property GroupChoice: TComboBox read FGroupChoice;
    /// <summary>Hauptschalter „Regeln der Gruppe … prüfen“.</summary>
    property Master: TCheckBox read FMaster;
    /// <summary>Stufe T der Gruppe „Compiler vorab“ (#1024); nur in dieser Gruppe sichtbar.</summary>
    property TypeLevel: TCheckBox read FTypeLevel;
    /// <summary>Statuszeile der Tabelle.</summary>
    property Status: TLabel read FStatus;
    /// <summary>Tabelle der Regeln.</summary>
    property List: TListView read FList;
    /// <summary>Logik der Regeltabelle; setzt der Ersteller vor SetRules (Shell bzw. Test).</summary>
    property Table: IAtlasRuleTable read FTable write FTable;
  end;

  /// <summary>Unterer Teil: Name, Marke, Beschreibung, Schweregrad, Ausnahmen, Optionen und Beispiele der
  /// markierten Regel.</summary>
  TAtlasRulesDetailsView = class(TAtlasRulesTable)
  private
    FTitle: TLabel;
    FMark: TLabel;
    FDescription: TLabel;
    FConflictBar: TAtlasRulesConflictBar;
    FSeverityRow: TAtlasRulesBox;
    FSeverity: TComboBox;
    FPreviewButton: TAtlasRulesPreviewButton;
    FExcludeLabel: TLabel;
    FExclude: TEdit;
    FOptionsTitle: TLabel;
    FOptionsBox: TAtlasRulesBox;
    FOptionControls: TArray<TControl>;
    FInvalid: TLabel;
    FBadLabel: TLabel;
    FBad: TMemo;
    FGoodLabel: TLabel;
    FGood: TMemo;
    /// <summary>Felder für die Optionen der Regel ARow neu anlegen.</summary>
    procedure BuildOptions(const ARow: TAtlasRuleRow);
    /// <summary>Tabelle der Option AOption (Art "object-list", #1133) in ALine; Tag = AIndex.</summary>
    function BuildTable(ALine: TWinControl; const AOption: TAtlasRuleOption; AIndex: Integer): TControl;
  protected
    /// <summary>Regel ARow zeigen (APresent False: keine markiert); AOverriding nennt die Gegenregel (#1025).
    /// </summary>
    procedure ShowRow(const ARow: TAtlasRuleRow; APresent: Boolean; const AOverriding: string);
    /// <summary>Auswahl des Schweregrads einmal füllen.</summary>
    procedure FillSeverities;
    /// <summary>Hauptschalter aus: Tabelle und alle Felder gesperrt (wie #890); ohne Auswahl nur die
    /// Beschreibung.</summary>
    procedure SetEditable(AOn, ASelected: Boolean);
    /// <summary>Eingabe in einem Feld einer Option (Tag = Index der Option).</summary>
    procedure OptionChange(Sender: TObject); virtual; abstract;
    /// <summary>Eingabe in der Tabelle einer Option (Tag = Index der Option).</summary>
    procedure OptionTableEdit(Sender: TObject; ACol, ARow: Integer; const AValue: string); virtual; abstract;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Name der Regel.</summary>
    property TitleLabel: TLabel read FTitle;
    /// <summary>Markierung der Regel (etwa übersteuert).</summary>
    property MarkLabel: TLabel read FMark;
    /// <summary>Beschreibung der Regel.</summary>
    property DescriptionLabel: TLabel read FDescription;
    /// <summary>Hinweis „Widerspruch mit einer Einstellung“ (#2612); sichtbar nur mit einem Widerspruch, den sein
    /// Finder für die markierte Regel meldet.</summary>
    property ConflictBar: TAtlasRulesConflictBar read FConflictBar;
    /// <summary>Auswahl des Schweregrads.</summary>
    property SeverityChoice: TComboBox read FSeverity;
    /// <summary>„Folgen prüfen …“ (#2602); nur sichtbar, wenn der Besitzer PreviewButton.OnPreview setzt.</summary>
    property PreviewButton: TAtlasRulesPreviewButton read FPreviewButton;
    /// <summary>Pfadausnahmen der Regel.</summary>
    property ExcludeEdit: TEdit read FExclude;
    /// <summary>Felder der Optionen.</summary>
    property OptionControls: TArray<TControl> read FOptionControls;
    /// <summary>Hinweis auf eine ungültige Eingabe.</summary>
    property InvalidLabel: TLabel read FInvalid;
    /// <summary>Überschrift der Optionen.</summary>
    property OptionsTitleLabel: TLabel read FOptionsTitle;
    /// <summary>Bereich der Optionen.</summary>
    property OptionsBox: TAtlasRulesBox read FOptionsBox;
    /// <summary>Überschrift des Beispiels „Falsch“.</summary>
    property BadLabel: TLabel read FBadLabel;
    /// <summary>Überschrift des Beispiels „Richtig“.</summary>
    property GoodLabel: TLabel read FGoodLabel;
    /// <summary>Beispiel „Falsch“.</summary>
    property BadMemo: TMemo read FBad;
    /// <summary>Beispiel „Richtig“.</summary>
    property GoodMemo: TMemo read FGood;
  end;

  TAtlasRulesEditor = class(TAtlasRulesDetailsView)
  private
    FCatalog: TJSONValue;
    FRulesJson: string;
    FOtherRulesJson: string;
    FRows: TArray<TAtlasRuleRow>;
    /// <summary>Zeilen der Tabelle als Index in FRows.</summary>
    FVisible: TArray<Integer>;
    FLoaded: Boolean;
    FDirty: Boolean;
    FSelectedId: string;
    FOnChange: TNotifyEvent;
    /// <summary>Index der Regel AId in den Zeilen; -1 ohne.</summary>
    function RowOf(const AId: string): Integer;
    /// <summary>Index der markierten Regel in den Zeilen; -1 ohne Auswahl.</summary>
    function SelectedRow: Integer;
    /// <summary>Lässt der Filter (Gruppe, Suche) die Zeile ARow (Index in FRows) stehen?</summary>
    function RowShown(ARow: Integer): Boolean;
    /// <summary>Tabelle nach Gruppe und Suche neu füllen; die markierte Regel bleibt markiert.</summary>
    procedure Refill;
    /// <summary>Einzelheiten der markierten Regel zeigen.</summary>
    procedure ShowDetails;
    /// <summary>Neuen Wert ARulesJson von "rules" übernehmen und die Zeilen nachführen, ohne Fokus und Eingabe zu
    /// verlieren.</summary>
    procedure Apply(const ARulesJson: string);
    /// <summary>Feste Gruppe setzen und die Tabelle neu füllen.</summary>
    procedure SetFixedGroup(const AValue: string);
    /// <summary>Suche oder Gruppenauswahl geändert.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Hauptschalter der Gruppe geändert.</summary>
    procedure MasterClick(Sender: TObject);
    /// <summary>Schalter „typeLevel“ der Gruppe geändert.</summary>
    procedure TypeLevelClick(Sender: TObject);
    /// <summary>Regel markiert: Einzelheiten zeigen.</summary>
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Haken einer Regel geändert: Regel ein- oder ausschalten.</summary>
    procedure ListChecked(Sender: TObject; Item: TListItem);
    /// <summary>Schweregrad der markierten Regel geändert.</summary>
    procedure SeverityChange(Sender: TObject);
    /// <summary>Pfadausnahmen der markierten Regel geändert.</summary>
    procedure ExcludeChange(Sender: TObject);
    /// <summary>„Folgen prüfen“ für die markierte Regel mit dem Eintrag, den das Einschalten schreiben würde.</summary>
    procedure PreviewClick(Sender: TObject);
  protected
    procedure OptionChange(Sender: TObject); override;
    procedure OptionTableEdit(Sender: TObject; ACol, ARow: Integer; const AValue: string); override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Katalog (atlas.server.settingsCatalog, bleibt beim Aufrufer und muss leben, solange der Editor
    /// lebt; nil ohne Server), Wert von "rules" der bearbeiteten Datei und der anderen Ebene (im Projekt die
    /// globale Datei, sonst '').</summary>
    procedure SetRules(ACatalog: TJSONValue; const ARulesJson, AOtherRulesJson: string);
    /// <summary>„Regelkatalog wird geladen …“ bis SetRules.</summary>
    procedure ShowLoading;
    /// <summary>Markiert die Regel AId (setzt Suche und Gruppenauswahl zurück, wenn sie sie verbergen);
    /// False ohne sie.</summary>
    function SelectRule(const AId: string): Boolean;
    /// <summary>Schweregrad der Regel AId setzen ('' = Vorgabe), ohne sie zu markieren; False ohne sie.</summary>
    function SetRuleSeverity(const AId, ASeverity: string): Boolean;
    /// <summary>Gruppe abgeschaltet ("group:&lt;gruppe&gt;": "off")?</summary>
    function GroupOff: Boolean;
    /// <summary>Gibt es die Regel AId in der Tabelle?</summary>
    function HasRule(const AId: string): Boolean;
    /// <summary>Regel AId einschalten wie über den Haken in der Tabelle (eine eingeschaltete bleibt, wie sie ist);
    /// False ohne die Regel.</summary>
    function EnableRule(const AId: string): Boolean;
    /// <summary>Option AOption der Regel AId auf AValueJson setzen wie über das Feld der Option (gleich der Vorgabe:
    /// Option entfernen); False ohne die Regel (#2612).</summary>
    function SetRuleOption(const AId, AOption, AValueJson: string): Boolean;
    /// <summary>Feste Gruppe (Knoten der Optionsseite); '' = alle Regeln mit Suche und Gruppenauswahl.
    /// </summary>
    property FixedGroup: string read FFixedGroup write SetFixedGroup;
    /// <summary>Aktueller Wert von "rules" als JSON-Text.</summary>
    property RulesJson: string read FRulesJson;
    /// <summary>Zeilen der Tabelle.</summary>
    property Rows: TArray<TAtlasRuleRow> read FRows;
    /// <summary>Wert von "rules" geändert.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    /// <summary>Höhe oder Breite geändert; die Höhe folgt dem Inhalt der markierten Regel (#1296).</summary>
    property OnResize;
  end;

/// <summary>Beschriftung der Gruppe AGroup (Kennung des Katalogs) in der Sprache der Oberfläche.</summary>
function AtlasRuleGroupCaption(const AGroup: string): string;

implementation

uses
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  System.StrUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RuleEditor.Hosting.Texts,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Theme.Service;

const
  cGap = 6;
  cListHeight = 230;
  /// <summary>Einrückung des Kästchens für die Typebene unter der Auswahl.</summary>
  cSubIndent = 18;
  /// <summary>Höhe der Beispiel-Memos bei kurzen Beispielen.</summary>
  cMinMemoHeight = 72;
  /// <summary>Weitere Maße in logischen Pixeln: Beschriftung vor Auswahl und Optionen, Auswahlfelder, Leiste oben,
  /// Kästchen, Zeile einer Option, Tabelle einer Option und ihre Spalten, Rand unter den Zeilen eines Memos.</summary>
  cCaptionWidth = 160;
  cChoiceWidth = 200;
  cPreviewWidth = 150;
  cTopBarHeight = 26;
  cCheckHeight = 20;
  cOptionRowHeight = 24;
  cTableHeight = 150;
  cTableColumnWidth = 120;
  cMemoPadding = 8;
  /// <summary>Zeilenhöhe eines Memos: fünf Viertel der Schrifthöhe.</summary>
  cLineSpacing = 5;
  cLineSpacingOf = 4;
  /// <summary>Abstand der Top-Werte gestapelter bzw. der Zeilen von Optionen: hält nur die Reihenfolge.</summary>
  cStackStep = 1000;
  cOptionOrderStep = 30;
  /// <summary>Farben wie im Fenster „Regel erklären“: Hinweis „experimentell“, schlechtes und gutes Beispiel.
  /// </summary>
  cMarkColor = $000080C0;
  cBadColor = $003C3CD8;
  cGoodColor = $0050A030;
  /// <summary>Auswahl des Schweregrads; Eintrag 0 ist die Vorgabe.</summary>
  cSeverityValues: array[0..5] of string = ('', 'error', 'warning', 'info', 'hint', 'off');
  cGroupTexts: array[0..14] of TAtlasRulesEditorTextId =
    (TAtlasRulesEditorTextId.RulesGroupFindBugs, TAtlasRulesEditorTextId.RulesGroupExceptions,
    TAtlasRulesEditorTextId.RulesGroupThreads, TAtlasRulesEditorTextId.RulesGroupDatabase,
    TAtlasRulesEditorTextId.RulesGroupCompiler, TAtlasRulesEditorTextId.RulesGroupRobustness,
    TAtlasRulesEditorTextId.RulesGroupMigration, TAtlasRulesEditorTextId.RulesGroupPerformance,
    TAtlasRulesEditorTextId.RulesGroupSecurity, TAtlasRulesEditorTextId.RulesGroupComponents,
    TAtlasRulesEditorTextId.RulesGroupForms, TAtlasRulesEditorTextId.RulesGroupArchitecture,
    TAtlasRulesEditorTextId.RulesGroupStyle, TAtlasRulesEditorTextId.RulesGroupPackages,
    TAtlasRulesEditorTextId.RulesGroupInternal);

{ TAtlasRulesPreviewButton }

constructor TAtlasRulesPreviewButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Align := alLeft;
  AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(Self, cGap, 0, 0, 0);
  Width := ScaleValue(cPreviewWidth);
  Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesPreview);
  Hint := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesPreviewHint);
  ShowHint := True;
  Visible := False;
end;

procedure TAtlasRulesPreviewButton.SetOnPreview(const AValue: TAtlasRulePreviewEvent);
begin
  FOnPreview := AValue;
  Visible := Assigned(FOnPreview);
end;

{ TAtlasRulesBox }

constructor TAtlasRulesBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
end;

function AtlasRuleGroupCaption(const AGroup: string): string;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(cAtlasRuleGroupIds) do
  begin
    if SameText(cAtlasRuleGroupIds[mIndex], AGroup) then
    begin
      Exit(TAtlasRulesEditorStrings.Text(cGroupTexts[mIndex]));
    end;
  end;
  Result := AGroup;
end;


function SeverityCaption(const ASeverity: string): string;
const
  cSeverities: array[0..5] of string = ('error', 'warning', 'info', 'information', 'hint', 'off');
  cTexts: array[0..5] of TAtlasRulesEditorTextId = (
    TAtlasRulesEditorTextId.RulesSeverityError, TAtlasRulesEditorTextId.RulesSeverityWarning,
    TAtlasRulesEditorTextId.RulesSeverityInfo, TAtlasRulesEditorTextId.RulesSeverityInfo,
    TAtlasRulesEditorTextId.RulesSeverityHint, TAtlasRulesEditorTextId.RulesSeverityOff);
var
  mIndex: Integer;
begin
  Result := ASeverity;
  mIndex := IndexText(ASeverity, cSeverities);
  if mIndex >= 0 then
  begin
    Result := TAtlasRulesEditorStrings.Text(cTexts[mIndex]);
  end;
end;

/// <summary>Spalte Schweregrad: eingestellt, sonst „Vorgabe (…)“; ein Wert der anderen Ebene steht dahinter als
/// „(global: …)“.</summary>
function SeverityColumn(const ARow: TAtlasRuleRow): string;
begin
  if ARow.Severity <> '' then
  begin
    Result := SeverityCaption(ARow.Severity);
  end
  else
  begin
    Result := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesSeverityDefault,
      [SeverityCaption(ARow.DefaultSeverity)]);
  end;
  if ARow.GlobalSeverity <> '' then
  begin
    Result := Result + ' ' + TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesGlobal,
      [SeverityCaption(ARow.GlobalSeverity)]);
  end;
end;

/// <summary>Zeile der Tabelle; mit fester Gruppe steht in der dritten Spalte die Kategorie.</summary>
procedure FillItem(AItem: TListItem; const ARow: TAtlasRuleRow; AFixedGroup: Boolean; const ATable: IAtlasRuleTable);
begin
  AItem.Caption := ARow.Id;
  AItem.SubItems.Clear;
  AItem.SubItems.Add(ARow.Name);
  if AFixedGroup then
  begin
    AItem.SubItems.Add(ARow.Category);
  end
  else
  begin
    AItem.SubItems.Add(AtlasRuleGroupCaption(ARow.Group));
  end;
  AItem.SubItems.Add(SeverityColumn(ARow));
  AItem.SubItems.Add(ATable.ListText(ARow.Exclude));
  AItem.Checked := ARow.Enabled;
end;

/// <summary>Eintrag der Auswahl des Schweregrads für ARow; 0 = Vorgabe.</summary>
function SeverityIndex(const ARow: TAtlasRuleRow): Integer;
var
  mValue: Integer;
begin
  Result := 0;
  for mValue := 1 to High(cSeverityValues) do
  begin
    if SameText(cSeverityValues[mValue], ARow.Severity) or
      (SameText(ARow.Severity, 'information') and (cSeverityValues[mValue] = 'info')) then
    begin
      Result := mValue;
    end;
  end;
end;

/// <summary>Schweregrad nach dem Haken in der Tabelle: aus "off"; an die Vorgabe, wenn sie meldet, sonst Warnung.
/// </summary>
function CheckedSeverity(const ARow: TAtlasRuleRow; AChecked: Boolean): string;
begin
  Result := 'off';
  if AChecked then
  begin
    Result := '';
    if SameText(ARow.DefaultSeverity, 'off') or SameText(ARow.GlobalSeverity, 'off') then
    begin
      Result := 'warning';
    end;
  end;
end;

/// <summary>Text über der Tabelle: lädt, kein Katalog, keine Regel; '' sonst.</summary>
function StatusText(ALoaded, AHasCatalog, AEmpty: Boolean): string;
begin
  Result := '';
  if not ALoaded then
  begin
    Result := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesLoading);
  end
  else if not AHasCatalog then
  begin
    Result := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesNoCatalog);
  end
  else if AEmpty then
  begin
    Result := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesEmpty);
  end;
end;

/// <summary>AControl und alle Kinder sperren bzw. freigeben.</summary>
procedure SetTreeEnabled(AControl: TControl; AEnabled: Boolean);
var
  mIndex: Integer;
begin
  AControl.Enabled := AEnabled;
  if AControl is TWinControl then
  begin
    for mIndex := 0 to TWinControl(AControl).ControlCount - 1 do
    begin
      SetTreeEnabled(TWinControl(AControl).Controls[mIndex], AEnabled);
    end;
  end;
end;

/// <summary>Zellen der Tabelle AGrid ohne Kopfzeile.</summary>
function GridCells(AGrid: TStringGrid): TArray<TArray<string>>;
var
  mRow, mCol: Integer;
  mLine: TArray<string>;
begin
  Result := nil;
  for mRow := AGrid.FixedRows to AGrid.RowCount - 1 do
  begin
    mLine := nil;
    for mCol := 0 to AGrid.ColCount - 1 do
    begin
      mLine := mLine + [AGrid.Cells[mCol, mRow]];
    end;
    Result := Result + [mLine];
  end;
end;

/// <summary>Kästchen für eine Option vom Typ boolean.</summary>
function NewOptionCheck(AOwner: TComponent; ALine: TWinControl; const AOption: TAtlasRuleOption;
  const AText: string; AOnClick: TNotifyEvent): TControl;
var
  mCheck: TCheckBox;
begin
  mCheck := TCheckBox.Create(AOwner);
  mCheck.Parent := ALine;
  mCheck.Align := alClient;
  mCheck.Caption := AOption.Name;
  mCheck.Hint := AOption.Description;
  mCheck.ShowHint := AOption.Description <> '';
  mCheck.Checked := SameText(AText, 'true');
  mCheck.OnClick := AOnClick;
  Result := mCheck;
end;

/// <summary>Beschriftung und Feld für eine Option (Zahl, Text, Liste, JSON).</summary>
function NewOptionEdit(AOwner: TComponent; ALine: TWinControl; const AOption: TAtlasRuleOption;
  const AText: string; AOnChange: TNotifyEvent): TControl;
var
  mCaption: TLabel;
  mEdit: TEdit;
begin
  mCaption := TLabel.Create(AOwner);
  mCaption.Parent := ALine;
  mCaption.Align := alLeft;
  mCaption.AutoSize := False;
  mCaption.Width := mCaption.ScaleValue(cCaptionWidth);
  mCaption.Layout := tlCenter;
  mCaption.ShowAccelChar := False;
  mCaption.Caption := AOption.Name + ':';
  mCaption.Hint := AOption.Description;
  mCaption.ShowHint := AOption.Description <> '';
  mEdit := TEdit.Create(AOwner);
  mEdit.Parent := ALine;
  mEdit.Align := alClient;
  mEdit.Text := AText;
  mEdit.NumbersOnly := SameText(AOption.Kind, 'integer');
  mEdit.Hint := AOption.Description;
  mEdit.ShowHint := AOption.Description <> '';
  mEdit.OnChange := AOnChange;
  Result := mEdit;
end;

{ TAtlasRulesLayout }

constructor TAtlasRulesLayout.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  AutoSize := True;
  FNextTop := 0;
end;

function TAtlasRulesLayout.CanAutoSize(var NewWidth, NewHeight: Integer): Boolean;
var
  mRequested: Integer;
begin
  mRequested := NewWidth;
  Result := inherited CanAutoSize(NewWidth, NewHeight);
  NewWidth := mRequested;
end;

function TAtlasRulesLayout.AddLabel(AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
  Stack(AParent, Result);
end;

function TAtlasRulesLayout.AddMemo(AParent: TWinControl): TMemo;
begin
  Result := TMemo.Create(Self);
  Result.ReadOnly := True;
  Result.ScrollBars := ssHorizontal;
  Result.WordWrap := False;
  Result.Font.Name := 'Consolas';
  Result.Height := Result.ScaleValue(cMinMemoHeight);
  Stack(AParent, Result);
end;

procedure TAtlasRulesLayout.FitMemo(AMemo: TMemo);
const
  cMaxLines = 20;
var
  mLines, mLineHeight: Integer;
  mBars: System.UITypes.TScrollStyle;
begin
  // Das ganze Beispiel zeigen statt vier Zeilen mit Rollbalken; sehr lange Beispiele bleiben rollbar.
  mLines := EnsureRange(AMemo.Lines.Count, 1, cMaxLines);
  mLineHeight := MulDiv(Abs(AMemo.Font.Height), cLineSpacing, cLineSpacingOf);
  mBars := ssHorizontal;
  if AMemo.Lines.Count > cMaxLines then
  begin
    mBars := ssBoth;
  end;
  // Nur bei Änderung: ScrollBars legt das Fenster des Memos neu an.
  if AMemo.ScrollBars <> mBars then
  begin
    AMemo.ScrollBars := mBars;
  end;
  // Nie kleiner als bisher: Kurze Beispiele behalten ihre gewohnte Höhe.
  AMemo.Height := Max(AMemo.ScaleValue(cMinMemoHeight),
    mLines * mLineHeight + GetSystemMetrics(SM_CYHSCROLL) + AMemo.ScaleValue(cMemoPadding));
end;

procedure TAtlasRulesLayout.Stack(AParent: TWinControl; AControl: TControl);
begin
  // Ein Zähler für alle Behälter: Nur die Reihenfolge innerhalb eines Behälters zählt.
  Inc(FNextTop, cStackStep);
  AControl.Parent := AParent;
  AControl.Align := alTop;
  AControl.AlignWithMargins := True;
  AControl.Top := FNextTop;
  FStacked := FStacked + [AControl];
end;

procedure TAtlasRulesLayout.Restack;
var
  mControl: TControl;
  mNext: Integer;
begin
  // alTop ordnet nach Top. Ausgeblendete Steuerelemente behalten ihr Top aus dem Aufbau, das größer ist als das
  // der inzwischen ausgerichteten Geschwister; eingeblendet rutschten sie ans Ende (#1296). Darum alle in
  // Aufbaureihenfolge neu durchnummerieren, jedes hinter alle bisherigen. In Einerschritten: Mit 1000er-Schritten
  // kamen die Memos über 32767, dort kappt Windows ihre Koordinaten (die Beschriftungen ohne Fenster nicht), und
  // „Falsch“/„Richtig“ standen unter statt über ihrem Memo.
  mNext := FNextTop;
  DisableAlign;
  FDetails.DisableAlign;
  try
    for mControl in FStacked do
    begin
      Inc(mNext);
      mControl.Top := mNext;
    end;
  finally
    FDetails.EnableAlign;
    EnableAlign;
  end;
  // Höhe ausdrücklich nachziehen: Nach DisableAlign/EnableAlign rechnet AutoSize sie nicht neu, der Editor
  // behielt seine alte Höhe und überdeckte die Felder darunter (DialogRuleEditorPushesFieldsDown).
  FDetails.AdjustSize;
  AdjustSize;
end;

{ TAtlasRulesTable }

constructor TAtlasRulesTable.Create(AOwner: TComponent);
var
  mColumn: TListColumn;
  mIndex: Integer;
const
  cColumns: array[0..4] of TAtlasRulesEditorTextId = (
    TAtlasRulesEditorTextId.RulesColumnId, TAtlasRulesEditorTextId.RulesColumnName,
    TAtlasRulesEditorTextId.RulesColumnGroup, TAtlasRulesEditorTextId.RulesColumnSeverity,
    TAtlasRulesEditorTextId.RulesColumnExclude);
  cWidths: array[0..4] of Integer = (190, 220, 120, 150, 140);
begin
  inherited Create(AOwner);
  FTopBar := TAtlasRulesBox.Create(Self);
  FTopBar.Height := FTopBar.ScaleValue(cTopBarHeight);
  Stack(Self, FTopBar);
  FSearchBar := TAtlasFilterBar.Create(Self);
  FSearchBar.Parent := FTopBar;
  FSearchBar.Align := alClient;
  FSearchBar.Delay := 0;
  FSearch := FSearchBar.Edit;
  FSearch.TextHint := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesSearchHint);
  FGroupChoice := TComboBox.Create(Self);
  FGroupChoice.Parent := FTopBar;
  FGroupChoice.Align := alRight;
  FGroupChoice.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FGroupChoice, cGap, 0, 0, 0);
  FGroupChoice.Width := FGroupChoice.ScaleValue(cChoiceWidth);
  FGroupChoice.Style := csDropDownList;
  FMaster := TCheckBox.Create(Self);
  FMaster.Height := FMaster.ScaleValue(cCheckHeight);
  FMaster.Visible := False;
  Stack(Self, FMaster);
  FTypeLevel := TCheckBox.Create(Self);
  FTypeLevel.Height := FTypeLevel.ScaleValue(cCheckHeight);
  FTypeLevel.Visible := False;
  FTypeLevel.Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesTypeLevel);
  FTypeLevel.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FTypeLevel, cSubIndent, 0, 0, 0);
  Stack(Self, FTypeLevel);
  FStatus := AddLabel(Self, '');
  TAtlasUiTheme.UseFontColor(FStatus, clGrayText);
  FStatus.Visible := False;
  FList := TAtlasListView.Create(Self);
  FList.ViewStyle := vsReport;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.HideSelection := False;
  FList.Checkboxes := True;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung zu FVisible über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(FList);
  FList.Height := FList.ScaleValue(cListHeight);
  for mIndex := 0 to High(cColumns) do
  begin
    mColumn := FList.Columns.Add;
    mColumn.Caption := TAtlasRulesEditorStrings.Text(cColumns[mIndex]);
    mColumn.Width := FList.ScaleValue(cWidths[mIndex]);
  end;
  Stack(Self, FList);
end;

function TAtlasRulesTable.Group: string;
begin
  Result := FFixedGroup;
  if (Result = '') and (FGroupChoice.ItemIndex > 0) and
    (FGroupChoice.ItemIndex <= Length(cAtlasRuleGroupIds)) then
  begin
    Result := cAtlasRuleGroupIds[FGroupChoice.ItemIndex - 1];
  end;
end;

procedure TAtlasRulesTable.ShowFixedGroup(const AValue: string);
begin
  FFixedGroup := AValue;
  // Fester Knoten einer Gruppe: keine Suche und keine Gruppenauswahl; die Spalte zeigt die Kategorie.
  FTopBar.Visible := AValue = '';
  if AValue <> '' then
  begin
    FList.Columns[2].Caption := TAtlasStrings.Text(TAtlasTextId.ProblemsColumnCategory);
  end
  else
  begin
    FList.Columns[2].Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesColumnGroup);
  end;
end;

procedure TAtlasRulesTable.ShowMaster(const ARulesJson: string);
begin
  FMaster.Visible := Group <> '';
  FTypeLevel.Visible := SameText(Group, cAtlasRuleCompilerGroup);
  if Group = '' then
  begin
    Exit;
  end;
  FMaster.Caption := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesGroupMaster,
    [AtlasRuleGroupCaption(Group)]);
  FFilling := True;
  try
    FMaster.Checked := not FTable.GroupOff(ARulesJson, Group);
    FTypeLevel.Checked := not SameText(FTable.GroupOption(ARulesJson, Group, 'typeLevel'), 'off');
  finally
    FFilling := False;
  end;
end;

procedure TAtlasRulesTable.ShowStatus(const AText: string);
begin
  FStatus.Caption := AText;
  FStatus.Visible := AText <> '';
end;

procedure TAtlasRulesTable.FillGroups;
var
  mIndex: Integer;
begin
  if FGroupChoice.Items.Count > 0 then
  begin
    Exit;
  end;
  FGroupChoice.Items.BeginUpdate;
  try
    FGroupChoice.Items.Add(TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesAllGroups));
    for mIndex := 0 to High(cAtlasRuleGroupIds) do
    begin
      FGroupChoice.Items.Add(AtlasRuleGroupCaption(cAtlasRuleGroupIds[mIndex]));
    end;
  finally
    FGroupChoice.Items.EndUpdate;
  end;
  FGroupChoice.ItemIndex := 0;
end;

{ TAtlasRulesDetailsView }

constructor TAtlasRulesDetailsView.Create(AOwner: TComponent);
var
  mCaption: TLabel;
begin
  inherited Create(AOwner);
  FDetails := TAtlasRulesBox.Create(Self);
  FDetails.AutoSize := True;
  Stack(Self, FDetails);
  FTitle := AddLabel(FDetails, TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesNoSelection));
  FTitle.Font.Style := [fsBold];
  FMark := AddLabel(FDetails, TAtlasStrings.Text(TAtlasTextId.ProblemsExperimental));
  FMark.Font.Color := cMarkColor;
  FMark.Visible := False;
  FDescription := TAtlasWrapLabel.Create(Self);
  Stack(FDetails, FDescription);
  FConflictBar := TAtlasRulesConflictBar.Create(Self);
  FConflictBar.OnVisibleChanged := Restack;
  Stack(FDetails, FConflictBar);
  FSeverityRow := TAtlasRulesBox.Create(Self);
  FSeverityRow.Height := FSeverityRow.ScaleValue(cOptionRowHeight);
  Stack(FDetails, FSeverityRow);
  mCaption := TLabel.Create(Self);
  mCaption.Parent := FSeverityRow;
  mCaption.Align := alLeft;
  mCaption.Layout := tlCenter;
  mCaption.Width := mCaption.ScaleValue(cCaptionWidth);
  mCaption.AutoSize := False;
  mCaption.Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesSeverity);
  FSeverity := TComboBox.Create(Self);
  FSeverity.Parent := FSeverityRow;
  FSeverity.Align := alLeft;
  FSeverity.Width := FSeverity.ScaleValue(cChoiceWidth);
  FSeverity.Style := csDropDownList;
  FPreviewButton := TAtlasRulesPreviewButton.Create(Self);
  FPreviewButton.Parent := FSeverityRow;
  FExcludeLabel := AddLabel(FDetails, TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesExclude));
  FExclude := TEdit.Create(Self);
  Stack(FDetails, FExclude);
  FOptionsTitle := AddLabel(FDetails, TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesOptions));
  FOptionsTitle.Font.Style := [fsBold];
  FOptionsBox := TAtlasRulesBox.Create(Self);
  FOptionsBox.AutoSize := True;
  Stack(FDetails, FOptionsBox);
  FInvalid := AddLabel(FDetails, '');
  FInvalid.Font.Color := clRed;
  FInvalid.Visible := False;
  FBadLabel := AddLabel(FDetails, TAtlasStrings.Text(TAtlasTextId.ProblemsExplainBad));
  FBadLabel.Font.Color := cBadColor;
  FBad := AddMemo(FDetails);
  FGoodLabel := AddLabel(FDetails, TAtlasStrings.Text(TAtlasTextId.ProblemsExplainGood));
  FGoodLabel.Font.Color := cGoodColor;
  FGood := AddMemo(FDetails);
end;

procedure TAtlasRulesDetailsView.BuildOptions(const ARow: TAtlasRuleRow);
var
  mIndex: Integer;
  mOption: TAtlasRuleOption;
  mLine: TAtlasRulesBox;
  mControl: TControl;
begin
  for mControl in FOptionControls do
  begin
    mControl.Parent.Free;
  end;
  FOptionControls := nil;
  FOptionsTitle.Visible := Length(ARow.Options) > 0;
  for mIndex := 0 to High(ARow.Options) do
  begin
    mOption := ARow.Options[mIndex];
    mLine := TAtlasRulesBox.Create(Self);
    mLine.Parent := FOptionsBox;
    mLine.Align := alTop;
    mLine.AlignWithMargins := True;
    mLine.Height := mLine.ScaleValue(cOptionRowHeight);
    mLine.Top := mIndex * cOptionOrderStep;
    if SameText(mOption.Kind, 'boolean') then
    begin
      mControl := NewOptionCheck(Self, mLine, mOption, FTable.OptionText(mOption), OptionChange);
    end
    else if SameText(mOption.Kind, 'object-list') and (mOption.Columns <> nil) then
    begin
      mLine.Height := mLine.ScaleValue(cTableHeight);
      mControl := BuildTable(mLine, mOption, mIndex);
    end
    else
    begin
      mControl := NewOptionEdit(Self, mLine, mOption, FTable.OptionText(mOption), OptionChange);
    end;
    mControl.Tag := mIndex;
    FOptionControls := FOptionControls + [mControl];
  end;
end;

function TAtlasRulesDetailsView.BuildTable(ALine: TWinControl; const AOption: TAtlasRuleOption;
  AIndex: Integer): TControl;
var
  mCaption: TLabel;
  mGrid: TStringGrid;
  mCells: TArray<TArray<string>>;
  mRow, mCol: Integer;
begin
  mCaption := TLabel.Create(Self);
  mCaption.Parent := ALine;
  mCaption.Align := alTop;
  mCaption.ShowAccelChar := False;
  mCaption.Caption := AOption.Name + ':';
  mCaption.Hint := AOption.Description;
  mCaption.ShowHint := AOption.Description <> '';
  // Eine Zeile je Eintrag und unten eine leere für den nächsten; eine geleerte Zeile entfällt beim Speichern.
  mCells := FTable.TableCells(AOption);
  mGrid := TStringGrid.Create(Self);
  mGrid.Parent := ALine;
  mGrid.Align := alClient;
  mGrid.ColCount := Length(AOption.Columns);
  mGrid.RowCount := Length(mCells) + 2;
  mGrid.FixedCols := 0;
  mGrid.FixedRows := 1;
  mGrid.Options := mGrid.Options + [goEditing, goTabs, goColSizing, goThumbTracking];
  mGrid.Hint := AOption.Description;
  mGrid.ShowHint := AOption.Description <> '';
  for mCol := 0 to High(AOption.Columns) do
  begin
    mGrid.Cells[mCol, 0] := AOption.Columns[mCol].Name;
    mGrid.ColWidths[mCol] := mGrid.ScaleValue(cTableColumnWidth);
  end;
  for mRow := 0 to High(mCells) do
  begin
    for mCol := 0 to High(mCells[mRow]) do
    begin
      mGrid.Cells[mCol, mRow + 1] := mCells[mRow][mCol];
    end;
  end;
  mGrid.OnSetEditText := OptionTableEdit;
  mGrid.Tag := AIndex;
  Result := mGrid;
end;

procedure TAtlasRulesDetailsView.ShowRow(const ARow: TAtlasRuleRow; APresent: Boolean; const AOverriding: string);
begin
  FTitle.Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesNoSelection);
  if APresent then
  begin
    FTitle.Caption := ARow.Id;
  end;
  if APresent and (ARow.Name <> '') then
  begin
    FTitle.Caption := ARow.Name + '  ·  ' + ARow.Id;
  end;
  FMark.Visible := APresent and ARow.Experimental;
  FDescription.Caption := ARow.Description;
  // Gegenregel an (#1025): z. B. redundant-begin-end schweigt, solange missing-begin-end an ist.
  if AOverriding <> '' then
  begin
    FDescription.Caption := Trim(ARow.Description + sLineBreak + sLineBreak +
      TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesOverriddenBy, [AOverriding]));
  end;
  if FSeverity.Items.Count > 0 then
  begin
    FSeverity.ItemIndex := -1;
  end;
  if APresent and (FSeverity.Items.Count > 0) then
  begin
    FSeverity.Items[0] := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesSeverityDefault,
      [SeverityCaption(ARow.DefaultSeverity)]);
    FSeverity.ItemIndex := SeverityIndex(ARow);
  end;
  FExclude.Text := FTable.ListText(ARow.Exclude);
  BuildOptions(ARow);
  FBad.Lines.Text := ARow.Bad;
  FGood.Lines.Text := ARow.Good;
  if APresent then
  begin
    FitMemo(FBad);
    FitMemo(FGood);
  end;
  FBadLabel.Visible := APresent and (ARow.Bad <> '');
  FBad.Visible := FBadLabel.Visible;
  FGoodLabel.Visible := APresent and (ARow.Good <> '');
  FGood.Visible := FGoodLabel.Visible;
  FInvalid.Visible := False;
  FConflictBar.PresentRule(ARow.Id, APresent);
end;

procedure TAtlasRulesDetailsView.FillSeverities;
var
  mValue: string;
begin
  if FSeverity.Items.Count > 0 then
  begin
    Exit;
  end;
  for mValue in cSeverityValues do
  begin
    if mValue = '' then
    begin
      FSeverity.Items.Add(TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesSeverityDefault, ['']));
    end
    else
    begin
      FSeverity.Items.Add(SeverityCaption(mValue));
    end;
  end;
end;

procedure TAtlasRulesDetailsView.SetEditable(AOn, ASelected: Boolean);
begin
  TypeLevel.Enabled := AOn;
  List.Enabled := AOn;
  SetTreeEnabled(FDetails, AOn and ASelected);
  FTitle.Enabled := True;
  FDescription.Enabled := True;
end;

{ TAtlasRulesEditor }

constructor TAtlasRulesEditor.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSearchBar.OnFilter := FilterChange;
  GroupChoice.OnChange := FilterChange;
  Master.OnClick := MasterClick;
  TypeLevel.OnClick := TypeLevelClick;
  List.OnSelectItem := ListSelect;
  List.OnItemChecked := ListChecked;
  SeverityChoice.OnChange := SeverityChange;
  ExcludeEdit.OnChange := ExcludeChange;
  PreviewButton.OnClick := PreviewClick;
  // Auswahl und Memos brauchen ein Fenster: CreateWnd füllt über Refill auch die Details.
  FDirty := True;
end;

procedure TAtlasRulesEditor.SetFixedGroup(const AValue: string);
begin
  ShowFixedGroup(AValue);
  FDirty := True;
  if HandleAllocated then
  begin
    Refill;
  end;
end;

procedure TAtlasRulesEditor.OptionChange(Sender: TObject);
var
  mRow, mIndex: Integer;
  mOption: TAtlasRuleOption;
  mText, mJson: string;
begin
  mRow := SelectedRow;
  if FFilling or (mRow < 0) or not (Sender is TControl) then
  begin
    Exit;
  end;
  mIndex := TControl(Sender).Tag;
  if (mIndex < 0) or (mIndex > High(FRows[mRow].Options)) then
  begin
    Exit;
  end;
  mOption := FRows[mRow].Options[mIndex];
  if Sender is TCheckBox then
  begin
    mText := 'false';
    if TCheckBox(Sender).Checked then
    begin
      mText := 'true';
    end;
  end
  else
  begin
    mText := TEdit(Sender).Text;
  end;
  // Ungültige Eingabe bleibt im Feld stehen, wird aber nicht übernommen.
  if not FTable.OptionJson(mOption.Kind, mText, mJson) then
  begin
    InvalidLabel.Caption := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesOptionInvalid, [mOption.Name]);
    if not InvalidLabel.Visible then
    begin
      InvalidLabel.Visible := True;
      Restack;
    end;
    Exit;
  end;
  if InvalidLabel.Visible then
  begin
    InvalidLabel.Visible := False;
    Restack;
  end;
  // Gleich der Vorgabe: Option entfernen.
  if mJson = mOption.DefaultJson then
  begin
    mJson := '';
  end;
  Apply(FTable.WithOption(FRulesJson, FRows[mRow].Id, mOption.Name, mJson));
end;

procedure TAtlasRulesEditor.OptionTableEdit(Sender: TObject; ACol, ARow: Integer; const AValue: string);
var
  mGrid: TStringGrid;
  mRuleRow, mIndex: Integer;
  mOption: TAtlasRuleOption;
  mJson: string;
begin
  mRuleRow := SelectedRow;
  if FFilling or (mRuleRow < 0) or not (Sender is TStringGrid) then
  begin
    Exit;
  end;
  mGrid := TStringGrid(Sender);
  mIndex := mGrid.Tag;
  if (mIndex < 0) or (mIndex > High(FRows[mRuleRow].Options)) then
  begin
    Exit;
  end;
  mOption := FRows[mRuleRow].Options[mIndex];
  // Unten bleibt immer eine leere Zeile für den nächsten Eintrag.
  if (ARow = mGrid.RowCount - 1) and (Trim(AValue) <> '') then
  begin
    mGrid.RowCount := mGrid.RowCount + 1;
  end;
  mJson := FTable.TableJson(mOption, GridCells(mGrid));
  // Gleich der Vorgabe: Option entfernen.
  if mJson = mOption.DefaultJson then
  begin
    mJson := '';
  end;
  InvalidLabel.Visible := False;
  Apply(FTable.WithOption(FRulesJson, FRows[mRuleRow].Id, mOption.Name, mJson));
end;

procedure TAtlasRulesEditor.CreateWnd;
begin
  inherited CreateWnd;
  // Auswahllisten und Tabelle brauchen ein Fenster.
  FillGroups;
  FillSeverities;
  if FDirty then
  begin
    Refill;
  end;
end;

function TAtlasRulesEditor.RowOf(const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FRows) do
  begin
    if SameText(FRows[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasRulesEditor.SelectedRow: Integer;
begin
  Result := -1;
  if (List.Selected <> nil) and (TAtlasListRows.RowIndexOf(List.Selected) <= High(FVisible)) then
  begin
    Result := FVisible[TAtlasListRows.RowIndexOf(List.Selected)];
  end;
end;

function TAtlasRulesEditor.RowShown(ARow: Integer): Boolean;
var
  mIndex: Integer;
begin
  for mIndex in FTable.Filter(FRows, Group, Search.Text) do
  begin
    if mIndex = ARow then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasRulesEditor.Refill;
var
  mIndex, mSelected: Integer;
begin
  FDirty := False;
  if SelectedRow >= 0 then
  begin
    FSelectedId := FRows[SelectedRow].Id;
  end;
  FVisible := FTable.Filter(FRows, Group, Search.Text);
  ShowStatus(StatusText(FLoaded, FCatalog <> nil, Length(FVisible) = 0));
  mSelected := -1;
  FFilling := True;
  List.Items.BeginUpdate;
  try
    List.Items.Clear;
    for mIndex := 0 to High(FVisible) do
    begin
      FillItem(List.Items.Add, FRows[FVisible[mIndex]], FFixedGroup <> '', FTable);
      if SameText(FRows[FVisible[mIndex]].Id, FSelectedId) then
      begin
        mSelected := mIndex;
      end;
    end;
  finally
    List.Items.EndUpdate;
    TAtlasListView.ResortList(List);
    FFilling := False;
  end;
  if mSelected >= 0 then
  begin
    FFilling := True;
    try
      TAtlasListRows.SelectRowIn(List, mSelected, True);
    finally
      FFilling := False;
    end;
  end;
  ShowMaster(FRulesJson);
  ShowDetails;
end;

procedure TAtlasRulesEditor.ShowDetails;
var
  mIndex: Integer;
  mRow: TAtlasRuleRow;
  mOverriding: string;
begin
  mIndex := SelectedRow;
  mRow := Default(TAtlasRuleRow);
  mOverriding := '';
  if mIndex >= 0 then
  begin
    mRow := FRows[mIndex];
    mOverriding := FTable.OverridingRule(FRows, mRow);
  end;
  FFilling := True;
  try
    ShowRow(mRow, mIndex >= 0, mOverriding);
  finally
    FFilling := False;
  end;
  Restack;
  SetEditable(not GroupOff, SelectedRow >= 0);
end;

procedure TAtlasRulesEditor.Apply(const ARulesJson: string);
var
  mIndex, mVisible: Integer;
begin
  // Zeilen aus dem neuen Wert; die Tabelle wird nur nachgeführt, damit Fokus und Eingabe bleiben.
  FRulesJson := ARulesJson;
  FRows := FTable.Rows(FCatalog, FRulesJson, FOtherRulesJson);
  FFilling := True;
  try
    for mVisible := 0 to High(FVisible) do
    begin
      mIndex := FVisible[mVisible];
      if (mIndex <= High(FRows)) and (TAtlasListRows.FindRow(List, mVisible) <> nil) then
      begin
        FillItem(TAtlasListRows.FindRow(List, mVisible), FRows[mIndex], FFixedGroup <> '', FTable);
      end;
    end;
  finally
    FFilling := False;
  end;
  ShowMaster(FRulesJson);
  SetEditable(not GroupOff, SelectedRow >= 0);
  if SelectedRow >= 0 then
  begin
    FConflictBar.PresentRule(FRows[SelectedRow].Id, True);
  end;
  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TAtlasRulesEditor.FilterChange(Sender: TObject);
begin
  if not FFilling then
  begin
    Refill;
  end;
end;

procedure TAtlasRulesEditor.MasterClick(Sender: TObject);
begin
  if FFilling or (Group = '') then
  begin
    Exit;
  end;
  Apply(FTable.WithGroup(FRulesJson, Group, Master.Checked));
end;

procedure TAtlasRulesEditor.TypeLevelClick(Sender: TObject);
var
  mValue: string;
begin
  if FFilling or (Group = '') then
  begin
    Exit;
  end;
  mValue := '';
  if not TypeLevel.Checked then
  begin
    mValue := 'off';
  end;
  Apply(FTable.WithGroupOption(FRulesJson, Group, 'typeLevel', mValue));
end;

procedure TAtlasRulesEditor.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FFilling then
  begin
    Exit;
  end;
  if SelectedRow >= 0 then
  begin
    FSelectedId := FRows[SelectedRow].Id;
  end;
  ShowDetails;
end;

procedure TAtlasRulesEditor.ListChecked(Sender: TObject; Item: TListItem);
var
  mRow: Integer;
begin
  if FFilling or (Item = nil) or (TAtlasListRows.RowIndexOf(Item) > High(FVisible)) then
  begin
    Exit;
  end;
  mRow := FVisible[TAtlasListRows.RowIndexOf(Item)];
  if Item.Checked = FRows[mRow].Enabled then
  begin
    Exit;
  end;
  Apply(FTable.WithSeverity(FRulesJson, FRows[mRow].Id, CheckedSeverity(FRows[mRow], Item.Checked)));
  if mRow = SelectedRow then
  begin
    ShowDetails;
  end;
end;

procedure TAtlasRulesEditor.SeverityChange(Sender: TObject);
begin
  if FFilling or (SeverityChoice.ItemIndex < 0) or (SeverityChoice.ItemIndex > High(cSeverityValues)) then
  begin
    Exit;
  end;
  if SelectedRow >= 0 then
  begin
    SetRuleSeverity(FRows[SelectedRow].Id, cSeverityValues[SeverityChoice.ItemIndex]);
  end;
end;

procedure TAtlasRulesEditor.ExcludeChange(Sender: TObject);
var
  mRow: Integer;
begin
  mRow := SelectedRow;
  if FFilling or (mRow < 0) then
  begin
    Exit;
  end;
  Apply(FTable.WithExclude(FRulesJson, FRows[mRow].Id, FTable.ParseList(ExcludeEdit.Text)));
end;

procedure TAtlasRulesEditor.PreviewClick(Sender: TObject);
var
  mRow: Integer;
  mEntry: string;
begin
  mRow := SelectedRow;
  if FFilling or (mRow < 0) or not Assigned(PreviewButton.OnPreview) then
  begin
    Exit;
  end;
  // Eine eingeschaltete Regel prüft mit ihrem Eintrag, wie er ist; eine ausgeschaltete mit dem Eintrag, den das
  // Einschalten schreibt (Haken in der Tabelle).
  mEntry := FTable.EntryJson(FRulesJson, FRows[mRow].Id);
  if not FRows[mRow].Enabled then
  begin
    mEntry := FTable.EntryJson(FTable.WithSeverity(FRulesJson, FRows[mRow].Id, CheckedSeverity(FRows[mRow], True)),
      FRows[mRow].Id);
  end;
  PreviewButton.OnPreview(Self, FRows[mRow].Id, mEntry);
end;

procedure TAtlasRulesEditor.SetRules(ACatalog: TJSONValue; const ARulesJson, AOtherRulesJson: string);
begin
  FCatalog := ACatalog;
  FRulesJson := ARulesJson;
  FOtherRulesJson := AOtherRulesJson;
  FRows := FTable.Rows(FCatalog, FRulesJson, FOtherRulesJson);
  FLoaded := True;
  FDirty := True;
  if HandleAllocated then
  begin
    Refill;
  end;
end;

procedure TAtlasRulesEditor.ShowLoading;
begin
  FLoaded := False;
  ShowStatus(TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesLoading));
  Restack;
end;

function TAtlasRulesEditor.SelectRule(const AId: string): Boolean;
var
  mIndex, mRow: Integer;
begin
  mRow := RowOf(AId);
  Result := mRow >= 0;
  if not Result then
  begin
    Exit;
  end;
  FSelectedId := FRows[mRow].Id;
  if HandleAllocated then
  begin
    // Suche und Gruppenauswahl, die die Regel verbergen, zurücksetzen.
    if (FFixedGroup = '') and not RowShown(mRow) then
    begin
      FFilling := True;
      try
        Search.Text := '';
        GroupChoice.ItemIndex := 0;
      finally
        FFilling := False;
      end;
    end;
    Refill;
    for mIndex := 0 to High(FVisible) do
    begin
      if FVisible[mIndex] = mRow then
      begin
        TAtlasListRows.SelectRowIn(List, mIndex, True, True);
      end;
    end;
  end
  else
  begin
    FDirty := True;
  end;
end;

function TAtlasRulesEditor.SetRuleSeverity(const AId, ASeverity: string): Boolean;
var
  mRow: Integer;
begin
  mRow := RowOf(AId);
  Result := mRow >= 0;
  if not Result then
  begin
    Exit;
  end;
  Apply(FTable.WithSeverity(FRulesJson, FRows[mRow].Id, ASeverity));
  if mRow = SelectedRow then
  begin
    ShowDetails;
  end;
end;

function TAtlasRulesEditor.GroupOff: Boolean;
begin
  Result := (Group <> '') and FTable.GroupOff(FRulesJson, Group);
end;

function TAtlasRulesEditor.HasRule(const AId: string): Boolean;
begin
  Result := RowOf(AId) >= 0;
end;

function TAtlasRulesEditor.SetRuleOption(const AId, AOption, AValueJson: string): Boolean;
var
  mRow: Integer;
  mJson: string;
  mOption: TAtlasRuleOption;
begin
  mRow := RowOf(AId);
  Result := mRow >= 0;
  if not Result then
  begin
    Exit;
  end;
  mJson := AValueJson;
  for mOption in FRows[mRow].Options do
  begin
    if SameText(mOption.Name, AOption) and (mOption.DefaultJson = AValueJson) then
    begin
      mJson := '';
    end;
  end;
  Apply(FTable.WithOption(FRulesJson, AId, AOption, mJson));
  if mRow = SelectedRow then
  begin
    ShowDetails;
  end;
end;

function TAtlasRulesEditor.EnableRule(const AId: string): Boolean;
var
  mRow: Integer;
begin
  mRow := RowOf(AId);
  Result := mRow >= 0;
  if Result and not FRows[mRow].Enabled then
  begin
    Result := SetRuleSeverity(AId, CheckedSeverity(FRows[mRow], True));
  end;
end;

end.
