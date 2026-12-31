/// <summary>Regel-Editor im Dialog der Server-Einstellungen.</summary>
/// <remarks>
/// Regel-Editor im Dialog der Server-Einstellungen (#909), Teil des Moduls
/// Prüfregeln (#1755; vorher Atlas.IDE.Base.Settings.Hosting.ProjectDialog in Base). Der
/// Dialog von Base (TAtlasProjectSettingsDialog) zeigt "rules" ohne Modul als
/// JSON-Text; TAtlasRulesSettingsDialog leitet ab und zeigt dort den
/// Regel-Editor (TAtlasRulesEditor) aus dem Regelkatalog (Catalog): auf der
/// Seite alle Regeln mit Suche, darunter im Seitenbaum ein Knoten je Gruppe mit
/// Hauptschalter. Schweregrad, Ausnahmen und Optionen; Werte der globalen Datei
/// als „(global: …)“. Geändert wird je Regel nur ihr Wert in der Datei. Die
/// Prüfregeln stehen nur hier (Projekt und „Weitere globale Einstellungen“),
/// nicht in Tools › Optionen. Den Dialog öffnet Base über
/// IAtlasSettingsDialogProvider (Atlas.IDE.Rules.Adapters.DialogProvider).</remarks>
unit Atlas.IDE.Rules.Shell.SettingsDialog;

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Atlas.Plugin.Settings.Layers,
  Atlas.IDE.Base.Settings.Hosting.ProjectDialog,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Hosting.Editor;

type
  /// <summary>Der Dialog mit dem Regel-Editor (#909) für das Feld "rules".</summary>
  TAtlasRulesSettingsDialog = class(TAtlasProjectSettingsDialog)
  private
    // Regel-Editor: Wert von "rules" mit den Änderungen.
    FRulesJson: string;
    /// <summary>Im Projektmodus: "rules" der globalen Einstellungen, für die Anzeige „(global: …)“.</summary>
    FGlobalRulesJson: string;
    FRuleEditor: TAtlasRulesEditor;
    /// <summary>Die bearbeitete Einstellungsdatei: Der Hinweis auf Widersprüche merkt sich je Datei, was ignoriert
    /// ist (#2612).</summary>
    FConfigFile: string;
    /// <summary>Höhe des Regel-Editors, mit der die Felder darunter stehen (#1296).</summary>
    FRuleHeight: Integer;
    /// <summary>Gibt es die Regel AId in den Zeilen?</summary>
    function HasRule(const AId: string): Boolean;
    /// <summary>Knoten des Regel-Editors für die Gruppe der Regel AId; nil ohne Regel-Editor oder Katalog.</summary>
    function RuleTarget(const AId: string): TTreeNode;
    /// <summary>Neuen Wert AUpdated von "rules" übernehmen; nur die geänderten Regeln gehen in die Datei.</summary>
    procedure ApplyRules(const AUpdated: string);
    /// <summary>Regel-Editor geändert: Wert übernehmen und den Stand nachführen.</summary>
    procedure RuleEditorChange(Sender: TObject);
    /// <summary>Regel-Editor in der Höhe geändert: die Felder darunter verschieben.</summary>
    procedure RuleEditorResize(Sender: TObject);
    /// <summary>„Folgen prüfen …“ (#2602): Probelauf der Regel, bei Wahl „Einschalten“ schaltet der Editor sie ein.
    /// </summary>
    procedure RulePreviewRequested(Sender: TObject; const ARuleId, AEntryJson: string);
    /// <summary>Hinweis „Widerspruch mit einer Einstellung“ (#2612): Widerspruch der Regel ARuleId mit einer
    /// Einstellung, „setzen“ gleicht die Option an, „Ignorieren“ merkt sich es je Datei.</summary>
    function RuleConflict(const ARuleId: string): TAtlasRuleConflict;
    /// <summary>Knopf „Setzen“ im Hinweis: Option der Regel angleichen.</summary>
    procedure RuleConflictSetValue(Sender: TObject; const AConflict: TAtlasRuleConflict);
    /// <summary>Knopf „Ignorieren“ im Hinweis: Widerspruch für diese Einstellungsdatei merken.</summary>
    procedure RuleConflictIgnore(Sender: TObject; const AConflict: TAtlasRuleConflict);
    /// <summary>Tabelle des Regel-Editors; nil ohne Regel-Editor.</summary>
    function GetRuleList: TListView;
  protected
    function RuleGroups: TArray<string>; override;
    function RuleGroupCaption(const AGroup: string): string; override;
    procedure ValuesReady; override;
    procedure ShowGroup(AGroup: Integer); override;
    procedure ClearBox; override;
    procedure ResetValue(AIndex: Integer); override;
    function HasRuleEditor: Boolean; override;
    function AddRuleTable(ATop: Integer; const AGroup: string): Integer; override;
  public
    constructor CreateDialog(AOwner: TComponent; AModel: TAtlasSettingsModel; const AFileName: string); override;
    /// <summary>Schweregrad einer Regel wie über die Tabelle setzen ('' = Vorgabe); False ohne die Regel.</summary>
    function SetRuleSeverity(const AId, ASeverity: string): Boolean;
    function SelectRule(const AId: string): Boolean; override;
    /// <summary>Tabelle des Regel-Editors; nil ohne Regel-Editor.</summary>
    property RuleList: TListView read GetRuleList;
    /// <summary>Regel-Editor auf der gezeigten Seite; nil ohne "rules".</summary>
    property RuleEditor: TAtlasRulesEditor read FRuleEditor;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.Shell.RuleConflicts,
  Atlas.IDE.Rules.Shell.RulePreview,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Titel einer Regelgruppe und Regel-Editor darunter (logische Pixel).
  cTitleWidth = 400;
  cTitleHeight = 16;
  cTitleRow = 24;
  cEditorHeight = 400;
  cRightRoom = 5 * cGap;

