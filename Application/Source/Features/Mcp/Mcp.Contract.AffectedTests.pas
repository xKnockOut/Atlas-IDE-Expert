/// <summary>Was get_affected_tests vom Host braucht: den Bericht über die betroffenen Tests einer Änderung.</summary>
/// <remarks>
/// Was get_affected_tests (#1353) vom Host braucht: den Bericht über die betroffenen Tests einer Änderung. Der Host
/// bestimmt sie aus dem Unterschied laut Git oder SVN, dem Index der Gruppe und der Auswirkungsanalyse
/// (Adapters.Mcp.AffectedTests); die MCP-Werkzeuge kennen nur diese Unit.</remarks>
unit Mcp.Contract.AffectedTests;

interface

type
  /// <summary>Anfrage aus den Argumenten von get_affected_tests.</summary>
  TMcpAffectedQuery = record
    /// <summary>Arbeitsordner; dort laufen git bzw. svn.</summary>
    Root: string;
    /// <summary>Git-Ref bzw. SVN-Revision; '' = main bzw. BASE.</summary>
    Base: string;
    /// <summary>Units (Name oder Pfad) statt einer Änderung (#4053): die Testunits, die sie einbinden; Base und
    /// IncludeUncommitted gelten dann nicht.</summary>
    Units: TArray<string>;
    /// <summary>Index, Arbeitsverzeichnis und neue Dateien mitzählen.</summary>
    IncludeUncommitted: Boolean;
    /// <summary>1–5; 0 = tests.affectedDepth, mit Units alle Ebenen des Uses-Graphen.</summary>
    Depth: Integer;
    /// <summary>text, json, dunitx oder fpclist; '' = text.</summary>
    Format: string;
  end;

  IMcpAffectedTests = interface
    ['{5A1D8E36-0F4B-4C27-9B83-D2E6A47F1C09}']
    /// <summary>Bericht über die betroffenen Tests im Format von AQuery. False mit dem Grund in AError, wenn
    /// tests.affected aus ist, das Format unbekannt ist, keine Arbeitskopie gefunden wird oder eine Unit unbekannt
    /// ist.</summary>
    function Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
  end;

implementation

end.
