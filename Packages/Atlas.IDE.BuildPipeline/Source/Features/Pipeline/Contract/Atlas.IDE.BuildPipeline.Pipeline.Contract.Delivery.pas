/// <summary>Daten der Prüfung von SDK und Bereitstellung, die Root und Hosting teilen.</summary>
/// <remarks>
/// Daten der Prüfung von SDK und Bereitstellung vor dem Bauen (#2659), die Root (Atlas.IDE.BuildPipeline.Pipeline.
/// Delivery) und Hosting (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Delivery) teilen: was die IDE über SDK,
/// Bereitstellung und Ausgabeordner weiß, die Bibliotheken und Pflichtdateien des Servers, die Befunde und das Ergebnis
/// eines Laufs.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

interface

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

implementation

end.
