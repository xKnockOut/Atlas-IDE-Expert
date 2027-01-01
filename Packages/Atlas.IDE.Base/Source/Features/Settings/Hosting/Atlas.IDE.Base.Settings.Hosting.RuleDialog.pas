/// <summary>Dialog der Einstellungsdateien mit dem Regel-Editor eines Moduls.</summary>
/// <remarks>
/// Regel-Editor im Dialog der Server-Einstellungen (#909). TAtlasProjectSettingsDialog zeigt "rules" als JSON-Text;
/// TAtlasRuleSettingsDialog zeigt dort den Regel-Editor, den ein laufendes Modul über IAtlasRuleEditorProvider stellt
/// (Prüfregeln, #1755): auf der Seite alle Regeln mit Suche, darunter im Seitenbaum ein Knoten je Gruppe mit
/// Hauptschalter. Geändert wird je Regel nur ihr Wert in der Datei.</remarks>
unit Atlas.IDE.Base.Settings.Hosting.RuleDialog;

interface

uses
  System.Classes,
  System.JSON,
  Vcl.Controls,
  Atlas.Plugin.Settings.Layers,
  Atlas.Vcl.Options.FileDialog,
  Atlas.IDE.Base.Foundation.RuleEditor;

type
  /// <summary>Der Dialog mit dem Regel-Editor für das Feld "rules".</summary>
  TAtlasRuleSettingsDialog = class(TAtlasProjectSettingsDialog, IAtlasRuleEditorHost)
  private
    /// <summary>Regel-Editor des Moduls; hält die Werte von "rules".</summary>
    FPart: IAtlasRuleEditorPart;
    /// <summary>Bearbeitete Einstellungsdatei.</summary>
    FConfigFile: string;
    /// <summary>Steuerelement des Regel-Editors auf der gezeigten Seite; sonst nil.</summary>
    FRuleControl: TWinControl;
    /// <summary>Höhe des Regel-Editors, mit der die Felder darunter stehen (#1296).</summary>
    FRuleHeight: Integer;
    /// <summary>Katalog, den der Regel-Editor schon kennt.</summary>
    FKnownCatalog: TJSONValue;
    /// <summary>Katalog an den Regel-Editor geben, wenn es ein anderer ist.</summary>
    procedure PassCatalog;
  protected
    { IAtlasRuleEditorHost }
    /// <summary>Bearbeitete Einstellungsdatei.</summary>
    function ConfigFile: string;
    /// <summary>Wert unter APath ("rules.&lt;id&gt;") auf AJson setzen; '' entfernt ihn.</summary>
    procedure WriteRule(const APath, AJson: string);
    /// <summary>Der Benutzer hat Regeln geändert: Zustand des Felds nachführen.</summary>
    procedure RulesChanged;
    /// <summary>Der Regel-Editor hat eine andere Höhe: Felder darunter verschieben (#1296).</summary>
    procedure EditorResized;
    function RuleGroups: TArray<string>; override;
    function RuleGroupCaption(const AGroup: string): string; override;
    procedure ValuesReady; override;
    procedure ShowGroup(AGroup: Integer); override;
    procedure ClearBox; override;
    procedure ResetValue(AIndex: Integer); override;
    function HasRuleEditor: Boolean; override;
    function AddRuleTable(ATop: Integer; const AGroup: string): Integer; override;
  public
    /// <summary>Dialog über AModel zur Datei AFileName mit dem Regel-Editor aus AProvider.</summary>
    constructor CreateWithRules(AOwner: TComponent; AModel: TAtlasSettingsModel; const AFileName: string;
      const AProvider: IAtlasRuleEditorProvider);
    destructor Destroy; override;
    /// <summary>Neuer Dialog über AModel zur Datei AFileName: mit dem Regel-Editor eines laufenden Moduls (Prüfregeln,
    /// #1755), sonst mit "rules" als JSON-Text.</summary>
    class function NewFor(AModel: TAtlasSettingsModel; const AFileName: string): TAtlasProjectSettingsDialog; static;
    function SelectRule(const AId: string): Boolean; override;
    /// <summary>Steuerelement des Regel-Editors auf der gezeigten Seite; nil ohne "rules".</summary>
    property RuleControl: TWinControl read FRuleControl;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Atlas.Vcl.Theme.Scaling;

const
  cGap = 8;
  // Titel einer Regelgruppe und Regel-Editor darunter (logische Pixel).
  cTitleWidth = 400;
  cTitleHeight = 16;
  cTitleRow = 24;
  cEditorHeight = 400;
  cRightRoom = 5 * cGap;

{ TAtlasRuleSettingsDialog }

constructor TAtlasRuleSettingsDialog.CreateWithRules(AOwner: TComponent; AModel: TAtlasSettingsModel;
  const AFileName: string; const AProvider: IAtlasRuleEditorProvider);
begin
  // Vor dem Aufbau der Seiten: Der Baum fragt schon im geerbten Konstruktor nach den Gruppen, der Regel-Editor beim
  // ersten Markieren nach der Datei.
  FConfigFile := AFileName;
  FPart := AProvider.CreatePart(Self);
  inherited CreateDialog(AOwner, AModel, AFileName);
end;

destructor TAtlasRuleSettingsDialog.Destroy;
begin
  if FPart <> nil then
  begin
    FPart.Close;
  end;
  inherited Destroy;
end;

class function TAtlasRuleSettingsDialog.NewFor(AModel: TAtlasSettingsModel;
  const AFileName: string): TAtlasProjectSettingsDialog;
