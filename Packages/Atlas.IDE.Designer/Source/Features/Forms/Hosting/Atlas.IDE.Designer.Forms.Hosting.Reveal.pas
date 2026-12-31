/// <summary>Komponenten eines Formulars finden und sichtbar machen, auch auf verdeckten Registerseiten und in
/// eingebetteten Frames.</summary>
/// <remarks>Für „Im Designer zeigen“ (#511), die Komponentensuche (#539), die Eigenschaftssuche (#524) und Suchtreffer
/// in Formulardateien (#2291). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Reveal;

interface

uses
  System.Classes;

type
  TAtlasDesignerReveal = class
  public
    /// <summary>Registerseiten auf dem Weg zu AComponent aktivieren; True, wenn sich eine geändert hat.</summary>
    class function Reveal(AComponent: TComponent): Boolean; static;
    /// <summary>Komponente AName im Formular ARoot, auch in eingebetteten Frames; nil ohne.</summary>
    class function FindComponent(ARoot: TComponent; const AName: string): TComponent; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls;

{ TAtlasDesignerReveal }

class function TAtlasDesignerReveal.Reveal(AComponent: TComponent): Boolean;
var
  mControl: TControl;
  mSheet: TTabSheet;
begin
  Result := False;
  if not (AComponent is TControl) then
  begin
    Exit;
  end;
  mControl := TControl(AComponent);
  while mControl <> nil do
  begin
    if mControl is TTabSheet then
    begin
      mSheet := TTabSheet(mControl);
      if (mSheet.PageControl <> nil) and (mSheet.PageControl.ActivePage <> mSheet) then
      begin
        mSheet.PageControl.ActivePage := mSheet;
        Result := True;
      end;
    end;
    mControl := mControl.Parent;
  end;
end;

class function TAtlasDesignerReveal.FindComponent(ARoot: TComponent; const AName: string): TComponent;
var
  mIndex: Integer;
  mChild: TComponent;
begin
  Result := nil;
  if (ARoot = nil) or (AName = '') then
  begin
    Exit;
  end;
  if SameText(ARoot.Name, AName) then
  begin
    Exit(ARoot);
  end;
  Result := ARoot.FindComponent(AName);
  if Result <> nil then
  begin
    Exit;
  end;
  // Eingebettete Frames besitzen ihre Komponenten selbst.
  for mIndex := 0 to ARoot.ComponentCount - 1 do
  begin
    mChild := ARoot.Components[mIndex];
    if csInline in mChild.ComponentState then
    begin
      Result := FindComponent(mChild, AName);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

end.
