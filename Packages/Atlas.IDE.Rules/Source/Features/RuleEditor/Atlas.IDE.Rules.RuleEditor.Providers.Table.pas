/// <summary>IAtlasRuleTable über die Regeltabelle Atlas.IDE.Rules.RuleEditor.Internals.Table.</summary>
/// <remarks>
/// IAtlasRuleTable (Atlas.IDE.Rules.RuleEditor.Contract) über die Regeltabelle
/// Atlas.IDE.Rules.RuleEditor.Internals.Table. Die Shell des Moduls erzeugt sie und reicht sie dem Regel-Editor, dem
/// Dialog und den Regel-Aktionen am Befund.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Providers.Table;

interface

uses
  System.Generics.Collections,
  System.JSON,
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  TAtlasRuleTableProvider = class(TInterfacedObject, IAtlasRuleTable)
  public
    /// <inheritdoc/>
    function Rows(ACatalog: TJSONValue; const ARulesJson, AGlobalRulesJson: string): TArray<TAtlasRuleRow>;
    /// <inheritdoc/>
    procedure SeverityChange(const ARulesJson, AId, ASeverity: string; out APath, AJson: string);
    /// <inheritdoc/>
    function WithSeverity(const ARulesJson, AId, ASeverity: string): string;
    /// <inheritdoc/>
    function WithOption(const ARulesJson, AId, AOption, AValueJson: string): string;
    /// <inheritdoc/>
    function WithExclude(const ARulesJson, AId: string; const AExclude: TArray<string>): string;
    /// <inheritdoc/>
    function GroupOff(const ARulesJson, AGroup: string): Boolean;
    /// <inheritdoc/>
    function WithGroup(const ARulesJson, AGroup: string; AOn: Boolean): string;
    /// <inheritdoc/>
    function GroupOption(const ARulesJson, AGroup, AOption: string): string;
    /// <inheritdoc/>
    function WithGroupOption(const ARulesJson, AGroup, AOption, AValue: string): string;
    /// <inheritdoc/>
    function Filter(const ARows: TArray<TAtlasRuleRow>; const AGroup, AText: string): TArray<Integer>;
    /// <inheritdoc/>
    function OptionText(const AOption: TAtlasRuleOption): string;
    /// <inheritdoc/>
    function OptionJson(const AKind, AText: string; out AJson: string): Boolean;
    /// <inheritdoc/>
    function TableCells(const AOption: TAtlasRuleOption): TArray<TArray<string>>;
    /// <inheritdoc/>
    function TableJson(const AOption: TAtlasRuleOption; const ACells: TArray<TArray<string>>): string;
    /// <inheritdoc/>
    function OverridingRule(const ARows: TArray<TAtlasRuleRow>; const ARow: TAtlasRuleRow): string;
    /// <inheritdoc/>
    function ListText(const AItems: TArray<string>): string;
    /// <inheritdoc/>
    function ParseList(const AText: string): TArray<string>;
    /// <inheritdoc/>
    function Changes(const AOldJson, ANewJson: string): TArray<TPair<string, string>>;
    /// <inheritdoc/>
    function EntryJson(const ARulesJson, AId: string): string;
  end;

implementation

uses
  Atlas.IDE.Rules.RuleEditor.Internals.Table;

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
