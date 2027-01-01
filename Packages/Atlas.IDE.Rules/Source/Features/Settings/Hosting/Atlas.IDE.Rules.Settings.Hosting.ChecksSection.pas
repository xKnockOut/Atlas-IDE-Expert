/// <summary>Abschnitt „Prüfregeln“ des Moduls Prüfregeln im Optionsdialog (#1456).</summary>
/// <remarks>Fenster „Atlas-Prüfung“, Prüfen beim Speichern und deren Einstellungen bleiben in Base. Hier stehen
/// Modulschalter, „Folgen prüfen“ im Regel-Editor (#2602), „Regel daraus …“ im Kontextmenü des Editors (#2609),
/// Sammelkorrektur im Kontextmenü des Fensters (#1352), der Weg zu den Regeln (sie stehen in den Dialogen der
/// Einstellungsdateien, Projekt und global), Profile, Stand der Baseline mit „neu erzeugen“ und „löschen“ und die
/// Unterdrückungen je Regel (#909, #97, #147, #1755). Was dafür Dateien oder den Server braucht, kommt über
/// TAtlasRulesChecksHooks.</remarks>
unit Atlas.IDE.Rules.Settings.Hosting.ChecksSection;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Rules.Settings.Contract;

type
  /// <summary>Abschnitt der Seite „Prüfregeln“; Knöpfe ohne Haken sind gesperrt.</summary>
  TAtlasRulesChecksSection = class(TAtlasOptionsSection)
  private
    FHooks: TAtlasRulesChecksHooks;
    /// <summary>Besitzer der eigenen Elemente; die Zeilen gehören der Seite.</summary>
    FControls: TComponent;
    /// <summary>Modulschalter: Die eigenen Zeilen stehen in seinem Rahmen im Hauptknoten der Seite.</summary>
    FSwitch: TCheckBox;
    FRulesProject: TButton;
    FRulesGlobal: TButton;
    FBaselineInfo: TLabel;
    FBaselineUpdate: TButton;
    FBaselineDelete: TButton;
    FSuppressions: TListBox;
    FSuppressionsRefresh: TButton;
    FPatterns: TButton;
    FBaselineView: TButton;
    /// <summary>Zeile ohne eigenen Schlüssel im Rahmen des Modulschalters.</summary>
    function AddRow(AHeight: Integer): TWinControl;
    /// <summary>Knopf in ARow an ALeft (logische Pixel, 96 dpi).</summary>
    function AddButton(ARow: TWinControl; const ACaption: string; ALeft: Integer; AClick: TNotifyEvent): TButton;
    /// <summary>Hinweis und Knöpfe zu den Regeln des Projekts und den globalen Regeln anlegen.</summary>
    procedure AddRulesLinks;
    /// <summary>Profile und Baseline mit Stand und Knöpfen anlegen.</summary>
    procedure AddBaseline;
    /// <summary>Liste der Unterdrückungen je Regel mit Knopf zum Füllen anlegen.</summary>
    procedure AddSuppressions;
    /// <summary>Knopf zu den Regeln: Einstellungen des Projekts bzw. die globalen öffnen.</summary>
    procedure RulesLinkClick(Sender: TObject);
    /// <summary>Knopf der Baseline: aktualisieren bzw. nach Rückfrage löschen.</summary>
    procedure BaselineClick(Sender: TObject);
    /// <summary>Unterdrückungen je Regel auswerten und anzeigen.</summary>
    procedure SuppressionsClick(Sender: TObject);
    /// <summary>Knopf „Muster erkennen …“.</summary>
    procedure PatternsClick(Sender: TObject);
    /// <summary>Knopf der Ansicht „Baseline“.</summary>
    procedure BaselineViewClick(Sender: TObject);
  protected
    procedure BuildRows; override;
  public
    /// <summary>Neuer Abschnitt, dessen Knöpfe AHooks rufen.</summary>
    class function New(const AHooks: TAtlasRulesChecksHooks): TAtlasRulesChecksSection; static;
    function AreaId: string; override;
    destructor Destroy; override;
    procedure Close; override;
    /// <summary>Knopf zu den Regeln des Projekts.</summary>
    property RulesProjectButton: TButton read FRulesProject;
    /// <summary>Knopf zu den globalen Regeln.</summary>
    property RulesGlobalButton: TButton read FRulesGlobal;
    /// <summary>Stand der Baseline.</summary>
    property BaselineInfoLabel: TLabel read FBaselineInfo;
    /// <summary>Knopf zum Aktualisieren der Baseline.</summary>
    property BaselineUpdateButton: TButton read FBaselineUpdate;
    /// <summary>Knopf zum Löschen der Baseline.</summary>
    property BaselineDeleteButton: TButton read FBaselineDelete;
    /// <summary>Unterdrückungen je Regel.</summary>
    property SuppressionsList: TListBox read FSuppressions;
    /// <summary>Knopf zum Auswerten der Unterdrückungen.</summary>
    property SuppressionsRefreshButton: TButton read FSuppressionsRefresh;
    /// <summary>Knopf „Muster erkennen …“.</summary>
    property PatternsButton: TButton read FPatterns;
    /// <summary>Knopf der Ansicht „Baseline“.</summary>
    property BaselineViewButton: TButton read FBaselineView;
  end;

