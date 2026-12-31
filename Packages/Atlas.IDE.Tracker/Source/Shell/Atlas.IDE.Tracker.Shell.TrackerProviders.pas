/// <summary>Anbieter des Issue-Trackers (YouTrack, GitHub), je Aufruf neu.</summary>
/// <remarks>
/// Rolle Shell, weil nur sie die Anbieter (Rolle Providers) kennen darf; nur die Komposition
/// (Atlas.IDE.Tracker.Shell.Composition) nutzt diese Unit. Weitere Anbieter kommen ohne Änderung an Kachel und
/// Optionsseite dazu.</remarks>
unit Atlas.IDE.Tracker.Shell.TrackerProviders;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Access;

type
  /// <summary>Legt die Anbieter des Issue-Trackers an.</summary>
  TAtlasTrackerProviders = record
  public
    /// <summary>Fabrik der Anbieter. Alle Anbieter einer Fabrik teilen sich die Vorgaben der Sichtbarkeit (#2436);
    /// jeder Aufruf der Fabrik übernimmt geänderte Einstellungen und gehört deshalb in den Hauptthread.</summary>
    class function Factory: TAtlasTrackerProvidersFactory; static;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.CommentGroups,
  Atlas.IDE.Tracker.Issues.Providers.CommentDefaults,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

{ TAtlasTrackerProviders }

class function TAtlasTrackerProviders.Factory: TAtlasTrackerProvidersFactory;
var
  mDefaults: IAtlasCommentDefaults;
begin
  mDefaults := TAtlasCommentDefaults.Create;
  Result :=
    function: TArray<IAtlasTrackerProvider>
    begin
      mDefaults.Refresh;
      SetLength(Result, 2);
      Result[0] := TAtlasYouTrackTracker.Create(mDefaults);
      Result[1] := TAtlasGitHubTracker.Create;
    end;
end;

end.
