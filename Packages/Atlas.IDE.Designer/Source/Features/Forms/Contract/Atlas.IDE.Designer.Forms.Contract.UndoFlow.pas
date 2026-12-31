/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.UndoFlow: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.StateLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.UndoFlow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Contract.UndoApply,
  Atlas.IDE.Designer.Forms.Contract.Undo;

type
  /// <summary>Ergebnis von Restore: was nicht herstellbar war.</summary>
  TAtlasUndoOutcome = record
    Failures: TArray<string>;
    MissingMethods: TArray<TAtlasUndoMissingMethod>;
  end;

  /// <summary>Ablauf von Rückgängig im Designer: merkt Stände je Formular und lädt sie zurück.</summary>
  IAtlasDesignerUndoFlow = interface
    ['{6AD8B157-E26E-4370-ABF5-E0D09CA837F3}']
    /// <summary>Komponente eingefügt, gelöscht oder Werte geändert.</summary>
    procedure ItemsChanged(const ASurface: IAtlasDesignSurface);
    /// <summary>Die Auswahl im Designer hat sich geändert.</summary>
    procedure SelectionChanged(const ASurface: IAtlasDesignSurface);
    /// <summary>Ein Formular wurde im Designer geöffnet.</summary>
    procedure Opened(const ASurface: IAtlasDesignSurface);
    /// <summary>Der Designer schließt; ASurface.Root ist noch das Formular.</summary>
    procedure Closed(const ASurface: IAtlasDesignSurface);
    /// <summary>Erfasst den Stand des zuletzt gemeldeten Designers; die IDE ruft es nach OnQueue.</summary>
    procedure Capture;
    /// <summary>Verlauf des Formulars in ASurface; False ohne Designer, ohne Formular oder ohne Verlauf.</summary>
    function Active(const ASurface: IAtlasDesignSurface; out AHistory: IAtlasFormUndoHistory): Boolean;
    /// <summary>Gibt es einen Stand vor dem aktuellen?</summary>
    function CanUndo(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Gibt es einen Stand nach dem aktuellen?</summary>
    function CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
    /// <summary>Lädt den Stand AIndex des Verlaufs in den Designer; False, wenn es ihn nicht gibt.</summary>
    function Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer; out AOutcome: TAtlasUndoOutcome): Boolean;
    /// <summary>Der aktuelle Stand wird neuer Ausgangsstand.</summary>
    procedure Reset(const ASurface: IAtlasDesignSurface);
    /// <summary>Lesezugriff auf Enabled.</summary>
    function GetEnabled: Boolean;
    /// <summary>Schreibzugriff auf Enabled; aus vergisst alle Verläufe.</summary>
    procedure SetEnabled(const AValue: Boolean);
    /// <summary>Aus: Verläufe weg, nichts wird erfasst.</summary>
    property Enabled: Boolean read GetEnabled write SetEnabled;
    /// <summary>Lesezugriff auf MaxSteps.</summary>
    function GetMaxSteps: Integer;
    /// <summary>Schreibzugriff auf MaxSteps.</summary>
    procedure SetMaxSteps(const AValue: Integer);
    /// <summary>Höchstzahl der Schritte je Formular (designer.undoSteps).</summary>
    property MaxSteps: Integer read GetMaxSteps write SetMaxSteps;
    /// <summary>Lesezugriff auf OnQueue.</summary>
    function GetOnQueue: TProc;
    /// <summary>Schreibzugriff auf OnQueue.</summary>
    procedure SetOnQueue(const AValue: TProc);
    /// <summary>Ein Erfassen ist einzureihen: nach dem laufenden Ereignis Capture rufen.</summary>
    property OnQueue: TProc read GetOnQueue write SetOnQueue;
  end;

  /// <summary>Legt Abläufe für Rückgängig im Designer an.</summary>
  IAtlasUndoFlows = interface
    ['{8BF487B2-F7EE-471B-8133-706CAA7B7D9B}']
    /// <summary>Neuer Ablauf; AWords: Texte der Schritte, AReasons: Gründe beim Zurückladen.</summary>
    function New(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons): IAtlasDesignerUndoFlow;
  end;

implementation

end.
