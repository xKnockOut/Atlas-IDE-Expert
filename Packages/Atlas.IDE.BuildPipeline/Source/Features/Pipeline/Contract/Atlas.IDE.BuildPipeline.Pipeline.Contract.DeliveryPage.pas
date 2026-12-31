/// <summary>Daten der Seite „Auslieferung“, die Logik und Hosting teilen: Punkte, Ampel und Eingaben.</summary>
/// <remarks>
/// Daten der Seite „Auslieferung“ (#2661), die Logik (Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage) und
/// Hosting teilen: die Punkte der Seite, ihre Ampel und was die IDE-Schicht dafür einliest.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

type
{$SCOPEDENUMS ON}
  /// <summary>Ein Punkt der Seite; die Reihenfolge ist die der Zeilen. Release = Compileroptionen des Release-Wächters
  /// (ohne Version und Manifest), Deployment = Bereitstellung (#2659).</summary>
  TAtlasDeliveryPoint = (Release, Version, Manifest, Icon, Resources, Deployment);
  /// <summary>Ampel eines Punkts: Off = abgeschaltet, Unknown = nicht lesbar oder nicht bestimmbar, dann Grün, Gelb
  /// (Hinweis), Rot (Verstoß); die Reihenfolge ab Green ist die Schwere.</summary>
  TAtlasDeliveryLight = (Off, Unknown, Green, Yellow, Red);
{$SCOPEDENUMS OFF}

  TAtlasDeliveryPoints = set of TAtlasDeliveryPoint;

  /// <summary>Eine Ressourcenskript-Datei (.rc) des Projekts mit ihrem Text.</summary>
  TAtlasResourceFile = record
    FileName: string;
    Text: string;
  end;

  /// <summary>Alles, was die Seite für eine Konfiguration und Plattform braucht.</summary>
  TAtlasDeliveryPageInput = record
    /// <summary>Eingeschaltete Punkte (buildPipeline.delivery.checks).</summary>
    Checks: TAtlasDeliveryPoints;
    /// <summary>Optionen lesbar; Release enthält dann die Verstöße des Release-Wächters.</summary>
    ReleaseKnown: Boolean;
    Release: TAtlasReleaseFindings;
    /// <summary>Bereitstellung gelesen; Deployment enthält die Befunde aus #2659.</summary>
    DeploymentKnown: Boolean;
    Deployment: TAtlasDeliveryFindings;
    /// <summary>Symboldatei (.ico) gelesen; IconBytes ist ihr Inhalt.</summary>
    IconKnown: Boolean;
    IconBytes: TBytes;
    /// <summary>Ressourcenskripte gelesen.</summary>
    ResourcesKnown: Boolean;
    Resources: TArray<TAtlasResourceFile>;
  end;

  TAtlasDeliveryRow = record
    Point: TAtlasDeliveryPoint;
    Light: TAtlasDeliveryLight;
    /// <summary>Zahl der Befunde des Punkts.</summary>
    Count: Integer;
    /// <summary>Kurztext zum Befund: fehlende Symbolgrößen, doppelte Ressourcen, fehlende Dateien; sonst ''.</summary>
    Detail: string;
  end;

  /// <summary>Eine Zeile je Punkt, in der Reihenfolge von TAtlasDeliveryPoint.</summary>
  TAtlasDeliveryRows = TArray<TAtlasDeliveryRow>;

  /// <summary>Entscheidungen der Seite „Auslieferung“.</summary>
  IAtlasDeliveryPage = interface
    ['{E07A3DAA-25C0-4A82-B096-85D424113E40}']
    /// <summary>Eingeschaltete Punkte aus buildPipeline.delivery.checks: Namen durch Komma schalten ein, "-Name" aus;
    /// leer = alle. Namen: release, version, manifest, icon, resources, deployment (Groß-/Kleinschreibung egal);
    /// nennt die Liste nur Namen, gelten genau diese.</summary>
    function ParseChecks(const AText: string): TAtlasDeliveryPoints;
    /// <summary>Projekt für die Prüfung der Bereitstellung; mit der Ausgabedatei, wenn AOptions den Ausgabeordner
    /// nennt.</summary>
    function CompileProject(const AOptions: TAtlasReleaseOptions): TAtlasCompileProject;
    /// <summary>Trägt Symbol und Ressourcenskripte der .dproj AProjectFile in AInput ein; was sich nicht lesen lässt,
    /// bleibt unbekannt.</summary>
    procedure ReadResources(const AProjectFile: string; var AInput: TAtlasDeliveryPageInput);
    /// <summary>Zeilen der Seite, eine je Punkt.</summary>
    function Evaluate(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRows;
    /// <summary>Schlimmste Ampel der Zeilen, ohne abgeschaltete und unbekannte; Off, wenn nichts eingeschaltet ist,
    /// Unknown, wenn alles unbekannt ist.</summary>
    function Overall(const ARows: TAtlasDeliveryRows): TAtlasDeliveryLight;
  end;

implementation

end.
