unit Atlas.Text.Lines.Contract;

// Position im Text (Zeile und Zeichen, 0-basiert, Zeichen in UTF-16-Einheiten wie im LSP) als Contract, damit
// Contracts anderer Features sie nutzen dürfen (#3093). Atlas.Text.Lines führt sie als Alias weiter.

interface

type
  /// <summary>Zeile und Zeichen, 0-basiert, Zeichen in UTF-16-Einheiten (LSP).</summary>
  TTextPosition = record
    Line: Integer;
    Character: Integer;
    constructor Create(ALine, ACharacter: Integer);
    class operator Equal(const A, B: TTextPosition): Boolean;
    class operator NotEqual(const A, B: TTextPosition): Boolean;
    /// <summary>Negativ, 0 oder positiv wie CompareText: zuerst die Zeile, dann das Zeichen.</summary>
    class function Compare(const A, B: TTextPosition): Integer; static;
  end;

implementation

{ TTextPosition }

constructor TTextPosition.Create(ALine, ACharacter: Integer);
begin
  Line := ALine;
  Character := ACharacter;
end;

class operator TTextPosition.Equal(const A, B: TTextPosition): Boolean;
begin
  Result := (A.Line = B.Line) and (A.Character = B.Character);
end;

class operator TTextPosition.NotEqual(const A, B: TTextPosition): Boolean;
begin
  Result := not (A = B);
end;

class function TTextPosition.Compare(const A, B: TTextPosition): Integer;
begin
  Result := A.Line - B.Line;
  if Result = 0 then
  begin
    Result := A.Character - B.Character;
  end;
end;

end.
