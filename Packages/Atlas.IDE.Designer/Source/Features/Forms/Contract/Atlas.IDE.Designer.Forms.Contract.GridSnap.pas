/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.GridSnap: die Schnittstelle der Logik, über die das Hosting
/// rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasLayoutLogic (Atlas.IDE.Designer.Forms.Hosting.LayoutLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.GridSnap;

interface

type

  /// <summary>Logik von TAtlasGridSnap für das Hosting.</summary>
  IAtlasGridSnap = interface
    ['{384C4D91-688C-4F08-96CE-A7761C417D7A}']
    /// <summary>AValue auf das nächste Vielfache von AGrid gerundet; mit AGrid bis 1 unverändert.</summary>
    function Snap(AValue, AGrid: Integer): Integer;
  end;

implementation

end.
