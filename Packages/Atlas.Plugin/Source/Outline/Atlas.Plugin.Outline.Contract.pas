/// <summary>Knoten der Gliederung als Contract, damit Contracts anderer Features sie führen dürfen.</summary>
/// <remarks>
/// Knoten der Gliederung (#124, #845) als Contract, damit Contracts anderer Features sie führen dürfen (#3093);
/// Atlas.Plugin.Outline.Model führt die Typen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Outline.Contract;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>None: außerhalb von Typen (globale Deklarationen, Typen auf Unit-Ebene).</summary>
  TAtlasOutlineVisibility = (None, StrictPrivate, Private, StrictProtected, Protected, Public, Published);
  TAtlasOutlineCategory = (Section, TypeDecl, Field, Method, PropertyDecl, Constant, Variable, Routine,
    EnumMember);
{$SCOPEDENUMS OFF}
  TAtlasOutlineVisibilities = set of TAtlasOutlineVisibility;
  TAtlasOutlineCategories = set of TAtlasOutlineCategory;

  TAtlasOutlineNode = record
    Name: string;
    /// <summary>Art des Typs („class“, „record“, „interface“); sonst leer.</summary>
    Detail: string;
    /// <summary>LSP SymbolKind.</summary>
    Kind: Integer;
    Category: TAtlasOutlineCategory;
    /// <summary>Ganze Deklaration, 0-basiert, Ende exklusiv.</summary>
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    /// <summary>Anfang des Namens, 0-basiert.</summary>
    NameLine: Integer;
    NameCharacter: Integer;
    Visibility: TAtlasOutlineVisibility;
    ClassMember: Boolean;
    IsOverride: Boolean;
    IsVirtual: Boolean;
    IsAbstract: Boolean;
    /// <summary>Deklariert, aber nicht implementiert (#124).</summary>
    Unimplemented: Boolean;
    /// <summary>Index des Elternknotens, -1 auf oberster Ebene.</summary>
    Parent: Integer;
    Depth: Integer;
    /// <summary>Rumpf einer Deklaration: nicht in der Liste, Declaration zeigt auf sie.</summary>
    Hidden: Boolean;
    /// <summary>Bei verborgenen Rümpfen die Deklaration, sonst -1.</summary>
    Declaration: Integer;
    /// <summary>Bei Deklarationen der Rumpf, sonst -1.</summary>
    Body: Integer;
    /// <summary>Position im Rumpf einer Routine (Kinder verborgen).</summary>
    InBody: Boolean;
    /// <summary>Bedingung des aktiven {$IFDEF}-Zweigs (#845), bei Deklarationen auch die ihres Rumpfs;
    /// sonst leer.</summary>
    Condition: string;
  end;

  TAtlasOutlineNodes = TArray<TAtlasOutlineNode>;

implementation

end.
