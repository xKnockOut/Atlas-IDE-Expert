unit Atlas.IDE.Designer.Forms.Hosting.TestLogic;

// Logik des Features Forms für die Tests des Hostings (#3093): Im Plugin legt die Shell sie beim Anmelden des Moduls
// an und reicht sie den Werkzeugen; die Tests bekommen hier ein Objekt für die ganze Laufzeit.

interface

uses
  Atlas.IDE.Designer.Forms.Hosting.Logic;

function TestDesignerLogic: TAtlasDesignerLogic;

implementation

uses
  Atlas.IDE.Designer.Forms.Composition;

var
  GLogic: TAtlasDesignerLogic;

function TestDesignerLogic: TAtlasDesignerLogic;
begin
  Result := GLogic;
end;

initialization
  GLogic := TAtlasDesignerLogic.Create(NewDesignerLogic);

finalization
  GLogic.Free;

end.
