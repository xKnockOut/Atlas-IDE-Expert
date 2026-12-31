/// <summary>Adapter zwischen atlas.server.sbom und dem Host: Stückliste wie --sbom mit den Befunden an den
/// Bibliotheken.</summary>
/// <remarks>
/// Host-Adapter zwischen dem Befehl atlas.server.sbom (Lsp.Internals.ProjectSbom, #3617) und dem Host, als
/// Methodenreferenz TLspSbomRunner aus Lsp.Contract.Sbom: bildet die Stückliste wie --sbom (TCoreSbom) mit den
/// Einstellungen des geladenen Projekts und sucht die Befunde an den Bibliotheken (Atlas.Common.Sbom.Problems) nach
/// sbom.licenses.deny und .review. Verlangt der Auftrag es (vor dem Build), kommen mit sbom.vulnerabilities osv die
/// Befunde des Abgleichs mit OSV.dev dazu (#3616); beim Schreiben und für das Fenster „Atlas Components“ fragt niemand
/// danach, dann geht auch nichts hinaus. Kennt nur den Contract und den Host.</remarks>
unit Adapters.Lsp.Sbom;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Core.Sbom,
  Lsp.Contract.Sbom;

type
  /// <summary>Einstellungen des Projekts AProject (.dproj); False, wenn der Server es nicht geladen hat.</summary>
  TLspSbomSettingsFunc = reference to function(const AProject: string; out ASettings: TServerSettings): Boolean;

  TLspSbomAdapter = class
  public
    /// <summary>Der Läufer für Lsp.Internals.ProjectSbom; ASettings liefert die Einstellungen je Projekt, AHost den
    /// Host der
    /// Stückliste (Delphi-Installation, Dateizugriff).</summary>
    class function Runner(const ASettings: TLspSbomSettingsFunc; const AHost: TFunc<TCoreSbomHost>): TLspSbomRunner;
      static;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Problems,
  Core.Sbom.Vulnerabilities,
  Atlas.Common.Sbom.Settings;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspSbomAdapterText = (NotLoaded, NoEntry);

const
  cTexts: array[TLspSbomAdapterText] of TAtlasText = (
    (De: 'Projekt %s ist nicht geladen.'; En: 'Project %s is not loaded.'),
    (De: 'Für %s entstand keine Stückliste.'; En: 'No bill of materials was built for %s.'));

{$SCOPEDENUMS OFF}

function RequestOf(const ARequest: TLspSbomRequest): TCoreSbomRequest;
begin
  Result := Default(TCoreSbomRequest);
  Result.Target := ARequest.Project;
  Result.Config := ARequest.Config;
  Result.Platform := ARequest.Platform;
  Result.Format := ARequest.Format;
  Result.DryRun := not ARequest.Write;
end;

function RunSbom(const ARequest: TLspSbomRequest; const ASettings: TLspSbomSettingsFunc;
  const AHost: TFunc<TCoreSbomHost>; out AResult: TLspSbomResult; out AError: string): Boolean;
var
  mSettings: TServerSettings;
  mEntries: TArray<TCoreSbomEntry>;
  mHost: TCoreSbomHost;
begin
  AResult := Default(TLspSbomResult);
  Result := ASettings(ARequest.Project, mSettings);
  if not Result then
  begin
    AError := cTexts[TLspSbomAdapterText.NotLoaded].Fmt([ARequest.Project]);
    Exit;
  end;
  mHost := AHost();
  Result := TCoreSbom.Run(RequestOf(ARequest), mSettings, mHost, mEntries, AError);
  if not Result then
  begin
    Exit;
  end;
  Result := Length(mEntries) > 0;
  if not Result then
  begin
    AError := cTexts[TLspSbomAdapterText.NoEntry].Fmt([ARequest.Project]);
    Exit;
  end;
  AResult.Document := mEntries[0].Document;
  AResult.FileName := mEntries[0].FileName;
  AResult.Written := mEntries[0].Written;
  AResult.Problems := TSbomProblems.Find(mEntries[0].Document, TSbomSettings.From(mSettings).LicenseDeny,
    TSbomSettings.From(mSettings).LicenseReview);
  if ARequest.CheckVulnerabilities then
  begin
    AResult.Problems := AResult.Problems + TSbomProblems.OfVulnerabilities(TCoreSbomVulnerabilities.Check(
      AResult.Document, mSettings, mHost, TCoreSbomVulnerabilities.cGuardTimeoutSeconds));
  end;
end;

{ TLspSbomAdapter }

class function TLspSbomAdapter.Runner(const ASettings: TLspSbomSettingsFunc;
  const AHost: TFunc<TCoreSbomHost>): TLspSbomRunner;
begin
  Result :=
    function(const ARequest: TLspSbomRequest; out AResult: TLspSbomResult; out AError: string): Boolean
    begin
      Result := RunSbom(ARequest, ASettings, AHost, AResult, AError);
    end;
end;

initialization
  TAtlasTextTables.Add('Adapters.Lsp.Sbom', cTexts);

end.