implementation

uses
  System.SysUtils,
  System.UITypes,
  Vcl.Graphics,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Vcl.Controls.ListBox,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Rules.Settings.Hosting.Texts;

const
  cButtonWidth = 210;
  cButtonHeight = 25;
  cButtonGap = 216;
  cRowHeight = 28;
  // Beschriftungen der Baseline-Zeilen (logische Pixel).
  cInfoWidth = 400;
  cInfoHeight = 16;
  cInfoTop = 6;
  // Hinweis mit zwei Zeilen, Zeile mit Überschrift und Liste der Unterdrückungen (logische Pixel).
  cHintHeight = 34;
  cTitleRowHeight = 20;
  cSuppressionsHeight = 110;

{ TAtlasRulesChecksSection }

class function TAtlasRulesChecksSection.New(const AHooks: TAtlasRulesChecksHooks): TAtlasRulesChecksSection;
begin
  Result := TAtlasRulesChecksSection.Create;
  Result.FHooks := AHooks;
end;

destructor TAtlasRulesChecksSection.Destroy;
begin
  FreeAndNil(FControls);
  inherited Destroy;
end;

procedure TAtlasRulesChecksSection.BuildRows;
begin
  // Erst der Modulschalter und die Zeilen in seinem Rahmen (Hauptknoten, auch „Folgen prüfen“), dann die
  // Sammelkorrektur (Unterpunkt „Prüffenster“): Zeilen ohne Schlüssel stehen sonst auf dem Unterpunkt der Zeile
  // davor.
  FreeAndNil(FControls);
  FControls := TComponent.Create(nil);
  FSwitch := ModuleSwitch('ruleChecks.enabled');
  Switch('rules.preview', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RulesPreview));
  Switch('rules.fromExample', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RuleFromExample));
  AddRulesLinks;
  AddBaseline;
  AddSuppressions;
  Switch('fix.bulk', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.FixBulk));
  Switch('problems.reportFalseAlarm', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.ReportFalseAlarm));
  Switch('ruleChecks.suppressionPatterns',
    TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.SuppressionPatterns));
  Switch('fix.compilerBulk', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.FixCompilerBulk));
  Switch('ruleChecks.baselineView', TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineView));
end;

function TAtlasRulesChecksSection.AreaId: string;
begin
  // Seite (x-page) im Schema, kein angezeigter Text.
  Result := 'Prüfregeln'; // german-ok
end;

procedure TAtlasRulesChecksSection.Close;
begin
  // Rückwärts zum Aufbau: erst die eigenen Elemente (Klassen des Moduls), dann die Haken zur IDE.
  FSwitch := nil;
  FRulesProject := nil;
  FRulesGlobal := nil;
  FBaselineInfo := nil;
  FBaselineUpdate := nil;
  FBaselineDelete := nil;
  FSuppressions := nil;
  FSuppressionsRefresh := nil;
  FPatterns := nil;
  FBaselineView := nil;
  FreeAndNil(FControls);
  FHooks := Default(TAtlasRulesChecksHooks);
  inherited Close;
end;

function TAtlasRulesChecksSection.AddRow(AHeight: Integer): TWinControl;
begin
  Result := Host.AddRow(AHeight, nil) as TWinControl;
  Host.Attach(Result, FSwitch);
end;

function TAtlasRulesChecksSection.AddButton(ARow: TWinControl; const ACaption: string; ALeft: Integer;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(FControls);
  Result.Parent := ARow;
  Result.Caption := ACaption;
  Result.SetBounds(Result.ScaleValue(ALeft), Result.ScaleValue(1), Result.ScaleValue(cButtonWidth),
    Result.ScaleValue(cButtonHeight));
  Result.OnClick := AClick;
end;

procedure TAtlasRulesChecksSection.AddRulesLinks;
var
  mRow: TWinControl;
begin
  // Die Regeln stehen in atlas.json des Projekts und in settings.json („Weitere globale Einstellungen“), mit
  // einem Knoten je Gruppe; hier nur der Weg dorthin.
  Host.AddHint(TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RulesGlobalNote), cHintHeight);
  mRow := AddRow(cRowHeight);
  FRulesProject := AddButton(mRow, TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RulesProjectButton), 0,
    RulesLinkClick);
  FRulesGlobal := AddButton(mRow, TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RulesGlobalButton), cButtonGap,
    RulesLinkClick);
  FRulesProject.Enabled := Assigned(FHooks.OpenProject);
  FRulesGlobal.Enabled := Assigned(FHooks.OpenGlobal);
end;

procedure TAtlasRulesChecksSection.AddBaseline;
var
  mRow: TWinControl;
  mTitle: TLabel;
