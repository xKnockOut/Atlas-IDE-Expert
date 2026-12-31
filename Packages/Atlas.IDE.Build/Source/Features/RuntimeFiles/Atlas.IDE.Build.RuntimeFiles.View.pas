/// <summary>Kern von „Laufzeitdateien ermitteln“ ohne VCL und Open Tools API: Antwort lesen, Argumente, Liste und
/// Kopierplan.</summary>
/// <remarks>
/// „Laufzeitdateien ermitteln“ (#573), Kern ohne VCL und Open Tools API: liest die Antwort von
/// atlas.server.runtimeFiles, baut die Argumente, die Liste für die Zwischenablage und den Kopierplan.</remarks>
unit Atlas.IDE.Build.RuntimeFiles.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.RuntimeFiles.Contract;

type
  TAtlasRuntimeFilesReader = record
  public
    /// <summary>Antwort von atlas.server.runtimeFiles; False bei null oder unlesbarer Antwort. Es gilt der erste
    /// Eintrag.</summary>
    class function FromJson(const AValue: TJSONValue; out AReport: TAtlasRuntimeReport): Boolean; static;
    /// <summary>Liest die Antwort AText in AReport; False bei ungültigem JSON.</summary>
    class function FromText(const AText: string; out AReport: TAtlasRuntimeReport): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: Projektdatei, Konfiguration, Plattform.</summary>
    class function Arguments(const AProject, AConfig, APlatform: string): string; static;
    /// <summary>Was „neben die exe kopieren“ kopieren würde: Dateien mit CanCopy, die dort noch nicht liegen.
    /// </summary>
    class function Copies(const AReport: TAtlasRuntimeReport;
      const AExists: TFunc<string, Boolean>): TArray<TAtlasRuntimeCopy>; static;
    /// <summary>Eine Zeile je Datei (Name, Ort, Pfad, Grund) für die Zwischenablage.</summary>
    class function ListText(const AReport: TAtlasRuntimeReport): string; static;
    /// <summary>Zählt die Dateien in AReport, die fehlen (AMissing) und die im Installationsordner liegen
    /// (AInstallation).</summary>
    class procedure Counts(const AReport: TAtlasRuntimeReport; out AMissing, AInstallation: Integer); static;
    /// <summary>Kern für die IDE-Seite.</summary>
    class function Logic: TAtlasRuntimeFilesLogic; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json;

const
  cLocationNames: array[TAtlasRuntimeLocation] of string = ('notFound', 'programFolder', 'systemFolder',
    'searchPath', 'installation');

function LocationOf(const AName: string): TAtlasRuntimeLocation;
var
  mLocation: TAtlasRuntimeLocation;
begin
  Result := TAtlasRuntimeLocation.NotFound;
  for mLocation := Low(TAtlasRuntimeLocation) to High(TAtlasRuntimeLocation) do
  begin
    if cLocationNames[mLocation] = AName then
    begin
      Result := mLocation;
    end;
  end;
end;

function FileOf(const AEntry: TJSONObject): TAtlasRuntimeFile;
begin
  Result := Default(TAtlasRuntimeFile);
  Result.Name := AEntry.GetValue<string>('name', '');
  Result.Kind := AEntry.GetValue<string>('kind', '');
  Result.Reason := AEntry.GetValue<string>('reason', '');
  Result.FilePath := AEntry.GetValue<string>('file', '');
  Result.Location := LocationOf(AEntry.GetValue<string>('location', ''));
  Result.Version := AEntry.GetValue<string>('version', '');
  Result.CanCopy := AEntry.GetValue<Boolean>('canCopy', False);
end;

