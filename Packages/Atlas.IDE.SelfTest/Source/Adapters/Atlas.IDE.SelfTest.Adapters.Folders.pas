/// <summary>Ordner der Szenarien: Tests\Ide\Scenarios neben der Projektgruppe oder der Ordner aus
/// ATLAS_SELFTEST_FOLDER.</summary>
/// <remarks>
/// Wo liegen die Szenarien? (#3638) Im Ordner `Tests\Ide\Scenarios` neben der Projektgruppe. Die Umgebungsvariable
/// ATLAS_SELFTEST_FOLDER nennt einen anderen Ordner (für den Lauf ohne Aufsicht und für Tests). Ist die Projektgruppe
/// in einem Unterordner des Repositorys gespeichert, sucht die Suche bis zu cParentLevels Ordner höher. Ohne VCL und
/// ohne IDE: Ob ein Ordner existiert, fragt die Suche über AExists.</remarks>
unit Atlas.IDE.SelfTest.Adapters.Folders;

interface

type
  /// <summary>Gibt es den Ordner APath?</summary>
  TAtlasSelfTestFolderExists = reference to function(const APath: string): Boolean;

  TAtlasSelfTestFolders = class
  public const
    /// <summary>Umgebungsvariable mit dem Ordner der Szenarien.</summary>
    cEnvironmentVariable = 'ATLAS_SELFTEST_FOLDER';
    /// <summary>So viele Ordner über dem der Projektgruppe sucht ScenarioFolder höchstens mit.</summary>
    cParentLevels = 3;
  public
    /// <summary>Ordner der Szenarien: AOverride, wenn gesetzt; sonst der erste vorhandene Ordner
    /// Tests\Ide\Scenarios unter dem Ordner einer Datei aus AGroup (Projektgruppe, dann ihre Projekte) oder
    /// dessen Elternordnern; '' ohne.</summary>
    class function ScenarioFolder(const AOverride: string; const AGroup: TArray<string>;
      const AExists: TAtlasSelfTestFolderExists): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cScenarioPath: array[0..2] of string = ('Tests', 'Ide', 'Scenarios');

/// <summary>ABase\Tests\Ide\Scenarios mit den Trennern der Plattform.</summary>
function ScenarioPathUnder(const ABase: string): string;
var
  mPart: string;
begin
  Result := IncludeTrailingPathDelimiter(ABase);
  for mPart in cScenarioPath do
  begin
    Result := IncludeTrailingPathDelimiter(Result + mPart);
  end;
  Result := ExcludeTrailingPathDelimiter(Result);
end;

/// <summary>Elternordner von AFolder (mit Trenner am Ende); '' an der Wurzel.</summary>
function ParentOf(const AFolder: string): string;
begin
  Result := ExtractFilePath(ExcludeTrailingPathDelimiter(AFolder));
  if Result = AFolder then
  begin
    Result := '';
  end;
end;

{ TAtlasSelfTestFolders }

class function TAtlasSelfTestFolders.ScenarioFolder(const AOverride: string; const AGroup: TArray<string>;
  const AExists: TAtlasSelfTestFolderExists): string;
var
  mEntry: string;
  mFolder: string;
  mLevel: Integer;
begin
  Result := AOverride;
  if (Result <> '') or not Assigned(AExists) then
  begin
    Exit;
  end;
  for mEntry in AGroup do
  begin
    mFolder := ExtractFilePath(mEntry);
    mLevel := 0;
    while (mFolder <> '') and (mLevel <= cParentLevels) do
    begin
      if AExists(ScenarioPathUnder(mFolder)) then
      begin
        Exit(ScenarioPathUnder(mFolder));
      end;
      mFolder := ParentOf(mFolder);
      Inc(mLevel);
    end;
  end;
end;

end.
