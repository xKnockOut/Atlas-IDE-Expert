/// <summary>Befehl atlas.server.projectChanges (#561): was sich an einer Projektdatei (.dproj) zwischen zwei Ständen
/// geändert hat, als Zeilen in Klartext.</summary>
/// <remarks>
/// Das Plugin zeigt sie im Fenster „Projektänderungen“; den alten Stand holt es aus der Versionsverwaltung, es wertet
/// die Dateien nicht selbst aus. Argument:
///   [{ "file": Pfad oder URI, "oldText": Text der Datei davor, "newText": Text danach (ohne: von der Platte) }]
/// Antwort:
///   { changes: [{ kind, option, item, oldValue, newValue, scope, text, list, undo,
///                 columns: [{ config, platform, site: { base, config, platform } }] }],
///     hidden: Anzahl, hiddenText }
/// kind: entryAdded, entryRemoved, valueSet, valueChanged, valueRemoved, unitAdded, unitRemoved, packageAdded,
/// packageRemoved, configAdded, configRemoved, platformAdded, platformRemoved; undo: Die Änderung lässt sich über die
/// Projektoptionen zurücknehmen; site (nur wenn bekannt) ist die Ebene der Projektoptionen, auf der die Option in
/// dieser Spalte gesetzt wird: base = Ebene Projekt (config dann leer), sonst die Konfiguration; platform '' = die
/// Ebene selbst. Die Logik liegt in Atlas.Common.Projects.Changes.</remarks>
unit Lsp.Adapters.ProjectChanges;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.Changes,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects;

type
  TLspProjectChanges = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.projectChanges';
  private
    FReadText: TLspProjectTextReader;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Liest die Projektdateien über AReadText.</summary>
    constructor Create(const AReadText: TLspProjectTextReader);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError bei fehlendem alten Stand, nicht lesbarer Datei oder
    /// ungültigem XML. Der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AReadText: TLspProjectTextReader): TJSONObject; static;
    /// <summary>Die Änderungen als JSON; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const ASet: TProjectChangeSet): TJSONObject; static;
    /// <summary>Kennung der Art im JSON.</summary>
    class function KindName(AKind: TProjectChangeKind): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspProjectChangesText = (NoFile, NoBaseline, NotReadable);

const
  cTexts: array[TLspProjectChangesText] of TAtlasText = (
    (De: 'Es wurde keine Projektdatei angegeben.'; En: 'No project file was given.'),
    (De: 'Es gibt keinen früheren Stand der Projektdatei.'; En: 'There is no earlier version of the project file.'),
    (De: 'Die Projektdatei %s ist nicht lesbar.'; En: 'The project file %s cannot be read.'));

{$SCOPEDENUMS OFF}

const
  cKindNames: array[TProjectChangeKind] of string = ('entryAdded', 'entryRemoved', 'valueSet', 'valueChanged',
    'valueRemoved', 'unitAdded', 'unitRemoved', 'packageAdded', 'packageRemoved', 'configAdded', 'configRemoved',
    'platformAdded', 'platformRemoved');

function SiteJson(const ASite: TProjectChangeSite): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('base', TJSONBool.Create(ASite.IsBase));
  Result.AddPair('config', ASite.Config);
  Result.AddPair('platform', ASite.Platform);
end;

function ColumnJson(const AColumn: TProjectChangeColumn): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('config', AColumn.Config);
  Result.AddPair('platform', AColumn.Platform);
  if AColumn.Site.Known then
  begin
    Result.AddPair('site', SiteJson(AColumn.Site));
  end;
end;

function ChangeJson(const AChange: TProjectChange): TJSONObject;
var
  mColumns: TJSONArray;
  mColumn: TProjectChangeColumn;
begin
  mColumns := TJSONArray.Create;
  for mColumn in AChange.Columns do
  begin
    mColumns.AddElement(ColumnJson(mColumn));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('kind', TLspProjectChanges.KindName(AChange.Kind));
  Result.AddPair('option', AChange.Option);
  Result.AddPair('item', AChange.Item);
  Result.AddPair('oldValue', AChange.OldValue);
  Result.AddPair('newValue', AChange.NewValue);
  Result.AddPair('scope', AChange.Scope);
  Result.AddPair('text', AChange.Text);
  Result.AddPair('list', TJSONBool.Create(AChange.IsListChange));
  Result.AddPair('undo', TJSONBool.Create(AChange.CanUndo));
  Result.AddPair('columns', mColumns);
end;

{ TLspProjectChanges }

constructor TLspProjectChanges.Create(const AReadText: TLspProjectTextReader);
begin
  inherited Create;
  FReadText := AReadText;
end;

function TLspProjectChanges.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments, FReadText);
end;

procedure TLspProjectChanges.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspProjectChanges.KindName(AKind: TProjectChangeKind): string;
begin
  Result := cKindNames[AKind];
end;

class function TLspProjectChanges.ToJson(const ASet: TProjectChangeSet): TJSONObject;
var
  mChanges: TJSONArray;
  mChange: TProjectChange;
begin
  mChanges := TJSONArray.Create;
  for mChange in ASet.Changes do
  begin
    mChanges.AddElement(ChangeJson(mChange));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('changes', mChanges);
  Result.AddPair('hidden', TJSONNumber.Create(ASet.Hidden));
  Result.AddPair('hiddenText', ASet.HiddenText);
end;

class function TLspProjectChanges.Run(const AArguments: TJSONArray;
  const AReadText: TLspProjectTextReader): TJSONObject;
var
  mOptions: TJSONObject;
  mFileName, mOldText, mNewText: string;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mFileName := TDocumentUris.PathOrSelf(TJsonRead.Text(mOptions, 'file'));
  if mFileName = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspProjectChangesText.NoFile].Text);
  end;
  mOldText := TJsonRead.Text(mOptions, 'oldText');
  if mOldText = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspProjectChangesText.NoBaseline].Text);
  end;
  mNewText := TJsonRead.Text(mOptions, 'newText');
  if (mNewText = '') and not AReadText(mFileName, mNewText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TLspProjectChangesText.NotReadable].Fmt([mFileName]));
  end;
  try
    Result := ToJson(TProjectChanges.Compare(mFileName, mOldText, mNewText));
  except
    on E: EProjectError do
    begin
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.ProjectChanges', cTexts);

end.
