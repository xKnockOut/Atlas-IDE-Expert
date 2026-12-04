unit Atlas.IDE.Designer.Forms.Contract.UndoFlow;

// Vertrag zu Atlas.IDE.Designer.Forms.UndoFlow (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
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
    procedure ItemsChanged(const ASurface: IAtlasDesignSurface);
    procedure SelectionChanged(const ASurface: IAtlasDesignSurface);
    procedure Opened(const ASurface: IAtlasDesignSurface);
    procedure Closed(const ASurface: IAtlasDesignSurface);
    procedure Capture;
    function Active(const ASurface: IAtlasDesignSurface; out AHistory: IAtlasFormUndoHistory): Boolean;
    function CanUndo(const ASurface: IAtlasDesignSurface): Boolean;
    function CanRedo(const ASurface: IAtlasDesignSurface): Boolean;
    function Restore(const ASurface: IAtlasDesignSurface; AIndex: Integer; out AOutcome: TAtlasUndoOutcome): Boolean;
    procedure Reset(const ASurface: IAtlasDesignSurface);
    function FormCount: Integer;
    function GetEnabled: Boolean;
    procedure SetEnabled(const AValue: Boolean);
    property Enabled: Boolean read GetEnabled write SetEnabled;
    function GetMaxSteps: Integer;
    procedure SetMaxSteps(const AValue: Integer);
    property MaxSteps: Integer read GetMaxSteps write SetMaxSteps;
    function GetOnQueue: TProc;
    procedure SetOnQueue(const AValue: TProc);
    property OnQueue: TProc read GetOnQueue write SetOnQueue;
  end;

  /// <summary>Legt Abläufe für Rückgängig im Designer an.</summary>
  IAtlasUndoFlows = interface
    ['{8BF487B2-F7EE-471B-8133-706CAA7B7D9B}']
    function New(const AWords: TAtlasUndoWords; const AReasons: TAtlasUndoReasons): IAtlasDesignerUndoFlow;
  end;

implementation

end.
