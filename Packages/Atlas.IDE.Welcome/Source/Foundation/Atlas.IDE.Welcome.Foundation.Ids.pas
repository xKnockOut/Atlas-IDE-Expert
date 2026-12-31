/// <summary>Kennungen der Bereiche und Plugins der Atlas-Willkommensseite.</summary>
/// <remarks>
/// Feste Kennungen der Bereiche (#753). Shell, Core und das Feature Page nennen die Bereiche damit; auch gespeicherte
/// Layouts enthalten sie, sie ändern sich also nicht.</remarks>
unit Atlas.IDE.Welcome.Foundation.Ids;

interface

type
  /// <summary>Kennungen der Bereiche und der Plugins auf der Willkommensseite der IDE.</summary>
  TAtlasWelcomeIds = record
  public const
    /// <summary>Kopf mit Symbol, Grußzeile, Version und Kurzstatus (#753).</summary>
    cHeader = 'atlas.header';
    /// <summary>Alle Atlas-Bereiche im Atlas-Layout als ein Bereich der IDE (#753).</summary>
    cBoard = 'atlas.board';
    cState = 'atlas.state';
    cContinue = 'atlas.continue';
    cProjects = 'atlas.projects';
    cHistory = 'atlas.history';
    cNews = 'atlas.news';
    cDiscover = 'atlas.discover';
    cSetup = 'atlas.setup';
    cSearch = 'atlas.search';
    cUnsaved = 'atlas.unsaved';
    cTests = 'atlas.tests';
    cIssues = 'atlas.issues';
    /// <summary>Sprint-Kachel mit Burndown (#1277).</summary>
    cSprint = 'atlas.sprint';
    /// <summary>Kachel „Versionen“: unveröffentlichte Versionen bzw. offene Meilensteine des Trackers.</summary>
    cVersions = 'atlas.versions';
    cHelp = 'atlas.help';
    /// <summary>Vorsilbe der Plugin-Kennungen in der IDE.</summary>
    cPluginPrefix = 'Atlas.Welcome.';
  end;

implementation

end.
