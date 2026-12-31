/// <summary>Layout-Rechnung des Fensters „Atlas-Selbsttest“ ohne VCL: Höhen von Baum und Einzelheiten, Breiten der
/// Teile.</summary>
/// <remarks>
/// Layout-Rechnung des Fensters „Atlas-Selbsttest“ (#3638) ohne VCL, damit sie testbar ist: Der Nebenbereich
/// (Einzelheiten) gibt bei knapper Höhe zuerst nach, der Baum behält seine Mindesthöhe (wie im Fenster Atlas-Tests);
/// wird das Fenster wieder größer, kehren die Einzelheiten zur zuletzt gezogenen Höhe zurück. Dazu die Breite der
/// Knöpfe (Textbreite plus 32, mindestens 75, am längeren Text beider Sprachen) und die Mindestgröße des Fensters. Alle
/// Maße in logischen Pixeln bei 96 dpi.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Layout;

interface

type
  TAtlasSelfTestLayout = class
  public const
    /// <summary>Mindesthöhen von Baum (etwa vier Zeilen) und Einzelheiten.</summary>
    cMinTreeHeight = 100;
    cMinDetailsHeight = 60;
    /// <summary>Vorgabe für die Höhe der Einzelheiten und Dicke des Teilers.</summary>
    cDetailsHeight = 140;
    cSplitterHeight = 4;
    /// <summary>Mindestgröße des Fensters; darunter rollt der Inhalt (kein Kürzen, nichts verschwindet).</summary>
    cMinWidth = 240;
    cMinHeight = 280;
    /// <summary>Knopfhöhe in Andockfenstern, Mindestbreite und Zugabe zur Textbreite.</summary>
    cButtonHeight = 24;
    cMinButtonWidth = 75;
    cButtonPadding = 32;
    /// <summary>Grundabstand und halber Abstand zwischen Zeilen.</summary>
    cGap = 6;
    /// <summary>Breite der Auswahlliste des Satzes und des Suchfelds.</summary>
    cSetWidth = 180;
    cSearchWidth = 160;
    /// <summary>Kästchen eines Häkchens samt Abstand zum Text.</summary>
    cCheckPadding = 24;
    /// <summary>Breite der Spalte mit der Zeit und Größe des Symbols.</summary>
    cTimeColumnWidth = 70;
    cIconSize = 16;
  public
    /// <summary>Höhe der Einzelheiten bei AAvailable Pixeln für Baum und Einzelheiten zusammen: AWanted (zuletzt
    /// gezogen), höchstens so viel, dass der Baum AMinTree behält, und mindestens AMinDetails. Reicht der Platz
    /// nicht für beide Mindesthöhen, teilen sie ihn im Verhältnis der Mindesthöhen; ohne Platz 0.</summary>
    class function DetailsHeight(AAvailable, AWanted, AMinTree, AMinDetails: Integer): Integer; static;
    /// <summary>Breite eines Knopfes: Textbreite des längeren Textes plus cButtonPadding, mindestens
    /// cMinButtonWidth. ATextWidths: die Breiten aller Texte, die der Knopf je zeigt (beide Sprachen).</summary>
    class function ButtonWidth(const ATextWidths: TArray<Integer>): Integer; static;
    /// <summary>Breite der Zeit (z. B. „1234 ms“) rechts im Baum: die breitere von cTimeColumnWidth und der
    /// Textbreite plus Abstand.</summary>
    class function TimeColumnWidth(ATextWidth, AGap: Integer): Integer; static;
  end;

implementation

{ TAtlasSelfTestLayout }

class function TAtlasSelfTestLayout.DetailsHeight(AAvailable, AWanted, AMinTree, AMinDetails: Integer): Integer;
begin
  if AAvailable <= 0 then
  begin
    Result := 0;
  end
  else if AAvailable < AMinTree + AMinDetails then
  begin
    Result := Integer(Int64(AAvailable) * AMinDetails div (AMinTree + AMinDetails));
  end
  else
  begin
    Result := AWanted;
    if Result > AAvailable - AMinTree then
    begin
      Result := AAvailable - AMinTree;
    end;
    if Result < AMinDetails then
    begin
      Result := AMinDetails;
    end;
  end;
end;

class function TAtlasSelfTestLayout.ButtonWidth(const ATextWidths: TArray<Integer>): Integer;
var
  mWidth: Integer;
begin
  Result := cMinButtonWidth;
  for mWidth in ATextWidths do
  begin
    if mWidth + cButtonPadding > Result then
    begin
      Result := mWidth + cButtonPadding;
    end;
  end;
end;

class function TAtlasSelfTestLayout.TimeColumnWidth(ATextWidth, AGap: Integer): Integer;
begin
  Result := cTimeColumnWidth;
  if ATextWidth + AGap > Result then
  begin
    Result := ATextWidth + AGap;
  end;
end;

end.
