/// <summary>Vertrag der geerbten Mitglieder in der Gliederung: Antwort des Servers und „Überschreiben“.</summary>
/// <remarks>
/// Der Server liefert je Typ die Vorfahren mit ihren Mitgliedern (#2581); wie sie in der Liste stehen, entscheidet das
/// Fenster.</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Ancestors;

interface

uses
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Outline.Contract;

type
  /// <summary>Mitglied eines Vorfahrs.</summary>
  TAtlasOutlineInheritedMember = record
    Name: string;
    /// <summary>method, constructor, property, field.</summary>
    Kind: string;
    /// <summary>Schlüsselwort der Sichtbarkeit (protected, public …).</summary>
    Visibility: string;
    /// <summary>Kopf der Deklaration im Vorfahr.</summary>
    Signature: string;
    FileName: string;
    Line: Integer;
    Character: Integer;
    IsAbstract: Boolean;
    Overridden: Boolean;
  end;

  /// <summary>Vorfahr mit den Mitgliedern, die er selbst deklariert.</summary>
  TAtlasOutlineInheritedAncestor = record
    Name: string;
    UnitName: string;
    Library_: Boolean;
    Members: TArray<TAtlasOutlineInheritedMember>;
  end;

  /// <summary>Antwort des Servers für einen Typ der Gliederung.</summary>
  TAtlasOutlineInherited = record
    /// <summary>Name wie TypeName (ohne Typparameter).</summary>
    TypeName: string;
    /// <summary>Vorfahr, an dem die Kette abbrach; leer, wenn vollständig.</summary>
    Missing: string;
    Ancestors: TArray<TAtlasOutlineInheritedAncestor>;
  end;

  /// <summary>Geerbtes aller Typen einer Datei.</summary>
  TAtlasOutlineInheritedSet = TArray<TAtlasOutlineInherited>;

  /// <summary>Abstraktes Mitglied, das ein Typ der Gliederung überschreiben soll.</summary>
  TAtlasOutlineOverride = record
    /// <summary>Typ der Gliederung, der die Überschreibung bekommt.</summary>
    TypeNode: Integer;
    /// <summary>Kopf der Deklaration im Vorfahr.</summary>
    Signature: string;
    /// <summary>Schlüsselwort der Sichtbarkeit im Vorfahr.</summary>
    Visibility: string;
  end;

  /// <summary>Typen für die Anfrage, ihre Antwort und die Änderung für „Überschreiben“.</summary>
  IAtlasOutlineInheritedPlan = interface
    ['{5A93D7F0-3C16-4D28-A7B4-E08C6B25F139}']
    /// <summary>Klassen und Interfaces der Gliederung, die einen Vorfahr haben können, in Baumreihenfolge.
    /// </summary>
    function TypesOf(const ANodes: TAtlasOutlineNodes): TArray<Integer>;
    /// <summary>Namen der Typen aus TypesOf ohne Typparameter, wie der Server sie erwartet.</summary>
    function TypeNames(const ANodes: TAtlasOutlineNodes): TArray<string>;
    /// <summary>Antwort von atlas.server.inheritedMembers für ATypeName; False ohne gültige Antwort.</summary>
    function FromJson(const ATypeName, AText: string; out AResult: TAtlasOutlineInherited): Boolean;
    /// <summary>Änderung für „Überschreiben“ in AFileName mit dem Text AText: Sichtbarkeit und Deklaration vor dem
    /// end des Typs ATarget.TypeNode; ADeclarationLine: Zeile (0-basiert) der neuen Deklaration. False, wenn das end
    /// nicht in AText steht.</summary>
    function OverrideEdit(const ANodes: TAtlasOutlineNodes; const ATarget: TAtlasOutlineOverride;
      const AFileName, AText: string; out AEdit: TLspWorkspaceEdit; out ADeclarationLine: Integer): Boolean;
  end;

implementation

end.
