/// <summary>Pfade eines Szenarios: relative Angaben zu Projekt und Datei als volle Pfade der Plattform.</summary>
/// <remarks>
/// Pfade eines Szenarios (#3638): Projekt und Datei stehen in der Szenariodatei relativ, das Projekt zum Ordner der
/// Szenariodatei, die Datei zum Ordner des Projekts (ohne Projekt zum Ordner der Szenariodatei). Hier werden daraus
/// volle Pfade mit den Trennern der Plattform. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Internals.Paths;

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  TAtlasScenarioPaths = class
  public
    /// <summary>Pfad des Projekts eines Szenarios: relativ zum Ordner der Szenariodatei; '' ohne Projekt. Trenner
    /// sind die der Plattform.</summary>
    class function ProjectPath(const AScenario: TAtlasScenario): string; static;
    /// <summary>Pfad der Datei eines Szenarios: relativ zum Ordner des Projekts (ohne Projekt zum Ordner der
    /// Szenariodatei); '' ohne Datei.</summary>
    class function FilePath(const AScenario: TAtlasScenario): string; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Beginnt AText mit einem Laufwerk oder einem Trenner?</summary>
function IsRooted(const AText: string): Boolean;
begin
  Result := (AText <> '') and ((AText[1] = '/') or (AText[1] = '\'));
  if not Result then
  begin
    Result := (Length(AText) >= 2) and (AText[2] = ':');
  end;
end;

/// <summary>Die Trenner / und \ durch den der Plattform ersetzen.</summary>
function WithPlatformDelimiters(const AText: string): string;
begin
  Result := StringReplace(StringReplace(AText, '/', PathDelim, [rfReplaceAll]), '\', PathDelim, [rfReplaceAll]);
end;

/// <summary>ARelative unter ABase (einem Ordner oder ''); ein absoluter Pfad bleibt.</summary>
function Combine(const ABase, ARelative: string): string;
begin
  Result := WithPlatformDelimiters(ARelative);
  if (ARelative <> '') and (ABase <> '') and not IsRooted(ARelative) then
  begin
    Result := IncludeTrailingPathDelimiter(WithPlatformDelimiters(ABase)) + Result;
  end;
end;

{ TAtlasScenarioPaths }

class function TAtlasScenarioPaths.ProjectPath(const AScenario: TAtlasScenario): string;
begin
  Result := Combine(ExtractFilePath(WithPlatformDelimiters(AScenario.SourceFile)), AScenario.Project);
end;

class function TAtlasScenarioPaths.FilePath(const AScenario: TAtlasScenario): string;
var
  mBase: string;
begin
  if AScenario.Project <> '' then
  begin
    mBase := ExtractFilePath(ProjectPath(AScenario));
  end
  else
  begin
    mBase := ExtractFilePath(WithPlatformDelimiters(AScenario.SourceFile));
  end;
  Result := Combine(mBase, AScenario.FileName);
end;

end.
