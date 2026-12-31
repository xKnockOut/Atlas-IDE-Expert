/// <summary>Issue-Suche der Befehlspalette: was die Zusatzquelle der Palette von der Steuerung braucht.</summary>
/// <remarks>
/// Issue-Suche der Befehlspalette (#1270): was die Zusatzquelle der Palette von der Steuerung
/// (Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch) braucht. Den Vertrag der Palette erfüllt
/// Atlas.IDE.Tracker.Adapters.PaletteSearch über diese Schnittstelle.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.PaletteSearch;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract;

type
  IAtlasIssuePaletteSearch = interface
    ['{C6E669D9-A647-4A7B-B804-8BB82F214794}']
    /// <summary>Palette geöffnet; AShow zeigt die Gruppe der gefundenen Issues.</summary>
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    /// <summary>Suchtext geändert.</summary>
    procedure Changed(const APattern: string);
    /// <summary>Eintrag AItem mit AAction ausführen.</summary>
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    /// <summary>Palette geschlossen: offene Anfragen verwerfen.</summary>
    procedure Closed;
  end;

implementation

end.
