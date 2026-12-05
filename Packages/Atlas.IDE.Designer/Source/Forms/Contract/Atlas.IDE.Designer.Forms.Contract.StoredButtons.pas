unit Atlas.IDE.Designer.Forms.Contract.StoredButtons;

// Vertrag zu Atlas.IDE.Designer.Forms.StoredButtons (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

type

  /// <summary>Logik von TAtlasIdeDesignerButtonStates für das Hosting.</summary>
  IAtlasIdeDesignerButtonStates = interface
    ['{BA4C2470-7016-483E-B387-7D7C8637738C}']
    function Pressed(const AId: string; ADefault: Boolean): Boolean;
    procedure Remember(const AId: string; APressed: Boolean);
  end;

implementation

end.
