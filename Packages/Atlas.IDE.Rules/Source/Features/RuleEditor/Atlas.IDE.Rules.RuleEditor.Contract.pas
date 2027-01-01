/// <summary>Vertrag des Regel-Editors: Zeilen der Regeltabelle und die Logik der Tabelle für die Oberfläche.</summary>
/// <remarks>
/// Vertrag des Regel-Editors (#909, #1755): Zeilen der Regeltabelle (Katalog des Servers und Wert von "rules") und
/// IAtlasRuleTable, über die der Regel-Editor, der Dialog der Einstellungsdateien und die Regel-Aktionen am Befund
/// die Logik der Tabelle (Atlas.IDE.Rules.RuleEditor.Internals.Table) erreichen. Die Shell des Moduls erzeugt die
/// Implementierung (Atlas.IDE.Rules.RuleEditor.Providers.Table) und reicht sie hinein.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Contract;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Base.Foundation.RuleEditor;

const
  /// <summary>Gruppen des Regelkatalogs (TRuleGroup des Servers) in der Reihenfolge der Seite Prüfregeln.</summary>
  cAtlasRuleGroupIds: array[0..14] of string = ('find-bugs', 'exceptions', 'threads', 'database', 'compiler',
    'robustness', 'migration', 'performance', 'security', 'components', 'forms', 'architecture', 'style', 'packages',
    'internal');
  /// <summary>Gruppe „Compiler vorab“ (#1024) mit der Option "typeLevel".</summary>
  cAtlasRuleCompilerGroup = 'compiler';