function ReportOf(const AEntry: TJSONObject): TAtlasRuntimeReport;
var
  mFiles: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasRuntimeReport);
  Result.Project := AEntry.GetValue<string>('project', '');
  Result.Config := AEntry.GetValue<string>('config', '');
  Result.Platform := AEntry.GetValue<string>('platform', '');
  Result.ExeFolder := AEntry.GetValue<string>('exeFolder', '');
  Result.TableError := AEntry.GetValue<string>('tableError', '');
  if AEntry.TryGetValue<TJSONArray>('files', mFiles) then
  begin
    for mItem in mFiles do
    begin
      if mItem is TJSONObject then
      begin
        Result.Files := Result.Files + [FileOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

{ TAtlasRuntimeFilesReader }

class function TAtlasRuntimeFilesReader.FromJson(const AValue: TJSONValue; out AReport: TAtlasRuntimeReport): Boolean;
var
  mEntries: TJSONArray;
begin
  AReport := Default(TAtlasRuntimeReport);
  Result := (AValue is TJSONObject) and TJSONObject(AValue).TryGetValue<TJSONArray>('entries', mEntries) and
    (mEntries.Count > 0) and (mEntries.Items[0] is TJSONObject);
  if Result then
  begin
    AReport := ReportOf(TJSONObject(mEntries.Items[0]));
  end;
end;

class function TAtlasRuntimeFilesReader.FromText(const AText: string; out AReport: TAtlasRuntimeReport): Boolean;
var
  mValue: TJSONValue;
begin
  AReport := Default(TAtlasRuntimeReport);
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    Result := (mValue <> nil) and FromJson(mValue, AReport);
  finally
    mValue.Free;
  end;
end;

class function TAtlasRuntimeFilesReader.Arguments(const AProject, AConfig, APlatform: string): string;
begin
  Result := TJsonBuild.BuildTarget(AProject, AConfig, APlatform);
end;

class function TAtlasRuntimeFilesReader.Copies(const AReport: TAtlasRuntimeReport;
  const AExists: TFunc<string, Boolean>): TArray<TAtlasRuntimeCopy>;
var
  mFile: TAtlasRuntimeFile;
  mCopy: TAtlasRuntimeCopy;
begin
  Result := nil;
  if AReport.ExeFolder = '' then
  begin
    Exit;
  end;
  for mFile in AReport.Files do
  begin
    if not (mFile.CanCopy and (mFile.FilePath <> '')) then
    begin
      Continue;
    end;
    mCopy.Source := mFile.FilePath;
    mCopy.Destination := IncludeTrailingPathDelimiter(AReport.ExeFolder) + ExtractFileName(mFile.FilePath);
    if not (Assigned(AExists) and AExists(mCopy.Destination)) then
    begin
      Result := Result + [mCopy];
    end;
  end;
end;

class function TAtlasRuntimeFilesReader.ListText(const AReport: TAtlasRuntimeReport): string;
var
  mFile: TAtlasRuntimeFile;
  mLines: TArray<string>;
begin
  mLines := nil;
  for mFile in AReport.Files do
  begin
    mLines := mLines + [mFile.Name + #9 + cLocationNames[mFile.Location] + #9 + mFile.FilePath + #9 +
      mFile.Reason];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

class procedure TAtlasRuntimeFilesReader.Counts(const AReport: TAtlasRuntimeReport; out AMissing,
  AInstallation: Integer);
var
  mFile: TAtlasRuntimeFile;
begin
  AMissing := 0;
  AInstallation := 0;
  for mFile in AReport.Files do
  begin
    if mFile.Location = TAtlasRuntimeLocation.NotFound then
    begin
      Inc(AMissing);
    end
    else if mFile.Location = TAtlasRuntimeLocation.Installation then
    begin
      Inc(AInstallation);
    end;
  end;
end;

class function TAtlasRuntimeFilesReader.Logic: TAtlasRuntimeFilesLogic;
begin
  Result := Default(TAtlasRuntimeFilesLogic);
  Result.Read :=
    function(const AText: string; out AReport: TAtlasRuntimeReport): Boolean
    begin
      Result := FromText(AText, AReport);
    end;
  Result.Arguments :=
    function(const AProject, AConfig, APlatform: string): string
    begin
      Result := Arguments(AProject, AConfig, APlatform);
    end;
  Result.Copies :=
    function(const AReport: TAtlasRuntimeReport; const AExists: TFunc<string, Boolean>): TArray<TAtlasRuntimeCopy>
    begin
      Result := Copies(AReport, AExists);
    end;
  Result.ListText :=
    function(const AReport: TAtlasRuntimeReport): string
    begin
      Result := ListText(AReport);
    end;
  Result.Counts :=
    procedure(const AReport: TAtlasRuntimeReport; out AMissing, AInstallation: Integer)
    begin
      Counts(AReport, AMissing, AInstallation);
    end;
end;

end.
