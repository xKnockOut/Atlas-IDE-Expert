unit Atlas.Common.Findings.BulkFix.TestSupport;

// Gemeinsame Hilfen der Tests der Sammelkorrektur (BulkFix, Kreis-Erkennung).

interface

uses
  Atlas.Common.Findings.BulkFix;

/// <summary>Prüfer ohne Syntaxfehler in jedem Text.</summary>
function NoErrors: TBulkFixSyntaxErrors;

implementation

function NoErrors: TBulkFixSyntaxErrors;
begin
  Result :=
    function(const AText: string): Integer
    begin
      Result := 0;
    end;
end;

end.
