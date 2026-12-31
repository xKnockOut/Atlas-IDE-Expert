/// <summary>Empfänger der Meldung des Trackers für bekannte Fehler beim Exception-Halt.</summary>
/// <remarks>
/// Hat der Tracker eine Suche beendet (#2460, IAtlasKnownErrorsView), fragt die Exception-Leiste für den gezeigten
/// Halt erneut (Atlas.IDE.Debugger.Debug.Hosting.KnownErrors). Die Shell verbindet beide und stellt den Empfänger über
/// den Scope des Debuggers bereit. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Adapters.KnownErrorsView;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.KnownErrors;

type
  /// <summary>Empfänger der Meldung des Trackers.</summary>
  TAtlasDebugKnownErrorsViewAdapter = class(TInterfacedObject, IAtlasKnownErrorsView)
  private
    FChanged: TProc;
  public
    /// <summary>AChanged fragt für den gezeigten Halt erneut; ein Fehler darin erreicht den Tracker nicht.</summary>
    constructor Create(const AChanged: TProc);
    /// <inheritdoc/>
    procedure KnownErrorsChanged;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasDebugKnownErrorsViewAdapter }

constructor TAtlasDebugKnownErrorsViewAdapter.Create(const AChanged: TProc);
begin
  inherited Create;
  FChanged := AChanged;
end;

procedure TAtlasDebugKnownErrorsViewAdapter.KnownErrorsChanged;
begin
  TAtlasGuard.Run(TAtlasFeature.Debugger, FChanged);
end;

end.
