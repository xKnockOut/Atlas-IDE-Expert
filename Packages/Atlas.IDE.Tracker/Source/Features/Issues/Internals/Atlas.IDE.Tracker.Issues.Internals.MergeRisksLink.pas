/// <summary>Meldung an die Versionsverwaltung nach „Beenden“, damit sie Merge-Risiken prüft.</summary>
/// <remarks>
/// Merge-Risiken nach „Beenden“ (#3637) über den Vertrag Atlas.IDE.Base.Foundation.MergeRisks. Ohne das Modul
/// Versionsverwaltung wirkungslos. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MergeRisksLink;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Verbindung zur Prüfung der Merge-Risiken.</summary>
  TAtlasTrackerMergeRisksLink = class
  public
    /// <summary>Das Issue in AProject ist beendet: die Versionsverwaltung prüfen lassen.</summary>
    class procedure IssueEnded(const AViews: IAtlasTrackerViews; const AProject: string); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MergeRisks;

{ TAtlasTrackerMergeRisksLink }

class procedure TAtlasTrackerMergeRisksLink.IssueEnded(const AViews: IAtlasTrackerViews; const AProject: string);
var
  mItem: IInterface;
  mMergeRisks: IAtlasMergeRisks;
begin
  for mItem in AViews.Registered(IAtlasMergeRisks) do
  begin
    if Supports(mItem, IAtlasMergeRisks, mMergeRisks) then
    begin
      mMergeRisks.IssueEnded(AProject);
    end;
  end;
end;

end.
