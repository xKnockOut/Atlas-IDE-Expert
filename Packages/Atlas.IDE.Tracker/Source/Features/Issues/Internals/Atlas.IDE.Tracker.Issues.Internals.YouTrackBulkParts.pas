/// <summary>Befehle auf mehrere Issues am Anbieter YouTrack (#3804).</summary>
/// <remarks>
/// Vorfahr von TAtlasYouTrackParts und damit von TAtlasYouTrackTracker, wie
/// Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryParts: Supports findet die
/// Schnittstelle am Anbieter, ohne dass dessen Klasse weiterwächst. Die Arbeit
/// macht TAtlasYouTrackCommands.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackBulkParts;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkCommands,
  Atlas.IDE.Tracker.Issues.Internals.YouTrackQueryParts;

type
  /// <summary>Abfragen und Befehle bei YouTrack; zustandslos.</summary>
  TAtlasYouTrackBulkParts = class(TAtlasYouTrackQueryParts, IAtlasTrackerBulkCommands)
  public
    { IAtlasTrackerBulkCommands }
    /// <inheritdoc/>
    function CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>; const ACommand: string;
      ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function RunCommand(const ACall: TAtlasTrackerCall; const AKey, ACommand: string): TAtlasBulkItem;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.YouTrackCommands;

{ TAtlasYouTrackBulkParts }

function TAtlasYouTrackBulkParts.CheckCommand(const ACall: TAtlasTrackerCall; const AKeys: TArray<string>;
  const ACommand: string; ACaret: Integer; out ACheck: TAtlasCommandCheck; out AError: TAtlasCiFetchError): Boolean;
begin
  Result := TAtlasYouTrackCommands.Check(ACall, AKeys, ACommand, ACaret, ACheck, AError);
end;

function TAtlasYouTrackBulkParts.RunCommand(const ACall: TAtlasTrackerCall; const AKey,
  ACommand: string): TAtlasBulkItem;
begin
  Result := TAtlasYouTrackCommands.Run(ACall, AKey, ACommand);
end;

end.
