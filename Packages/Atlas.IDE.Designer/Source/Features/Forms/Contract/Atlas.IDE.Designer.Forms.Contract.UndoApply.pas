/// <summary>Datentypen zum Zurückladen eines Formularstands: fehlende Handler und die Gründe, warum etwas nicht
/// herstellbar war (#3093).</summary>
/// <remarks>Eine Schnittstelle gibt es hier nicht: Das Hosting lädt Stände über IAtlasDesignerUndoFlow
/// (Atlas.IDE.Designer.Forms.Contract.UndoFlow).</remarks>
unit Atlas.IDE.Designer.Forms.Contract.UndoApply;

interface

type
  /// <summary>Ereignis, dessen Handler im Code fehlt.</summary>
  TAtlasUndoMissingMethod = record
    Component: string;
    Path: string;
    Handler: string;
  end;

  /// <summary>Gründe in Failures in der Sprache der Oberfläche.</summary>
  TAtlasUndoReasons = record
    /// <summary>Komponente ließ sich nicht löschen.</summary>
    Delete: string;
    /// <summary>Komponente fehlt.</summary>
    Missing: string;
    /// <summary>Klassenname: Klasse unbekannt oder nicht anlegbar.</summary>
    ClassUnknown: string;
    /// <summary>Pfad: Wert nicht herstellbar.</summary>
    Value: string;
    /// <summary>Geerbt oder in einem eingebetteten Frame.</summary>
    Skipped: string;
  end;

implementation

end.
