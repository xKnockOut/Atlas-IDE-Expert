/// <summary>Wirkung ausgeblendeter Elemente der Leiste im Fenster „Atlas-Prüfung“, ohne VCL und OTA.</summary>
/// <remarks>
/// Wirkung ausgeblendeter Elemente der Leiste im Fenster „Atlas-Prüfung“ (#3541), ohne VCL und OTA. Die Kennungen
/// und die Liste (problems.window.hiddenControls) stehen in Atlas.Plugin.Settings.ProblemsBar.
/// - KindId: Kennung des Umschalters einer Art (error, warning, info).
/// - Effective: Ein ausgeblendeter Filter wirkt neutral, damit nichts unsichtbar weggefiltert ist: Art wieder an,
///   alle Kategorien, Textfilter leer, Quelle „Atlas und IDE“, „Nur neu“ aus. Bereich und
///   Gruppierung bleiben, wie sie gespeichert sind; sie zeigen auch ausgeblendet alles, nur anders geordnet bzw.
///   begrenzt.
/// - NewCodeOn: dasselbe für die Abfrage der geänderten Zeilen, damit Fenster und Statusleisten übereinstimmen.
/// </remarks>
unit Atlas.Plugin.Problems.HiddenControls;

interface

uses
  Atlas.Plugin.Problems.Findings;

type
  TAtlasProblemsHiddenControls = class
  public
    /// <summary>Kennung des Umschalters der Art AKind (error, warning, info).</summary>
    class function KindId(AKind: TAtlasFindingKind): string; static;
    /// <summary>AFilter ohne die Einschränkungen ausgeblendeter Elemente.</summary>
    class function Effective(const AFilter: TAtlasFindingFilter;
      const AHidden: TArray<string>): TAtlasFindingFilter; static;
    /// <summary>Gilt „Nur neu“? ASwitched: der Schalter ist an; AHidden: problems.window.hiddenControls.</summary>
    class function NewCodeOn(ASwitched: Boolean; const AHidden: string): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Settings.ProblemsBar;

{ TAtlasProblemsHiddenControls }

class function TAtlasProblemsHiddenControls.KindId(AKind: TAtlasFindingKind): string;
begin
  case AKind of
    TAtlasFindingKind.Error:
      Result := TAtlasProblemsBar.cError;
    TAtlasFindingKind.Warning:
      Result := TAtlasProblemsBar.cWarning;
  else
    Result := TAtlasProblemsBar.cInfo;
  end;
end;

class function TAtlasProblemsHiddenControls.Effective(const AFilter: TAtlasFindingFilter;
  const AHidden: TArray<string>): TAtlasFindingFilter;
var
  mKind: TAtlasFindingKind;
begin
  Result := AFilter;
  for mKind := Low(TAtlasFindingKind) to High(TAtlasFindingKind) do
  begin
    if TAtlasProblemsBar.IsHidden(AHidden, KindId(mKind)) then
    begin
      Include(Result.Kinds, mKind);
    end;
  end;
  if TAtlasProblemsBar.IsHidden(AHidden, TAtlasProblemsBar.cCategory) then
  begin
    Result.OneCategory := False;
  end;
  if TAtlasProblemsBar.IsHidden(AHidden, TAtlasProblemsBar.cFilter) then
  begin
    Result.Text := '';
  end;
  if TAtlasProblemsBar.IsHidden(AHidden, TAtlasProblemsBar.cSource) then
  begin
    Result.Origin := TAtlasFindingOrigin.All;
  end;
  if TAtlasProblemsBar.IsHidden(AHidden, TAtlasProblemsBar.cNewCode) then
  begin
    Result.NewCode := nil;
  end;
end;

class function TAtlasProblemsHiddenControls.NewCodeOn(ASwitched: Boolean; const AHidden: string): Boolean;
begin
  Result := ASwitched and not TAtlasProblemsBar.IsHidden(TAtlasProblemsBar.Parse(AHidden),
    TAtlasProblemsBar.cNewCode);
end;

end.
