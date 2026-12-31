/// <summary>Befehle des Moduls Prüfregeln für die Palette.</summary>
/// <remarks>
/// Befehle des Moduls Prüfregeln (#1455) für die Palette, die die Modulklasse (Atlas.IDE.Rules.Adapters.Module)
/// als Methodenreferenz bekommt: Baseline des Projekts aktualisieren (#97, Atlas.IDE.Rules.Shell.BaselineUpdate),
/// Compilermeldungen in die Baseline (#530), Eigenschaftsregeln anwenden (#309,
/// Atlas.IDE.Rules.DfmRules.Hosting.Apply) und den Assistenten „Eigene Prüfregel“ (#1821,
/// Atlas.IDE.Rules.CustomRule.Providers.Command), auch in Datei › Neu › Weitere, „Regel daraus …“ (#2609,
/// Atlas.IDE.Rules.Shell.RuleFromExample), auch im Kontextmenü des Editors, und die Ansicht „Baseline“ (#2606,
/// Atlas.IDE.Rules.Shell.BaselineViewServices; Atlas-Menü, Ansicht und Palette).</remarks>
unit Atlas.IDE.Rules.Shell.Commands;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasRulesCommands = class
  public const
    /// <summary>Befehl der Ansicht „Baseline“ (#2606).</summary>
    cBaselineViewCommand = 'Atlas.BaselineView';
  public
    /// <summary>Befehle in der Sprache der IDE; AOpenBaselineView öffnet die Ansicht „Baseline“.</summary>
    class function All(const AOpenBaselineView: TProc): TArray<TAtlasModuleCommand>; static;
    /// <summary>Einträge im Atlas-Menü und unter Ansicht › Atlas in der Sprache der IDE.</summary>
    class function MenuEntries: TArray<TAtlasMenuEntry>; static;
    /// <summary>Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module,
    /// #3569).</summary>
    class function ModuleName: string; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Rules.DfmRules.Hosting.Apply,
  Atlas.IDE.Rules.CustomRule.Contract,
  Atlas.IDE.Rules.CustomRule.Providers.Command,
  Atlas.IDE.Rules.Adapters.Module,
  Atlas.IDE.Rules.Shell.BaselineUpdate,
  Atlas.IDE.Rules.Shell.RuleFromExample,
  Atlas.IDE.Rules.Shell.Services,
  Atlas.IDE.Rules.Shell.Settings,
  Atlas.IDE.Rules.Shell.Texts;

