/// <summary>Bestimmt, wo Atlas-Popups ohne eigenen Anker erscheinen: aktives Formular, sonst Hauptfenster, sonst
/// Arbeitsbereich (#2929).</summary>
/// <remarks>
/// Wo Atlas-Popups ohne eigenen Anker erscheinen (#2929): das aktive Formular, sonst das Hauptfenster, sonst der
/// Arbeitsbereich des Bildschirms. TAtlasIdeHost.PopupArea und PopupAnchor reichen hierher weiter.</remarks>
unit Atlas.Vcl.Popup.Area;

interface

uses
  System.SysUtils,
  System.Types;

type
  TAtlasPopupArea = class
  public const
    /// <summary>Abstand des Ersatzankers von der linken unteren Ecke.</summary>
    cAnchorInset = 40;
  public
    /// <summary>Rechteck des aktiven Formulars, sonst des Hauptfensters, sonst des Arbeitsbereichs.</summary>
    class function Area: TRect; static;
    /// <summary>AOnAnchor (darf nil sein oder X = MaxInt liefern), sonst links unten in Area.</summary>
    class function Anchor(const AOnAnchor: TFunc<TPoint>): TPoint; static;
  end;

implementation

uses
  Vcl.Forms;

{ TAtlasPopupArea }

class function TAtlasPopupArea.Area: TRect;
begin
  if Screen.ActiveForm <> nil then
  begin
    Result := Screen.ActiveForm.BoundsRect;
  end
  else if Application.MainForm <> nil then
  begin
    Result := Application.MainForm.BoundsRect;
  end
  else
  begin
    Result := Screen.WorkAreaRect;
  end;
end;

class function TAtlasPopupArea.Anchor(const AOnAnchor: TFunc<TPoint>): TPoint;
var
  mArea: TRect;
begin
  Result := Point(MaxInt, MaxInt);
  if Assigned(AOnAnchor) then
  begin
    Result := AOnAnchor();
  end;
  if Result.X = MaxInt then
  begin
    mArea := Area;
    Result := Point(mArea.Left + cAnchorInset, mArea.Bottom - cAnchorInset);
  end;
end;

end.
