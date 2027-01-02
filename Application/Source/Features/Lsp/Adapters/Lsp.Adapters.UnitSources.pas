/// <summary>Befehl atlas.server.unitSources (#2624): Suchpfad-Doktor; Fundorte der Units eines Projekts mit doppelten,
/// verdeckten und veralteten Quellen für das Fenster des Plugins.</summary>
/// <remarks>
/// Das Plugin zeigt den Bericht im Fenster „Suchpfad-Doktor“ und bietet Aktionen an (Ordner öffnen, aus dem Suchpfad
/// nehmen, verschieben, .dcu löschen). Die Fundorte liefert die Unit-Suche des geladenen Projekts, die Units, die das
/// Projekt verwendet, der Symbolindex; die Auswertung steht in Atlas.Common.Index.UnitSources. Argument:
///   [{"project": Pfad oder URI der .dproj ('' = das aktive Projekt), "units": [Name, …], "all": Boolean}]
/// units fehlt oder ist leer: alle Units, die das Projekt in uses nennt. all: auch Units ohne Auffälligkeit. Antwort:
/// der Bericht als JSON (Format in Atlas.Common.Projects.UnitSources.Report).</remarks>
unit Lsp.Adapters.UnitSources;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects;

type
  TLspUnitSources = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.unitSources';
  private
    FFind: TLspUnitSourcesFind;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>AFind liefert Unit-Suche und Index eines geladenen Projekts.</summary>
    constructor Create(const AFind: TLspUnitSourcesFind);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError, wenn das Projekt nicht geladen ist. Der Aufrufer
    /// übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AFind: TLspUnitSourcesFind): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Documents.Uris,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Index.UnitSources,
  Atlas.Common.Projects.UnitSources.Report,
  Atlas.Common.Projects.Contract.UnitLookup;

{$SCOPEDENUMS ON}

type
  TLspUnitSourcesText = (NotLoaded, NoActiveProject);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLspUnitSourcesText] of TAtlasText = (
    (De: 'Projekt %s ist nicht geladen.'; En: 'Project %s is not loaded.'),
    (De: 'Es ist kein Projekt geladen.'; En: 'No project is loaded.'));

{ TLspUnitSources }

constructor TLspUnitSources.Create(const AFind: TLspUnitSourcesFind);
begin
  inherited Create;
  FFind := AFind;
end;

function TLspUnitSources.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments, FFind);
end;

procedure TLspUnitSources.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspUnitSources.Run(const AArguments: TJSONArray; const AFind: TLspUnitSourcesFind): TJSONObject;
var
  mOptions: TJSONObject;
  mProject, mMessage: string;
  mLookup: IUnitLookup;
  mIndex: ISymbolIndex;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mProject := Trim(TJsonRead.Text(mOptions, 'project'));
  if mProject <> '' then
  begin
    mProject := TDocumentUris.PathOrSelf(mProject);
  end;
  if not AFind(mProject, mLookup, mIndex) then
  begin
    mMessage := cTexts[TLspUnitSourcesText.NoActiveProject].Text;
    if mProject <> '' then
    begin
      mMessage := cTexts[TLspUnitSourcesText.NotLoaded].Fmt([mProject]);
    end;
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mMessage);
  end;
  Result := TUnitSourceReports.JsonObject(TIndexUnitSources.Report(mLookup, mIndex,
    TJsonRead.Strings(mOptions, 'units'), TJsonRead.Flag(mOptions, 'all')));
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.UnitSources', cTexts);

end.
