/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Undo: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet (#3093).</summary>
/// <remarks>Den Verlauf bekommt das Hosting je Formular über IAtlasDesignerUndoFlow.Active.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Undo;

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
    /// <summary>Neuen Stand anhängen (der erste ist der Ausgangsstand); Schritte nach dem aktuellen fallen weg. False,
    /// wenn sich der Text nicht vom aktuellen unterscheidet.</summary>
    function Add(const AText, ACaption: string): Boolean;
    /// <summary>Gibt es einen Stand vor dem aktuellen?</summary>
    function CanUndo: Boolean;
    /// <summary>Gibt es einen Stand nach dem aktuellen?</summary>
    function CanRedo: Boolean;
    /// <summary>Zahl der Stände.</summary>
    function Count: Integer;
    /// <summary>Stand AIndex.</summary>
    function State(AIndex: Integer): TAtlasUndoState;
    /// <summary>AIndex ist aktuell; weicht AActualText ab (nach dem Zurückladen nicht alles hergestellt, Änderung
    /// ohne eigenen Schritt), gilt er als Text dieses Stands.</summary>
    procedure MoveTo(AIndex: Integer; const AActualText: string);
    /// <summary>Vergisst alle Stände.</summary>
    procedure Clear;
    /// <summary>Lesezugriff auf Index.</summary>
    function GetIndex: Integer;
    /// <summary>Index des aktuellen Stands; -1 ohne.</summary>
    property Index: Integer read GetIndex;
    /// <summary>Lesezugriff auf MaxSteps.</summary>
    function GetMaxSteps: Integer;
    /// <summary>Schreibzugriff auf MaxSteps; begrenzt auf 5 bis 200.</summary>
    procedure SetMaxSteps(const AValue: Integer);
    /// <summary>Höchstzahl der Schritte ohne den Ausgangsstand (5 bis 200).</summary>
    property MaxSteps: Integer read GetMaxSteps write SetMaxSteps;
  end;

implementation

end.
