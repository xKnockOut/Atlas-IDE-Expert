/// <summary>Regel-Editor im Dialog der Einstellungsdateien.</summary>
/// <remarks>
/// Regel-Editor im Dialog der Server-Einstellungen (#909), Teil des Moduls Prüfregeln (#1755). Der Dialog gehört Base
/// (Atlas.IDE.Base.Settings.Hosting.RuleDialog) und erreicht den Editor nur über IAtlasRuleEditorPart. Je Seite
/// entsteht ein TAtlasRulesEditor aus dem Regelkatalog: Schweregrad, Ausnahmen und Optionen; Werte der globalen Datei
/// als „(global: …)“. Die Prüfregeln stehen nur hier (Projekt und „Weitere globale Einstellungen“), nicht in Tools ›
/// Optionen. Regeltabelle, Widersprüche und „Folgen prüfen“ reicht die Shell als Dienste herein.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart;

interface

uses
  System.Classes,
  System.JSON,
  Atlas.IDE.Base.Foundation.RuleEditor,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Hosting.Editor;

type
  /// <summary>Regel-Editor eines Dialogs; hält den Wert von "rules" über die Seiten hinweg.</summary>
  TAtlasRuleEditorPart = class(TInterfacedObject, IAtlasRuleEditorPart)
  private
    FHost: IAtlasRuleEditorHost;
    FServices: TAtlasRuleEditorServices;
    FCatalog: TJSONValue;
    /// <summary>Wert von "rules" mit den Änderungen.</summary>
    FRulesJson: string;
    /// <summary>Im Projekt: "rules" der globalen Einstellungen, für die Anzeige „(global: …)“.</summary>
    FGlobalRulesJson: string;
    /// <summary>Editor auf der gezeigten Seite; gehört der Seite.</summary>
    FEditor: TAtlasRulesEditor;
    /// <summary>Neuen Wert AUpdated von "rules" übernehmen; nur die geänderten Regeln gehen in die Datei.</summary>
    procedure ApplyRules(const AUpdated: string);
    /// <summary>Ereignisse des Editors anschließen.</summary>
    procedure Connect;
    /// <summary>Regel-Editor geändert: Wert übernehmen und den Stand nachführen.</summary>
    procedure EditorChange(Sender: TObject);
    /// <summary>Regel-Editor in der Höhe geändert.</summary>
    procedure EditorResize(Sender: TObject);
    /// <summary>„Folgen prüfen …“ (#2602): Probelauf der Regel, bei Wahl „Einschalten“ schaltet der Editor sie ein.
    /// </summary>
    procedure PreviewRequested(Sender: TObject; const ARuleId, AEntryJson: string);
    /// <summary>Regel AId im Editor einschalten, wenn er noch da ist.</summary>
    procedure EnableRule(const AId: string);
    /// <summary>Hinweis „Widerspruch mit einer Einstellung“ (#2612) zur Regel ARuleId.</summary>
    function Conflict(const ARuleId: string): TAtlasRuleConflict;
    /// <summary>Knopf „Setzen“ im Hinweis: Option der Regel angleichen.</summary>
    procedure ConflictSetValue(Sender: TObject; const AConflict: TAtlasRuleConflict);
    /// <summary>Knopf „Ignorieren“ im Hinweis: Widerspruch für diese Einstellungsdatei merken.</summary>
    procedure ConflictIgnore(Sender: TObject; const AConflict: TAtlasRuleConflict);
  public
    /// <summary>Regel-Editor für den Dialog AHost mit den Diensten des Moduls.</summary>
    constructor Create(const AHost: IAtlasRuleEditorHost; const AServices: TAtlasRuleEditorServices);
    destructor Destroy; override;
    /// <summary>Erzeugt je Dialog einen Regel-Editor mit AServices.</summary>
    class function FactoryFor(const AServices: TAtlasRuleEditorServices): TAtlasRuleEditorFactory; static;
    /// <inheritdoc/>
    function Groups: TArray<string>;
    /// <inheritdoc/>
    function GroupCaption(const AGroup: string): string;
    /// <inheritdoc/>
    procedure SetValues(const ARulesJson, AGlobalRulesJson: string);
    /// <inheritdoc/>
    procedure ResetValues;
    /// <inheritdoc/>
    procedure SetCatalog(const AJson: string);
    /// <inheritdoc/>
    function Build(AParent: TComponent; const APlace: TAtlasRuleEditorPlace; const AGroup: string): TComponent;
    /// <inheritdoc/>
    procedure Cleared;
    /// <inheritdoc/>
    function FindGroup(const AId: string; out AGroup: string): Boolean;
    /// <inheritdoc/>
    function SelectRule(const AId: string): Boolean;
    /// <inheritdoc/>
    procedure Close;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Controls;