/// <summary>Logik der Regeltabelle.</summary>
function RuleTable: IAtlasRuleTable;
begin
  Result := TAtlasRuleTableProvider.Create;
end;

{ TAtlasRulesSettingsDialog }

constructor TAtlasRulesSettingsDialog.CreateDialog(AOwner: TComponent; AModel: TAtlasSettingsModel;
  const AFileName: string);
begin
  // Vor dem Aufbau der Seiten: Der Regel-Editor fragt den Hinweis beim ersten Markieren.
  FConfigFile := AFileName;
  inherited CreateDialog(AOwner, AModel, AFileName);
end;

function TAtlasRulesSettingsDialog.GetRuleList: TListView;
begin
  Result := nil;
  if FRuleEditor <> nil then
  begin
    Result := FRuleEditor.List;
  end;
end;

function TAtlasRulesSettingsDialog.RuleGroups: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cAtlasRuleGroupIds));
  for mIndex := 0 to High(cAtlasRuleGroupIds) do
  begin
    Result[mIndex] := cAtlasRuleGroupIds[mIndex];
  end;
end;

function TAtlasRulesSettingsDialog.RuleGroupCaption(const AGroup: string): string;
begin
  Result := AtlasRuleGroupCaption(AGroup);
end;

procedure TAtlasRulesSettingsDialog.ValuesReady;
begin
  if FRuleIndex >= 0 then
  begin
    FRulesJson := FModel.Current(FRuleIndex);
    if not FModel.Global then
    begin
      FGlobalRulesJson := FModel.Inherited_(FRuleIndex);
    end;
  end;
end;

procedure TAtlasRulesSettingsDialog.ShowGroup(AGroup: Integer);
var
  mTitle: TLabel;