begin
  // Profile gelten je Projekt (atlas.json), die Baseline je Projekt.
  Title(TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RulesProfilesNode));
  Host.AddHint(TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.RulesProfilesText), cHintHeight);
  mRow := AddRow(cTitleRowHeight);
  mTitle := TLabel.Create(FControls);
  mTitle.Parent := mRow;
  TAtlasControlScaling.Place(mTitle, 0, 2, cInfoWidth, cInfoHeight);
  mTitle.ShowAccelChar := False;
  mTitle.Font.Style := [TFontStyle.fsBold];
  mTitle.Caption := TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineTitle);
  mRow := AddRow(cRowHeight);
  FBaselineInfo := TLabel.Create(FControls);
  FBaselineInfo.Parent := mRow;
  TAtlasControlScaling.Place(FBaselineInfo, 0, cInfoTop, cInfoWidth, cInfoHeight);
  FBaselineInfo.ShowAccelChar := False;
  FBaselineInfo.Caption := TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineNone);
  if Assigned(FHooks.BaselineInfo) then
  begin
    FBaselineInfo.Caption := FHooks.BaselineInfo();
  end;
  mRow := AddRow(cRowHeight);
  FBaselineUpdate := AddButton(mRow, TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineUpdateButton), 0,
    BaselineClick);
  FBaselineDelete := AddButton(mRow, TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineDelete),
    cButtonGap,
    BaselineClick);
  FBaselineUpdate.Enabled := Assigned(FHooks.BaselineUpdate);
  FBaselineDelete.Enabled := Assigned(FHooks.BaselineDelete);
  // Ansicht „Baseline“ (#2606): Abbauplan und Verlauf der Baseline in einem Fenster.
  mRow := AddRow(cRowHeight);
  FBaselineView := AddButton(mRow, TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineViewButton), 0,
    BaselineViewClick);
  FBaselineView.Enabled := Assigned(FHooks.BaselineView);
end;

procedure TAtlasRulesChecksSection.AddSuppressions;
var
  mRow: TWinControl;
begin
  // Unterdrückungen „lsp-ignore“ je Regel (#147, nur Anzeige); gefüllt erst auf Klick (startet AtlasServer.exe).
  Title(TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.SuppressionsTitle));
  mRow := AddRow(cSuppressionsHeight);
  FSuppressions := TAtlasListBox.Create(FControls);
  FSuppressions.Parent := mRow;
  FSuppressions.Align := alClient;
  mRow := AddRow(cRowHeight);
  FSuppressionsRefresh := AddButton(mRow,
    TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.SuppressionsRefresh), 0,
    SuppressionsClick);
  FSuppressionsRefresh.Enabled := Assigned(FHooks.Suppressions);
  // Muster in den Unterdrückungen und der Baseline (#2614): derselbe Weg, der Dialog zeigt die Gruppen.
  FPatterns := AddButton(mRow, TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.Patterns), cButtonGap,
    PatternsClick);
  FPatterns.Enabled := Assigned(FHooks.Patterns);
end;

procedure TAtlasRulesChecksSection.RulesLinkClick(Sender: TObject);
var
  mOpen: TProc;
begin
  mOpen := FHooks.OpenGlobal;
  if Sender = FRulesProject then
  begin
    mOpen := FHooks.OpenProject;
  end;
  if Assigned(mOpen) then
  begin
    mOpen();
  end;
end;

procedure TAtlasRulesChecksSection.BaselineClick(Sender: TObject);
begin
  if Sender = FBaselineUpdate then
  begin
    if Assigned(FHooks.BaselineUpdate) then
    begin
      FBaselineInfo.Caption := FHooks.BaselineUpdate();
    end;
  end
  else if Assigned(FHooks.BaselineDelete) and
    TAtlasDialog.Confirmed(FHooks.Confirm,
      TAtlasRulesPageStrings.Text(TAtlasRulesPageTextId.BaselineDeleteConfirm))
  then
  begin
    FBaselineInfo.Caption := FHooks.BaselineDelete();
  end;
end;

procedure TAtlasRulesChecksSection.SuppressionsClick(Sender: TObject);
var
  mLine: string;
begin
  if not Assigned(FHooks.Suppressions) then
  begin
    Exit;
  end;
  FSuppressions.Items.BeginUpdate;
  try
    FSuppressions.Items.Clear;
    for mLine in FHooks.Suppressions() do
    begin
      FSuppressions.Items.Add(mLine);
    end;
  finally
    FSuppressions.Items.EndUpdate;
  end;
end;

procedure TAtlasRulesChecksSection.PatternsClick(Sender: TObject);
begin
  if Assigned(FHooks.Patterns) then
  begin
    FHooks.Patterns();
  end;
end;

procedure TAtlasRulesChecksSection.BaselineViewClick(Sender: TObject);
begin
  if Assigned(FHooks.BaselineView) then
  begin
    FHooks.BaselineView();
  end;
end;

end.
