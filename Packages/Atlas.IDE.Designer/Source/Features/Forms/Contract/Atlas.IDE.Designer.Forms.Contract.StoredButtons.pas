/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.StoredButtons: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.StoredButtons (#3093): Datentypen und die Schnittstelle der Logik,
/// über die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die
/// Zugänge TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic
/// (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.StoredButtons;

interface

type

  /// <summary>Logik von TAtlasIdeDesignerButtonStates für das Hosting.</summary>
  IAtlasIdeDesignerButtonStates = interface
    /// <summary>Zustand des Knopfs AId beim Anlegen des Werkzeugs; ADefault ohne gemerkten Zustand.</summary>
    ['{BA4C2470-7016-483E-B387-7D7C8637738C}']
    function Pressed(const AId: string; ADefault: Boolean): Boolean;
    /// <summary>Neuen Zustand des Knopfs AId nach einem Klick merken.</summary>
    procedure Remember(const AId: string; APressed: Boolean);
  end;

implementation

end.
