/// <summary>Entscheidungen der Arbeitssitzung je Branch ohne VCL und Open Tools API: Sitzung beim Branch-Wechsel
/// speichern und wiederherstellen.</summary>
/// <remarks>
/// Entscheidungen der Arbeitssitzung je Branch (#513), ohne VCL und Open Tools API: Einstellung
/// vcs.sessionPerBranch lesen, beim Branch-Wechsel (#571) die Sitzung des alten Branchs speichern und die des neuen
/// erfragen oder wiederherstellen, im neuen Branch fehlende Dateien überspringen.
/// - Ohne Repository oder mit off ist die Funktion aus: nichts wird gespeichert oder wiederhergestellt.
/// - Losgelöster HEAD (Branch leer): nichts speichern, nichts wiederherstellen.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Plan;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Sessions.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Wert von vcs.sessionPerBranch.</summary>
  TAtlasBranchSessionMode = (
    /// <summary>Aus: Atlas verhält sich wie ohne die Funktion.</summary>
    Off,
    /// <summary>Beim Wechsel fragen, ob die Sitzung wiederhergestellt wird (Vorgabe).</summary>
    Ask,
    /// <summary>Beim Wechsel ohne Rückfrage wiederherstellen.</summary>
    Auto);

  /// <summary>Was nach einem Branch-Wechsel mit der Sitzung des neuen Branchs geschieht.</summary>
  TAtlasBranchSessionAction = (
    None,
    /// <summary>Nachfragen, dann wiederherstellen.</summary>
    Ask,
    /// <summary>Ohne Rückfrage wiederherstellen.</summary>
    Restore);

{$SCOPEDENUMS OFF}

  /// <summary>Gibt es AFileName (im neuen Branch)?</summary>
  TAtlasBranchSessionFileExists = reference to function(const AFileName: string): Boolean;

  TAtlasBranchSessionPlan = class
  public
    /// <summary>off, ask, auto (ohne Groß-/Kleinschreibung, Leerraum außen egal); sonst Ask.</summary>
    class function ModeOf(const AText: string): TAtlasBranchSessionMode; static;
    /// <summary>Sitzung des Branchs AOldBranch vor dem Wechsel speichern?</summary>
    class function ShouldSave(AMode: TAtlasBranchSessionMode; AHasRepository: Boolean;
      const AOldBranch: string): Boolean; static;
    /// <summary>Was mit der Sitzung von ANewBranch geschieht; AHaveSession: für ANewBranch liegt eine Sitzung vor.
    /// </summary>
    class function OnSwitch(AMode: TAtlasBranchSessionMode; AHasRepository: Boolean; const AOldBranch,
      ANewBranch: string; AHaveSession: Boolean): TAtlasBranchSessionAction; static;
    /// <summary>ASession ohne die Dateien, die es nicht gibt. Aktive Datei: die gespeicherte, wenn es sie gibt,
    /// sonst die erste verbliebene, sonst ''.</summary>
    class function Restorable(const ASession: TAtlasBranchSession;
      const AExists: TAtlasBranchSessionFileExists): TAtlasBranchSession; static;
    /// <summary>Dateien aus AOpen, die das Wiederherstellen von ASession schließt: nicht in der Sitzung, und nichts
    /// spricht dagegen (TAtlasBranchOpenFile.State). Sonst sammelten sich die Reiter aller Branches.</summary>
    class function Obsolete(const AOpen: TArray<TAtlasBranchOpenFile>;
      const ASession: TAtlasBranchSession): TArray<string>; static;
  end;

implementation

uses
  Atlas.Text.PathKeys;

/// <summary>Steht AFileName in den Dateien AFiles?</summary>
function Contains(const AFiles: TAtlasBranchSessionFiles; const AFileName: string): Boolean;
var
  mFile: TAtlasBranchSessionFile;
begin
  Result := False;
  for mFile in AFiles do
  begin
    if TPathKeys.Same(mFile.FileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasBranchSessionPlan }

class function TAtlasBranchSessionPlan.ModeOf(const AText: string): TAtlasBranchSessionMode;
begin
  if SameText(Trim(AText), 'off') then
  begin
    Result := TAtlasBranchSessionMode.Off;
  end
  else if SameText(Trim(AText), 'auto') then
  begin
    Result := TAtlasBranchSessionMode.Auto;
  end
  else
  begin
    Result := TAtlasBranchSessionMode.Ask;
  end;
end;

class function TAtlasBranchSessionPlan.ShouldSave(AMode: TAtlasBranchSessionMode; AHasRepository: Boolean;
  const AOldBranch: string): Boolean;
begin
  Result := (AMode <> TAtlasBranchSessionMode.Off) and AHasRepository and (Trim(AOldBranch) <> '');
end;

class function TAtlasBranchSessionPlan.OnSwitch(AMode: TAtlasBranchSessionMode; AHasRepository: Boolean;
  const AOldBranch, ANewBranch: string; AHaveSession: Boolean): TAtlasBranchSessionAction;
begin
  Result := TAtlasBranchSessionAction.None;
  if (AMode = TAtlasBranchSessionMode.Off) or not AHasRepository or not AHaveSession or (Trim(ANewBranch) = '') or
    SameText(Trim(AOldBranch), Trim(ANewBranch)) then
  begin
    Exit;
  end;
  if AMode = TAtlasBranchSessionMode.Auto then
  begin
    Result := TAtlasBranchSessionAction.Restore;
  end
  else
  begin
    Result := TAtlasBranchSessionAction.Ask;
  end;
end;

class function TAtlasBranchSessionPlan.Restorable(const ASession: TAtlasBranchSession;
  const AExists: TAtlasBranchSessionFileExists): TAtlasBranchSession;
var
  mFile: TAtlasBranchSessionFile;
  mActiveFound: Boolean;
begin
  Result := ASession;
  Result.Files := nil;
  mActiveFound := False;
  for mFile in ASession.Files do
  begin
    if AExists(mFile.FileName) then
    begin
      Result.Files := Result.Files + [mFile];
      mActiveFound := mActiveFound or TPathKeys.Same(mFile.FileName, ASession.ActiveFile);
    end;
  end;
  if not mActiveFound then
  begin
    Result.ActiveFile := '';
    if Result.Files <> nil then
    begin
      Result.ActiveFile := Result.Files[0].FileName;
    end;
  end;
end;

class function TAtlasBranchSessionPlan.Obsolete(const AOpen: TArray<TAtlasBranchOpenFile>;
  const ASession: TAtlasBranchSession): TArray<string>;
var
  mFile: TAtlasBranchOpenFile;
begin
  Result := nil;
  for mFile in AOpen do
  begin
    if (mFile.State = []) and not Contains(ASession.Files, mFile.FileName) then
    begin
      Result := Result + [mFile.FileName];
    end;
  end;
end;

end.
