/// <summary>Ausgeführte Schritte des Ausblendens für „Rückgängig“, ohne VCL und Open Tools API (#4580).</summary>
/// <remarks>
/// Jede Meldung „Ausgeblendet · Rückgängig“ gehört zu einem Schritt. Meldungen bleiben in der Liste stehen; mit nur
/// einem gemerkten Schritt nähme eine ältere den jüngsten zurück. Deshalb bekommt jeder Schritt eine Nummer, und
/// Take gibt ihn genau einmal heraus.</remarks>
unit Atlas.IDE.Editor.Hide.Hosting.Steps;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Editor.Hide,
  Atlas.Plugin.Settings.HiddenPlaces;

type
  /// <summary>Ein ausgeführter Schritt: was zum Zurücknehmen nötig ist.</summary>
  TAtlasHideStep = record
    Kind: TAtlasHideKind;
    /// <summary>Eingefügter Kommentar (LineComment, FileComment).</summary>
    Insert: TAtlasTextInsert;
    /// <summary>Quelldatei des Kommentars bzw. Teamdatei.</summary>
    FileName: string;
    /// <summary>Eintrag der Teamdatei.</summary>
    Place: TAtlasHiddenPlace;
    /// <summary>Schlüssel der Einstellung und ihr Wert davor.</summary>
    Key: string;
    OldValue: string;
    /// <summary>Hat sich die gespeicherte Einstellung geändert?</summary>
    Changed: Boolean;
    /// <summary>Gab es einen Sitzungswert „an“, und wie lautete er?</summary>
    HadSession: Boolean;
    SessionValue: Boolean;
  end;

  /// <summary>Merkt Schritte unter ihrer Nummer. Nur im Hauptthread verwenden.</summary>
  TAtlasHideSteps = class
  private class var
    // Über alle Instanzen gezählt: Nach einem Neustart des Moduls trifft eine alte Meldung keinen neuen Schritt.
    FLast: Integer;
  private
    FSteps: TDictionary<Integer, TAtlasHideStep>;
  public
    /// <summary>Noch kein Schritt.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Merkt AStep; das Ergebnis ist seine Nummer (ab 1).</summary>
    function Add(const AStep: TAtlasHideStep): Integer;
    /// <summary>Gibt den Schritt AId heraus und vergisst ihn; False, wenn es ihn nicht (mehr) gibt.</summary>
    function Take(AId: Integer; out AStep: TAtlasHideStep): Boolean;
  end;

implementation

{ TAtlasHideSteps }

constructor TAtlasHideSteps.Create;
begin
  inherited Create;
  FSteps := TDictionary<Integer, TAtlasHideStep>.Create;
end;

destructor TAtlasHideSteps.Destroy;
begin
  FSteps.Free;
  inherited Destroy;
end;

function TAtlasHideSteps.Add(const AStep: TAtlasHideStep): Integer;
begin
  Inc(FLast);
  FSteps.Add(FLast, AStep);
  Result := FLast;
end;

function TAtlasHideSteps.Take(AId: Integer; out AStep: TAtlasHideStep): Boolean;
begin
  Result := FSteps.TryGetValue(AId, AStep);
  if Result then
  begin
    FSteps.Remove(AId);
  end;
end;

end.
