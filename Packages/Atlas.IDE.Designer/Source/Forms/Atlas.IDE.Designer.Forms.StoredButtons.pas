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
  TAtlasIdeDesignerButtonStates = class
  public
    /// <summary>Zustand des Knopfs AId beim Anlegen des Werkzeugs; ADefault ohne gemerkten Zustand.</summary>
    class function Pressed(const AId: string; ADefault: Boolean): Boolean; static;
    /// <summary>Neuen Zustand des Knopfs AId nach einem Klick merken.</summary>
    class procedure Remember(const AId: string; APressed: Boolean); static;
  end;

  /// <summary>IAtlasIdeDesignerButtonStates über die Klassenmethoden von TAtlasIdeDesignerButtonStates (für das
  /// Hosting).</summary>
  TAtlasIdeDesignerButtonStatesService = class(TInterfacedObject, IAtlasIdeDesignerButtonStates)
  public
    /// <inheritdoc/>
    function Pressed(const AId: string; ADefault: Boolean): Boolean;
    /// <inheritdoc/>
    procedure Remember(const AId: string; APressed: Boolean);
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Designer.Forms.ButtonStates,
  Atlas.Plugin.Settings.Access;

class function TAtlasIdeDesignerButtonStates.Pressed(const AId: string; ADefault: Boolean): Boolean;
begin
  Result := ADefault;
  if TAtlasSettings.Current.DesignerRememberButtons then
  begin
    Result := TAtlasDesignerButtonStates.Pressed(TAtlasSettings.Stored.DesignerBarButtons, AId, ADefault);
  end;
end;

class procedure TAtlasIdeDesignerButtonStates.Remember(const AId: string; APressed: Boolean);
var
  mNext: TAtlasPluginSettings;
  mText: string;
begin
  if not TAtlasSettings.Current.DesignerRememberButtons then
  begin
    Exit;
  end;
  mNext := TAtlasSettings.Stored;
  mText := TAtlasDesignerButtonStates.WithPressed(mNext.DesignerBarButtons, AId, APressed);
  if mText = mNext.DesignerBarButtons then
  begin
    Exit;
  end;
  mNext.DesignerBarButtons := mText;
  TAtlasSettings.Update(mNext);
end;

{ TAtlasIdeDesignerButtonStatesService }

function TAtlasIdeDesignerButtonStatesService.Pressed(const AId: string; ADefault: Boolean): Boolean;
begin
  Result := TAtlasIdeDesignerButtonStates.Pressed(AId, ADefault);
end;

procedure TAtlasIdeDesignerButtonStatesService.Remember(const AId: string; APressed: Boolean);
begin
  TAtlasIdeDesignerButtonStates.Remember(AId, APressed);
end;

end.
