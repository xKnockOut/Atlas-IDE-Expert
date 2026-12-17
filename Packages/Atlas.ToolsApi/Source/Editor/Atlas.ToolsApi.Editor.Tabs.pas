/// <summary>Reiter des obersten Editorfensters der IDE: Die Open Tools API nennt keine Reihenfolge der Reiter. Das
/// Editorfenster führt sie in einem Steuerelement „TabControl“ (TTabSet-Abkömmling) mit der veröffentlichten
/// Eigenschaft „Tabs“; deren Beschriftungen ordnet TAtlasEditorTabOrder den offenen Dateien zu. Genutzt von
/// „Fortsetzen“ der Willkommensseite und vom IDE-Zustand für KI-Assistenten (#2050). Nur im Hauptthread.</summary>
unit Atlas.ToolsApi.Editor.Tabs;

interface

uses
  System.Classes;

type
  TAtlasEditorTabs = class
  public
    /// <summary>Das Steuerelement mit den Reitern des obersten Editorfensters; nil ohne Editorfenster oder wenn die
    /// IDE keines mit veröffentlichter Eigenschaft „Tabs“ führt (#563: Marken an den Reitern).</summary>
    class function TabControl: TComponent; static;
    /// <summary>Beschriftungen der Reiter des obersten Editorfensters in ihrer Reihenfolge; leer ohne.</summary>
    class function Captions: TArray<string>; static;
    /// <summary>AFiles in der Reihenfolge der Reiter (siehe Captions); ohne Reiter unverändert.</summary>
    class function Ordered(const AFiles: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Vcl.Forms,
  ToolsAPI,
  Atlas.ToolsApi.Editor.TabOrder;

/// <summary>Beschriftungen eines Reiter-Steuerelements (veröffentlichte Eigenschaft „Tabs“ als TStrings).</summary>
function TabsOf(AComponent: TComponent): TArray<string>;
var
  mValue: TObject;
begin
  Result := nil;
  if (AComponent = nil) or not IsPublishedProp(AComponent, 'Tabs') or
    (PropType(AComponent, 'Tabs') <> tkClass) then
  begin
    Exit;
  end;
  mValue := GetObjectProp(AComponent, 'Tabs');
  if mValue is TStrings then
  begin
    Result := TStrings(mValue).ToStringArray;
  end;
end;

/// <summary>Formular des obersten Editorfensters; nil ohne.</summary>
function EditForm: TCustomForm;
var
  mServices: INTAEditorServices;
  mWindow: INTAEditWindow;
begin
  Result := nil;
  if Supports(BorlandIDEServices, INTAEditorServices, mServices) then
  begin
    mWindow := mServices.TopEditWindow;
    if mWindow <> nil then
    begin
      Result := mWindow.Form;
    end;
  end;
end;

class function TAtlasEditorTabs.TabControl: TComponent;
var
  mForm: TCustomForm;
  mIndex: Integer;
begin
  Result := nil;
  mForm := EditForm;
  if mForm = nil then
  begin
    Exit;
  end;
  if Length(TabsOf(mForm.FindComponent('TabControl'))) > 0 then
  begin
    Result := mForm.FindComponent('TabControl');
    Exit;
  end;
  mIndex := 0;
  while (Result = nil) and (mIndex < mForm.ComponentCount) do
  begin
    if Length(TabsOf(mForm.Components[mIndex])) > 0 then
    begin
      Result := mForm.Components[mIndex];
    end;
    Inc(mIndex);
  end;
end;

class function TAtlasEditorTabs.Captions: TArray<string>;
begin
  Result := TabsOf(TabControl);
end;

class function TAtlasEditorTabs.Ordered(const AFiles: TArray<string>): TArray<string>;
begin
  Result := TAtlasEditorTabOrder.Order(AFiles, Captions);
end;

end.
