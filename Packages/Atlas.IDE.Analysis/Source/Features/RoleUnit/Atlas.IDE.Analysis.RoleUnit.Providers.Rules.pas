/// <summary>Regeln des Assistenten „Unit nach Architekturrolle“ als IAtlasRoleUnitRules über TAtlasRoleUnit.</summary>
/// <remarks>
/// Regeln des Assistenten „Unit nach Architekturrolle“ (#1821) als IAtlasRoleUnitRules für Dialog und Befehl;
/// rechnet über TAtlasRoleUnit (Atlas.IDE.Analysis.RoleUnit.Internals.Template).</remarks>
unit Atlas.IDE.Analysis.RoleUnit.Providers.Rules;

interface

uses
  Atlas.IDE.Analysis.RoleUnit.Contract;

type
  TAtlasRoleUnitRules = class(TInterfacedObject, IAtlasRoleUnitRules)
  public
    /// <summary>Bezeichner der Rolle ARole im Unit-Namen; '' für Root.</summary>
    function RoleName(ARole: TAtlasArchitectureRole): string;
    /// <summary>Name der Unit aus den Angaben AInput.</summary>
    function UnitName(const AInput: TAtlasRoleUnitInput): string;
    /// <summary>Erster Fehler der Angaben AInput; None, wenn alles stimmt.</summary>
    function Check(const AInput: TAtlasRoleUnitInput): TAtlasRoleUnitProblem;
    /// <summary>Rollen, die ARole im eigenen Feature (AOwn) und in fremden Features (AForeign) importieren
    /// darf.</summary>
    procedure Imports(ARole: TAtlasArchitectureRole; out AOwn, AForeign: TArray<TAtlasArchitectureRole>);
    /// <summary>Name der Contract-Unit des Features (Präfix.Feature.Contract).</summary>
    function ContractUnit(const AInput: TAtlasRoleUnitInput): string;
    /// <summary>Text der neuen Unit mit Kopfkommentar, Importregeln und uses des Contracts, falls
    /// AContractExists.</summary>
    function UnitText(const AInput: TAtlasRoleUnitInput; AContractExists: Boolean; const AOwnText, AForeignText,
      ALineBreak: string): string;
    /// <inheritdoc/>
    function RoleList(const ARoles: TArray<TAtlasArchitectureRole>; const ARootName: string): string;
    /// <summary>Präfixe aus architecture-role-import im JSON-Text von "rules"; leer ohne.</summary>
    function Prefixes(const ARulesJson: string): TArray<string>;
    /// <inheritdoc/>
    function PrefixOf(const AUnitName: string; const APrefixes: TArray<string>): string;
    /// <summary>Ordner der neuen Unit aus den Dateien AFiles des Projekts; AFallback ohne passende Datei.</summary>
    function FolderFor(const AInput: TAtlasRoleUnitInput; const AFiles: TArray<string>;
      const AFallback: string): string;
  end;

implementation

uses
  Atlas.IDE.Analysis.RoleUnit.Internals.Template;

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