begin
  ClearBox;
  FCurrentPage := -1;
  FCurrentGroup := AGroup;
  mTitle := TLabel.Create(FBox);
  mTitle.Parent := FBox;
  TAtlasControlScaling.Place(mTitle, cGap * 2, cGap, cTitleWidth, cTitleHeight);
  mTitle.Font.Style := [fsBold];
  mTitle.Caption := AtlasRuleGroupCaption(FGroups[AGroup]);
  AddRuleTable(FBox.ScaleValue(cGap + cTitleRow), FGroups[AGroup]);
end;

procedure TAtlasRulesSettingsDialog.ClearBox;
begin
  inherited ClearBox;
  FRuleEditor := nil;
end;

procedure TAtlasRulesSettingsDialog.ResetValue(AIndex: Integer);
begin
  inherited ResetValue(AIndex);
  if AIndex = FRuleIndex then
  begin
    FRulesJson := '';
  end;
end;

function TAtlasRulesSettingsDialog.HasRuleEditor: Boolean;
begin
  Result := True;
end;

function TAtlasRulesSettingsDialog.AddRuleTable(ATop: Integer; const AGroup: string): Integer;
begin
  // Regel-Editor (#909); er braucht für Tabelle und Auswahllisten ein Fenster. Mit AGroup nur diese Gruppe mit
  // ihrem Hauptschalter.
  FRuleEditor := TAtlasRulesEditor.Create(FBox);
  FRuleEditor.Table := RuleTable;
  FRuleEditor.Parent := FBox;
  FRuleEditor.SetBounds(FBox.ScaleValue(cGap * 2), ATop, FBox.ClientWidth - FBox.ScaleValue(cRightRoom),
    FBox.ScaleValue(cEditorHeight));
  FRuleEditor.Anchors := [akLeft, akTop, akRight];
  FRuleEditor.FixedGroup := AGroup;
  FRuleEditor.SetRules(FCatalog, FRulesJson, FGlobalRulesJson);
  FRuleEditor.OnChange := RuleEditorChange;
  FRuleEditor.ConflictBar.Finder := RuleConflict;
  FRuleEditor.ConflictBar.OnSetValue := RuleConflictSetValue;
  FRuleEditor.ConflictBar.OnIgnore := RuleConflictIgnore;
  if TAtlasRulePreviewHost.Available then
  begin
    FRuleEditor.PreviewButton.OnPreview := RulePreviewRequested;
  end;
  FRuleEditor.HandleNeeded;
  FRuleHeight := FRuleEditor.Height;
  FRuleEditor.OnResize := RuleEditorResize;
  Result := ATop + FRuleHeight + FBox.ScaleValue(cGap);
end;

function TAtlasRulesSettingsDialog.SelectRule(const AId: string): Boolean;
var
  mTarget: TTreeNode;
begin
  Result := False;
  mTarget := RuleTarget(AId);
  if mTarget <> nil then
  begin
    SelectNode(mTarget);
    Result := (FRuleEditor <> nil) and FRuleEditor.SelectRule(AId);
  end;
end;

function TAtlasRulesSettingsDialog.HasRule(const AId: string): Boolean;
var
  mRow: TAtlasRuleRow;
begin
  Result := False;
  for mRow in RuleTable.Rows(FCatalog, FRulesJson, FGlobalRulesJson) do
  begin
    if SameText(mRow.Id, AId) then
    begin
      Result := True;
    end;
  end;
end;

function TAtlasRulesSettingsDialog.RuleTarget(const AId: string): TTreeNode;
var
  mRow: TAtlasRuleRow;
begin
  Result := nil;
  if (FRuleIndex < 0) or (FCatalog = nil) then
  begin
    Exit;
  end;
  for mRow in RuleTable.Rows(FCatalog, FRulesJson, FGlobalRulesJson) do
  begin
    if SameText(mRow.Id, AId) then
    begin
      // Knoten der Gruppe der Regel, sonst die Seite mit allen Regeln.
      Result := GroupNode(mRow.Group);
      if (Result = nil) and (RulePage >= 0) then
      begin
        Result := FPageNodes[RulePage];
      end;
    end;
  end;
