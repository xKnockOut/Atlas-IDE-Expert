/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.GridSnap: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.GridSnap (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.GridSnap;

interface

type

  /// <summary>Logik von TAtlasGridSnap für das Hosting.</summary>
  IAtlasGridSnap = interface
    /// <summary>AValue auf das nächste Vielfache von AGrid gerundet; mit AGrid bis 1 unverändert.</summary>
    ['{384C4D91-688C-4F08-96CE-A7761C417D7A}']
    function Snap(AValue, AGrid: Integer): Integer;
  end;

implementation

end.
