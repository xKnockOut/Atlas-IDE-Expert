/// <summary>Erzeugt die Logik des Formular-Designers.</summary>
/// <remarks>
/// Einzige Stelle des Features, die seine Providers erzeugt. Die Shell reicht das Ergebnis im Kontext an die Werkzeuge,
/// die Tests an Dialoge und Frames.</remarks>
unit Atlas.IDE.Designer.Forms.Composition;

interface

uses
  Atlas.IDE.Designer.Forms.Hosting.Logic;

/// <summary>Logik des Features aus seinen Providern, bei jedem Aufruf neu.</summary>
function NewDesignerLogic: TAtlasDesignerLogicGroups;

implementation

uses
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic,
  Atlas.IDE.Designer.Forms.Contract.ModelLogic,
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.Providers.LayoutLogic,
  Atlas.IDE.Designer.Forms.Providers.ModelLogic,
  Atlas.IDE.Designer.Forms.Providers.StateLogic,
  Atlas.IDE.Designer.Forms.Providers.ToolLogic;

function NewDesignerLogic: TAtlasDesignerLogicGroups;
begin
  Result.Layout := (TAtlasDesignerLayoutLogics.Create as IAtlasDesignerLayoutLogics).New;
  Result.Tool := (TAtlasDesignerToolLogics.Create as IAtlasDesignerToolLogics).New;
  Result.Model := (TAtlasDesignerModelLogics.Create as IAtlasDesignerModelLogics).New;
  Result.State := (TAtlasDesignerStateLogics.Create as IAtlasDesignerStateLogics).New;
end;

end.
