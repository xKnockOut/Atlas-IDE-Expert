/// <summary>Vertrag der Kosten einer Änderung im interface: der Hinweis, den die Statusleiste zeigt.</summary>
/// <remarks>
/// Vertrag der Kosten einer Änderung im interface (#2636): was die Statusleiste zeigt. Der Verfolger
/// (Atlas.IDE.Build.ChangeCost.Tracking) füllt den Hinweis, die Texte (…Hosting.Texts) setzen ihn zu Feld und Tooltip
/// zusammen.</remarks>
unit Atlas.IDE.Build.ChangeCost.Contract;

interface

type
  TAtlasChangeHint = record
    /// <summary>Es gibt etwas zu zeigen: mindestens eine Datei mit geändertem interface seit dem letzten Build.
    /// </summary>
    Visible: Boolean;
    /// <summary>Der Server baut den Uses-Graphen noch auf: Zahl und Zeit folgen.</summary>
    Pending: Boolean;
    /// <summary>Dateien mit geändertem interface.</summary>
    Files: Integer;
    /// <summary>Units, die neu übersetzt werden (vereinigt).</summary>
    Units: Integer;
    /// <summary>Die ersten Namen davon.</summary>
    Names: TArray<string>;
    /// <summary>Erste geänderte Datei ohne Pfad und Endung, für „Änderung im interface von X“.</summary>
    FirstUnit: string;
    /// <summary>Zeit geschätzt (nach mindestens einem gemessenen Build).</summary>
    EstimateKnown: Boolean;
    /// <summary>Sekunden dürfen genannt werden; sonst nur Level.</summary>
    EstimateReliable: Boolean;
    Seconds: Integer;
    /// <summary>low, medium oder high.</summary>
    Level: string;
    /// <summary>units oder lines.</summary>
    Basis: string;
    /// <summary>Zahl der Messungen, aus denen geschätzt wurde.</summary>
    Samples: Integer;
  end;

implementation

end.
