/// <summary>Rechnungen der Gliederung, zusammen gereicht.</summary>
/// <remarks>
/// Die Composition gibt sie dem Hosting; Dienst und Fensterinhalt teilen sich dieselben Instanzen.</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Plans;

interface

uses
  Atlas.IDE.Editor.Outline.Contract.Bodies,
  Atlas.IDE.Editor.Outline.Contract.Calls,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Contract.Ancestors,
  Atlas.IDE.Editor.Outline.Contract.Members,
  Atlas.IDE.Editor.Outline.Contract.Structure;

type
  /// <summary>Rechnungen der Gliederung; jede ist gesetzt.</summary>
  IAtlasOutlinePlans = interface
    ['{F94F7A49-42BB-44E5-B82D-FF08D36C3D63}']
    /// <summary>Fehlende Rümpfe (#2577).</summary>
    function Bodies: IAtlasOutlineBodyPlan;
    /// <summary>Ordnung „Aufrufe“ (#2580).</summary>
    function Calls: IAtlasOutlineCallPlan;
    /// <summary>Änderungen gegenüber der Vergleichsbasis (#2576).</summary>
    function Changes: IAtlasOutlineChangePlan;
    /// <summary>Geerbte Mitglieder (#2581).</summary>
    function Inheritance: IAtlasOutlineInheritedPlan;
    /// <summary>Mehrfachauswahl und Umbauten (#2578).</summary>
    function Members: IAtlasOutlineMemberPlan;
    /// <summary>Gliederung in der Strukturansicht der IDE (#2655).</summary>
    function Structure: IAtlasStructurePlan;
  end;

implementation

end.
