/// <summary>Dienste des Features Ai für die Shell: Einstellungen, Tageszähler, Probe und Brücke zur IDE.</summary>
/// <remarks>
/// Die Shell hält IAtlasAiServices von der Anmeldung bis zum Abmelden des Moduls. Umgesetzt in
/// Atlas.IDE.Assistants.Ai.Providers.Services. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Ai.Contract.Services;

interface

uses
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Contract.IdeAi,
  Atlas.IDE.Assistants.Ai.Contract.Settings;

type
  /// <summary>„Verbindung testen“ und „Modelle abrufen“ (#2056) im Hintergrund. Läuft, solange die Shell die Probe
  /// hält; danach sind laufende Anfragen abgebrochen (Regel 3).</summary>
  IAtlasAiProbe = interface
    ['{572D237E-B864-4744-AF88-36C92A702B4B}']
    /// <summary>Kleine Anfrage schicken; ADone bekommt den Text mit Dauer und Modell.</summary>
    procedure Probe(const AInput: TAtlasAssistantsProbeInput; const ADone: TAtlasAssistantsProbeDone);
    /// <summary>Modelle abrufen; ADone bekommt die Liste oder den Fehler.</summary>
    procedure Models(const AInput: TAtlasAssistantsProbeInput; const ADone: TAtlasAssistantsModelsDone);
  end;

  /// <summary>Dienste des Features.</summary>
  IAtlasAiServices = interface
    ['{B14DA339-B6C0-424E-99DA-989872CAE1D8}']
    /// <summary>Aktuelle Einstellungen, bei jedem Aufruf neu gelesen.</summary>
    function Settings: TAtlasAiValues;
    /// <summary>Prüfregel der Einstellungen anmelden; AScope löst sie beim Abmelden.</summary>
    procedure OwnSettings(const AScope: IAtlasModuleScope);
    /// <summary>Eine Anfrage zur Tagesgrenze zählen, wenn heute noch unter ALimit; sonst False.</summary>
    function TakeRequest(ALimit: Integer): Boolean;
    /// <summary>Anfragen heute.</summary>
    function RequestsToday: Integer;
    /// <summary>Neue Probe mit Transport AHttp und Zugriff auf die Schlüssel AKeys.</summary>
    function NewProbe(const AHttp: IAtlasAiHttp; const AKeys: TAtlasAiKeyReader): IAtlasAiProbe;
    /// <summary>Eigener Anbieter als Anbieter der IDE (#2745). AText: eigener Anbieter; ATake: Tagesgrenze; AModels:
    /// Modellliste oder nil; APost: später im Hauptthread.</summary>
    function NewBridge(const AText: IAtlasAiText; const ATake: TAtlasIdeAiTake; const AModels: TAtlasIdeAiModelLister;
      const APost: TAtlasIdeAiPost; const ATexts: TAtlasIdeAiBridgeTexts): IAtlasIdeAiBridge;
  end;

implementation

end.
