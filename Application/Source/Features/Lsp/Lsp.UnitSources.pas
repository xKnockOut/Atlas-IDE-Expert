/// <summary>Befehl atlas.server.unitSources (#2624): Suchpfad-Doktor; Fundorte der Units eines Projekts mit doppelten,
/// verdeckten und veralteten Quellen für das Fenster des Plugins.</summary>
/// <remarks>
/// Befehl atlas.server.unitSources (#2624): Suchpfad-Doktor. Das Plugin zeigt den Bericht im Fenster „Suchpfad-Doktor“
/// und bietet Aktionen an (Ordner öffnen, aus dem Suchpfad nehmen, verschieben, .dcu löschen). Die Fundorte liefert die
/// Unit-Suche des geladenen Projekts, die Units, die das Projekt verwendet, der Symbolindex; die Auswertung steht in
/// Atlas.Common.Index.UnitSources. Argument:
///   [{"project": Pfad oder URI der .dproj ('' = das aktive Projekt), "units": [Name, …], "all": Boolean}]
/// units fehlt oder ist leer: alle Units, die das Projekt in uses nennt. all: auch Units ohne Auffälligkeit. Antwort:
/// der Bericht als JSON (Format in Atlas.Common.Projects.UnitSources.Report).</remarks>
unit Lsp.UnitSources;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup;

type
  /// <summary>Unit-Suche und Index des geladenen Projekts AProject (Pfad der .dproj; '' = aktives Projekt); False,
  /// wenn das Projekt nicht geladen ist.</summary>
  TLspUnitSourcesFind = reference to function(const AProject: string; out ALookup: IUnitLookup;
    out AIndex: ISymbolIndex): Boolean;

  TLspUnitSources = class
  public const
    cCommand = 'atlas.server.unitSources';
  public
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
  Atlas.Common.Projects.UnitSources.Report;

{$SCOPEDENUMS ON}

type
  TLspUnitSourcesText = (NotLoaded, NoActiveProject);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLspUnitSourcesText] of TAtlasText = (
    (De: 'Projekt %s ist nicht geladen.'; En: 'Project %s is not loaded.'),
    (De: 'Es ist kein Projekt geladen.'; En: 'No project is loaded.'));

{ TLspUnitSources }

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

end.
