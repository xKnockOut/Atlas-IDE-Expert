/// <summary>Stern eines Issues in YouTrack setzen und entfernen (#2435).</summary>
/// <remarks>Befehl „star“ bzw. „unstar“ über /api/commands; die Befehle heißen in jeder Sprache des Servers gleich.
/// Den Stand liefert „watchers(hasStar)“ mit der Liste und den Einzelheiten der Issues (YouTrackParse).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.YouTrackStars;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars;

type
  /// <summary>Umschalten als Teil des Anbieters, der auch die Referenzen zählt.</summary>
  TAtlasYouTrackStarsPart = class(TAggregatedObject, IAtlasTrackerStars)
  public
    /// <inheritdoc/>
    function SetStar(const ACall: TAtlasTrackerCall; const AKey: string; AStarred: Boolean): TAtlasTrackerWriteResult;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.YouTrackApi;

{ TAtlasYouTrackStarsPart }

function TAtlasYouTrackStarsPart.SetStar(const ACall: TAtlasTrackerCall; const AKey: string;
  AStarred: Boolean): TAtlasTrackerWriteResult;
var
  mCommand: string;
begin
  mCommand := 'unstar';
  if AStarred then
  begin
    mCommand := 'star';
  end;
  Result := TAtlasYouTrackApi.RunCommand(ACall, AKey, mCommand);
end;

end.