type
  /// <summary>Spalte einer Option der Art "object-list" (#1133).</summary>
  TAtlasRuleColumn = record
    Name: string;
    /// <summary>Der Wert ist eine Liste von Texten (in der Zelle mit "; " getrennt).</summary>
    List: Boolean;
  end;

  /// <summary>Option einer Regel aus dem Katalog; Werte als JSON-Text.</summary>
  TAtlasRuleOption = record
    Name: string;
    /// <summary>"integer", "boolean", "string", "string-list", "number-list" (#937), "object-list" (#1133) oder
    /// "json".</summary>
    Kind: string;
    /// <summary>Nur "object-list": Spalten der Tabelle.</summary>
    Columns: TArray<TAtlasRuleColumn>;
    /// <summary>Vorgabe als JSON-Text; '' = keine.</summary>
    DefaultJson: string;
    Description: string;
    /// <summary>Eingestellter Wert als JSON-Text; '' = Vorgabe.</summary>
    ValueJson: string;
  end;

  TAtlasRuleRow = record
    Id: string;
    Name: string;
    Category: string;
    /// <summary>Vorgabe des Katalogs, z. B. "warning".</summary>
    DefaultSeverity: string;
    /// <summary>Eingestellter Schweregrad; '' = Vorgabe.</summary>
    Severity: string;
    /// <summary>Die Regel ist als Objekt mit Optionen eingestellt.</summary>
    HasOptions: Boolean;
    /// <summary>Steht im Katalog des Servers.</summary>
    Known: Boolean;
    /// <summary>Im Projekt: Schweregrad aus den globalen Einstellungen; '' = dort nicht gesetzt.</summary>
    GlobalSeverity: string;
    /// <summary>Gruppe des Katalogs, z. B. "exceptions"; '' = unbekannt.</summary>
    Group: string;
    Description: string;
    /// <summary>Beispiel mit Befund und ohne.</summary>
    Bad: string;
    Good: string;
    Experimental: Boolean;
    Options: TArray<TAtlasRuleOption>;
    /// <summary>Muster aus "exclude" (Glob oder Unit-Name).</summary>
    Exclude: TArray<string>;
    /// <summary>Regeln, die diese übersteuern (Katalog "overriddenBy", #1025): Ist eine davon an, meldet diese
    /// nichts.</summary>
    OverriddenBy: TArray<string>;
    /// <summary>Wirksamer Schweregrad: eingestellt, sonst global, sonst Vorgabe.</summary>
    function Effective: string;
    /// <summary>Regel meldet etwas (wirksamer Schweregrad nicht "off").</summary>
    function Enabled: Boolean;
    /// <summary>AText kommt in Kennung, Name, Kategorie oder Beschreibung vor (ohne Groß-/Kleinschreibung); ''
    /// passt immer.</summary>
    function Matches(const AText: string): Boolean;
  end;

  /// <summary>Widerspruch einer Option mit einer Einstellung (#2612), z. B. method-order.placement mit
  /// editor.methodPlacement: Die Regel meldet, was die Einstellung selbst erzeugt.</summary>
  TAtlasRuleConflict = record
    /// <summary>Schlüssel des Eintrags der Tabelle ("method-order.placement"); '' = kein Widerspruch.</summary>
    Id: string;
    RuleId: string;
    Option: string;
    /// <summary>Wert der Option (Text, nicht JSON).</summary>
    RuleValue: string;
    /// <summary>Beschriftung der Einstellung und ihr Wert, wie die Oberfläche sie nennt.</summary>
    SettingCaption: string;
    SettingValue: string;
    /// <summary>Was der Widerspruch bewirkt (ein Satz).</summary>
    Consequence: string;
    /// <summary>Wert, den „setzen“ der Option gibt (JSON-Text).</summary>
    SuggestedJson: string;
    /// <summary>Der Wert zum Anzeigen in „Option = Wert setzen“.</summary>
    SuggestedText: string;
    /// <summary>Gibt es einen Widerspruch?</summary>
    function Present: Boolean;
  end;

  /// <summary>Widerspruch der Regel ARuleId mit einer Einstellung; ohne Widerspruch ist Present False.</summary>
  TAtlasRuleConflictFinder = reference to function(const ARuleId: string): TAtlasRuleConflict;

  /// <summary>Liest die Einstellung AKey ("editor.methodPlacement") als Text; False ohne Wert.</summary>
  TAtlasRuleSettingReader = reference to function(const AKey: string; out AValue: string): Boolean;

  /// <summary>Widersprüche von Regeloptionen mit Einstellungen des Plugins und die je Einstellungsdatei ignorierten
  /// (#2612).</summary>
  IAtlasRuleConflicts = interface
    ['{B3F1A6D2-5C84-4E19-9A70-6D2E8C4F0B17}']
    /// <summary>Widerspruch der eingeschalteten Regel ARow mit einer Einstellung in der bearbeiteten Datei
    /// AConfigFile; ohne Widerspruch oder wenn er für die Datei ignoriert ist, ist Present False.</summary>
    function Find(const ARow: TAtlasRuleRow; const AConfigFile: string;
      const AReader: TAtlasRuleSettingReader): TAtlasRuleConflict;
    /// <summary>AConflict gilt für die bearbeitete Datei AConfigFile nicht mehr; False, wenn es sich nicht merken
    /// lässt.</summary>
    function Ignore(const AConflict: TAtlasRuleConflict; const AConfigFile: string): Boolean;
  end;

  /// <summary>Logik der Regeltabelle (Atlas.IDE.Rules.RuleEditor.Internals.Table) für die Oberfläche; Werte von "rules"
  /// als JSON-Text.</summary>
  IAtlasRuleTable = interface
    ['{6D0C9E1B-4F27-4B8A-9C3E-2A7F5D1B8E40}']
    /// <summary>Zeilen aus ACatalog (atlas.server.settingsCatalog, darf nil sein), ARulesJson und dem Wert der
    /// anderen Ebene AGlobalRulesJson ('' ohne).</summary>
    function Rows(ACatalog: TJSONValue; const ARulesJson, AGlobalRulesJson: string): TArray<TAtlasRuleRow>;
    /// <summary>Pfad und JSON-Text, um ASeverity für AId zu setzen ('' = entfernen).</summary>
    procedure SeverityChange(const ARulesJson, AId, ASeverity: string; out APath, AJson: string);
    /// <summary>Neuer Wert von "rules" mit ASeverity für AId; '' entfernt die Regel (bei Optionen nur
    /// "severity").</summary>
    function WithSeverity(const ARulesJson, AId, ASeverity: string): string;
    /// <summary>Neuer Wert von "rules" mit Option AOption = AValueJson (JSON-Text) für AId; '' entfernt die
    /// Option.</summary>
    function WithOption(const ARulesJson, AId, AOption, AValueJson: string): string;
    /// <summary>Neuer Wert von "rules" mit den Mustern AExclude in "exclude" von AId; leer entfernt sie.</summary>
    function WithExclude(const ARulesJson, AId: string; const AExclude: TArray<string>): string;
    /// <summary>Ist die Gruppe AGroup in "rules" abgeschaltet?</summary>
    function GroupOff(const ARulesJson, AGroup: string): Boolean;
    /// <summary>Neuer Wert von "rules" mit dem Hauptschalter der Gruppe AGroup an (AOn) oder aus.</summary>
    function WithGroup(const ARulesJson, AGroup: string; AOn: Boolean): string;
    /// <summary>Option AOption der Gruppe als Text; '' = nicht gesetzt.</summary>
    function GroupOption(const ARulesJson, AGroup, AOption: string): string;
    /// <summary>Neuer Wert von "rules" mit Option AOption = AValue (Text) der Gruppe; '' entfernt sie.</summary>
    function WithGroupOption(const ARulesJson, AGroup, AOption, AValue: string): string;
    /// <summary>Indizes der Zeilen, die zu AGroup gehören ('' = alle) und auf AText passen.</summary>
    function Filter(const ARows: TArray<TAtlasRuleRow>; const AGroup, AText: string): TArray<Integer>;
    /// <summary>Wert der Option als Feldtext: eingestellt, sonst Vorgabe.</summary>
    function OptionText(const AOption: TAtlasRuleOption): string;
    /// <summary>Feldtext AText einer Option der Art AKind als JSON-Text; '' = Vorgabe. False bei ungültiger
    /// Eingabe.</summary>
    function OptionJson(const AKind, AText: string; out AJson: string): Boolean;
    /// <summary>Zellen einer Option der Art "object-list": je Objekt eine Zeile mit den Spalten der Option.</summary>
    function TableCells(const AOption: TAtlasRuleOption): TArray<TArray<string>>;
    /// <summary>JSON-Text zu den Zellen ACells mit den Spalten von AOption; "[]" ohne Zeile.</summary>
    function TableJson(const AOption: TAtlasRuleOption; const ACells: TArray<TArray<string>>): string;
    /// <summary>Kennung der eingeschalteten Regel, die ARow übersteuert; '' ohne.</summary>
    function OverridingRule(const ARows: TArray<TAtlasRuleRow>; const ARow: TAtlasRuleRow): string;
    /// <summary>Muster als Feldtext, mit "; " getrennt.</summary>
    function ListText(const AItems: TArray<string>): string;
    /// <summary>Feldtext an ";" geteilt, ohne Leerraum und leere Einträge.</summary>
    function ParseList(const AText: string): TArray<string>;
    /// <summary>Änderungen von "rules" zwischen AOldJson und ANewJson je Regel als Pfad und JSON-Text.</summary>
    function Changes(const AOldJson, ANewJson: string): TArray<TPair<string, string>>;
    /// <summary>Eintrag der Regel AId in ARulesJson als JSON-Text; '' ohne Eintrag (#2602).</summary>
    function EntryJson(const ARulesJson, AId: string): string;
  end;

  /// <summary>Widerspruch der Regel ARow mit einer Einstellung in der bearbeiteten Datei AConfigFile (#2612).</summary>
  TAtlasRuleConflictLookup = reference to function(const ARow: TAtlasRuleRow;
    const AConfigFile: string): TAtlasRuleConflict;
  /// <summary>AConflict gilt für die bearbeitete Datei AConfigFile nicht mehr.</summary>
  TAtlasRuleConflictIgnore = reference to procedure(const AConflict: TAtlasRuleConflict; const AConfigFile: string);
  /// <summary>„Folgen prüfen …“ (#2602): ARule mit dem Eintrag AEntryJson zeigen; AEnable schaltet sie im Regel-Editor
  /// ein.</summary>
  TAtlasRulePreviewReview = reference to procedure(const ARule, AEntryJson: string; const AEnable: TProc);

  /// <summary>Was der Regel-Editor im Dialog der Einstellungsdateien vom Modul braucht; die Shell setzt es.</summary>
  TAtlasRuleEditorServices = record
    Table: IAtlasRuleTable;
    FindConflict: TAtlasRuleConflictLookup;
    IgnoreConflict: TAtlasRuleConflictIgnore;
    /// <summary>Soll der Regel-Editor „Folgen prüfen …“ anbieten? nil = nein.</summary>
    PreviewAvailable: TFunc<Boolean>;
    Preview: TAtlasRulePreviewReview;
  end;

  /// <summary>Erzeugt den Regel-Editor für den Dialog AHost.</summary>
  TAtlasRuleEditorFactory = reference to function(const AHost: IAtlasRuleEditorHost): IAtlasRuleEditorPart;

implementation

{ TAtlasRuleConflict }

function TAtlasRuleConflict.Present: Boolean;
begin
  Result := Id <> '';
end;

{ TAtlasRuleRow }

function TAtlasRuleRow.Effective: string;
begin
  Result := Severity;
  if Result = '' then
  begin
    Result := GlobalSeverity;
  end;
  if Result = '' then
  begin
    Result := DefaultSeverity;
  end;
end;

function TAtlasRuleRow.Enabled: Boolean;
begin
  Result := not SameText(Effective, 'off');
end;

function TAtlasRuleRow.Matches(const AText: string): Boolean;
var
  mNeedle: string;
begin
  if AText = '' then
  begin
    Exit(True);
  end;
  mNeedle := AText.ToLower;
  Result := Id.ToLower.Contains(mNeedle) or Name.ToLower.Contains(mNeedle) or
    Category.ToLower.Contains(mNeedle) or Description.ToLower.Contains(mNeedle);
end;

end.
