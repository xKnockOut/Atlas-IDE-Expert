/// <summary>Regel-Editor im Dialog der Einstellungsdateien mit den Diensten des Moduls.</summary>
/// <remarks>
/// Verbindet den Regel-Editor (Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart) mit Regeltabelle, Widersprüchen (#2612)
/// und „Folgen prüfen …“ (#2602). Die Composition des Moduls meldet den Anbieter beim Registrieren an; Base fragt
/// laufende Module bei jedem Öffnen des Dialogs. Mit abgeschaltetem rules.preview zeigt der Regel-Editor den Knopf
/// „Folgen prüfen …“ nicht.</remarks>
unit Atlas.IDE.Rules.Shell.RuleEditorParts;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.RuleEditor;

type
  TAtlasRuleEditorParts = class
  public
    /// <summary>Anbieter des Regel-Editors; Befehle an den Server laufen über AScope.</summary>
    class function NewProvider(const AScope: IAtlasModuleScope): IAtlasRuleEditorProvider; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.Adapters.DialogProvider,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Hosting.DialogPart,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.RulePreview.Contract,
  Atlas.IDE.Rules.RulePreview.Providers.Previews,
  Atlas.IDE.Rules.Shell.RuleConflicts,
  Atlas.IDE.Rules.Shell.RulePreviewServices,
  Atlas.IDE.Rules.Shell.Settings;

function FindConflict(const ARow: TAtlasRuleRow; const AConfigFile: string): TAtlasRuleConflict;
begin
  Result := TAtlasRuleConflictHost.Find(ARow, AConfigFile);
end;

procedure IgnoreConflict(const AConflict: TAtlasRuleConflict; const AConfigFile: string);
begin
  TAtlasRuleConflictHost.Ignore(AConflict, AConfigFile);
end;

function PreviewOn: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.RulesPreview;
end;

/// <summary>„Folgen prüfen …“ mit den Diensten AServices.</summary>
function PreviewWith(const AServices: TAtlasRulePreviewServices): TAtlasRulePreviewReview;
var
  mServices: TAtlasRulePreviewServices;
begin
  mServices := AServices;
  Result :=
    procedure(const ARule, AEntryJson: string; const AEnable: TProc)
    var
      mPreviews: IAtlasRulePreviews;
    begin
      if PreviewOn then
      begin
        mPreviews := TAtlasRulePreviews.Create;
        mPreviews.Review(mServices, ARule, AEntryJson, AEnable);
      end;
    end;
end;

/// <summary>Dienste des Regel-Editors; Befehle über AScope.</summary>
function EditorServices(const AScope: IAtlasModuleScope): TAtlasRuleEditorServices;
begin
  Result := Default(TAtlasRuleEditorServices);
  Result.Table := TAtlasRuleTableProvider.Create;
  Result.FindConflict := FindConflict;
  Result.IgnoreConflict := IgnoreConflict;
  Result.PreviewAvailable := PreviewOn;
  Result.Preview := PreviewWith(TAtlasRulePreviewWiring.Services(AScope));
end;

/// <summary>Erzeugt je Dialog einen Regel-Editor mit AServices.</summary>
function PartFactory(const AServices: TAtlasRuleEditorServices): TAtlasRuleEditorFactory;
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

{ TAtlasRuleEditorParts }

class function TAtlasRuleEditorParts.NewProvider(const AScope: IAtlasModuleScope): IAtlasRuleEditorProvider;
begin
  Result := TAtlasRulesDialogProvider.Create(PartFactory(EditorServices(AScope)));
end;

end.
