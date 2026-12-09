unit Atlas.IDE.Rules.RuleEditor.Providers.Table;

// IAtlasRuleTable (Atlas.IDE.Rules.RuleEditor.Contract) über die Regeltabelle Atlas.IDE.Rules.RuleEditor.Table. Die
// Shell des Moduls erzeugt sie und reicht sie dem Regel-Editor, dem Dialog und den Regel-Aktionen am Befund.

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  TAtlasRuleTableProvider = class(TInterfacedObject, IAtlasRuleTable)
  public
    function Rows(ACatalog: TJSONValue; const ARulesJson, AGlobalRulesJson: string): TArray<TAtlasRuleRow>;
    procedure SeverityChange(const ARulesJson, AId, ASeverity: string; out APath, AJson: string);
    function WithSeverity(const ARulesJson, AId, ASeverity: string): string;
    function WithOption(const ARulesJson, AId, AOption, AValueJson: string): string;
    function WithExclude(const ARulesJson, AId: string; const AExclude: TArray<string>): string;
    function GroupOff(const ARulesJson, AGroup: string): Boolean;
    function WithGroup(const ARulesJson, AGroup: string; AOn: Boolean): string;
    function GroupOption(const ARulesJson, AGroup, AOption: string): string;
    function WithGroupOption(const ARulesJson, AGroup, AOption, AValue: string): string;
    function Filter(const ARows: TArray<TAtlasRuleRow>; const AGroup, AText: string): TArray<Integer>;
    function OptionText(const AOption: TAtlasRuleOption): string;
    function OptionJson(const AKind, AText: string; out AJson: string): Boolean;
    function TableCells(const AOption: TAtlasRuleOption): TArray<TArray<string>>;
    function TableJson(const AOption: TAtlasRuleOption; const ACells: TArray<TArray<string>>): string;
    function OverridingRule(const ARows: TArray<TAtlasRuleRow>; const ARow: TAtlasRuleRow): string;
    function ListText(const AItems: TArray<string>): string;
    function ParseList(const AText: string): TArray<string>;
    function Changes(const AOldJson, ANewJson: string): TArray<TPair<string, string>>;
    function EntryJson(const ARulesJson, AId: string): string;
  end;

implementation

uses
  Atlas.IDE.Rules.RuleEditor.Table;

{ TAtlasRuleTableProvider }

function TAtlasRuleTableProvider.Rows(ACatalog: TJSONValue;
  const ARulesJson, AGlobalRulesJson: string): TArray<TAtlasRuleRow>;
begin
  Result := TAtlasRuleTable.Rows(ACatalog, ARulesJson, AGlobalRulesJson);
end;

procedure TAtlasRuleTableProvider.SeverityChange(const ARulesJson, AId, ASeverity: string; out APath, AJson: string);
begin
  TAtlasRuleTable.SeverityChange(ARulesJson, AId, ASeverity, APath, AJson);
end;

function TAtlasRuleTableProvider.WithSeverity(const ARulesJson, AId, ASeverity: string): string;
begin
  Result := TAtlasRuleTable.WithSeverity(ARulesJson, AId, ASeverity);
end;

function TAtlasRuleTableProvider.WithOption(const ARulesJson, AId, AOption, AValueJson: string): string;
begin
  Result := TAtlasRuleTable.WithOption(ARulesJson, AId, AOption, AValueJson);
end;

function TAtlasRuleTableProvider.WithExclude(const ARulesJson, AId: string; const AExclude: TArray<string>): string;
begin
  Result := TAtlasRuleTable.WithExclude(ARulesJson, AId, AExclude);
end;

function TAtlasRuleTableProvider.GroupOff(const ARulesJson, AGroup: string): Boolean;
begin
  Result := TAtlasRuleTable.GroupOff(ARulesJson, AGroup);
end;

function TAtlasRuleTableProvider.WithGroup(const ARulesJson, AGroup: string; AOn: Boolean): string;
begin
  Result := TAtlasRuleTable.WithGroup(ARulesJson, AGroup, AOn);
end;

function TAtlasRuleTableProvider.GroupOption(const ARulesJson, AGroup, AOption: string): string;
begin
  Result := TAtlasRuleTable.GroupOption(ARulesJson, AGroup, AOption);
end;

function TAtlasRuleTableProvider.WithGroupOption(const ARulesJson, AGroup, AOption, AValue: string): string;
begin
  Result := TAtlasRuleTable.WithGroupOption(ARulesJson, AGroup, AOption, AValue);
end;

function TAtlasRuleTableProvider.Filter(const ARows: TArray<TAtlasRuleRow>;
  const AGroup, AText: string): TArray<Integer>;
begin
  Result := TAtlasRuleTable.Filter(ARows, AGroup, AText);
end;

function TAtlasRuleTableProvider.OptionText(const AOption: TAtlasRuleOption): string;
begin
  Result := TAtlasRuleTable.OptionText(AOption);
end;

function TAtlasRuleTableProvider.OptionJson(const AKind, AText: string; out AJson: string): Boolean;
begin
  Result := TAtlasRuleTable.OptionJson(AKind, AText, AJson);
end;

function TAtlasRuleTableProvider.TableCells(const AOption: TAtlasRuleOption): TArray<TArray<string>>;
begin
  Result := TAtlasRuleTable.TableCells(AOption);
end;

function TAtlasRuleTableProvider.TableJson(const AOption: TAtlasRuleOption;
  const ACells: TArray<TArray<string>>): string;
begin
  Result := TAtlasRuleTable.TableJson(AOption, ACells);
end;

function TAtlasRuleTableProvider.OverridingRule(const ARows: TArray<TAtlasRuleRow>; const ARow: TAtlasRuleRow): string;
begin
  Result := TAtlasRuleTable.OverridingRule(ARows, ARow);
end;

function TAtlasRuleTableProvider.ListText(const AItems: TArray<string>): string;
begin
  Result := TAtlasRuleTable.ListText(AItems);
end;

function TAtlasRuleTableProvider.ParseList(const AText: string): TArray<string>;
begin
  Result := TAtlasRuleTable.ParseList(AText);
end;

function TAtlasRuleTableProvider.Changes(const AOldJson, ANewJson: string): TArray<TPair<string, string>>;
begin
  Result := TAtlasRuleTable.Changes(AOldJson, ANewJson);
end;

function TAtlasRuleTableProvider.EntryJson(const ARulesJson, AId: string): string;
begin
  Result := TAtlasRuleTable.EntryJson(ARulesJson, AId);
end;

end.