{ Eigenschaftsregeln (#309) }

procedure Warn(AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

/// <summary>„Eigenschaftsregeln anwenden“ für Formular, Projekt oder Projektgruppe.</summary>
procedure ApplyDfmPropertyRules(AScope: TAtlasDfmRulesScope);
begin
  if not TAtlasIdeSettings.Current.DfmPropertyRules then
  begin
    Exit;
  end;
  TAtlasIdeDfmPropertyRules.Execute(TAtlasIdeHost.ActiveSession, TAtlasRulesServices.CodeEdits, AScope,
    TAtlasUnopenedPolicies.FromSetting(TAtlasIdeSettings.Current.OpenForEdits), Warn);
end;

procedure ApplyDfmRulesForm;
begin
  ApplyDfmPropertyRules(TAtlasDfmRulesScope.Form);
end;

procedure ApplyDfmRulesProject;
begin
  ApplyDfmPropertyRules(TAtlasDfmRulesScope.Project);
end;

procedure ApplyDfmRulesGroup;
begin
  ApplyDfmPropertyRules(TAtlasDfmRulesScope.Group);
end;

function DfmPropertyRulesVisible: Boolean;
begin
  Result := TAtlasIdeSettings.Current.DfmPropertyRules;
end;

{ Baseline (#97, #530) }

function BaselineVisible: Boolean;
begin
  Result := TAtlasIdeRulesBaseline.Enabled;
end;

procedure UpdateBaseline;
begin
  TAtlasIdeRulesBaseline.UpdateActiveProject;
end;

procedure AddCompilerMessages;
begin
  TAtlasIdeRulesBaseline.AddCompilerMessages;
end;

{ Eigene Prüfregel (#1821) }

procedure NewCustomRule;
var
  mCommand: IAtlasCustomRuleCommand;
begin
  mCommand := TAtlasCustomRuleCommand.Create;
  mCommand.Run(TAtlasRulesServices.CustomRule);
end;

{ Ansicht „Baseline“ (#2606) }

function BaselineViewVisible: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.RuleChecksBaselineView;
end;

{ Regel daraus … (#2609) }

function RuleFromExampleVisible: Boolean;
begin
  Result := TAtlasRuleFromExampleHost.Available;
end;

procedure RuleFromExample;
begin
  TAtlasRuleFromExampleHost.Run;
end;

{ Befehle }

function Command(const AId: string; ACaption: TAtlasRulesShellTextId; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := Default(TAtlasModuleCommand);
  Result.Id := AId;
  Result.Caption := TAtlasRulesShellStrings.Text(ACaption);
  Result.Run := ARun;
  Result.Visible := AVisible;
end;

{ TAtlasRulesCommands }

class function TAtlasRulesCommands.ModuleName: string;
begin
  Result := TAtlasRulesShellStrings.Text(TAtlasRulesShellTextId.ModuleName);
end;

class function TAtlasRulesCommands.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mEntry: TAtlasMenuEntry;
begin
  mEntry := Default(TAtlasMenuEntry);
  mEntry.CommandId := cBaselineViewCommand;
  mEntry.Place := TAtlasMenuPlace.AtlasMenu;
  mEntry.Section := TAtlasRulesShellStrings.Text(TAtlasRulesShellTextId.ModuleName);
  Result := [mEntry];
  mEntry.Section := '';
  mEntry.Place := TAtlasMenuPlace.ViewMenu;
  mEntry.Caption := TAtlasRulesShellStrings.Text(TAtlasRulesShellTextId.BaselineViewMenu);
  Result := Result + [mEntry];
end;

class function TAtlasRulesCommands.All(const AOpenBaselineView: TProc): TArray<TAtlasModuleCommand>;
begin
  Result := [
    // Baseline des Projekts aktualisieren (#97); nur sichtbar, solange baseline.update an ist.
    Command('Atlas.UpdateBaseline', TAtlasRulesShellTextId.BaselineUpdateCommand, UpdateBaseline, BaselineVisible),
    // Compilermeldungen des letzten Builds in die Baseline (#530); mit derselben Einstellung abschaltbar.
    Command('Atlas.CompilerBaseline', TAtlasRulesShellTextId.CompilerBaselineCommand, AddCompilerMessages,
      BaselineVisible),
    // Ansicht „Baseline“ (#2606): Abbauplan und Verlauf; nur sichtbar, solange ruleChecks.baselineView an ist.
    Command(cBaselineViewCommand, TAtlasRulesShellTextId.BaselineViewCommand, AOpenBaselineView,
      BaselineViewVisible),
    // Eigenschaftsregeln anwenden (#309); nur sichtbar, solange dfmRules.apply an ist.
    Command('Atlas.ApplyDfmRulesForm', TAtlasRulesShellTextId.DfmRulesFormCommand, ApplyDfmRulesForm,
      DfmPropertyRulesVisible),
    Command('Atlas.ApplyDfmRulesProject', TAtlasRulesShellTextId.DfmRulesProjectCommand, ApplyDfmRulesProject,
      DfmPropertyRulesVisible),
    Command('Atlas.ApplyDfmRulesGroup', TAtlasRulesShellTextId.DfmRulesGroupCommand, ApplyDfmRulesGroup,
      DfmPropertyRulesVisible),
    // Assistent in Datei › Neu › Weitere (#1821); auch in der Palette.
    Command(TAtlasRulesModule.cNewCustomRuleCommand, TAtlasRulesShellTextId.RulesGalleryCustomRule, NewCustomRule,
      nil),
    // Regel aus dem Code unter dem Cursor (#2609); nur sichtbar, solange rules.fromExample an ist.
    Command(TAtlasRulesModule.cRuleFromExampleCommand, TAtlasRulesShellTextId.RuleFromExampleCommand,
      RuleFromExample, RuleFromExampleVisible)];
  Result[High(Result) - 1].Description := TAtlasRulesShellStrings.Text(
    TAtlasRulesShellTextId.RulesGalleryCustomRuleHint);
  Result[High(Result)].Description := TAtlasRulesShellStrings.Text(TAtlasRulesShellTextId.RuleFromExampleHint);
end;

end.
