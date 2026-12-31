/// <summary>Regel-Aktionen am Befund im Modul Prüfregeln: Regel einstellen, für eine Zeile unterdrücken, abschalten
/// (#909, #1755).</summary>
/// <remarks>Base fragt laufende Module nach IAtlasRuleActions (Atlas.IDE.Base.Foundation.Rules), aus dem Fenster
/// „Atlas-Prüfung“, dem Befund-Hover und dem Serverfenster:
/// - „Regel einstellen…“ öffnet den Dialog der Projekt-Einstellungen (ohne
///   Projekt den der globalen) im Knoten der Gruppe der Regel (Regel-Editor des Moduls).
/// - „Für diese Zeile unterdrücken“ springt zum Befund (außer er steht schon im
///   oberen Editor) und wendet die Code-Aktion rule.suppressLine des Servers an.
/// - „Regel abschalten“ schreibt rules.&lt;id&gt; = "off" in atlas.json des Projekts
///   bzw. ohne Projekt in die globale Datei; hat die Regel Optionen, nur
///   "severity". Kommentare und andere Schlüssel bleiben.
/// Dateien, Dialog, Code-Aktionen, Editor und Meldungsansicht von Base reicht die Shell als TAtlasRuleActionServices
/// herein, die Regeltabelle als IAtlasRuleTable. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Adapters.FindingActions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  /// <summary>Wert an einem Pfad einer Einstellungsdatei schreiben (APath wie "rules.no-with", AJson als JSON-Text);
  /// Kommentare und andere Schlüssel bleiben. False, wenn die Datei fehlt oder nicht zu schreiben ist.</summary>
  TAtlasRuleSettingsWrite = reference to function(const APath, AJson: string): Boolean;

  /// <summary>Im Editor zu Zeile und Zeichen (ab 0) der Datei AFileName springen.</summary>
  TAtlasRuleGoTo = reference to procedure(const AFileName: string; ALine, ACharacter: Integer);

  /// <summary>Was die Regel-Aktionen am Befund von Base brauchen; die Shell des Moduls setzt es.</summary>
  TAtlasRuleActionServices = record
    /// <summary>atlas.json des aktiven Projekts ('' ohne Projekt) und der Wert von "rules" darin ('' ohne).</summary>
    ProjectFile: TFunc<string>;
    ProjectRules: TFunc<string>;
    WriteProject: TAtlasRuleSettingsWrite;
    /// <summary>Globale Einstellungsdatei ('' ohne) und der Wert von "rules" darin ('' ohne).</summary>
    GlobalFile: TFunc<string>;
    GlobalRules: TFunc<string>;
    WriteGlobal: TAtlasRuleSettingsWrite;
    /// <summary>Einstellungsdialog der Datei bei der Regel öffnen.</summary>
    ShowRule: TProc<string>;
    /// <summary>Code-Aktionen am Befund der Editor-Funktionen; nil ohne sie.</summary>
    ProblemFixes: TFunc<IAtlasProblemFixes>;
    /// <summary>Zum Befund im Editor springen.</summary>
    JumpTo: TAtlasRuleGoTo;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
  end;

  TAtlasIdeRuleActions = class(TInterfacedObject, IAtlasRuleActions)
  private
    FTable: IAtlasRuleTable;
    FServices: TAtlasRuleActionServices;
    /// <summary>ARule in der Datei AFile mit dem Wert ARulesJson von "rules" abschalten; False, wenn AFile ''
    /// ist oder AWrite scheitert.</summary>
    function DisableIn(const AFile, AFileRules, ARule: string; const AWrite: TAtlasRuleSettingsWrite): Boolean;
  public
    /// <summary>Aktionen mit der Logik der Regeltabelle ATable und den Diensten AServices.</summary>
    constructor Create(const ATable: IAtlasRuleTable; const AServices: TAtlasRuleActionServices);
    /// <inheritdoc/>
    procedure Configure(const ARule: string);
    /// <inheritdoc/>
    procedure Suppress(const APlace: TAtlasRuleFindingPlace);
    /// <inheritdoc/>
    procedure Disable(const ARule: string);
  end;

implementation

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Rules.RuleEditor.Internals.Texts;

const
  /// <summary>Kennung der Code-Aktion (cRuleSuppressLineTag in Atlas.Common.CodeActions.Contract; das Plugin hängt
  /// nicht von Atlas.Common ab).</summary>
  cSuppressLineTag = 'rule.suppressLine';

{ TAtlasIdeRuleActions }

constructor TAtlasIdeRuleActions.Create(const ATable: IAtlasRuleTable; const AServices: TAtlasRuleActionServices);
begin
  inherited Create;
  FTable := ATable;
  FServices := AServices;
end;

function TAtlasIdeRuleActions.DisableIn(const AFile, AFileRules, ARule: string;
  const AWrite: TAtlasRuleSettingsWrite): Boolean;
var
  mPath, mJson: string;
begin
  if AFile = '' then
  begin
    Exit(False);
  end;
  // Nur "severity", wenn die Regel Optionen hat; Kommentare und alle anderen Schlüssel bleiben.
  FTable.SeverityChange(AFileRules, ARule, 'off', mPath, mJson);
  Result := AWrite(mPath, mJson);
  if Result then
  begin
    FServices.Message(TAtlasRuleActionStrings.Fmt(TAtlasRuleActionTextId.RuleDisabled,
      [ARule, ExtractFileName(AFile)]));
  end;
end;

procedure TAtlasIdeRuleActions.Configure(const ARule: string);
begin
  FServices.ShowRule(ARule);
end;

procedure TAtlasIdeRuleActions.Suppress(const APlace: TAtlasRuleFindingPlace);
var
  mFixes: IAtlasProblemFixes;
  mProblem: TAtlasProblem;
begin
  // Die Code-Aktion wenden die Editor-Funktionen an; ohne sie gibt es nichts zu tun.
  mFixes := FServices.ProblemFixes();
  if mFixes = nil then
  begin
    Exit;
  end;
  // Die Code-Aktion gilt für den oberen Editor: erst hin, dann anwenden.
  if APlace.FileName <> '' then
  begin
    FServices.JumpTo(APlace.FileName, APlace.StartLine, APlace.StartCharacter);
  end;
  mProblem := Default(TAtlasProblem);
  mProblem.StartLine := APlace.StartLine;
  mProblem.StartCharacter := APlace.StartCharacter;
  mProblem.EndLine := APlace.EndLine;
  mProblem.EndCharacter := APlace.EndCharacter;
  mFixes.ApplyTagged(mProblem, cSuppressLineTag);
end;

procedure TAtlasIdeRuleActions.Disable(const ARule: string);
begin
  // Ohne Projekt: globale Datei.
  if not DisableIn(FServices.ProjectFile(), FServices.ProjectRules(), ARule, FServices.WriteProject) then
  begin
    DisableIn(FServices.GlobalFile(), FServices.GlobalRules(), ARule, FServices.WriteGlobal);
  end;
end;

end.
