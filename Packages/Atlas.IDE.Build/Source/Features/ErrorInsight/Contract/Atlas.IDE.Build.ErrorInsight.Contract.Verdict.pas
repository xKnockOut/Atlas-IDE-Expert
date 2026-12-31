/// <summary>Werte des Vergleichs mit der Error Insight: ein Fehler der Error Insight und das Urteil über ein
/// Projekt.</summary>
/// <remarks>
/// Werte des Vergleichs mit der Error Insight (#567), ohne VCL und Open Tools API: ein Fehler der Error Insight und das
/// Urteil über die Fehler eines Projekts. Der Vergleich selbst steht in Atlas.IDE.Build.ErrorInsight.Hosting.Check.
/// </remarks>
unit Atlas.IDE.Build.ErrorInsight.Contract.Verdict;

interface

type
  /// <summary>Ein Fehler der Error Insight der IDE; Zeile und Spalte 1-basiert.</summary>
  TAtlasInsightError = record
    FileName: string;
    Line: Integer;
    Column: Integer;
    Text: string;
  end;

  TAtlasInsightVerdict = record
    /// <summary>Hat Atlas geurteilt? False, wenn der Compiler Fehler gemeldet hat.</summary>
    Judged: Boolean;
    /// <summary>Fehler der Error Insight ohne Gegenstück im Compiler, nach Datei, Zeile und Spalte geordnet.</summary>
    Unconfirmed: TArray<TAtlasInsightError>;
    /// <summary>Fehler der Error Insight, die der Compiler an derselben Stelle auch meldet.</summary>
    Confirmed: Integer;
  end;

implementation

end.
