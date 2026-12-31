/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.StoredButtons: die Schnittstelle der Logik, über die das
/// Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.StateLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.StoredButtons;

interface

type

  /// <summary>Logik von TAtlasIdeDesignerButtonStates für das Hosting.</summary>
  IAtlasIdeDesignerButtonStates = interface
    ['{BA4C2470-7016-483E-B387-7D7C8637738C}']
    /// <summary>Zustand des Knopfs AId beim Anlegen des Werkzeugs; ADefault ohne gemerkten Zustand.</summary>
    function Pressed(const AId: string; ADefault: Boolean): Boolean;
    /// <summary>Neuen Zustand des Knopfs AId nach einem Klick merken.</summary>
    procedure Remember(const AId: string; APressed: Boolean);
  end;

implementation

end.
