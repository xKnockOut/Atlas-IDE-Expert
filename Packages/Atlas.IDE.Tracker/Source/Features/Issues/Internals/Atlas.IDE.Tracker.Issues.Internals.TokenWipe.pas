/// <summary>Token im Speicher überschreiben.</summary>
/// <remarks>
/// Beide Zugänge (Issue-Tracker und Build-Server) leeren damit ihre Kopie des Tokens, sobald sie gebraucht ist.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.TokenWipe;

interface

/// <summary>Leert ein Token und überschreibt die Kopie im Speicher.</summary>
procedure WipeToken(var AToken: string);

implementation

procedure WipeToken(var AToken: string);
begin
  // Die Kopie des Tokens nicht im Speicher liegen lassen.
  if AToken <> '' then
  begin
    UniqueString(AToken);
    FillChar(PChar(AToken)^, Length(AToken) * SizeOf(Char), 0);
  end;
  AToken := '';
end;

end.
