/// <summary>Hinweis auf langsame Builds: verbindet das Urteil des Meldungsverlaufs mit den Quelltextänderungen zu einer
/// Meldung.</summary>
/// <remarks>
/// Hinweis auf langsame Builds (#570): Der Meldungsverlauf (#518) beurteilt jeden Build
/// (Atlas.IDE.Build.Framework.BuildReport.Assessment) und meldet einen langsamen (Slow); der Server liefert beim Merken
/// des Stands (#555) die Quelltextänderungen seit dem vorigen (Delta). Beides kommt in unbestimmter Reihenfolge; der
/// Hinweis erscheint, sobald beides da ist und zum selben Build gehört (gleiches Projekt, Zeiten höchstens cPairSeconds
/// auseinander), sofort, wenn keine Schnappschüsse gemerkt werden. Der Text nennt Dauer, Median und was sich seit dem
/// letzten normalen Build geändert hat: geänderte, neue und entfernte Units oder einen Neubau durch Atlas. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.SlowBuild.Providers.Notes;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Framework.BuildReport.Assessment,
  Atlas.IDE.Build.SlowBuild.Contract;

type
  /// <summary>Hinweis auf langsame Builds: hält Urteil und Änderungen, bis beides zusammenpasst.</summary>
  TAtlasSlowBuildNotes = class(TInterfacedObject, IAtlasSlowBuildNotes)
  public const
    /// <summary>So weit dürfen der Build und das Merken seines Stands auseinanderliegen.</summary>
    cPairSeconds = 10;
    cShownUnits = 4;
  private
    FServices: TAtlasSlowBuildServices;
    FHasBuild: Boolean;
    FBuild: TAtlasBuildRecord;
    FVerdict: TAtlasSlowBuildVerdict;
    FHasDelta: Boolean;
    FDelta: TAtlasSlowBuildDelta;
    /// <summary>Gehören Urteil und Delta zum selben Build (gleiches Projekt, Zeiten nah genug beieinander)?</summary>
    function Paired: Boolean;
    /// <summary>Text „seit dem letzten normalen Build“: mit AWithCauses die Änderungen AChanges, sonst nur ein Neubau
    /// durch Atlas.</summary>
    function SinceText(const AChanges: TArray<TAtlasSlowBuildChange>; AKnown: Boolean; AWithCauses: Boolean): string;
    /// <summary>Meldet den langsamen Build mit Dauer, Median und Änderungen und vergisst Urteil und Delta.</summary>
    procedure Emit(const AChanges: TArray<TAtlasSlowBuildChange>; AKnown: Boolean; AWithCauses: Boolean);
    /// <summary>Meldet, sobald Urteil und Delta zusammenpassen, oder sofort, wenn keine Änderungen gemerkt
    /// werden.</summary>
    procedure TryEmit;
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasSlowBuildServices);
    /// <inheritdoc/>
    procedure Slow(const ABuild: TAtlasBuildRecord; const AVerdict: TAtlasSlowBuildVerdict);
    /// <inheritdoc/>
    procedure Delta(const ADelta: TAtlasSlowBuildDelta);
    /// <summary>Was sich geändert hat, als Satzteil: „3 Unit(s) geändert (A.pas, B.pas, …), 1 neu“.</summary>
    class function CauseText(const AChanges: TArray<TAtlasSlowBuildChange>; AKnown: Boolean;
      const ARequestedBy: string): string; static;
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.Build.Framework.BuildReport.History,
  Atlas.IDE.Build.SlowBuild.Internals.Texts;

const
  cInternalFix = 'internal-fix';
  cListSeparator = ', ';

function CountOf(const AChanges: TArray<TAtlasSlowBuildChange>; AKind: TAtlasSlowBuildChangeKind): Integer;
var
  mChange: TAtlasSlowBuildChange;
begin
  Result := 0;
  for mChange in AChanges do
  begin
    if mChange.Kind = AKind then
    begin
      Inc(Result);
    end;
  end;
end;

function ChangedNames(const AChanges: TArray<TAtlasSlowBuildChange>; ALimit: Integer): string;
var
  mNames: TArray<string>;
  mChange: TAtlasSlowBuildChange;
  mTotal: Integer;
