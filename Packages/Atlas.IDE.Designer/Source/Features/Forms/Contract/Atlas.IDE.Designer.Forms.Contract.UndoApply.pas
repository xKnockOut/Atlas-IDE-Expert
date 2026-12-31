/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.UndoApply: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.UndoApply (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.UndoApply;

interface

uses
  System.Classes,
  Atlas.IDE.Designer.Forms.Contract;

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
