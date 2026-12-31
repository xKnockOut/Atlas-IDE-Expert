/// <summary>Eigene Marke im lokalen Verlauf (#4005): nach dem Namen fragen und setzen.</summary>
/// <remarks>Der eine Weg für „Marke setzen …“ im Fenster „Atlas-Lokaler Verlauf“, in der Befehlspalette und im
/// Atlas-Menü; sie unterscheiden sich nur darin, wo das Ergebnis steht. Ohne VCL und ohne IDE. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.VersionControl.LocalHistory.OwnMark;

interface

uses
  System.SysUtils,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract;

type
  /// <summary>Befehl „Marke setzen …“.</summary>
  TAtlasLocalHistoryOwnMark = class
  public
    /// <summary>Fragt mit AAskName nach dem Namen ('' = abgebrochen) und setzt die Marke in AAccess. ADone bekommt im
    /// Hauptthread den Namen und das Ergebnis. False und kein ADone ohne Namen und ohne Verlauf, auch wenn er während
    /// der Frage endet.</summary>
    class function Ask(const AAccess: IAtlasLocalHistoryAccess; const AAskName: TFunc<string>;
      const ADone: TProc<string, TAtlasLocalHistoryOutcome>): Boolean; static;
  end;

implementation

{ TAtlasLocalHistoryOwnMark }

class function TAtlasLocalHistoryOwnMark.Ask(const AAccess: IAtlasLocalHistoryAccess;
  const AAskName: TFunc<string>; const ADone: TProc<string, TAtlasLocalHistoryOutcome>): Boolean;
var
  mAccess: IAtlasLocalHistoryAccess;
  mMark: TAtlasLocalHistoryMark;
  mDone: TProc<string, TAtlasLocalHistoryOutcome>;
begin
  Result := False;
  if AAccess.Availability <> TAtlasLocalHistoryAvailability.Ready then
  begin
    Exit;
  end;
  // Eigene Referenz: Während der Frage kann das Modul anhalten und seine loslassen.
  mAccess := AAccess;
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.Own;
  mMark.Text := Trim(AAskName());
  if mMark.Text = '' then
  begin
    Exit;
  end;
  mDone := ADone;
  Result := mAccess.SetMark(mMark,
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    begin
      mDone(mMark.Text, AOutcome);
    end);
end;

end.
