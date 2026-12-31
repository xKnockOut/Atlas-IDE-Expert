/// <summary>Daten der Prüfung von SDK und Bereitstellung, die Logik und Hosting teilen.</summary>
/// <remarks>
/// Daten der Prüfung von SDK und Bereitstellung vor dem Bauen (#2659), die Logik
/// (Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery) und Hosting (….Pipeline.Hosting.Delivery) teilen: was die IDE
/// über SDK, Bereitstellung und Ausgabeordner weiß, die Bibliotheken und Pflichtdateien des Servers, die Befunde und
/// das Ergebnis eines Laufs.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Steps,
  Atlas.Plugin.Build.Contract.Gate;


type
{$SCOPEDENUMS ON}
  /// <summary>Welcher der beiden Schritte: SDK der Zielplattform oder Bereitstellung (Bibliotheken, Pflichtdateien).
  /// </summary>
  TAtlasDeliveryPart = (Sdk, Files);
  /// <summary>Art eines Befunds: kein SDK, kein SDK als Standard (Profil) festgelegt, Pfad des SDK-Profils fehlt, Datei
  /// fehlt in der Bereitstellung, Datei fehlt neben der EXE.</summary>
  TAtlasDeliveryIssue = (SdkMissing, SdkNotAssigned, SdkPathMissing, NotDeployed, NotInOutput);
  /// <summary>Woher der Server eine Datei kennt: Importdeklaration (external), LoadLibrary mit Literal, Treiber-Unit
  /// von FireDAC, Pflichtdatei aus deployment.required.</summary>
  TAtlasDeliveryOrigin = (External, Load, Driver, Required);
  /// <summary>Ergebnis eines Laufs.</summary>
  TAtlasDeliveryOutcome = (Passed, Reported, Blocked, Overridden);
{$SCOPEDENUMS OFF}

  /// <summary>Was die IDE über das SDK der Zielplattform sagt (PlatformAPI).</summary>
  TAtlasDeliverySdk = record
    /// <summary>Die Plattform braucht ein SDK (nicht Win32 und Win64).</summary>
    Needed: Boolean;
    /// <summary>Die IDE hat Auskunft gegeben; ohne sie (Starter-Edition, Dienst fehlt) gibt es keinen Befund.</summary>
    Known: Boolean;
    /// <summary>Name des SDK-Profils, das für die Plattform gilt (das als Standard festgelegte); '' ohne.</summary>
    Profile: string;
    /// <summary>Für die Plattform ist mindestens ein SDK eingerichtet.</summary>
    Present: Boolean;
    /// <summary>Eines davon ist als Standard der Plattform (dem Profil) zugeordnet.</summary>
    Assigned: Boolean;
    /// <summary>Pfade des SDK-Profils, die es nicht gibt.</summary>
    MissingPaths: TArray<string>;
  end;

  /// <summary>Eine Datei, die das Programm braucht.</summary>
  TAtlasDeliveryFile = record
    /// <summary>Name wie im Quelltext (Literal) bzw. in deployment.required.</summary>
    Name: string;
    Origin: TAtlasDeliveryOrigin;
    /// <summary>Fundstelle im Quelltext; Zeile ab 1; '' und 0 bei Pflichtdateien.</summary>
    FileName: string;
    Line: Integer;
  end;

  TAtlasDeliveryFiles = TArray<TAtlasDeliveryFile>;

  /// <summary>Alles, was die Prüfung eines Laufs braucht; die IDE-Schicht (Hosting) füllt es.</summary>
  TAtlasDeliveryInput = record
    Project: string;
    Configuration: string;
    Platform: string;
    Sdk: TAtlasDeliverySdk;
    Files: TAtlasDeliveryFiles;
    /// <summary>Die Plattform hat eine Bereitstellung (alle außer Windows) und die IDE hat sie geliefert: Deployed
    /// ist ihre Liste. Sonst gibt es keinen Befund zu Dateien der Bereitstellung.</summary>
    HasDeployment: Boolean;
    /// <summary>Dateien der Bereitstellung für Konfiguration und Plattform: lokaler Name, ggf. mit Pfad.</summary>
    Deployed: TArray<string>;
    /// <summary>Windows nach dem Bauen: der Ordner neben der EXE; '' = nicht bekannt.</summary>
    OutputFolder: string;
  end;

  TAtlasDeliveryFinding = record
    Issue: TAtlasDeliveryIssue;
    /// <summary>Regel-ID: delivery-sdk oder delivery-files.</summary>
    Rule: string;
    Platform: string;
    /// <summary>SdkPathMissing: der Pfad; Dateien: der Name; sonst ''.</summary>
    Value: string;
    /// <summary>SdkPathMissing: das SDK-Profil, zu dem der Pfad gehört; sonst ''.</summary>
    Profile: string;
    Origin: TAtlasDeliveryOrigin;
    /// <summary>Fundstelle der Deklaration; Zeile ab 1, sonst ''/0.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>NotInOutput: der Ordner, in dem die Datei fehlt.</summary>
    Folder: string;
  end;

  TAtlasDeliveryFindings = TArray<TAtlasDeliveryFinding>;

  /// <summary>Was ein Lauf eines der beiden Schritte ergeben hat, für die Schrittübersicht (#2302).</summary>
  TAtlasDeliveryRunInfo = record
    Part: TAtlasDeliveryPart;
    Platform: string;
    Outcome: TAtlasDeliveryOutcome;
    Findings: TAtlasDeliveryFindings;
  end;

  /// <summary>Einstellungen eines der beiden Schritte, wie die Shell sie aus den Plugin-Einstellungen liest.</summary>
  TAtlasDeliveryConfig = record
    /// <summary>SDK-Schritt: buildPipeline.sdkCheck. Der Bereitstellungsschritt läuft nach DeploymentCheck.</summary>
    Enabled: Boolean;
    /// <summary>SDK-Schritt: geltende Stufe von build.gate für das Projekt, auch nach Branch (#2634).</summary>
    Level: TAtlasGateLevel;
    /// <summary>Bereitstellungsschritt: buildPipeline.deploymentCheck (off, warn, block).</summary>
    DeploymentCheck: string;
    /// <summary>build.gateOverride (#2639).</summary>
    OverrideOffered: Boolean;
  end;

  /// <summary>Gibt es die Datei? Windows-Pfad mit Ordner.</summary>
  TAtlasDeliveryExistsFunc = reference to function(const APath: string): Boolean;

  /// <summary>Einstellungen für AProject; die Stufe des SDK-Schritts hängt vom Branch der Arbeitskopie ab.</summary>
  TAtlasDeliveryConfigFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasDeliveryConfig;
  /// <summary>Angaben zum Lauf aus der IDE bzw. vom Server; False, wenn nicht lesbar (dann keine Prüfung).</summary>
  TAtlasDeliveryReadFunc = reference to function(const AProject: TAtlasCompileProject; APart: TAtlasDeliveryPart;
    out AInput: TAtlasDeliveryInput): Boolean;
  /// <summary>Meldet das Ergebnis im Meldungsfenster; liefert bei Blocked den Grund für den Abbruch. AAsking: Atlas
  /// fragt nach dem Abbruch (#2639), die Meldung nennt dann nicht das Übergehen binnen 10 s.</summary>
  TAtlasDeliveryReportFunc = reference to function(const AProject: TAtlasCompileProject;
    const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel; AAsking: Boolean): string;
  /// <summary>Schritt für die Schrittübersicht (#2302); ARan = False: ein Teilnehmer davor hat abgebrochen.</summary>
  TAtlasDeliveryStepFunc = reference to function(const AInfo: TAtlasDeliveryRunInfo; const ALevel: TAtlasGateLevel;
    ARan: Boolean): TAtlasBuildStep;
  /// <summary>Hängt den Schritt an den Ablauf des gerade beendeten Builds.</summary>
  TAtlasDeliveryAddStepProc = reference to procedure(const AProject: TAtlasCompileProject;
    const AStep: TAtlasBuildStep);

  /// <summary>Entscheidungen zu SDK und Bereitstellung ohne laufenden Build: was gelesen werden muss und welche
  /// Befunde es gibt.</summary>
  IAtlasDeliveryChecks = interface
    ['{E16E2EFE-23BC-4B22-80F9-13F77FA57F67}']
    /// <summary>Ist APlatform eine Windows-Plattform (Win32, Win64 …)?</summary>
    function IsWindows(const APlatform: string): Boolean;
    /// <summary>Braucht die Plattform ein SDK? Jede außer Windows; ohne Plattform nein.</summary>
    function NeedsSdk(const APlatform: string): Boolean;
    /// <summary>Befunde des Teils APart zu den Angaben AInput; Dateien neben der EXE sucht die Prüfung auf der
    /// Platte.</summary>
    function Evaluate(APart: TAtlasDeliveryPart; const AInput: TAtlasDeliveryInput): TAtlasDeliveryFindings;
    /// <summary>Lokale Namen der Dateien, die die .dproj AProjectFile für AConfiguration und APlatform bereitstellt;
    /// False ohne lesbare Datei oder ohne Abschnitt Deployment.</summary>
    function ReadDeployed(const AProjectFile, AConfiguration, APlatform: string;
      out ADeployed: TArray<string>): Boolean;
  end;

  /// <summary>Frage nach Bibliotheken und Pflichtdateien eines Projekts an den laufenden Server.</summary>
  IAtlasDeliveryServer = interface
    ['{0EC33644-F54C-47EF-BE3E-C2AF930D1FCA}']
    /// <summary>Fragt nach dem Projekt AProject (.dproj) mit seinen Quelltexten ASources und den Symbolen ADefines;
    /// False ohne Sitzung, bei Zeitlimit, Fehler oder unlesbarer Antwort.</summary>
    function Query(const AProject, APlatform: string; const ASources, ADefines: TArray<string>;
      out AFiles: TAtlasDeliveryFiles): Boolean;
  end;

implementation

end.
