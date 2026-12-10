unit Atlas.IDE.Rules.BulkFix.Contract;

// Vertrag der Sammelkorrektur (#1352): eine Datei der Vorschau und IAtlasBulkFixPreview, über die der Dialog
// (Atlas.IDE.Rules.BulkFix.Hosting.Dialog) die Vorschau (Atlas.IDE.Rules.BulkFix.Preview) liest und die Auswahl
// setzt. Die Änderungen selbst (WorkspaceEdit) behält die Vorschau.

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
    function GetRule: string;
    function GetSummary: string;
    function GetFile(AIndex: Integer): TAtlasBulkFixFile;
    function Count: Integer;
    /// <summary>Datei wählen bzw. abwählen; verworfene bleiben abgewählt.</summary>
    procedure SetChecked(AIndex: Integer; AChecked: Boolean);
    /// <summary>Gewählte Dateien und ihre Korrekturen.</summary>
    function SelectedCount: Integer;
    function SelectedFixes: Integer;
    property Rule: string read GetRule;
    /// <summary>Zusammenfassung des Servers (Korrekturen je Regel, Übersprungenes).</summary>
    property Summary: string read GetSummary;
    property Files[AIndex: Integer]: TAtlasBulkFixFile read GetFile;
  end;

implementation

end.
