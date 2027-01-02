/// <summary>Testhilfe: gemerkte Fundorte von git und svn über einen Test hinweg festhalten.</summary>
/// <remarks>TAtlasVcsTools merkt sich die Fundorte für den ganzen Prozess. Verwirft ein Test sie (Configure, Preset),
/// legt der nächste Test, der git oder svn sucht, sie neu an, und der Leckmonitor schreibt sie ihm zu (#4700).</remarks>
unit Atlas.Tests.VcsTools;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>Fundorte zu Beginn eines Tests; Keep im Setup, Restore im TearDown.</summary>
  TKeptVcsTools = record
  private
    FFound: array[TAtlasVcsKind] of TAtlasVcsToolLocation;
  public
    /// <summary>Hält die Fundorte fest.</summary>
    procedure Keep;
    /// <summary>Nimmt eigene Pfade zurück, setzt die festgehaltenen Fundorte wieder ein und leert sich.</summary>
    procedure Restore;
  end;

implementation

{ TKeptVcsTools }

procedure TKeptVcsTools.Keep;
var
  mKind: TAtlasVcsKind;
begin
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    FFound[mKind] := TAtlasVcsTools.Where(mKind);
  end;
end;

procedure TKeptVcsTools.Restore;
var
  mKind: TAtlasVcsKind;
begin
  for mKind := Low(TAtlasVcsKind) to High(TAtlasVcsKind) do
  begin
    TAtlasVcsTools.Configure(mKind, '');
    TAtlasVcsTools.Remember(mKind, FFound[mKind]);
    FFound[mKind] := TAtlasVcsToolLocation.Empty;
  end;
end;

end.
