/// <summary>Rechnung von „Alle Konfigurationen und Plattformen bauen“: Kombinationen, Auswahl und
/// Ergebniszeilen.</summary>
/// <remarks>
/// Alle Konfigurationen und Plattformen bauen (#553), Rechnung ohne VCL und Open Tools API:
/// - Kombinationen aus Konfiguration und Plattform („Debug|Win32“), die Einstellung build.matrix als Text
/// („Debug|Win32,
///   Release|Win64“; leer = alle Kombinationen des Projekts), Auswahl aus dem, was das Projekt kennt.
/// - Zeilen des Ergebnisses: Zustand, Dauer, Zahl der Fehler, Warnungen und Hinweise und die Meldungen des Laufs.
/// - Meldungen, die nur in einer Kombination vorkommen („nur hier“): Zwei Meldungen gelten als dieselbe, wenn Nummer,
///   Dateiname (ohne Ordner), Zeile und Text gleich sind. Verglichen werden nur Zeilen, die tatsächlich gebaut wurden,
///   und nur, wenn es mindestens zwei sind.
/// </remarks>
unit Atlas.IDE.Build.Framework.MatrixRows.Matrix;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Framework.MatrixRows.Contract;

type
  TAtlasMatrixState = Atlas.IDE.Build.Framework.MatrixRows.Contract.TAtlasMatrixState;
  TAtlasMatrixCombo = Atlas.IDE.Build.Framework.MatrixRows.Contract.TAtlasMatrixCombo;
  TAtlasMatrixRow = Atlas.IDE.Build.Framework.MatrixRows.Contract.TAtlasMatrixRow;

  TAtlasBuildMatrix = class
  private
    class function CountOwners(const ARows: TArray<TAtlasMatrixRow>): TDictionary<string, Integer>; static;
  public
    /// <summary>Kombination als Text „Config|Plattform“.</summary>
    class function Name(const ACombo: TAtlasMatrixCombo): string; static;
    /// <summary>Anzeigename: mit dem Projekt davor, wenn die Kombination zu einem Projekt der Gruppe gehört.</summary>
    class function Caption(const ACombo: TAtlasMatrixCombo): string; static;
    /// <summary>Text der Einstellung (Trenner Komma, Semikolon oder Zeilenumbruch) in Kombinationen; Einträge ohne
    /// „|“ oder mit leerer Hälfte fallen weg, doppelte auch.</summary>
    class function Parse(const AText: string): TArray<TAtlasMatrixCombo>; static;
    /// <summary>Kombinationen als Text der Einstellung.</summary>
    class function Format(const ACombos: TArray<TAtlasMatrixCombo>): string; static;
    /// <summary>Auswahl für den Lauf: leere Einstellung = alle AAvailable; sonst die Einträge der Einstellung, die das
    /// Projekt kennt, in der Reihenfolge von AAvailable (ohne Beachtung der Schreibweise, mit der des Projekts).
    /// </summary>
    class function Select(const ASetting: string; const AAvailable: TArray<TAtlasMatrixCombo>):
      TArray<TAtlasMatrixCombo>; static;
    /// <summary>Zeile vor dem Lauf.</summary>
    class function NewRow(const ACombo: TAtlasMatrixCombo): TAtlasMatrixRow; static;
    /// <summary>Zeile nach einem gebauten Lauf (Zahlen und Zustand aus den Meldungen).</summary>
    class function Built(const ACombo: TAtlasMatrixCombo; ASucceeded: Boolean; ADurationMs: Int64;
      const AMessages: TArray<TAtlasCompilerMessage>): TAtlasMatrixRow; static;
    /// <summary>Setzt OnlyHere und OnlyHereCount aller Zeilen.</summary>
    class procedure MarkOnlyHere(var ARows: TArray<TAtlasMatrixRow>); static;
    /// <summary>Zeilen, die gebaut wurden (Erfolg oder Fehler).</summary>
    class function BuiltCount(const ARows: TArray<TAtlasMatrixRow>): Integer; static;
    /// <summary>Zeilen mit Erfolg.</summary>
    class function SucceededCount(const ARows: TArray<TAtlasMatrixRow>): Integer; static;
  end;

implementation

uses
  Atlas.Text.PathKeys;

const
  cSeparator = '|';
  cProjectSeparator = ': ';