end;

procedure TAtlasRulesSettingsDialog.ApplyRules(const AUpdated: string);
var
  mChange: TPair<string, string>;
begin
  // Nur die geänderten Regeln in die Datei: Kommentare und andere Regeln bleiben.
  for mChange in RuleTable.Changes(FRulesJson, AUpdated) do
  begin
    FModel.SetPath(mChange.Key, mChange.Value);
  end;
  FRulesJson := AUpdated;
end;

procedure TAtlasRulesSettingsDialog.RuleEditorChange(Sender: TObject);
begin
  ApplyRules(FRuleEditor.RulesJson);
  UpdateState(FRuleIndex);
end;

procedure TAtlasRulesSettingsDialog.RulePreviewRequested(Sender: TObject; const ARuleId, AEntryJson: string);
var
  mRule: string;
begin
  mRule := ARuleId;
  TAtlasRulePreviewHost.Review(mRule, AEntryJson,
    procedure
    begin
      if FRuleEditor <> nil then
      begin
        FRuleEditor.EnableRule(mRule);
      end;
    end);
end;

function TAtlasRulesSettingsDialog.RuleConflict(const ARuleId: string): TAtlasRuleConflict;
var
  mRow: TAtlasRuleRow;
begin
  Result := Default(TAtlasRuleConflict);
  if FRuleEditor = nil then
  begin
    Exit;
  end;
  for mRow in FRuleEditor.Rows do
  begin
    if SameText(mRow.Id, ARuleId) then
    begin
      Result := TAtlasRuleConflictHost.Find(mRow, FConfigFile);
    end;
  end;
end;

procedure TAtlasRulesSettingsDialog.RuleConflictSetValue(Sender: TObject; const AConflict: TAtlasRuleConflict);
begin
  if FRuleEditor <> nil then
  begin
    FRuleEditor.SetRuleOption(AConflict.RuleId, AConflict.Option, AConflict.SuggestedJson);
  end;
end;

procedure TAtlasRulesSettingsDialog.RuleConflictIgnore(Sender: TObject; const AConflict: TAtlasRuleConflict);
begin
  TAtlasRuleConflictHost.Ignore(AConflict, FConfigFile);
end;

procedure TAtlasRulesSettingsDialog.RuleEditorResize(Sender: TObject);
var
  mIndex, mShift, mBottom: Integer;
  mControl: TControl;
begin
  // Die Seite steht mit festen Positionen; der Editor wächst mit der markierten Regel (Optionen, Beispiele) und
  // überdeckte sonst die Felder darunter (#1296). Alles unter seiner alten Unterkante rückt um die Differenz.
  if (FRuleEditor = nil) or (csDestroying in FRuleEditor.ComponentState) then
  begin
    Exit;
  end;
  mShift := FRuleEditor.Height - FRuleHeight;
  if mShift = 0 then
  begin
    Exit;
  end;
  mBottom := FRuleEditor.Top + FRuleHeight;
  FRuleHeight := FRuleEditor.Height;
  FBox.DisableAlign;
  try
    for mIndex := 0 to FBox.ControlCount - 1 do
    begin
      mControl := FBox.Controls[mIndex];
      if (mControl <> FRuleEditor) and (mControl.Top >= mBottom) then
      begin
        mControl.Top := mControl.Top + mShift;
      end;
    end;
  finally
    FBox.EnableAlign;
  end;
end;

function TAtlasRulesSettingsDialog.SetRuleSeverity(const AId, ASeverity: string): Boolean;
begin
  if FRuleEditor <> nil then
  begin
    Exit(FRuleEditor.SetRuleSeverity(AId, ASeverity));
  end;
  Result := HasRule(AId);
  if Result then
  begin
    ApplyRules(RuleTable.WithSeverity(FRulesJson, AId, ASeverity));
  end;
end;

end.
