/// <summary>Bild des Formulars bzw. Frames im Designer des aktiven Moduls für „An Issue anhängen …“.</summary>
/// <remarks>
/// Bild des Formulars bzw. Frames im Designer des aktiven Moduls für den Dialog „An Issue anhängen …“ (#1276):
/// GetFormImage bzw. PaintTo; nil bei Datenmodul, FMX oder ohne Designer. Die Shell reicht Capture an
/// TAtlasAttachDialogs weiter.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.DesignerImage;

interface

uses
  Vcl.Graphics;

type
  TAtlasIdeDesignerImage = record
  public
    /// <summary>Bild des Formulars bzw. Frames im Designer des aktiven Moduls mit seinem Namen; nil ohne. Der
    /// Aufrufer gibt das Bild frei.</summary>
    class function Capture(out AName: string): TBitmap; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  ToolsAPI;

/// <summary>Bild eines Formulars bzw. Frames im Designer; nil ohne Fenster.</summary>
function RootImage(ARoot: TComponent): TBitmap;
begin
  Result := nil;
  if ARoot is TCustomForm then
  begin
    Result := TCustomForm(ARoot).GetFormImage;
  end
  else if (ARoot is TWinControl) and TWinControl(ARoot).HandleAllocated then
  begin
    Result := TBitmap.Create;
    try
      Result.SetSize(TWinControl(ARoot).Width, TWinControl(ARoot).Height);
      TWinControl(ARoot).PaintTo(Result.Canvas.Handle, 0, 0);
    except
      FreeAndNil(Result);
      raise;
    end;
  end;
end;

/// <summary>Wurzel des ersten Formular-Editors im Modul; nil ohne.</summary>
function DesignerRoot(const AModule: IOTAModule): TComponent;
var
  mEditor: IOTAFormEditor;
  mComponent: INTAComponent;
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if Supports(AModule.ModuleFileEditors[mIndex], IOTAFormEditor, mEditor) and
      Supports(mEditor.GetRootComponent, INTAComponent, mComponent) then
    begin
      Exit(mComponent.GetComponent);
    end;
  end;
end;

{ TAtlasIdeDesignerImage }

class function TAtlasIdeDesignerImage.Capture(out AName: string): TBitmap;
var
  mServices: IOTAModuleServices;
  mRoot: TComponent;
begin
  Result := nil;
  AName := '';
  mRoot := nil;
  if Supports(BorlandIDEServices, IOTAModuleServices, mServices) and (mServices.CurrentModule <> nil) then
  begin
    mRoot := DesignerRoot(mServices.CurrentModule);
  end;
  if mRoot <> nil then
  begin
    Result := RootImage(mRoot);
  end;
  if Result <> nil then
  begin
    AName := mRoot.Name;
  end;
end;

end.
