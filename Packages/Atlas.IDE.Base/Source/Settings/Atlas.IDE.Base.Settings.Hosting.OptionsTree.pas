unit Atlas.IDE.Base.Settings.Hosting.OptionsTree;

// Navigationsbaum von Tools › Optionen finden (#1903): Der Baum des Dialogs liegt im Dialog selbst, die Seiten
// sind Frames. Die Seite von Atlas hat einen eigenen Baum (Navigation der Abschnitte); lag er in der Reihenfolge
// der Elemente vor dem des Dialogs, suchte der Sprung zu Atlas › Module › … im falschen Baum und meldete
// „Knoten … nicht im Baum TTreeView“. Bäume in Frames zählen daher nur, wenn der Dialog keinen eigenen hat.

interface

uses
  Vcl.Controls,
  Vcl.ComCtrls;

type
  TAtlasOptionsTree = class
  public
    /// <summary>Baum des Dialogs unter AParent: zuerst ein Baum außerhalb von Seiten (Frames), sonst der erste in
    /// einer Seite; nil ohne Baum. Delphi 13 nimmt eine eigene Ableitung von TCustomTreeView.</summary>
    class function Find(AParent: TWinControl): TCustomTreeView; static;
  end;

implementation

uses
  Vcl.Forms;

/// <summary>Erster Baum unter AParent; mit AInPages auch in Frames, sonst nur außerhalb.</summary>
function FindTreeIn(AParent: TWinControl; AInPages: Boolean): TCustomTreeView;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if mControl is TCustomTreeView then
    begin
      Exit(TCustomTreeView(mControl));
    end;
    if (mControl is TWinControl) and (AInPages or not (mControl is TCustomFrame)) then
    begin
      Result := FindTreeIn(TWinControl(mControl), AInPages);
      if Result <> nil then
      begin
        Exit;
      end;
    end;
  end;
end;

{ TAtlasOptionsTree }

class function TAtlasOptionsTree.Find(AParent: TWinControl): TCustomTreeView;
begin
  Result := nil;
  if AParent = nil then
  begin
    Exit;
  end;
  Result := FindTreeIn(AParent, False);
  if Result = nil then
  begin
    Result := FindTreeIn(AParent, True);
  end;
end;

end.
