/// <summary>Wechsel erkennen: Branch-Wechsel und neue Revision einer Arbeitskopie, mit billiger Marke vor der
/// Abfrage.</summary>
/// <remarks>
/// Wechsel erkennen (#571): Branch-Wechsel (git checkout/switch, svn switch)
/// und neue Revision (Commit, Pull, svn update). TAtlasVcsWatch merkt sich den
/// letzten Stand einer Arbeitskopie; Check fragt git bzw. svn nur, wenn sich
/// die billige Marke aus den Verwaltungsdateien (ChangeMarker) geändert hat.
/// Check startet dann einen Prozess und gehört in einen Hintergrund-Thread;
/// eine Instanz ist nicht für mehrere Threads gleichzeitig gedacht.</remarks>
unit Atlas.VersionControl.Repository.Switches;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasVcsSwitches = class
  public
    /// <summary>Wechsel von AOld nach ANew. Ohne bekannten alten Stand (leer) None.</summary>
    class function Compare(const AOld, ANew: TAtlasVcsHead): TAtlasVcsSwitch; static;
  end;

  TAtlasVcsWatch = class
  private
    FVcs: IAtlasVersionControl;
    FMarker: string;
    FHead: TAtlasVcsHead;
    FKnown: Boolean;
    FUpToDate: Boolean;
  public
    /// <summary>Beobachtet die Arbeitskopie hinter AVcs; der Stand ist bis zum ersten Check unbekannt.</summary>
    constructor Create(const AVcs: IAtlasVersionControl);
    /// <summary>Erster Aufruf merkt den Stand und liefert None. Danach: None ohne Wechsel oder wenn git bzw.
    /// svn nicht antwortet (der alte Stand bleibt), sonst die Art des Wechsels.</summary>
    function Check: TAtlasVcsSwitch;
    /// <summary>Zuletzt bekannter Stand; leer vor dem ersten erfolgreichen Check.</summary>
    property Head: TAtlasVcsHead read FHead;
    /// <summary>Ein Stand ist bekannt: Check hat schon einmal erfolgreich gefragt.</summary>
    property Known: Boolean read FKnown;
    /// <summary>Der letzte Check hat Head bestätigt oder erneuert; False, wenn git bzw. svn nicht geantwortet
    /// hat.</summary>
    property UpToDate: Boolean read FUpToDate;
    /// <summary>Die beobachtete Versionsverwaltung.</summary>
    property Vcs: IAtlasVersionControl read FVcs;
  end;

implementation

{ TAtlasVcsSwitches }

class function TAtlasVcsSwitches.Compare(const AOld, ANew: TAtlasVcsHead): TAtlasVcsSwitch;
begin
  if (AOld.Branch = '') and (AOld.Revision = '') and not AOld.Detached then
  begin
    Exit(TAtlasVcsSwitch.None);
  end;
  // Path: Unter SVN heißen branches/features/x und branches/features/y beide "branches/features".
  if (AOld.Branch <> ANew.Branch) or (AOld.Path <> ANew.Path) or (AOld.Detached <> ANew.Detached) then
  begin
    Result := TAtlasVcsSwitch.Branch;
  end
  else if AOld.Revision <> ANew.Revision then
  begin
    Result := TAtlasVcsSwitch.Revision;
  end
  else
  begin
    Result := TAtlasVcsSwitch.None;
  end;
end;

{ TAtlasVcsWatch }

constructor TAtlasVcsWatch.Create(const AVcs: IAtlasVersionControl);
begin
  inherited Create;
  FVcs := AVcs;
  FHead := TAtlasVcsHead.Empty;
end;

function TAtlasVcsWatch.Check: TAtlasVcsSwitch;
var
  mMarker: string;
  mCurrent: TAtlasVcsHead;
begin
  Result := TAtlasVcsSwitch.None;
  mMarker := FVcs.ChangeMarker;
  FUpToDate := FKnown and (mMarker <> '') and (mMarker = FMarker);
  if FUpToDate or (FVcs.Head(mCurrent) <> TAtlasVcsOutcome.Ok) then
  begin
    Exit;
  end;
  if FKnown then
  begin
    Result := TAtlasVcsSwitches.Compare(FHead, mCurrent);
  end;
  FHead := mCurrent;
  FMarker := mMarker;
  FKnown := True;
  FUpToDate := True;
end;

end.
