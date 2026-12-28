/// <summary>Hinweis auf langsame Builds in der IDE: hält den Ablauf, solange der Meldungsverlauf läuft.</summary>
/// <remarks>
/// Hinweis auf langsame Builds (#570) in der IDE: hält den Ablauf (Atlas.IDE.Build.SlowBuild.Hosting.Service), solange
/// der Meldungsverlauf läuft (Shell.Messages startet und stoppt ihn mit), und nimmt zwei Meldungen entgegen: das Urteil
/// des Verlaufs (Hint) und die Quelltextänderungen aus dem Merken des Stands (Delta, Shell.Snapshots). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.SlowBuild;

interface

uses
  Atlas.Plugin.Build.Contract.Report,
  Atlas.IDE.Build.Snapshots.Contract;

type
  TAtlasBuildShellSlowBuild = class
  public
    /// <summary>Legt den Ablauf an.</summary>
    class procedure Start; static;
    /// <summary>Gibt den Ablauf frei.</summary>
    class procedure Stop; static;
    /// <summary>Ein Build war langsam (vom Meldungsverlauf).</summary>
    class procedure Hint(const ABuild: TAtlasBuildRecord; const AVerdict: TAtlasSlowBuildVerdict); static;
    /// <summary>Der Stand wurde gemerkt; AChanges seit dem vorigen (von Shell.Snapshots).</summary>
    class procedure Stored(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime; AKnown: Boolean;
      const AChanges: TArray<TAtlasSnapshotChange>); static;
    /// <summary>Schwelle in Prozent aus der Einstellung build.slowBuildPercent; 0 = aus.</summary>
    class function Percent: Integer; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Build.Messages.Hosting.Texts,
  Atlas.IDE.Build.Shell.Settings,
  Atlas.IDE.Build.SlowBuild.Contract,
  Atlas.IDE.Build.SlowBuild.Hosting.Service;

var
  GNotes: TAtlasSlowBuildNotes;

function Services: TAtlasSlowBuildServices;
begin
  Result := Default(TAtlasSlowBuildServices);
  Result.Message :=
    procedure(AText: string)
    begin
      TAtlasIdeHost.Message(AText);
    end;
  Result.Decimal := TAtlasMessagesStrings.Decimal;
  Result.CausesAvailable :=
    function: Boolean
    begin
      Result := TAtlasIdeSettings.Current.BuildSnapshots > 0;
    end;
end;

{ TAtlasBuildShellSlowBuild }

class procedure TAtlasBuildShellSlowBuild.Start;
begin
  GNotes := TAtlasSlowBuildNotes.Create(Services);
end;

class procedure TAtlasBuildShellSlowBuild.Stop;
begin
  FreeAndNil(GNotes);
end;

class function TAtlasBuildShellSlowBuild.Percent: Integer;
begin
  Result := TAtlasBuildShellSettings.Current.BuildSlowBuildPercent;
end;

class procedure TAtlasBuildShellSlowBuild.Hint(const ABuild: TAtlasBuildRecord;
  const AVerdict: TAtlasSlowBuildVerdict);
begin
  if GNotes <> nil then
  begin
    GNotes.Slow(ABuild, AVerdict);
  end;
end;

class procedure TAtlasBuildShellSlowBuild.Stored(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime;
  AKnown: Boolean; const AChanges: TArray<TAtlasSnapshotChange>);
var
  mDelta: TAtlasSlowBuildDelta;
  mIndex: Integer;
begin
  if GNotes = nil then
  begin
    Exit;
  end;
  mDelta.Project := ATarget.Project;
  mDelta.Time := ATime;
  mDelta.Known := AKnown;
  SetLength(mDelta.Changes, Length(AChanges));
  for mIndex := 0 to High(AChanges) do
  begin
    mDelta.Changes[mIndex].FileName := AChanges[mIndex].FileName;
    mDelta.Changes[mIndex].Kind := TAtlasSlowBuildChangeKind(Ord(AChanges[mIndex].Kind));
  end;
  GNotes.Delta(mDelta);
end;

end.
