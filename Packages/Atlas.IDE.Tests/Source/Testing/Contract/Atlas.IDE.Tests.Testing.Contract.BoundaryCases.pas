/// <summary>Vorschlag der Grenzfälle, den Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Vorschlag der Grenzfälle (#2173), den Ablauf und Fenster teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.BoundaryCases;

interface

type
  TAtlasBoundaryParameter = record
    Name: string;
    TypeName: string;
    /// <summary>ordinal, float, text, boolean, enum, reference, unknown.</summary>
    Kind: string;
  end;

  TAtlasBoundaryCase = record
    /// <summary>Index des Parameters, an dem der Fall hängt.</summary>
    Parameter: Integer;
    /// <summary>Wert des Parameters in der Schreibweise von [TestCase].</summary>
    Value: string;
    Reason: string;
    /// <summary>Zeile der Bedingung in der Unit (0-basiert).</summary>
    Line: Integer;
    /// <summary>Passt der Fall in ein [TestCase] (Werte ohne nil, Zeiger, Objekte)?</summary>
    TestCase: Boolean;
    /// <summary>Werte aller Parameter.</summary>
    Values: TArray<string>;
    /// <summary>Name des Testfalls, vorgeschlagen aus Parameter und Wert; änderbar.</summary>
    Name: string;
    /// <summary>Erwartetes Ergebnis; '' = noch offen.</summary>
    Expected: string;
    /// <summary>Gewählt zum Übernehmen.</summary>
    Use: Boolean;
  end;

  TAtlasBoundarySuggestion = record
    Uri: string;
    Routine: string;
    /// <summary>Ergebnistyp der Funktion; '' bei Prozeduren.</summary>
    ResultType: string;
    Line: Integer;
    /// <summary>Mehr Fälle als tests.boundaryCases.maxCases: der Rest fehlt.</summary>
    Truncated: Boolean;
    Parameters: TArray<TAtlasBoundaryParameter>;
    Cases: TArray<TAtlasBoundaryCase>;
    /// <summary>Titel des Fensters, wenn er nicht „Grenzfälle von &lt;Routine&gt;“ lauten soll (Testvorschlag zu einer
    /// Mutante, #2406); '' = Vorgabe.</summary>
    Title: string;
    /// <summary>Erklärung, die das Fenster über seinem Hinweis zeigt (kein Wert bestimmbar); '' ohne.</summary>
    Hint: string;
    /// <summary>Funktion: Spalte Erwartet zeigen.</summary>
    function HasResult: Boolean;
    /// <summary>Gewählte Fälle, die in ein [TestCase] passen.</summary>
    function Chosen: TArray<TAtlasBoundaryCase>;
  end;

implementation

{ TAtlasBoundarySuggestion }

function TAtlasBoundarySuggestion.HasResult: Boolean;
begin
  Result := ResultType <> '';
end;

function TAtlasBoundarySuggestion.Chosen: TArray<TAtlasBoundaryCase>;
var
  mCase: TAtlasBoundaryCase;
begin
  Result := nil;
  for mCase in Cases do
  begin
    if mCase.Use and mCase.TestCase then
    begin
      Result := Result + [mCase];
    end;
  end;
end;

end.
