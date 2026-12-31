/// <summary>Meldung an die Versionsverwaltung nach „Beenden“, damit sie Merge-Risiken prüft.</summary>
/// <remarks>
/// Merge-Risiken nach „Beenden“ (#3637) über den Vertrag Atlas.IDE.Base.Foundation.MergeRisks. Ohne das Modul
/// Versionsverwaltung wirkungslos. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MergeRisksLink;

interface

type
  /// <summary>Verbindung zur Prüfung der Merge-Risiken.</summary>
  TAtlasTrackerMergeRisksLink = class
  public
    /// <summary>Das Issue in AProject ist beendet: die Versionsverwaltung prüfen lassen.</summary>
    class procedure IssueEnded(const AProject: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MergeRisks,
  Atlas.IDE.Tracker.Issues.Internals.Views;

{ TAtlasTrackerMergeRisksLink }

class procedure TAtlasTrackerMergeRisksLink.IssueEnded(const AProject: string);
var
  mItem: IInterface;
  mMergeRisks: IAtlasMergeRisks;
begin
  for mItem in TAtlasTrackerViews.Registered(IAtlasMergeRisks) do
  begin
    if Supports(mItem, IAtlasMergeRisks, mMergeRisks) then
    begin
      mMergeRisks.IssueEnded(AProject);
    end;
  end;
end;

end.