begin
  mNames := nil;
  mTotal := 0;
  for mChange in AChanges do
  begin
    if mChange.Kind <> TAtlasSlowBuildChangeKind.Changed then
    begin
      Continue;
    end;
    Inc(mTotal);
    if Length(mNames) < ALimit then
    begin
      mNames := mNames + [ExtractFileName(StringReplace(mChange.FileName, '/', '\', [rfReplaceAll]))];
    end;
  end;
  Result := string.Join(cListSeparator, mNames);
  if mTotal > ALimit then
  begin
    Result := Result + cListSeparator + TAtlasSlowBuildTexts.Fmt(TAtlasSlowBuildTextId.More, [mTotal - ALimit]);
  end;
end;

{ TAtlasSlowBuildNotes }

constructor TAtlasSlowBuildNotes.Create(const AServices: TAtlasSlowBuildServices);
begin
  inherited Create;
  FServices := AServices;
end;

class function TAtlasSlowBuildNotes.CauseText(const AChanges: TArray<TAtlasSlowBuildChange>; AKnown: Boolean;
  const ARequestedBy: string): string;
var
  mParts: TArray<string>;
  mChanged, mAdded, mRemoved: Integer;
begin
  mParts := nil;
  if SameText(ARequestedBy, cInternalFix) then
  begin
    mParts := mParts + [TAtlasSlowBuildTexts.Text(TAtlasSlowBuildTextId.RebuildByAtlas)];
  end;
  mChanged := CountOf(AChanges, TAtlasSlowBuildChangeKind.Changed);
  mAdded := CountOf(AChanges, TAtlasSlowBuildChangeKind.Added);
  mRemoved := CountOf(AChanges, TAtlasSlowBuildChangeKind.Removed);
  if not AKnown then
  begin
    mParts := mParts + [TAtlasSlowBuildTexts.Text(TAtlasSlowBuildTextId.SinceUnknown)];
  end
  else if Length(AChanges) = 0 then
  begin
    mParts := mParts + [TAtlasSlowBuildTexts.Text(TAtlasSlowBuildTextId.SinceNoChange)];
  end
  else
  begin
    if mChanged > 0 then
    begin
      mParts := mParts + [TAtlasSlowBuildTexts.Fmt(TAtlasSlowBuildTextId.SinceUnits, [mChanged]) + ' (' +
        ChangedNames(AChanges, cShownUnits) + ')'];
    end;
    if mAdded > 0 then
    begin
      mParts := mParts + [TAtlasSlowBuildTexts.Fmt(TAtlasSlowBuildTextId.Added, [mAdded])];
    end;
    if mRemoved > 0 then
    begin
      mParts := mParts + [TAtlasSlowBuildTexts.Fmt(TAtlasSlowBuildTextId.Removed, [mRemoved])];
    end;
  end;
  Result := string.Join(cListSeparator, mParts);
end;

function TAtlasSlowBuildNotes.Paired: Boolean;
begin
  Result := FHasBuild and FHasDelta and SameText(FBuild.Project, FDelta.Project) and
    (Abs(SecondsBetween(FBuild.Time, FDelta.Time)) <= cPairSeconds);
end;

function TAtlasSlowBuildNotes.SinceText(const AChanges: TArray<TAtlasSlowBuildChange>; AKnown: Boolean;
  AWithCauses: Boolean): string;
var
  mCauses: string;
begin
  mCauses := '';
  if AWithCauses then
  begin
    mCauses := CauseText(AChanges, AKnown, FBuild.RequestedBy);
  end
  else if SameText(FBuild.RequestedBy, cInternalFix) then
  begin
    mCauses := TAtlasSlowBuildTexts.Text(TAtlasSlowBuildTextId.RebuildByAtlas);
  end;
  Result := '';
  if mCauses <> '' then
  begin
    Result := TAtlasSlowBuildTexts.Fmt(TAtlasSlowBuildTextId.SinceCaption, [mCauses]);
  end;
end;

procedure TAtlasSlowBuildNotes.Emit(const AChanges: TArray<TAtlasSlowBuildChange>; AKnown: Boolean;
  AWithCauses: Boolean);
var
  mMark: Char;
begin
  mMark := FServices.Decimal();
  FServices.Message(TAtlasSlowBuildTexts.Fmt(TAtlasSlowBuildTextId.Slow,
    [ChangeFileExt(ExtractFileName(FBuild.Project), ''), TAtlasBuildHistory.DurationText(FBuild.DurationMs, mMark),
    FVerdict.Samples, TAtlasBuildHistory.DurationText(FVerdict.MedianMs, mMark), FVerdict.Percent,
    SinceText(AChanges, AKnown, AWithCauses)]));
  FHasBuild := False;
  FHasDelta := False;
end;

procedure TAtlasSlowBuildNotes.TryEmit;
begin
  if not FHasBuild then
  begin
    Exit;
  end;
  if Paired then
  begin
    Emit(FDelta.Changes, FDelta.Known, True);
  end
  else if not FServices.CausesAvailable() then
  begin
    Emit(nil, False, False);
  end;
end;

procedure TAtlasSlowBuildNotes.Slow(const ABuild: TAtlasBuildRecord; const AVerdict: TAtlasSlowBuildVerdict);
begin
  // Ein älterer, noch wartender Hinweis erscheint ohne Ursachen, bevor der neue ihn ersetzt.
  if FHasBuild then
  begin
    Emit(nil, False, False);
  end;
  FBuild := ABuild;
  FVerdict := AVerdict;
  FHasBuild := True;
  TryEmit;
end;

procedure TAtlasSlowBuildNotes.Delta(const ADelta: TAtlasSlowBuildDelta);
begin
  FDelta := ADelta;
  FHasDelta := True;
  TryEmit;
end;

end.