function SameCombo(const ALeft, ARight: TAtlasMatrixCombo): Boolean;
begin
  Result := SameText(ALeft.Config, ARight.Config) and SameText(ALeft.Platform, ARight.Platform);
end;

function IsCounted(const AMessage: TAtlasCompilerMessage): Boolean;
begin
  Result := AMessage.Severity <> TAtlasCompilerSeverity.Info;
end;

/// <summary>Meldungen gelten nur innerhalb ihres Projekts als „nur hier“: der Schlüssel trägt das Projekt.</summary>
function MessageKey(const AProject: string; const AMessage: TAtlasCompilerMessage): string;
begin
  Result := TPathKeys.KeyOf(AProject) + cSeparator + AMessage.Code + cSeparator +
    AnsiLowerCase(ExtractFileName(AMessage.FileName.Replace('/', PathDelim))) + cSeparator +
    IntToStr(AMessage.Line) + cSeparator + AMessage.Text;
end;

{ TAtlasBuildMatrix }

class function TAtlasBuildMatrix.Name(const ACombo: TAtlasMatrixCombo): string;
begin
  Result := ACombo.Config + cSeparator + ACombo.Platform;
end;

class function TAtlasBuildMatrix.Caption(const ACombo: TAtlasMatrixCombo): string;
begin
  Result := Name(ACombo);
  if ACombo.Project <> '' then
  begin
    Result := ChangeFileExt(ExtractFileName(ACombo.Project), '') + cProjectSeparator + Result;
  end;
end;

class function TAtlasBuildMatrix.Parse(const AText: string): TArray<TAtlasMatrixCombo>;
var
  mParts: TArray<string>;
  mPart, mConfig, mPlatform: string;
  mCombo: TAtlasMatrixCombo;
  mKnown: TAtlasMatrixCombo;
  mDuplicate: Boolean;
  mAt: Integer;
begin
  Result := nil;
  mParts := AText.Replace(#13#10, ',').Replace(#10, ',').Replace(';', ',').Split([',']);
  for mPart in mParts do
  begin
    mAt := mPart.IndexOf(cSeparator);
    if mAt < 0 then
    begin
      Continue;
    end;
    mConfig := mPart.Substring(0, mAt).Trim;
    mPlatform := mPart.Substring(mAt + 1).Trim;
    if (mConfig = '') or (mPlatform = '') then
    begin
      Continue;
    end;
    mCombo.Config := mConfig;
    mCombo.Platform := mPlatform;
    mDuplicate := False;
    for mKnown in Result do
    begin
      mDuplicate := mDuplicate or SameCombo(mKnown, mCombo);
    end;
    if not mDuplicate then
    begin
      Result := Result + [mCombo];
    end;
  end;
end;

class function TAtlasBuildMatrix.Format(const ACombos: TArray<TAtlasMatrixCombo>): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mNames, Length(ACombos));
  for mIndex := 0 to High(ACombos) do
  begin
    mNames[mIndex] := Name(ACombos[mIndex]);
  end;
  Result := string.Join(',', mNames);
end;

class function TAtlasBuildMatrix.Select(const ASetting: string; const AAvailable: TArray<TAtlasMatrixCombo>):
  TArray<TAtlasMatrixCombo>;
var
  mWanted: TArray<TAtlasMatrixCombo>;
  mCombo, mItem: TAtlasMatrixCombo;
begin
  Result := nil;
  mWanted := Parse(ASetting);
  if Length(mWanted) = 0 then
  begin
    Result := Copy(AAvailable);
    Exit;
  end;
  for mCombo in AAvailable do
  begin
    for mItem in mWanted do
    begin
      if SameCombo(mCombo, mItem) then
      begin
        Result := Result + [mCombo];
        Break;
      end;
    end;
  end;
end;

class function TAtlasBuildMatrix.NewRow(const ACombo: TAtlasMatrixCombo): TAtlasMatrixRow;
begin
  Result := Default(TAtlasMatrixRow);
  Result.Combo := ACombo;
  Result.State := TAtlasMatrixState.Pending;
end;

class function TAtlasBuildMatrix.Built(const ACombo: TAtlasMatrixCombo; ASucceeded: Boolean; ADurationMs: Int64;
  const AMessages: TArray<TAtlasCompilerMessage>): TAtlasMatrixRow;
