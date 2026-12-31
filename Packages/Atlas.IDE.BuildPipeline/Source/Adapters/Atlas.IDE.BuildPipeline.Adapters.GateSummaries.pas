/// <summary>Beobachter der Projekt-Zusammenfassungen: Ein anderer Branch ändert die Stufe der Prüfung vor dem
/// Compile.</summary>
/// <remarks>
/// Rolle Adapters für IAtlasProjectSummaryListener aus Atlas.IDE.Base.Foundation.Projects (#2634): Ändert sich eine
/// Zusammenfassung, führt die Shell das Statusfeld nach. Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Adapters.GateSummaries;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Projects;

type
  /// <summary>Meldet jede geänderte Zusammenfassung weiter; ein Fehler dabei bleibt bei der Prüfung.</summary>
  TAtlasGateSummaryListener = class(TInterfacedObject, IAtlasProjectSummaryListener)
  private
    FChanged: TProc;
  public
    /// <summary>AChanged läuft nach jeder geänderten Zusammenfassung.</summary>
    constructor Create(const AChanged: TProc);
    /// <inheritdoc/>
    procedure SummaryChanged(const AProject: string);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasGateSummaryListener }

constructor TAtlasGateSummaryListener.Create(const AChanged: TProc);
begin
  inherited Create;
  FChanged := AChanged;
end;

procedure TAtlasGateSummaryListener.SummaryChanged(const AProject: string);
begin
  TAtlasGuard.Run(TAtlasFeature.Build, FChanged);
end;

end.
