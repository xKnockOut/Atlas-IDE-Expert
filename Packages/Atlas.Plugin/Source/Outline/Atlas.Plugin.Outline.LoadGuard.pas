/// <summary>Schutz des Gliederungsstands während einer Abfrage, damit das Laden keinen freigegebenen Eintrag
/// liest.</summary>
/// <remarks>
/// Schutz des Gliederungsstands während einer Abfrage (gegen eine Zugriffsverletzung
/// in AnsiLowerCase): Beim Laden holt der Stand die Sitzung, und das
/// kann den Server starten oder die Projektkontexte abgleichen. Ändert sich
/// dabei der Kontext, vergisst der Manager alle Stände, also auch den Eintrag,
/// der gerade lädt; das Laden las danach freigegebenen Speicher. Auch das
/// Warten auf documentSymbol arbeitet Nachrichten ab, und ein zweiter Takt
/// konnte Einträge entfernen. Während einer Abfrage merkt sich der Wächter
/// deshalb Entfernen und Leeren nur vor; nach der äußersten Abfrage gibt
/// Leave zurück, was nachzuholen ist. Ohne VCL und Open Tools API.
/// </remarks>
unit Atlas.Plugin.Outline.LoadGuard;

interface

type
  TAtlasOutlineLoadGuard = class
  private
    FDepth: Integer;
    FClearAll: Boolean;
    FKeys: TArray<string>;
  public
    /// <summary>Eine Abfrage beginnt (verschachtelt erlaubt).</summary>
    procedure Enter;
    /// <summary>Eine Abfrage endet. True nur nach der äußersten Abfrage und wenn etwas nachzuholen ist:
    /// AClearAll = alle Stände vergessen, sonst die Schlüssel in AKeys.</summary>
    function Leave(out AClearAll: Boolean; out AKeys: TArray<string>): Boolean;
    /// <summary>Läuft gerade eine Abfrage?</summary>
    function Busy: Boolean;
    /// <summary>True: sofort leeren. False: vorgemerkt bis zum Ende der Abfrage.</summary>
    function ClearAll: Boolean;
    /// <summary>True: sofort entfernen. False: vorgemerkt bis zum Ende der Abfrage.</summary>
    function Remove(const AKey: string): Boolean;
  end;

implementation

{ TAtlasOutlineLoadGuard }

procedure TAtlasOutlineLoadGuard.Enter;
begin
  Inc(FDepth);
end;

function TAtlasOutlineLoadGuard.Leave(out AClearAll: Boolean; out AKeys: TArray<string>): Boolean;
begin
  AClearAll := False;
  AKeys := nil;
  if FDepth > 0 then
  begin
    Dec(FDepth);
  end;
  if FDepth > 0 then
  begin
    Exit(False);
  end;
  AClearAll := FClearAll;
  if not AClearAll then
  begin
    AKeys := FKeys;
  end;
  FClearAll := False;
  FKeys := nil;
  Result := AClearAll or (Length(AKeys) > 0);
end;

function TAtlasOutlineLoadGuard.Busy: Boolean;
begin
  Result := FDepth > 0;
end;

function TAtlasOutlineLoadGuard.ClearAll: Boolean;
begin
  Result := FDepth = 0;
  if Result then
  begin
    Exit;
  end;
  FClearAll := True;
  FKeys := nil;
end;

function TAtlasOutlineLoadGuard.Remove(const AKey: string): Boolean;
var
  mExisting: string;
begin
  Result := FDepth = 0;
  if Result or FClearAll then
  begin
    Exit;
  end;
  for mExisting in FKeys do
  begin
    if mExisting = AKey then
    begin
      Exit;
    end;
  end;
  FKeys := FKeys + [AKey];
end;

end.
