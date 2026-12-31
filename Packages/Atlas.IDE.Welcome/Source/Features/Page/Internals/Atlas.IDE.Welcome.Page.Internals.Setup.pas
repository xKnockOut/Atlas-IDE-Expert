/// <summary>Karte „Projekt einrichten“: Funde, Makros und Stand der Schritte für die Anzeige.</summary>
/// <remarks>
/// Aufbereitung der Karte „Projekt einrichten“ (#758), ohne VCL und Open Tools API. Prüfen, Zusammenfassen und
/// Speichern übernimmt der Host (Atlas.IDE.Welcome.Core.ProjectSetup).</remarks>
unit Atlas.IDE.Welcome.Page.Internals.Setup;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Setup,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views;

type
  /// <summary>Logik zu TAtlasSetupCard (der Record steht im Vertrag).</summary>
  TAtlasSetupCardHelper = record helper for TAtlasSetupCard
    /// <summary>Ist der Schritt AStep nach den Fakten der Karte erledigt?</summary>
    function StepDone(AStep: TAtlasSetupStep): Boolean;
  end;

  /// <summary>Texte und Zeilen der Karte.</summary>
  TAtlasSetupCards = class
  public const
    /// <summary>Höchstens so viele Makros nennt MacroList, dann „…“.</summary>
    cMaxMacros = 3;
    /// <summary>Höchstens so viele Funde stehen in der Karte; der Rest als „… und n weitere“.</summary>
    cMaxLines = cAtlasSetupMaxLines;
  public
    /// <summary>Ganze Sekunden seit AStarted (Millisekunden-Zähler); 0 bei Zählerüberlauf.</summary>
    class function Elapsed(AStarted, ANow: UInt64): Integer; static;
    /// <summary>Funde der letzten Prüfung: fehlende Units, dann Defines ohne Quelle, höchstens AMax; AMore =
    /// übrige Funde (auch über die gespeicherten hinaus). Unsichere Funde mit den übersprungenen Makros.
    /// </summary>
    class function Lines(const ASetup: TAtlasProjectSetup; AMax: Integer; out AMore: Integer):
      TArray<TAtlasSetupLine>; static;
    /// <summary>„$(A), $(B), $(C), …“ für die Karte.</summary>
    class function MacroList(const AMacros: TArray<string>): string; static;
    /// <summary>Lauf nach dem Ende eines Schritts.</summary>
    class function Finished(ASucceeded: Boolean): TAtlasSetupRun; static;
  end;

implementation

{ TAtlasSetupCardHelper }

function TAtlasSetupCardHelper.StepDone(AStep: TAtlasSetupStep): Boolean;
begin
  Result := TAtlasProjectSetups.StepDone(AStep, Facts);
end;

{ TAtlasSetupCards }

class function TAtlasSetupCards.Elapsed(AStarted, ANow: UInt64): Integer;
begin
  Result := 0;
  if (AStarted = 0) or (ANow < AStarted) then
  begin
    Exit;
  end;
  Result := Integer((ANow - AStarted) div 1000);
end;

class function TAtlasSetupCards.Lines(const ASetup: TAtlasProjectSetup; AMax: Integer;
  out AMore: Integer): TArray<TAtlasSetupLine>;

  procedure Add(AKind: TAtlasSetupFindingKind; const AFinding: TAtlasSetupFinding; var AList: TArray<TAtlasSetupLine>);
  var
    mLine: TAtlasSetupLine;
  begin
    mLine.Kind := AKind;
    mLine.Name := AFinding.Name;
    mLine.Project := AFinding.Project;
    mLine.Uncertain := AFinding.Uncertain;
    mLine.Macros := '';
    if mLine.Uncertain then
    begin
      mLine.Macros := TAtlasSetupCards.MacroList(ASetup.SkippedMacros);
    end;
    mLine.FileName := AFinding.FileName;
    mLine.Line := AFinding.Line;
    mLine.Count := AFinding.Count;
    mLine.Note := AFinding.Note;
    AList := AList + [mLine];
  end;

var
  mFinding: TAtlasSetupFinding;
  mList: TArray<TAtlasSetupLine>;
begin
  mList := nil;
  AMore := 0;
  // Bei einer Gruppe stehen Funde schon da, bevor alle Projekte geprüft sind.
  if not ASetup.Checked and (Length(ASetup.MissingUnits) + Length(ASetup.UndefinedDefines) = 0) then
  begin
    Exit(nil);
  end;
  for mFinding in ASetup.MissingUnits do
  begin
    if Length(mList) < AMax then
    begin
      Add(TAtlasSetupFindingKind.MissingUnit, mFinding, mList);
    end;
  end;
  for mFinding in ASetup.UndefinedDefines do
  begin
    if Length(mList) < AMax then
    begin
      Add(TAtlasSetupFindingKind.UndefinedDefine, mFinding, mList);
    end;
  end;
  // Hinweise zu requires-Packages (#759) zuletzt; sie sind keine Fehler.
  for mFinding in ASetup.Hints do
  begin
    if Length(mList) < AMax then
    begin
      Add(TAtlasSetupFindingKind.Hint, mFinding, mList);
    end;
  end;
  AMore := ASetup.MissingUnitCount + ASetup.UndefinedDefineCount + Length(ASetup.Hints) - Length(mList);
  if AMore < 0 then
  begin
    AMore := 0;
  end;
  Result := mList;
end;

class function TAtlasSetupCards.MacroList(const AMacros: TArray<string>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AMacros) do
  begin
    if mIndex >= cMaxMacros then
    begin
      Result := Result + ', …';
      Break;
    end;
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + '$(' + AMacros[mIndex] + ')';
  end;
end;

class function TAtlasSetupCards.Finished(ASucceeded: Boolean): TAtlasSetupRun;
begin
  Result := TAtlasSetupRun.Failed;
  if ASucceeded then
  begin
    Result := TAtlasSetupRun.Done;
  end;
end;

end.
