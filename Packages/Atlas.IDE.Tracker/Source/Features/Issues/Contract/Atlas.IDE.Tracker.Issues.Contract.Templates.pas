/// <summary>Vertrag der Vorlagen für Abfragen des Issue-Trackers: Art und Vorlage.</summary>
/// <remarks>
/// Vorlagen für Abfragen (#1263), ohne VCL und Open Tools API.
/// Den Anzeigenamen einer Art liefert die Oberfläche.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Templates;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Vorlage; der Name kommt aus Atlas.Plugin.Localization.Strings.</summary>
  TAtlasTrackerTemplateKind = (AssignedToMe, CurrentSprint, CreatedByMe, RecentlyChanged, Watched,
    Mentioned);
{$SCOPEDENUMS OFF}

  /// <summary>Fertige Abfrage eines Anbieters in einer Sprache.</summary>
  TAtlasTrackerTemplate = record
  public const
    /// <summary>Sprachen der Vorlagen.</summary>
    cGerman = 'de';
    cEnglish = 'en';
  public
    Kind: TAtlasTrackerTemplateKind;
    /// <summary>"youtrack" oder "github".</summary>
    Provider: string;
    /// <summary>"de" oder "en".</summary>
    Language: string;
    Query: string;
  end;

implementation

end.
