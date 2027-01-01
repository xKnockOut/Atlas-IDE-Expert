/// <summary>Was search_atlas_docs und explain_compiler_message vom Server brauchen: die Regeln des Katalogs.</summary>
/// <remarks>
/// Was search_atlas_docs und explain_compiler_message vom Server brauchen: die Regeln des Katalogs als reine Werte und
/// ihren Zustand im Projekt. Der Host verbindet es mit Rules (Adapters.Mcp.RuleDocs); die MCP-Werkzeuge kennen nur
/// diese Unit.</remarks>
unit Mcp.Contract.RuleDocs;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract;

type
  IMcpRuleDocs = interface
    ['{9222888D-9AC7-4A46-8656-074124F70597}']
    /// <summary>Alle Regeln des Katalogs; Name, Beschreibung und Beispiele in der Sprache ALanguage ("de" oder
    /// "en" wie TAtlasLocale.Code; sonst englisch).</summary>
    function Rules(const ALanguage: string): TArray<TFindingRuleInfo>;
    /// <summary>Wirksamer Schweregrad von ARuleId unter ASettings, Herkunft und Optionen aus ASettings.</summary>
    function State(const ARuleId: string; const ASettings: TServerSettings): TFindingRuleState;
    /// <summary>Läuft ARuleId für die Datei ARelativePath (relativ zum Projekt)? Zählt anders als State auch
    /// "overrides" und die Ausnahmen in den Optionen der Regel.</summary>
    function RuleOn(const ARuleId: string; const ASettings: TServerSettings; const ARelativePath: string): Boolean;
  end;

implementation

end.
