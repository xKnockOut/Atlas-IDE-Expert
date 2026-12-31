/// <summary>Vertrag der Atlas-Gliederung in der Strukturansicht der IDE: Baum, Quellen und Rechnung.</summary>
/// <remarks>
/// Die Anbindung an die Strukturansicht (#2655) hält nur den Baum und fragt IAtlasStructurePlan, ob Atlas den Kontext
/// setzt und welcher Eintrag zur Einfügemarke gehört.</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Structure;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Outline.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Werte von outline.structureView: Off wie ohne Atlas, Fallback nur ohne Struktur der IDE, Replace
  /// immer für Pascal-Units.</summary>
  TAtlasStructureMode = (Off, Fallback, Replace);
  /// <summary>Art eines Eintrags.</summary>
  TAtlasStructureKind = (Section, UsesClause, UsedUnit, TypeDecl, Member, Routine, Region, Other);
{$SCOPEDENUMS OFF}

  /// <summary>Eintrag des Baums; Eltern und Kinder sind Indizes in Items.</summary>
  TAtlasStructureItem = record
    Caption: string;
    /// <summary>Name ohne Zusatz (Befunde, Art des Typs).</summary>
    Name: string;
    Kind: TAtlasStructureKind;
    /// <summary>Sprungziel, 0-basiert.</summary>
    Line: Integer;
    Character: Integer;
    /// <summary>Bereich der Deklaration, 0-basiert, Ende exklusiv.</summary>
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    /// <summary>Rumpf einer Methode; BodyLine -1 ohne.</summary>
    BodyLine: Integer;
    BodyCharacter: Integer;
    BodyEndLine: Integer;
    BodyEndCharacter: Integer;
    Parent: Integer;
    Children: TArray<Integer>;
    Depth: Integer;
    /// <summary>Knoten der Gliederung; -1 bei uses und Regionen.</summary>
    Node: Integer;
    Findings: Integer;
    /// <summary>Schwerste Stufe der Befunde; nur gültig bei Findings > 0.</summary>
    Worst: TAtlasProblemSeverity;
    /// <summary>Anfangs aufgeklappt (Regionen und Units der uses-Klausel nicht).</summary>
    Expanded: Boolean;
  end;

  /// <summary>Baum der Strukturansicht; Roots und Children stehen in Quelltextreihenfolge.</summary>
  TAtlasStructureTree = record
    Items: TArray<TAtlasStructureItem>;
    Roots: TArray<Integer>;
  end;

  /// <summary>Stand einer Datei, aus dem der Baum entsteht.</summary>
  TAtlasStructureInput = record
    Nodes: TAtlasOutlineNodes;
    Lines: TArray<string>;
    Problems: TArray<TAtlasProblem>;
    /// <summary>outline.structureView.findings und Modul der Probleme vorhanden.</summary>
    Findings: Boolean;
  end;

  /// <summary>Rechnung der Strukturansicht.</summary>
  IAtlasStructurePlan = interface
    ['{2E8A6D43-91BF-4C7E-B5D0-6C1F3E7A9D52}']
    /// <summary>Wert von outline.structureView; unbekannt gilt fallback.</summary>
    function ModeOf(const AText: string): TAtlasStructureMode;
    /// <summary>Setzt Atlas den Kontext? AIdeRoots: Wurzelknoten des Kontexts der IDE für die Unit; AEmptyMs: so
    /// lange ist er schon leer.</summary>
    function Provide(AMode: TAtlasStructureMode; AIsPascal: Boolean; AIdeRoots: Integer; AEmptyMs: UInt64):
      Boolean;
    /// <summary>Baum der Strukturansicht aus AInput.</summary>
    function Build(const AInput: TAtlasStructureInput): TAtlasStructureTree;
    /// <summary>Innerster Eintrag an der Stelle (0-basiert); -1 außerhalb.</summary>
    function ItemAt(const ATree: TAtlasStructureTree; ALine, ACharacter: Integer): Integer;
    /// <summary>„▲2“ bei Befunden, sonst leer.</summary>
    function Badge(const AItem: TAtlasStructureItem): string;
  end;

implementation

end.
