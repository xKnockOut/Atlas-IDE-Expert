/// <summary>Knöpfe in einer Zeile der Optionsseite: Maße und Anlegen.</summary>
/// <remarks>
/// Knöpfe in einer Zeile der Optionsseite, für die Seiten von Base und die Abschnitte der Module, die die Seite nicht
/// selbst bauen (IAtlasSettingsSectionHost.AddRow). Alle Maße in logischen Pixeln (96 dpi); skaliert wird nach der
/// Auflösung des Elternelements.</remarks>
unit Atlas.Vcl.Options.RowButton;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls;

type
  TAtlasSettingsRowButton = class
  public const
    /// <summary>Höhe einer Zeile mit Knöpfen.</summary>
    cRowHeight = 32;
    /// <summary>Oberkante der Knöpfe in der Zeile.</summary>
    cTop = 3;
    /// <summary>Breite eines Knopfs in einer Knopfzeile.</summary>
    cWidth = 150;
    /// <summary>Abstand von Knopf zu Knopf (Breite und Lücke).</summary>
    cStep = 160;
  public
    /// <summary>Knopf mit Besitzer AOwner in AParent; ALeft und AWidth in logischen Pixeln (96 dpi).</summary>
    class function New(AOwner: TComponent; AParent: TWinControl; ALeft, AWidth: Integer; const ACaption: string;
      AClick: TNotifyEvent): TButton; static;
  end;

implementation

{ TAtlasSettingsRowButton }

class function TAtlasSettingsRowButton.New(AOwner: TComponent; AParent: TWinControl; ALeft, AWidth: Integer;
  const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := Result.ScaleValue(ALeft);
  Result.Top := Result.ScaleValue(cTop);
  Result.Width := Result.ScaleValue(AWidth);
  Result.OnClick := AClick;
end;

end.
