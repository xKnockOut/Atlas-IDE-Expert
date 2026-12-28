/// <summary>Gemerkter Zustand der Umschaltknöpfe der Designer-Leiste in der IDE.</summary>
/// <remarks>
/// Gemerkter Zustand der Umschaltknöpfe der Designer-Leiste in der IDE:
/// Die Werkzeuge fragen beim Anlegen Pressed und melden jeden Klick über
/// Remember. Gespeichert wird in der Zustandseinstellung designer.barButtons
/// (TAtlasDesignerButtonStates); mit designer.rememberButtons aus gilt die
/// Vorgabe des Werkzeugs, und nichts wird geschrieben.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.StoredButtons;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.StoredButtons;

type
  TAtlasIdeDesignerButtonStates = class(TInterfacedObject, IAtlasIdeDesignerButtonStates)
  public
    /// <inheritdoc/>
    function Pressed(const AId: string; ADefault: Boolean): Boolean;
    /// <inheritdoc/>
    procedure Remember(const AId: string; APressed: Boolean);
  end;

implementation

uses
  Atlas.IDE.Designer.Forms.ButtonStates,
  Atlas.IDE.Designer.Forms.Settings;

function TAtlasIdeDesignerButtonStates.Pressed(const AId: string; ADefault: Boolean): Boolean;
begin
  Result := ADefault;
  if TAtlasDesignerButtonsSettings.Current.DesignerRememberButtons then
  begin
    Result := TAtlasDesignerButtonStates.Pressed(TAtlasDesignerButtonsSettings.Stored.DesignerBarButtons, AId,
      ADefault);
  end;
end;

procedure TAtlasIdeDesignerButtonStates.Remember(const AId: string; APressed: Boolean);
var
  mNext: TAtlasDesignerButtonsValues;
  mText: string;
begin
  if not TAtlasDesignerButtonsSettings.Current.DesignerRememberButtons then
  begin
    Exit;
  end;
  mNext := TAtlasDesignerButtonsSettings.Stored;
  mText := TAtlasDesignerButtonStates.WithPressed(mNext.DesignerBarButtons, AId, APressed);
  if mText = mNext.DesignerBarButtons then
  begin
    Exit;
  end;
  mNext.DesignerBarButtons := mText;
  TAtlasDesignerButtonsSettings.Update(mNext);
end;

end.
