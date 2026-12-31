/// <summary>Liest aus den Hinweisen einer Komponente, aus welcher Datei ihre Lizenz erkannt wurde.</summary>
unit Atlas.Common.Sbom.LicenseNotes;

interface

type
  /// <summary>Lizenzdatei aus den Hinweisen (TSbomNotes.cLicenseFromFile).</summary>
  TSbomLicenseNotes = class abstract
  public
    /// <summary>Name der Datei, aus der die Lizenz erkannt wurde (cLicenseFromFile); '' ohne so einen Hinweis.
    /// </summary>
    class function LicenseFileOf(const ANotes: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Contract;

{ TSbomLicenseNotes }

class function TSbomLicenseNotes.LicenseFileOf(const ANotes: TArray<string>): string;
var
  mNote: string;
begin
  for mNote in ANotes do
  begin
    if mNote.StartsWith(TSbomNotes.cLicenseFromFilePrefix) and mNote.EndsWith(TSbomNotes.cLicenseFromFileSuffix) then
    begin
      Exit(Copy(mNote, Length(TSbomNotes.cLicenseFromFilePrefix) + 1,
        Length(mNote) - Length(TSbomNotes.cLicenseFromFilePrefix) - Length(TSbomNotes.cLicenseFromFileSuffix)));
    end;
  end;
  Result := '';
end;

end.
