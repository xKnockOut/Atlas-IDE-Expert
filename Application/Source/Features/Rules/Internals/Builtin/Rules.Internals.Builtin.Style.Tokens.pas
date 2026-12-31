/// <summary>Gemeinsame Tokenhilfen der Stilregeln: Bereich einer Tokenfolge und Tokenarten darin.</summary>
/// <remarks>
/// Code-Token und Klammern sucht Atlas.Common.Pascal.TokenCursor.
/// </remarks>
unit Rules.Internals.Builtin.Style.Tokens;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.Contract;

type
  TTokens = TArray<TPascalToken>;

/// <summary>Bereich vom Anfang des Tokens AFirst bis zum Ende des Tokens ALast.</summary>
function RangeOf(const ATokens: TTokens; AFirst, ALast: Integer): TTextRange;
/// <summary>Liegt unter den Tokens AFirst bis ALast eines der Arten AKinds, z. B. ein Kommentar?</summary>
function HasTokenOf(const ATokens: TTokens; AFirst, ALast: Integer; AKinds: TPascalTokenKinds): Boolean;

implementation

function RangeOf(const ATokens: TTokens; AFirst, ALast: Integer): TTextRange;
begin
  Result := TTextRange.Create(ATokens[AFirst].StartPos, ATokens[ALast].EndPos);
end;

function HasTokenOf(const ATokens: TTokens; AFirst, ALast: Integer; AKinds: TPascalTokenKinds): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := AFirst to ALast do
  begin
    if ATokens[mIndex].Kind in AKinds then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
