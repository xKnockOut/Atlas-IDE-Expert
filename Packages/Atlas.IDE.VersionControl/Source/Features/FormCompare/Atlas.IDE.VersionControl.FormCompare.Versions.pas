/// <summary>Fassung eines Formulars aus der Versionsverwaltung lesen, mit dem Grund, wenn es sie nicht gibt.</summary>
/// <remarks>
/// Fassung eines Formulars für den Formularvergleich (#2583) aus Git oder SVN: IAtlasVcsComparison löst die Basis auf
/// und liefert den Inhalt. Gibt es ihn nicht, sagt die Fassung, woran es liegt: Stand unbekannt (Branch gelöscht,
/// Revision vertippt), Formular fehlt in diesem Stand oder die Versionsverwaltung konnte nicht lesen. Startet
/// Prozesse, nur im Hintergrund.</remarks>
unit Atlas.IDE.VersionControl.FormCompare.Versions;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>Liest Fassungen eines Formulars aus der Versionsverwaltung.</summary>
  TAtlasFormVersions = class
  public
    /// <summary>AFormFile im Stand ABase; Outcome NoWorkingCopy, wenn AVcs keinen Vergleich bietet.</summary>
    class function Read(const AVcs: IAtlasVersionControl; const AFormFile: string;
      const ABase: TAtlasVcsBase): TAtlasFormVersion; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasFormVersions }

class function TAtlasFormVersions.Read(const AVcs: IAtlasVersionControl; const AFormFile: string;
  const ABase: TAtlasVcsBase): TAtlasFormVersion;
var
  mComparison: IAtlasVcsComparison;
  mStand: TAtlasVcsBaseStand;
  mFound: Boolean;
begin
  Result := Default(TAtlasFormVersion);
  Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  if not Supports(AVcs, IAtlasVcsComparison, mComparison) then
  begin
    Exit;
  end;
  Result.Outcome := mComparison.ResolveBase(ABase, '', mStand);
  if Result.Outcome = TAtlasVcsOutcome.Failed then
  begin
    Result.Gap := TAtlasFormVersionGap.UnknownBase;
  end;
  if Result.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  Result.Outcome := mComparison.ContentAt(AFormFile, mStand, Result.Content, mFound);
  if (Result.Outcome = TAtlasVcsOutcome.Ok) and not mFound then
  begin
    Result.Gap := TAtlasFormVersionGap.FileMissing;
    Result.Outcome := TAtlasVcsOutcome.Failed;
  end;
end;

end.
