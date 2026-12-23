/// <summary>Kachel „Meine Issues“ der Startseite aus anderen Teilen des Moduls Tracker zeigen und filtern.</summary>
/// <remarks>
/// Rolle Shell: Der Klick auf den Hinweis an der unit-Zeile (#2440) und auf ein Tag im Fenster „Atlas-Issue“ (#3803)
/// zeigt die Kachel. Beide fragen vorher, ob es sie gerade gibt. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueTile;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Kachel „Meine Issues“ auf der Startseite.</summary>
  TAtlasTrackerShellIssueTile = class
  public
    /// <summary>Läuft „Meine Issues“, und zeigt die Willkommensseite die Kachel?</summary>
    class function Shown: Boolean; static;
    /// <summary>Startseite mit der Kachel nach vorn holen.</summary>
    class procedure Open; static;
    /// <summary>Die Kachel auf Issues mit dem Tag ATag des Trackers ATarget eingrenzen und zeigen; False, wenn sie ihn
    /// nicht zeigen kann.</summary>
    class function FilterTag(ATarget: TAtlasTrackerTarget; ATag: TAtlasIssueTag): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Shell.IssuesLink;

const
  /// <summary>Befehl der Willkommensseite: Atlas-Startseite zeigen.</summary>
  cWelcomeStart = 'Atlas.WelcomeStart';

{ TAtlasTrackerShellIssueTile }

class function TAtlasTrackerShellIssueTile.Shown: Boolean;
var
  mBoard: IAtlasWelcomeBoard;
begin
  Result := (TAtlasTrackerShellLink.Session <> nil) and TAtlasSettings.Current.WelcomePage and
    TAtlasIdeIssuesTargets.Active and
    TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasWelcomeBoard, mBoard);
end;

class procedure TAtlasTrackerShellIssueTile.Open;
begin
  TAtlasIdeHost.ExecuteCommand(cWelcomeStart);
end;

class function TAtlasTrackerShellIssueTile.FilterTag(ATarget: TAtlasTrackerTarget; ATag: TAtlasIssueTag): Boolean;
begin
  Result := Shown and TAtlasTrackerShellLink.Session.Tools.FilterTag(ATarget, ATag);
  if Result then
  begin
    Open;
  end;
end;

end.