var
  mMessage: TAtlasCompilerMessage;
begin
  Result := NewRow(ACombo);
  Result.State := TAtlasMatrixState.Failed;
  if ASucceeded then
  begin
    Result.State := TAtlasMatrixState.Succeeded;
  end;
  Result.DurationMs := ADurationMs;
  Result.Messages := Copy(AMessages);
  for mMessage in AMessages do
  begin
    case mMessage.Severity of
      TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal:
        Inc(Result.Errors);
      TAtlasCompilerSeverity.Warning:
        Inc(Result.Warnings);
      TAtlasCompilerSeverity.Hint:
        Inc(Result.Hints);
    else
      // Info zählt nicht.
    end;
  end;
  SetLength(Result.OnlyHere, Length(AMessages));
end;

/// <summary>Zählt je Meldung, in wie vielen gebauten Zeilen sie vorkommt (je Zeile einmal).</summary>
class function TAtlasBuildMatrix.CountOwners(const ARows: TArray<TAtlasMatrixRow>): TDictionary<string, Integer>;
var
  mSeen: TDictionary<string, Boolean>;
  mRow, mIndex, mOwners: Integer;
  mKey: string;
begin
  Result := TDictionary<string, Integer>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mRow := 0 to High(ARows) do
    begin
      if not (ARows[mRow].State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed]) then
      begin
        Continue;
      end;
      mSeen.Clear;
      for mIndex := 0 to High(ARows[mRow].Messages) do
      begin
        mKey := MessageKey(ARows[mRow].Combo.Project, ARows[mRow].Messages[mIndex]);
        if IsCounted(ARows[mRow].Messages[mIndex]) and not mSeen.ContainsKey(mKey) then
        begin
          mSeen.Add(mKey, True);
          mOwners := 0;
          Result.TryGetValue(mKey, mOwners);
          Result.AddOrSetValue(mKey, mOwners + 1);
        end;
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Zeilen eines Projekts, die gebaut wurden: „nur hier“ gibt es erst ab zwei.</summary>
function BuiltInProject(const ARows: TArray<TAtlasMatrixRow>; const AProject: string): Integer;
var
  mRow: TAtlasMatrixRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    if TPathKeys.Same(mRow.Combo.Project, AProject) and
      (mRow.State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed]) then
    begin
      Inc(Result);
    end;
  end;
end;

class procedure TAtlasBuildMatrix.MarkOnlyHere(var ARows: TArray<TAtlasMatrixRow>);
var
  mCounts: TDictionary<string, Integer>;
  mRow, mIndex, mOwners: Integer;
begin
  for mRow := 0 to High(ARows) do
  begin
    ARows[mRow].OnlyHereCount := 0;
    SetLength(ARows[mRow].OnlyHere, Length(ARows[mRow].Messages));
  end;
  if BuiltCount(ARows) < 2 then
  begin
    Exit;
  end;
  mCounts := CountOwners(ARows);
  try
    for mRow := 0 to High(ARows) do
    begin
      if not (ARows[mRow].State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed]) or
        (BuiltInProject(ARows, ARows[mRow].Combo.Project) < 2) then
      begin
        Continue;
      end;
      for mIndex := 0 to High(ARows[mRow].Messages) do
      begin
        mOwners := 0;
        if IsCounted(ARows[mRow].Messages[mIndex]) and
          mCounts.TryGetValue(MessageKey(ARows[mRow].Combo.Project, ARows[mRow].Messages[mIndex]), mOwners) and
          (mOwners = 1) then
        begin
          ARows[mRow].OnlyHere[mIndex] := True;
          Inc(ARows[mRow].OnlyHereCount);
        end;
      end;
    end;
  finally
    mCounts.Free;
  end;
end;

class function TAtlasBuildMatrix.BuiltCount(const ARows: TArray<TAtlasMatrixRow>): Integer;
var
  mRow: TAtlasMatrixRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    if mRow.State in [TAtlasMatrixState.Succeeded, TAtlasMatrixState.Failed] then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasBuildMatrix.SucceededCount(const ARows: TArray<TAtlasMatrixRow>): Integer;
var
  mRow: TAtlasMatrixRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    if mRow.State = TAtlasMatrixState.Succeeded then
    begin
      Inc(Result);
    end;
  end;
end;

end.
