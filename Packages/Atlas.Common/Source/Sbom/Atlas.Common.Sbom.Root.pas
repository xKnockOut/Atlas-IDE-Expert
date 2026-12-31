/// <summary>Wurzel des Framework-Features Sbom (#3613): Stückliste bilden, schreiben und zusammenfassen; Einstieg für
/// Server und MCP.</summary>
/// <remarks>
/// Wurzel des Framework-Features Sbom (#3613): Stückliste eines Projekts bilden, in ein Format schreiben und
/// zusammenfassen. Hosted-Features (Server, MCP) binden nur diese Unit und den Contract ein.</remarks>
unit Atlas.Common.Sbom.Root;

interface

uses
  Atlas.Common.Projects.Contract,
  Atlas.Common.Sbom.Contract;

type
  TSbom = class
  public
    /// <summary>Bildet die Stückliste aus AInputs.</summary>
    class function Build(const AInputs: TSbomInputs): TSbomDocument; static;
    /// <summary>Text der Stückliste im Format AFormat.</summary>
    class function Render(const ADocument: TSbomDocument; AFormat: TSbomFormat): string; static;
    /// <summary>Ordner, in dem die exe des Projekts entsteht (DCC_ExeOutput, sonst der Ordner der Projektdatei);
    /// dort liegt auch die Stückliste, wenn kein anderes Ziel genannt ist.</summary>
    class function OutputFolder(const AProject: TProjectInfo): string; static;
    /// <summary>Nur die DLLs neben der exe von AProject, ohne die Quelltexte zu lesen; die ladende Unit fehlt.
    /// </summary>
    class function LibrariesBesideExe(const AFiles: ISbomFiles; const AProject: TProjectInfo): TArray<TSbomComponent>;
      static;
    /// <summary>Vorgabe für die Zieldatei: &lt;Programm&gt;.cdx.json bzw. &lt;Programm&gt;.spdx.json.</summary>
    class function DefaultFileName(const ADocument: TSbomDocument; AFormat: TSbomFormat): string; static;
    /// <summary>"cyclonedx" oder "spdx" (ohne Beachtung der Schreibweise) als Format; False bei anderem Text.
    /// </summary>
    class function TryParseFormat(const AText: string; out AFormat: TSbomFormat): Boolean; static;
    /// <summary>Drei bis vier Zeilen Zusammenfassung für den Menschen (Quelle, Komponenten, Lücken, geschriebene
    /// Datei); AFileName '' bei dryRun.</summary>
    class function Summary(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
      AWritten: Boolean): string; static;
    /// <summary>Dieselbe Zusammenfassung als JSON (Format 1) für MCP und Kommandozeile, nach einem Abgleich
    /// (AVulnerabilities.Done, #3616) mit dessen Ergebnis.</summary>
    class function Json(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
      AWritten: Boolean; const AVulnerabilities: TSbomVulnerabilityReport): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Sbom.Builder,
  Atlas.Common.Sbom.Internals.CycloneDx,
  Atlas.Common.Sbom.Report,
  Atlas.Common.Sbom.Internals.Spdx;

{ TSbom }

class function TSbom.Build(const AInputs: TSbomInputs): TSbomDocument;
begin
  Result := TSbomBuilder.Build(AInputs);
end;

class function TSbom.Render(const ADocument: TSbomDocument; AFormat: TSbomFormat): string;
begin
  if AFormat = TSbomFormat.Spdx then
  begin
    Result := TSbomSpdx.Write(ADocument);
  end
  else
  begin
    Result := TSbomCycloneDx.Write(ADocument);
  end;
end;

class function TSbom.OutputFolder(const AProject: TProjectInfo): string;
begin
  Result := TSbomBuilder.OutputFolder(AProject);
end;

class function TSbom.LibrariesBesideExe(const AFiles: ISbomFiles; const AProject: TProjectInfo):
  TArray<TSbomComponent>;
begin
  Result := TSbomBuilder.LibrariesBesideExe(AFiles, AProject);
end;

class function TSbom.DefaultFileName(const ADocument: TSbomDocument; AFormat: TSbomFormat): string;
begin
  if AFormat = TSbomFormat.Spdx then
  begin
    Result := ADocument.Root.Name + '.spdx.json';
  end
  else
  begin
    Result := ADocument.Root.Name + '.cdx.json';
  end;
end;

class function TSbom.TryParseFormat(const AText: string; out AFormat: TSbomFormat): Boolean;
var
  mText: string;
begin
  mText := LowerCase(Trim(AText));
  Result := True;
  if (mText = 'cyclonedx') or (mText = 'cdx') or (mText = '') then
  begin
    AFormat := TSbomFormat.CycloneDx;
  end
  else if mText = 'spdx' then
  begin
    AFormat := TSbomFormat.Spdx;
  end
  else
  begin
    AFormat := TSbomFormat.CycloneDx;
    Result := False;
  end;
end;

class function TSbom.Summary(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
  AWritten: Boolean): string;
begin
  Result := TSbomReport.Summary(ADocument, AFormat, AFileName, AWritten);
end;

class function TSbom.Json(const ADocument: TSbomDocument; AFormat: TSbomFormat; const AFileName: string;
  AWritten: Boolean; const AVulnerabilities: TSbomVulnerabilityReport): string;
begin
  Result := TSbomReport.Json(ADocument, AFormat, AFileName, AWritten, AVulnerabilities);
end;

end.
