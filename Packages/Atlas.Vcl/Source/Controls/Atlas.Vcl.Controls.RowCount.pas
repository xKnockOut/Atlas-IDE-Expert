/// <summary>Zählt die Zeilen der größten Liste bzw. des größten Baums in einem Fenster.</summary>
/// <remarks>
/// Zählt die Zeilen der größten Liste bzw. des größten Baums unter einem Steuerelement (#4381): Der Selbsttest fragt
/// damit, ob ein Fenster gefüllt ist, ohne dessen Aufbau zu kennen. Gezählt werden TListView (auch virtuell), TTreeView
/// (alle angelegten Knoten, auch in eingeklappten Zweigen) und TCustomListBox. Nur lesend: Ein Steuerelement ohne
/// Fenster zählt nicht mit, denn die Frage nach seinen Zeilen legte das Fenster an.</remarks>
unit Atlas.Vcl.Controls.RowCount;

interface

uses
  Vcl.Controls;

type
  TAtlasRowCount = class
  public
    /// <summary>Zeilen der größten Liste unter AParent (AParent eingeschlossen) in ARows; False ohne eine Liste mit
    /// Fenster, auch bei AParent = nil.</summary>
    class function Largest(AParent: TWinControl; out ARows: Integer): Boolean; static;
  end;

implementation

uses
  Vcl.StdCtrls,
  Vcl.ComCtrls;

/// <summary>Zeilen von AControl in ARows; False, wenn es keine Liste und kein Baum ist oder kein Fenster hat.</summary>
function RowsOf(AControl: TWinControl; out ARows: Integer): Boolean;
begin
  ARows := 0;
  Result := AControl.HandleAllocated;
  if not Result then
  begin
    Exit;
  end;
  if AControl is TListView then
  begin
    ARows := TListView(AControl).Items.Count;
  end
  else if AControl is TTreeView then
  begin
    ARows := TTreeView(AControl).Items.Count;
  end
  else if AControl is TCustomListBox then
  begin
    ARows := TCustomListBox(AControl).Items.Count;
  end
  else
  begin
    Result := False;
  end;
end;

{ TAtlasRowCount }

class function TAtlasRowCount.Largest(AParent: TWinControl; out ARows: Integer): Boolean;
var
  mIndex, mRows: Integer;
begin
  ARows := 0;
  Result := False;
  if AParent = nil then
  begin
    Exit;
  end;
  Result := RowsOf(AParent, ARows);
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if (AParent.Controls[mIndex] is TWinControl) and Largest(TWinControl(AParent.Controls[mIndex]), mRows) then
    begin
      Result := True;
      if mRows > ARows then
      begin
        ARows := mRows;
      end;
    end;
  end;
end;

end.
