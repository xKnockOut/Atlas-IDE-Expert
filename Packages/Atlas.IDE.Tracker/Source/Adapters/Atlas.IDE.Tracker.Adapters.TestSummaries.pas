/// <summary>Geänderte Projekt-Zusammenfassungen von Base an die Kachel „Testergebnisse“.</summary>
/// <remarks>
/// Rolle Adapters für IAtlasProjectSummaryListener aus Atlas.IDE.Base.Foundation.Projects (#763): Testlauf oder Branch
/// eines Projekts geändert. Die Shell reicht herein, wer davon erfährt. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Adapters.TestSummaries;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Projects;

type
  /// <summary>Meldet das Projekt jeder geänderten Zusammenfassung weiter.</summary>
  TAtlasTestsSummaryListener = class(TInterfacedObject, IAtlasProjectSummaryListener)
  private
    FChanged: TProc<string>;
  public
    /// <summary>AChanged bekommt das Projekt, dessen Zusammenfassung sich geändert hat.</summary>
    constructor Create(const AChanged: TProc<string>);
    /// <inheritdoc/>
    procedure SummaryChanged(const AProject: string);
  end;

implementation

{ TAtlasTestsSummaryListener }

constructor TAtlasTestsSummaryListener.Create(const AChanged: TProc<string>);
begin
  inherited Create;
  FChanged := AChanged;
end;

procedure TAtlasTestsSummaryListener.SummaryChanged(const AProject: string);
begin
  FChanged(AProject);
end;

end.
