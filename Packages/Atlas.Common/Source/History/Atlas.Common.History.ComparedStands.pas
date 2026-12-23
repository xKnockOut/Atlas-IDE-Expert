/// <summary>Beide Stände einer Unit für den Vergleich nach Klassen und Methoden: gelesen, zerlegt und einander
/// zugeordnet.</summary>
/// <remarks>
/// Gelesen wird aus allen Zweigen von $IFDEF. Steht in zwei Zweigen je ein Stück derselben Deklaration (uses-Klausel,
/// Klassenkopf, Kopf einer Routine), ergibt das zusammen keinen gültigen Quelltext; dann gelten für beide Stände die
/// Zweige, die der Compiler liest. Was in den anderen steht, bleibt als loser Text im Übrigen sichtbar.</remarks>
unit Atlas.Common.History.ComparedStands;

interface

uses
  Atlas.Common.History.ComparedParts,
  Atlas.Common.History.StructuredMatching,
  Atlas.Common.History.StructuredRenames;

type
  /// <summary>Beide Stände einer Unit, zerlegt und einander zugeordnet.</summary>
  TComparedStands = class
  private
    FOld: TComparedStand;
    FNew: TComparedStand;
    FMatching: TStructuredMatching;
    FRenames: TStructuredRenames;
    /// <summary>Liest beide Stände, aus allen oder nur den aktiven Zweigen; der neue bleibt nil, wenn sich der alte so
    /// nicht lesen lässt.</summary>
    procedure Read(const AOldText, ANewText: string; AActive: Boolean);
    /// <summary>Gibt beide Stände frei.</summary>
    procedure Clear;
  public
    /// <summary>Liest AOldText und ANewText und ordnet die Teile zu.</summary>
    constructor Create(const AOldText, ANewText: string);
    destructor Destroy; override;
    /// <summary>Ließen sich beide Stände lesen? Sonst gibt es keine Zuordnung.</summary>
    function Parsed: Boolean;
    /// <summary>Alter Stand.</summary>
    property Old: TComparedStand read FOld;
    /// <summary>Neuer Stand; nil, wenn schon der alte nicht lesbar ist.</summary>
    property New: TComparedStand read FNew;
    /// <summary>Zuordnung der Teile.</summary>
    property Matching: TStructuredMatching read FMatching;
    /// <summary>Was nur umbenannt ist.</summary>
    property Renames: TStructuredRenames read FRenames;
  end;

implementation

uses
  System.SysUtils;

{ TComparedStands }

constructor TComparedStands.Create(const AOldText, ANewText: string);
begin
  inherited Create;
  Read(AOldText, ANewText, False);
  if not Parsed then
  begin
    // Beide Seiten aus denselben Zweigen: Sonst fehlte auf einer, was nur im inaktiven Zweig steht.
    Clear;
    Read(AOldText, ANewText, True);
  end;
  if Parsed then
  begin
    FMatching := TStructuredMatching.Create(FOld.Parts, FNew.Parts);
    FRenames := TStructuredRenames.Create(FOld, FNew, FMatching);
  end;
end;

destructor TComparedStands.Destroy;
begin
  FRenames.Free;
  FMatching.Free;
  Clear;
  inherited Destroy;
end;

procedure TComparedStands.Clear;
begin
  FreeAndNil(FNew);
  FreeAndNil(FOld);
end;

procedure TComparedStands.Read(const AOldText, ANewText: string; AActive: Boolean);
begin
  FOld := TComparedStand.Create(AOldText, AActive);
  if FOld.Parsed then
  begin
    FNew := TComparedStand.Create(ANewText, AActive);
  end;
end;

function TComparedStands.Parsed: Boolean;
begin
  Result := (FNew <> nil) and FNew.Parsed;
end;

end.