{ TAtlasRuleEditorPart }

constructor TAtlasRuleEditorPart.Create(const AHost: IAtlasRuleEditorHost; const AServices: TAtlasRuleEditorServices);
begin
  inherited Create;
  FHost := AHost;
  FServices := AServices;
end;

destructor TAtlasRuleEditorPart.Destroy;
begin
  FCatalog.Free;
  inherited Destroy;
end;

class function TAtlasRuleEditorPart.FactoryFor(const AServices: TAtlasRuleEditorServices): TAtlasRuleEditorFactory;
var
  mServices: TAtlasRuleEditorServices;
begin
  mServices := AServices;
  Result :=
    function(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart
    begin
      Result := TAtlasRuleEditorPart.Create(AHost, mServices);
    end;
end;

function TAtlasRuleEditorPart.Groups: TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(cAtlasRuleGroupIds));
  for mIndex := 0 to High(cAtlasRuleGroupIds) do
  begin
    Result[mIndex] := cAtlasRuleGroupIds[mIndex];
  end;
end;

function TAtlasRuleEditorPart.GroupCaption(const AGroup: string): string;
begin
  Result := AtlasRuleGroupCaption(AGroup);
end;

procedure TAtlasRuleEditorPart.SetValues(const ARulesJson, AGlobalRulesJson: string);
begin
  FRulesJson := ARulesJson;
  FGlobalRulesJson := AGlobalRulesJson;
end;

procedure TAtlasRuleEditorPart.ResetValues;
begin
  FRulesJson := '';
end;

procedure TAtlasRuleEditorPart.SetCatalog(const AJson: string);
var
  mOld: TJSONValue;
begin
  // Der gezeigte Editor liest aus dem Katalog: erst umstellen, dann den alten freigeben.
  mOld := FCatalog;
  try
    FCatalog := nil;
    if AJson <> '' then
    begin
      FCatalog := TJSONObject.ParseJSONValue(AJson);
    end;
    if FEditor <> nil then
    begin
      FEditor.SetRules(FCatalog, FRulesJson, FGlobalRulesJson);
    end;
  finally
    mOld.Free;
  end;
end;

function TAtlasRuleEditorPart.Build(AParent: TComponent; const APlace: TAtlasRuleEditorPlace;
  const AGroup: string): TComponent;
begin
  // Der Editor braucht für Tabelle und Auswahllisten ein Fenster. Mit AGroup nur diese Gruppe mit ihrem
  // Hauptschalter.
  FEditor := TAtlasRulesEditor.Create(AParent);
  FEditor.Table := FServices.Table;
  FEditor.Parent := AParent as TWinControl;
  FEditor.SetBounds(APlace.Left, APlace.Top, APlace.Width, APlace.Height);
  FEditor.Anchors := [akLeft, akTop, akRight];
  FEditor.FixedGroup := AGroup;
  FEditor.SetRules(FCatalog, FRulesJson, FGlobalRulesJson);
  Connect;
  FEditor.HandleNeeded;
  // Erst jetzt: Den Aufbau misst der Dialog selbst.
  FEditor.OnResize := EditorResize;
  Result := FEditor;
end;

procedure TAtlasRuleEditorPart.Connect;
begin
  FEditor.OnChange := EditorChange;
  FEditor.ConflictBar.Finder := Conflict;
  FEditor.ConflictBar.OnSetValue := ConflictSetValue;
  FEditor.ConflictBar.OnIgnore := ConflictIgnore;
  if Assigned(FServices.PreviewAvailable) and FServices.PreviewAvailable() then
  begin
    FEditor.PreviewButton.OnPreview := PreviewRequested;
  end;
