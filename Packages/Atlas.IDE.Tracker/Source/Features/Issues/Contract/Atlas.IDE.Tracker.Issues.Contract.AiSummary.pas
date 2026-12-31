/// <summary>Vertrag der KI-Zusammenfassung eines Issues: Frage, Antwort, Units im Projekt und Überschriften.</summary>
/// <remarks>
/// Zusammenfassung eines Issues mit KI (#2462): Inhalt, Units im Projekt und Überschriften des Kommentars.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.AiSummary;

interface

type
  TAtlasIssueSummaryQuestion = record
    Question: string;
    /// <summary>Wer antworten soll; '' unbekannt.</summary>
    Who: string;
  end;

  TAtlasIssueSummary = record
    /// <summary>Stand des Issues.</summary>
    Status: string;
    Questions: TArray<TAtlasIssueSummaryQuestion>;
    NextStep: string;
    /// <summary>Unit-Namen ohne Endung, wie das Modell sie nennt.</summary>
    Units: TArray<string>;
  end;

  /// <summary>Unit aus der Zusammenfassung, die es im Projekt gibt.</summary>
  TAtlasIssueSummaryUnit = record
    Name: string;
    Path: string;
  end;

  /// <summary>Überschriften für „Als Kommentar übernehmen“ in der Sprache der Oberfläche.</summary>
  TAtlasIssueSummaryHeads = record
    Title: string;
    Status: string;
    Questions: string;
    NextStep: string;
    Units: string;
    /// <summary>Zeile unter dem Kommentar ("Zusammengefasst mit …"); '' ohne.</summary>
    Footer: string;
  end;

implementation

end.
