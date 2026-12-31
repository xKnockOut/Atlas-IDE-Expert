/// <summary>Name des Programms, das ein Start erzeugt, aus Startprofil und Projekt.</summary>
unit Atlas.IDE.Build.StartProfiles.Internals.ProgramName;

interface

type
  TAtlasStartProgramName = class
  public
    /// <summary>Dateiname des Programms, das ein Start erzeugt: die Host-Anwendung des Profils (auch mit Makro und
    /// beiden Pfadtrennern), sonst das Ziel des Projekts (ATarget mit Pfad), sonst der Name der Projektdatei mit
    /// .exe; '' ohne Angaben.</summary>
    class function NameOf(const AHost, ATarget, AProject: string): string; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Dateiname ohne Pfad; beide Pfadtrenner, damit Pfade mit Makros und aus .atlas gleich behandelt werden.
/// </summary>
function FileNameOf(const APath: string): string;
var
  mIndex: Integer;
begin
  Result := Trim(APath);
  for mIndex := Length(Result) downto 1 do
  begin
    if (Result[mIndex] = '\') or (Result[mIndex] = '/') then
    begin
      Exit(Copy(Result, mIndex + 1, MaxInt));
    end;
  end;
end;

{ TAtlasStartProgramName }

class function TAtlasStartProgramName.NameOf(const AHost, ATarget, AProject: string): string;
begin
  Result := FileNameOf(AHost);
  if Result = '' then
  begin
    Result := FileNameOf(ATarget);
  end;
  if Result = '' then
  begin
    Result := FileNameOf(AProject);
    if Result <> '' then
    begin
      Result := ChangeFileExt(Result, '.exe');
    end;
  end;
end;

end.