end;

procedure TAtlasRuleEditorPart.Cleared;
begin
  FEditor := nil;
end;

procedure TAtlasRuleEditorPart.Close;
begin
  if FEditor <> nil then
  begin
    FEditor.OnChange := nil;
    FEditor.OnResize := nil;
    FEditor.ConflictBar.Finder := nil;
    FEditor.ConflictBar.OnSetValue := nil;
    FEditor.ConflictBar.OnIgnore := nil;
    FEditor.PreviewButton.OnPreview := nil;
    FEditor := nil;
  end;
  FHost := nil;
end;

function TAtlasRuleEditorPart.FindGroup(const AId: string; out AGroup: string): Boolean;
var
  mRow: TAtlasRuleRow;
begin
  Result := False;
  AGroup := '';
  if FCatalog = nil then
  begin
    Exit;
  end;
  for mRow in FServices.Table.Rows(FCatalog, FRulesJson, FGlobalRulesJson) do
  begin
    if SameText(mRow.Id, AId) then
    begin
      AGroup := mRow.Group;
      Result := True;
    end;
  end;
end;

function TAtlasRuleEditorPart.SelectRule(const AId: string): Boolean;
begin
  Result := (FEditor <> nil) and FEditor.SelectRule(AId);
end;

procedure TAtlasRuleEditorPart.ApplyRules(const AUpdated: string);
var
  mChange: TPair<string, string>;
begin
  // Nur die geänderten Regeln in die Datei: Kommentare und andere Regeln bleiben.
  for mChange in FServices.Table.Changes(FRulesJson, AUpdated) do
  begin
    FHost.WriteRule(mChange.Key, mChange.Value);
  end;
  FRulesJson := AUpdated;
end;

procedure TAtlasRuleEditorPart.EditorChange(Sender: TObject);
begin
  ApplyRules(FEditor.RulesJson);
  FHost.RulesChanged;
end;

procedure TAtlasRuleEditorPart.EditorResize(Sender: TObject);
begin
  FHost.EditorResized;
end;

procedure TAtlasRuleEditorPart.PreviewRequested(Sender: TObject; const ARuleId, AEntryJson: string);
var
  mRule: string;
  mKeep: IAtlasRuleEditorPart;
begin
  mRule := ARuleId;
  // Der Rückruf hält den Regel-Editor, auch wenn der Dialog vorher schließt.
  mKeep := Self;
  FServices.Preview(mRule, AEntryJson,
    procedure
    begin
      if mKeep <> nil then
      begin
        EnableRule(mRule);
      end;
    end);
end;

procedure TAtlasRuleEditorPart.EnableRule(const AId: string);
begin
  if FEditor <> nil then
  begin
    FEditor.EnableRule(AId);
  end;
end;

function TAtlasRuleEditorPart.Conflict(const ARuleId: string): TAtlasRuleConflict;
var
  mRow: TAtlasRuleRow;
begin
  Result := Default(TAtlasRuleConflict);
  if (FEditor = nil) or not Assigned(FServices.FindConflict) then
  begin
    Exit;
  end;
  for mRow in FEditor.Rows do
  begin
    if SameText(mRow.Id, ARuleId) then
    begin
      Result := FServices.FindConflict(mRow, FHost.ConfigFile);
    end;
  end;
end;

procedure TAtlasRuleEditorPart.ConflictSetValue(Sender: TObject; const AConflict: TAtlasRuleConflict);
begin
  if FEditor <> nil then
  begin
    FEditor.SetRuleOption(AConflict.RuleId, AConflict.Option, AConflict.SuggestedJson);
  end;
end;

procedure TAtlasRuleEditorPart.ConflictIgnore(Sender: TObject; const AConflict: TAtlasRuleConflict);
begin
  if Assigned(FServices.IgnoreConflict) then
  begin
    FServices.IgnoreConflict(AConflict, FHost.ConfigFile);
  end;
end;

end.
