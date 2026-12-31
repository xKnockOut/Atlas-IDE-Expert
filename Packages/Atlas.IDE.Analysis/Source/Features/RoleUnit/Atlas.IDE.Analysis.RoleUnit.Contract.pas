/// <summary>Vertrag des Assistenten „Unit nach Architekturrolle“: Angaben, Rollen, Fehler, Regeln und Dienste von
/// Base.</summary>
/// <remarks>
/// Vertrag des Assistenten „Unit nach Architekturrolle“ (#1821): Angaben, Rollen und Fehler, die der Dialog und
/// die Regeln (Atlas.IDE.Analysis.RoleUnit.Internals.Template) teilen, dazu die Regeln als Interface für das Hosting
/// und die Dienste von Base, die die Shell hineinreicht.</remarks>
unit Atlas.IDE.Analysis.RoleUnit.Contract;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Rollen eines Features, Hosting nur bei Hosted-Features (Importregeln in docs/Architektur.md).</summary>
  TAtlasArchitectureRole = (Root, Contract, Internals, Providers, Adapters, Composition, Hosting);
  /// <summary>Erster Fehler der Angaben; None = in Ordnung.</summary>
  TAtlasRoleUnitProblem = (None, NoPrefix, BadPrefix, NoFeature, BadFeature, ReservedFeature, BadThing,
    ReservedThing);
{$SCOPEDENUMS OFF}

  /// <summary>Angaben des Assistenten.</summary>
  TAtlasRoleUnitInput = record
    Prefix: string;
    Feature: string;
    Role: TAtlasArchitectureRole;
    Thing: string;
  end;

  /// <summary>Regeln der Benennung und der Importe; erfüllt Atlas.IDE.Analysis.RoleUnit.Providers.Rules.</summary>
  IAtlasRoleUnitRules = interface
    ['{5DDD4841-80B8-4415-A1F0-39281B632334}']
    /// <summary>Bezeichner der Rolle im Unitnamen; '' für Root.</summary>
    function RoleName(ARole: TAtlasArchitectureRole): string;
    /// <summary>Name der Unit; Teile werden getrimmt.</summary>
    function UnitName(const AInput: TAtlasRoleUnitInput): string;
    /// <summary>Erster Fehler der Angaben.</summary>
    function Check(const AInput: TAtlasRoleUnitInput): TAtlasRoleUnitProblem;
    /// <summary>Rollen, die ARole importieren darf: im eigenen Feature (AOwn) und in fremden Features (AForeign).
    /// </summary>
    procedure Imports(ARole: TAtlasArchitectureRole; out AOwn, AForeign: TArray<TAtlasArchitectureRole>);
    /// <summary>Contract-Unit des Features (Prefix.Feature.Contract).</summary>
    function ContractUnit(const AInput: TAtlasRoleUnitInput): string;
    /// <summary>Text der Unit; siehe TAtlasRoleUnit.UnitText.</summary>
    function UnitText(const AInput: TAtlasRoleUnitInput; AContractExists: Boolean; const AOwnText, AForeignText,
      ALineBreak: string): string;
    /// <summary>Rollennamen durch Komma getrennt; Root heißt ARootName.</summary>
    function RoleList(const ARoles: TArray<TAtlasArchitectureRole>; const ARootName: string): string;
    /// <summary>"prefixes" von architecture-role-import aus dem JSON-Text von "rules"; leer ohne.</summary>
    function Prefixes(const ARulesJson: string): TArray<string>;
    /// <summary>Längstes Präfix aus APrefixes, mit dem AUnitName beginnt; '' ohne.</summary>
    function PrefixOf(const AUnitName: string; const APrefixes: TArray<string>): string;
    /// <summary>Ordner der neuen Unit (mit Trennzeichen am Ende) aus den Dateien des Projekts.</summary>
    function FolderFor(const AInput: TAtlasRoleUnitInput; const AFiles: TArray<string>;
      const AFallback: string): string;
  end;

  /// <summary>Legt die Unit AFileName mit AText im aktiven Projekt an; False mit AError.</summary>
  TAtlasRoleUnitCreate = reference to function(const AFileName, AText: string; out AError: string): Boolean;

  /// <summary>Dienste von Base für den Assistenten; die Shell setzt sie und nimmt sie beim Abmelden zurück.
  /// </summary>
  TAtlasRoleUnitServices = record
    /// <summary>JSON-Text von "rules" aus atlas.json des aktiven Projekts; '' ohne.</summary>
    ProjectRules: TFunc<string>;
    /// <summary>Dateien der Projektgruppe.</summary>
    GroupFiles: TFunc<TArray<string>>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
    CreateUnit: TAtlasRoleUnitCreate;
  end;

implementation

end.