var
  mItem: IInterface;
  mProvider: IAtlasRuleEditorProvider;
begin
  for mItem in TAtlasSettingsHost.Active(IAtlasRuleEditorProvider) do
  begin
    if Supports(mItem, IAtlasRuleEditorProvider, mProvider) then
    begin
      Exit(TAtlasRuleSettingsDialog.CreateWithRules(nil, AModel, AFileName, mProvider));
    end;
  end;
  Result := TAtlasProjectSettingsDialog.CreateDialog(nil, AModel, AFileName);
end;

function TAtlasRuleSettingsDialog.ConfigFile: string;
begin
  Result := FConfigFile;
end;

procedure TAtlasRuleSettingsDialog.WriteRule(const APath, AJson: string);
begin
  FModel.SetPath(APath, AJson);
end;

procedure TAtlasRuleSettingsDialog.RulesChanged;
begin
  UpdateState(FRuleIndex);
end;

procedure TAtlasRuleSettingsDialog.PassCatalog;
begin
  if FCatalog = FKnownCatalog then
  begin
    Exit;
  end;
  FKnownCatalog := FCatalog;
  if FCatalog = nil then
  begin
    FPart.SetCatalog('');
  end
  else
  begin
    FPart.SetCatalog(FCatalog.ToJSON);
  end;
end;

function TAtlasRuleSettingsDialog.RuleGroups: TArray<string>;
begin
  Result := FPart.Groups;
end;

function TAtlasRuleSettingsDialog.RuleGroupCaption(const AGroup: string): string;
begin
  Result := FPart.GroupCaption(AGroup);
end;

procedure TAtlasRuleSettingsDialog.ValuesReady;
var
  mGlobal: string;
begin
  if FRuleIndex < 0 then
  begin
    Exit;
  end;
  mGlobal := '';
  if not FModel.Global then
  begin
    mGlobal := FModel.Inherited_(FRuleIndex);
  end;
  FPart.SetValues(FModel.Current(FRuleIndex), mGlobal);
end;

procedure TAtlasRuleSettingsDialog.ShowGroup(AGroup: Integer);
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
  mTitle.Caption := FPart.GroupCaption(FGroups[AGroup]);
  AddRuleTable(FBox.ScaleValue(cGap + cTitleRow), FGroups[AGroup]);
end;

procedure TAtlasRuleSettingsDialog.ClearBox;
begin
  inherited ClearBox;
  FRuleControl := nil;
  FPart.Cleared;
end;

procedure TAtlasRuleSettingsDialog.ResetValue(AIndex: Integer);
begin
  inherited ResetValue(AIndex);
  if AIndex = FRuleIndex then
  begin
    FPart.ResetValues;
  end;
end;

function TAtlasRuleSettingsDialog.HasRuleEditor: Boolean;
begin
  Result := True;
end;

function TAtlasRuleSettingsDialog.AddRuleTable(ATop: Integer; const AGroup: string): Integer;
var
  mPlace: TAtlasRuleEditorPlace;
begin
  PassCatalog;
  mPlace.Left := FBox.ScaleValue(cGap * 2);
  mPlace.Top := ATop;
  mPlace.Width := FBox.ClientWidth - FBox.ScaleValue(cRightRoom);
  mPlace.Height := FBox.ScaleValue(cEditorHeight);
  FRuleControl := FPart.Build(FBox, mPlace, AGroup) as TWinControl;
  FRuleHeight := FRuleControl.Height;
  Result := ATop + FRuleHeight + FBox.ScaleValue(cGap);
end;

function TAtlasRuleSettingsDialog.SelectRule(const AId: string): Boolean;
var
  mGroup: string;
  mTarget: TTreeNode;
begin
  Result := False;
  PassCatalog;
  if (FRuleIndex < 0) or not FPart.FindGroup(AId, mGroup) then
  begin
    Exit;
  end;
  // Knoten der Gruppe der Regel, sonst die Seite mit allen Regeln.
  mTarget := GroupNode(mGroup);
  if (mTarget = nil) and (RulePage >= 0) then
  begin
    mTarget := FPageNodes[RulePage];
  end;
  if mTarget <> nil then
  begin
    SelectNode(mTarget);
    Result := (FRuleControl <> nil) and FPart.SelectRule(AId);
  end;
end;

procedure TAtlasRuleSettingsDialog.EditorResized;
var
  mIndex, mShift, mBottom: Integer;
  mControl: TControl;
begin
  // Die Seite steht mit festen Positionen; der Editor wächst mit der markierten Regel (Optionen, Beispiele) und
  // überdeckte sonst die Felder darunter (#1296). Alles unter seiner alten Unterkante rückt um die Differenz.
  if (FRuleControl = nil) or (csDestroying in FRuleControl.ComponentState) then
  begin
    Exit;
  end;
  mShift := FRuleControl.Height - FRuleHeight;
  if mShift = 0 then
  begin
    Exit;
  end;
  mBottom := FRuleControl.Top + FRuleHeight;
  FRuleHeight := FRuleControl.Height;
  FBox.DisableAlign;
  try
    for mIndex := 0 to FBox.ControlCount - 1 do
    begin
      mControl := FBox.Controls[mIndex];
      if (mControl <> FRuleControl) and (mControl.Top >= mBottom) then
      begin
        mControl.Top := mControl.Top + mShift;
      end;
    end;
  finally
    FBox.EnableAlign;
  end;
end;

end.
