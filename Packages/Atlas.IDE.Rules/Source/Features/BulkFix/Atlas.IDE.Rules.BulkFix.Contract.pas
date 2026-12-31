/// <summary>Vertrag der Sammelkorrektur zwischen Dialog und Vorschau.</summary>
/// <remarks>
/// Vertrag der Sammelkorrektur (#1352): eine Datei der Vorschau und IAtlasBulkFixPreview, über die der Dialog
/// (Atlas.IDE.Rules.BulkFix.Hosting.Dialog) die Vorschau (Atlas.IDE.Rules.BulkFix.Internals.Preview) liest und die
/// Auswahl setzt. Die Änderungen selbst (WorkspaceEdit) behält die Vorschau.</remarks>
unit Atlas.IDE.Rules.BulkFix.Contract;

interface

type
  TAtlasBulkFixFile = record
    FileName: string;
    Fixes: Integer;
    /// <summary>Verworfen: Die Korrekturen ergäben neue Syntaxfehler; ohne Diff und Edit.</summary>
    Rejected: Boolean;
    /// <summary>Regeln, deren Korrekturen einander aufheben ("a ↔ b", #2612); '' ohne Kreis. Die Datei bleibt dann
    /// unverändert, ohne Diff und Edit.</summary>
    Cycle: string;
    Diff: string;
    /// <summary>Mit lesbarem WorkspaceEdit; ohne lässt sich die Datei nicht wählen.</summary>
    Editable: Boolean;
    Checked: Boolean;
  end;

  /// <summary>Vorschau der Sammelkorrektur einer Regel: Dateien, Auswahl und Zusammenfassung des Servers.</summary>
  IAtlasBulkFixPreview = interface
    ['{4E7A2C19-8B3D-4F51-A6E0-9D2C7B1F3A58}']
    /// <summary>Name der Regel.</summary>
    function GetRule: string;
    /// <summary>Zusammenfassung des Servers.</summary>
    function GetSummary: string;
    /// <summary>Datei AIndex der Vorschau.</summary>
    function GetFile(AIndex: Integer): TAtlasBulkFixFile;
    /// <summary>Anzahl der Dateien.</summary>
    function Count: Integer;
    /// <summary>Datei wählen bzw. abwählen; verworfene bleiben abgewählt.</summary>
    procedure SetChecked(AIndex: Integer; AChecked: Boolean);
    /// <summary>Gewählte Dateien und ihre Korrekturen.</summary>
    function SelectedCount: Integer;
    /// <summary>Summe der Korrekturen in den gewählten Dateien.</summary>
    function SelectedFixes: Integer;
    /// <summary>Name der Regel.</summary>
    property Rule: string read GetRule;
    /// <summary>Zusammenfassung des Servers (Korrekturen je Regel, Übersprungenes).</summary>
    property Summary: string read GetSummary;
    /// <summary>Dateien der Vorschau.</summary>
    property Files[AIndex: Integer]: TAtlasBulkFixFile read GetFile;
  end;

implementation

end.
