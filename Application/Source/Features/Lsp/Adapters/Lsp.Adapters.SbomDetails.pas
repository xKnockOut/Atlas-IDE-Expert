/// <summary>Befehl atlas.server.sbomDetails (#3618): prüft die Angaben aus „Complete details“ (Lizenz als
/// SPDX-Ausdruck) und liefert die Änderung von sbom.components in atlas.json.</summary>
/// <remarks>
/// Befehl atlas.server.sbomDetails (#3618): Der Dialog „Complete details“ des Fensters „Atlas Components“ trägt
/// Name, Version, Lizenz, Lieferant und Package-URL einer Bibliothek in sbom.components (#3614) einer atlas.json ein.
/// Das Plugin bindet Atlas.Common nicht ein; die Prüfung des SPDX-Ausdrucks und die Textänderung kommen vom Server, die
/// Datei liest und schreibt das Plugin. Argument:
///   [{ "text": bisheriger Text der atlas.json ('' = es gibt noch keine), "match": Ordner (Maske) der Bibliothek,
///      "name", "version", "license", "supplier", "purl" }]
/// Antwort bei Erfolg:  { ok: true, text: neuer Text, license: Ausdruck in der Schreibweise der SPDX-Liste }
/// Antwort bei Fehler:  { ok: false, field: match | license | text, message, suggestion }
/// suggestion ist eine Kennung der SPDX-Liste, die der Eingabe bis auf die Schreibweise gleicht ('' ohne). Ein
/// vorhandener Eintrag mit demselben match wird ersetzt, sonst kommt ein neuer ans Ende der Liste; der übrige Text, die
/// Kommentare und die Zeilenumbrüche der Datei bleiben (Atlas.Common.Sbom.SettingsEdits).</remarks>
unit Lsp.Adapters.SbomDetails;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspSbomDetails = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.sbomDetails';
  private
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Sbom.SettingsEdits,
  Atlas.Common.Licenses.SpdxExpression,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Sbom.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspSbomDetailsText = (NoMatch, NotEditable);

const
  cTexts: array[TLspSbomDetailsText] of TAtlasText = (
    (De: 'Der Ordner (die Maske) der Bibliothek fehlt.'; En: 'The folder (mask) of the library is missing.'),
    (De: 'Die atlas.json lässt sich nicht ergänzen (sie ist kein JSON-Objekt, oder "sbom" bzw. "components" hat die ' +
      'falsche Form).';
    En: 'The atlas.json cannot be extended (it is not a JSON object, or "sbom" or "components" has the wrong form).'));

{$SCOPEDENUMS OFF}

function Failure(const AField, AMessage, ASuggestion: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('ok', TJSONBool.Create(False));
  Result.AddPair('field', AField);
  Result.AddPair('message', AMessage);
  Result.AddPair('suggestion', ASuggestion);
end;

function EntryOf(const AOptions: TJSONObject; const ALicense: string): TSbomComponentSetting;
begin
  Result := Default(TSbomComponentSetting);
  Result.Match := Trim(TJsonRead.Text(AOptions, 'match'));
  Result.Name := Trim(TJsonRead.Text(AOptions, 'name'));
  Result.Version := Trim(TJsonRead.Text(AOptions, 'version'));
  Result.License := ALicense;
  Result.Supplier := Trim(TJsonRead.Text(AOptions, 'supplier'));
  Result.Purl := Trim(TJsonRead.Text(AOptions, 'purl'));
end;

{ TLspSbomDetails }

function TLspSbomDetails.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments);
end;

procedure TLspSbomDetails.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspSbomDetails.Run(const AArguments: TJSONArray): TJSONObject;
var
  mOptions: TJSONObject;
  mRaw, mLicense, mError, mText: string;
  mEntry: TSbomComponentSetting;
  mEdit: TSbomSettingsEdit;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mRaw := Trim(TJsonRead.Text(mOptions, 'license'));
  mLicense := '';
  if (mRaw <> '') and not TSpdxExpression.Parse(mRaw, mLicense, mError) then
  begin
    Exit(Failure('license', mError, TSpdxExpression.Suggest(mRaw)));
  end;
  mEntry := EntryOf(mOptions, mLicense);
  if mEntry.Match = '' then
  begin
    Exit(Failure('match', cTexts[TLspSbomDetailsText.NoMatch].Text, ''));
  end;
  mText := TJsonRead.Text(mOptions, 'text');
  if Trim(mText) = '' then
  begin
    mText := '{}';
  end;
  if not TSbomSettingsEdits.SetComponent(mText, mEntry, mEdit) then
  begin
    Exit(Failure('text', cTexts[TLspSbomDetailsText.NotEditable].Text, ''));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('ok', TJSONBool.Create(True));
  Result.AddPair('text', TSbomSettingsEdits.Applied(mText, mEdit));
  Result.AddPair('license', mLicense);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.SbomDetails', cTexts);

end.
