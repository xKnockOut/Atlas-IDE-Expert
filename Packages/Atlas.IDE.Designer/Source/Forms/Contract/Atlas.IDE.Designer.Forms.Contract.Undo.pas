unit Atlas.IDE.Designer.Forms.Contract.Undo;

// Vertrag zu Atlas.IDE.Designer.Forms.Undo (#3093): Datentypen und die Schnittstelle der Logik, über die das Hosting
// des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge TAtlasLayoutLogic,
// TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.

interface

type
  /// <summary>Formate für Describe in der Sprache der Oberfläche.</summary>
  TAtlasUndoWords = record
    /// <summary>Name, alte Lage, neue Lage: '%s verschoben (%s, %s) → (%s, %s)'.</summary>
    Moved: string;
    /// <summary>Name, alte Größe, neue Größe: '%s Größe (%s, %s) → (%s, %s)'.</summary>
    Resized: string;
    /// <summary>Name, Pfad, alt, neu: '%s.%s: %s → %s'.</summary>
    Changed: string;
    /// <summary>Name, Anzahl: '%s: %d Eigenschaften geändert'.</summary>
    ChangedMany: string;
    Inserted: string;
    Deleted: string;
    /// <summary>Alter und neuer Name.</summary>
    Renamed: string;
    /// <summary>Anzahl: '%d Komponenten verschoben'.</summary>
    MovedMany: string;
    /// <summary>Anzahl: '%d Änderungen'.</summary>
    Several: string;
    /// <summary>Anzeige für einen nicht gespeicherten Wert: '(Vorgabe)'.</summary>
    DefaultValue: string;
  end;

  /// <summary>Ein Stand eines Formulars im Verlauf.</summary>
  TAtlasUndoState = record
    Text: string;
    /// <summary>Lesbarer Text der Änderung, die zu diesem Stand führte; '' beim Ausgangsstand.</summary>
    Caption: string;
  end;

  /// <summary>Stände eines Formulars; Index zeigt auf den aktuellen.</summary>
  IAtlasFormUndoHistory = interface
    ['{A11E66B6-FC20-45A8-B214-D173932FBEEA}']
    function Add(const AText, ACaption: string): Boolean;
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    function Count: Integer;
    function State(AIndex: Integer): TAtlasUndoState;
    procedure MoveTo(AIndex: Integer; const AActualText: string);
    procedure Clear;
    function GetIndex: Integer;
    property Index: Integer read GetIndex;
    function GetMaxSteps: Integer;
    procedure SetMaxSteps(const AValue: Integer);
    property MaxSteps: Integer read GetMaxSteps write SetMaxSteps;
  end;

implementation

end.
