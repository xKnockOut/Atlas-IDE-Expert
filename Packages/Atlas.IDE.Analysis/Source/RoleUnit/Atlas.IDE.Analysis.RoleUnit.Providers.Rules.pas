unit Atlas.IDE.Analysis.RoleUnit.Providers.Rules;

// Regeln des Assistenten „Unit nach Architekturrolle“ (#1821) als IAtlasRoleUnitRules für Dialog und Befehl;
// rechnet über TAtlasRoleUnit (Atlas.IDE.Analysis.RoleUnit.Template).

interface

uses
  Atlas.IDE.Analysis.RoleUnit.Contract;

type
  TAtlasRoleUnitRules = class(TInterfacedObject, IAtlasRoleUnitRules)
  public
    function RoleName(ARole: TAtlasArchitectureRole): string;
    function UnitName(const AInput: TAtlasRoleUnitInput): string;
    function Check(const AInput: TAtlasRoleUnitInput): TAtlasRoleUnitProblem;
    procedure Imports(ARole: TAtlasArchitectureRole; out AOwn, AForeign: TArray<TAtlasArchitectureRole>);
    function ContractUnit(const AInput: TAtlasRoleUnitInput): string;
    function UnitText(const AInput: TAtlasRoleUnitInput; AContractExists: Boolean; const AOwnText, AForeignText,
      ALineBreak: string): string;
    function RoleList(const ARoles: TArray<TAtlasArchitectureRole>; const ARootName: string): string;
    function Prefixes(const ARulesJson: string): TArray<string>;
    function PrefixOf(const AUnitName: string; const APrefixes: TArray<string>): string;
    function FolderFor(const AInput: TAtlasRoleUnitInput; const AFiles: TArray<string>;
      const AFallback: string): string;
  end;

implementation

uses
  Atlas.IDE.Analysis.RoleUnit.Template;

{ TAtlasRoleUnitRules }

function TAtlasRoleUnitRules.RoleName(ARole: TAtlasArchitectureRole): string;
begin
  Result := TAtlasRoleUnit.RoleName(ARole);
end;

function TAtlasRoleUnitRules.UnitName(const AInput: TAtlasRoleUnitInput): string;
begin
  Result := TAtlasRoleUnit.UnitName(AInput);
end;

function TAtlasRoleUnitRules.Check(const AInput: TAtlasRoleUnitInput): TAtlasRoleUnitProblem;
begin
  Result := TAtlasRoleUnit.Check(AInput);
end;

procedure TAtlasRoleUnitRules.Imports(ARole: TAtlasArchitectureRole; out AOwn,
  AForeign: TArray<TAtlasArchitectureRole>);
begin
  TAtlasRoleUnit.Imports(ARole, AOwn, AForeign);
end;

function TAtlasRoleUnitRules.ContractUnit(const AInput: TAtlasRoleUnitInput): string;
begin
  Result := TAtlasRoleUnit.ContractUnit(AInput);
end;

function TAtlasRoleUnitRules.UnitText(const AInput: TAtlasRoleUnitInput; AContractExists: Boolean; const AOwnText,
  AForeignText, ALineBreak: string): string;
begin
  Result := TAtlasRoleUnit.UnitText(AInput, AContractExists, AOwnText, AForeignText, ALineBreak);
end;

function TAtlasRoleUnitRules.RoleList(const ARoles: TArray<TAtlasArchitectureRole>; const ARootName: string): string;
begin
  Result := TAtlasRoleUnit.RoleList(ARoles, ARootName);
end;

function TAtlasRoleUnitRules.Prefixes(const ARulesJson: string): TArray<string>;
begin
  Result := TAtlasRoleUnit.Prefixes(ARulesJson);
end;

function TAtlasRoleUnitRules.PrefixOf(const AUnitName: string; const APrefixes: TArray<string>): string;
begin
  Result := TAtlasRoleUnit.PrefixOf(AUnitName, APrefixes);
end;

function TAtlasRoleUnitRules.FolderFor(const AInput: TAtlasRoleUnitInput; const AFiles: TArray<string>;
  const AFallback: string): string;
begin
  Result := TAtlasRoleUnit.FolderFor(AInput, AFiles, AFallback);
end;

end.
