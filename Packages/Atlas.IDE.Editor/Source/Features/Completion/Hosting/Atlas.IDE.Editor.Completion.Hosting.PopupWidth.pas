/// <summary>Breite des Vervollständigungs-Popups aus dem breitesten sichtbaren Eintrag, innerhalb fester
/// Grenzen.</summary>
/// <remarks>
/// Breite des Vervollständigungs-Popups (#416) ohne Fenster: Die Liste wird so
/// breit wie ihr breitester sichtbarer Eintrag, innerhalb fester Grenzen. Sie
/// wächst sofort, schrumpft während einer Sitzung aber nicht (sonst springt
/// das Popup beim Filtern von "A" zu "Add"). Eine von Hand gezogene Breite hat
/// Vorrang vor der Automatik; 0 heißt automatisch. Liste und Detailpanel haben
/// eigene Grenzen. Alle Werte in logischen Pixeln, Skalieren macht das Fenster.
/// </remarks>
unit Atlas.IDE.Editor.Completion.Hosting.PopupWidth;

interface

type
  TAtlasPopupWidth = class
  public const
    cMinListWidth = 280;
    cMaxListWidth = 720;
    cMinPanelWidth = 220;
    cMaxPanelWidth = 600;
  public
    /// <summary>AMeasured in die Grenzen AMin bis AMax.</summary>
    class function Fit(AMeasured, AMin, AMax: Integer): Integer; static;
    /// <summary>Breite der Sitzung nach einer neuen Messung: nur wachsen, nie schrumpfen.</summary>
    class function Grow(ASession, AMeasured: Integer): Integer; static;
    /// <summary>Gezogene Breite AManual, wenn gesetzt (größer 0), sonst die automatische AAuto.</summary>
    class function Effective(AManual, AAuto: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

{ TAtlasPopupWidth }

class function TAtlasPopupWidth.Fit(AMeasured, AMin, AMax: Integer): Integer;
begin
  Result := EnsureRange(AMeasured, AMin, AMax);
end;

class function TAtlasPopupWidth.Grow(ASession, AMeasured: Integer): Integer;
begin
  Result := Max(ASession, AMeasured);
end;

class function TAtlasPopupWidth.Effective(AManual, AAuto: Integer): Integer;
begin
  Result := AAuto;
  if AManual > 0 then
  begin
    Result := AManual;
  end;
end;

end.
