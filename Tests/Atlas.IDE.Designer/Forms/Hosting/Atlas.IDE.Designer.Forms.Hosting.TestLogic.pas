unit Atlas.IDE.Designer.Forms.Hosting.TestLogic;

// Logik des Features Forms für die Tests des Hostings (#3093): Im Plugin reicht sie die Shell beim Anmelden des
// Moduls an TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic; im Testprojekt übernimmt
// das diese Unit für die ganze Laufzeit.

interface

implementation

uses
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic,
  Atlas.IDE.Designer.Forms.LayoutLogic,
  Atlas.IDE.Designer.Forms.Hosting.LayoutLogic,
  Atlas.IDE.Designer.Forms.Contract.ToolLogic,
  Atlas.IDE.Designer.Forms.ToolLogic,
  Atlas.IDE.Designer.Forms.Hosting.ToolLogic,
  Atlas.IDE.Designer.Forms.Contract.ModelLogic,
  Atlas.IDE.Designer.Forms.ModelLogic,
  Atlas.IDE.Designer.Forms.Hosting.ModelLogic,
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.StateLogic,
  Atlas.IDE.Designer.Forms.Hosting.StateLogic;

initialization
  TAtlasLayoutLogic.Use(TAtlasDesignerLayoutLogics.New);
  TAtlasToolLogic.Use(TAtlasDesignerToolLogics.New);
  TAtlasModelLogic.Use(TAtlasDesignerModelLogics.New);
  TAtlasStateLogic.Use(TAtlasDesignerStateLogics.New);

finalization
  TAtlasLayoutLogic.Use(Default(TAtlasDesignerLayoutLogic));
  TAtlasToolLogic.Use(Default(TAtlasDesignerToolLogic));
  TAtlasModelLogic.Use(Default(TAtlasDesignerModelLogic));
  TAtlasStateLogic.Use(Default(TAtlasDesignerStateLogic));

end.
