/// <summary>Gemeinsame Hilfe der Eingabefelder für Abfragen hinter IAtlasQueryAssistSource.</summary>
/// <remarks>
/// Legt die Hilfe an und gibt sie heraus, solange issues.queryAssist an ist; die Fragen stellt
/// TAtlasIdeQueryAssist.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.QueryAssist;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.IdeQueryAssist;

type
  /// <summary>Hilfe für die Eingabefelder der Einstellungen; ein Zugang, eine Hilfe.</summary>
  TAtlasQueryAssistSource = class(TInterfacedObject, IAtlasQueryAssistSource)
  private
    FAssist: TAtlasIdeQueryAssist;
    /// <summary>Hält FAssist.</summary>
    FAssistRef: IAtlasQueryAssist;
  public
    /// <summary>AHooks: Anbieter und Transport über den Zugang des Moduls.</summary>
    constructor Create(const AHooks: TAtlasQueryAssistHooks);
    /// <inheritdoc/>
    function Offered: IAtlasQueryAssist;
    /// <inheritdoc/>
    procedure Stop;
  end;

implementation

{ TAtlasQueryAssistSource }

constructor TAtlasQueryAssistSource.Create(const AHooks: TAtlasQueryAssistHooks);
begin
  inherited Create;
  FAssist := TAtlasIdeQueryAssist.Create(AHooks);
  FAssistRef := FAssist;
end;

function TAtlasQueryAssistSource.Offered: IAtlasQueryAssist;
begin
  Result := TAtlasIdeQueryAssist.Offered(FAssistRef);
end;

procedure TAtlasQueryAssistSource.Stop;
begin
  FAssist.Stop;
end;

end.
