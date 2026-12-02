unit Atlas.IDE.Designer.Forms.Contract.GridSnap;

// Vertrag zu Atlas.IDE.Designer.Forms.GridSnap (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

type

  /// <summary>Logik von TAtlasGridSnap für das Hosting.</summary>
  IAtlasGridSnap = interface
    ['{384C4D91-688C-4F08-96CE-A7761C417D7A}']
    function Snap(AValue, AGrid: Integer): Integer;
  end;

implementation

end.
