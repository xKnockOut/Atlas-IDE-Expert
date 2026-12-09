unit Atlas.IDE.Rules.Adapters.Module;

// Modulklasse der Prüfregeln (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
// (Atlas.IDE.Rules.Shell.Composition) über den Scope des Moduls bereitstellt:
// - Befehle (Palette): Baseline des Projekts aktualisieren (#97), Compilermeldungen in die Baseline (#530),
//   Eigenschaftsregeln anwenden (#309), den Assistenten „Eigene Prüfregel“ (#1821), auch in Datei › Neu ›
//   Weitere, und „Regel daraus …“ (#2609), auch im Kontextmenü des Editors,
// - das Aktualisieren der Baseline (IAtlasBaselineSource) für die Einrichtung der Willkommensseite (#759),
// - übernommene Einstellungen an die Marke „Wer gibt das frei?“ (#1877); die Marke selbst startet die
//   Composition als Teil der Feature-Tabelle.
// Befehle, Aktualisieren der Baseline und Übernehmen der Einstellungen reicht die Shell
// (Atlas.IDE.Rules.Shell.Commands, .Composition) als Methodenreferenzen im Konstruktor; die Modulklasse kennt
// keine Unit eines Features.

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Rules;

type
  /// <summary>Baseline von AProject über den Server aktualisieren; '' = gestartet, sonst der Grund.</summary>
  TAtlasRulesBaselineStart = reference to function(const AProject: string;
    const ADone: TAtlasBaselineUpdateDone): string;

  TAtlasRulesModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasBaselineSource, IAtlasAppliesSettings)
  public const
    cModuleId = 'atlas.rules';
    cSwitch = 'ruleChecks';
    /// <summary>Befehl des Assistenten „Eigene Prüfregel“; steht auch in Datei › Neu › Weitere.</summary>
    cNewCustomRuleCommand = 'Atlas.NewCustomRule';
    /// <summary>Befehl „Regel daraus …“ (#2609); steht auch im Kontextmenü des Editors.</summary>
    cRuleFromExampleCommand = 'Atlas.RuleFromExample';
  private
    FName: string;
    FActive: Boolean;
    FCommands: TFunc<TArray<TAtlasModuleCommand>>;
    FStartUpdate: TAtlasRulesBaselineStart;
    FApplySettings: TProc;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module);
    /// ACommands: Befehle des Moduls; AStartUpdate: Baseline aktualisieren; AApplySettings: geänderte
    /// Einstellungen an die laufenden Teile der Feature-Tabelle.</summary>
    constructor Create(const AName: string; const ACommands: TFunc<TArray<TAtlasModuleCommand>>;
      const AStartUpdate: TAtlasRulesBaselineStart; const AApplySettings: TProc);
    function Info: TAtlasModuleInfo;
    procedure Start;
    procedure Stop;
    function IsActive: Boolean;
    function Commands: TArray<TAtlasModuleCommand>;
    function MenuEntries: TArray<TAtlasMenuEntry>;
    function StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
    procedure ApplySettings;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost;

{ TAtlasRulesModule }

constructor TAtlasRulesModule.Create(const AName: string; const ACommands: TFunc<TArray<TAtlasModuleCommand>>;
  const AStartUpdate: TAtlasRulesBaselineStart; const AApplySettings: TProc);
begin
  inherited Create;
  FName := AName;
  FCommands := ACommands;
  FStartUpdate := AStartUpdate;
  FApplySettings := AApplySettings;
end;

function TAtlasRulesModule.Info: TAtlasModuleInfo;
begin
  // Die Befehle liefen mit den Editorbefehlen schon im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance, // german-ok
    TAtlasSafeLevel.Safe, cSwitch);
end;

procedure TAtlasRulesModule.Start;
begin
  FActive := True;
end;

procedure TAtlasRulesModule.Stop;
begin
  FActive := False;
end;

function TAtlasRulesModule.IsActive: Boolean;
begin
  Result := FActive;
end;

function TAtlasRulesModule.Commands: TArray<TAtlasModuleCommand>;
begin
  Result := FCommands();
end;

function TAtlasRulesModule.MenuEntries: TArray<TAtlasMenuEntry>;
begin
  SetLength(Result, 2);
  Result[0] := Default(TAtlasMenuEntry);
  Result[0].CommandId := cNewCustomRuleCommand;
  Result[0].Place := TAtlasMenuPlace.Gallery;
  Result[1] := Default(TAtlasMenuEntry);
  Result[1].CommandId := cRuleFromExampleCommand;
  Result[1].Place := TAtlasMenuPlace.EditorContext;
end;

function TAtlasRulesModule.StartUpdate(const AProject: string; const ADone: TAtlasBaselineUpdateDone): string;
begin
  Result := FStartUpdate(AProject, ADone);
end;

procedure TAtlasRulesModule.ApplySettings;
begin
  // editor.ownershipHints, editor.ownershipHints.onlyProblems (#1877): nur, solange die Marke läuft.
  FApplySettings();
end;

end.
