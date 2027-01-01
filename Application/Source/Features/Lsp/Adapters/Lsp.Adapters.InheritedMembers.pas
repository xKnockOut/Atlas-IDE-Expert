/// <summary>Befehl atlas.server.inheritedMembers (#2581): geerbte Mitglieder einer Klasse bzw. eines Interfaces je
/// Vorfahr für „Geerbte zeigen“ in der Gliederung.</summary>
/// <remarks>
/// Das Plugin fragt erst, wenn der Schalter an ist. Argumente: [uri, typeName] Antwort (Zeilen und Zeichen ab 0 wie im
/// Protokoll):
///   {"found": true, "missing": "",
///    "ancestors": [{"name": "TAtlasFrame", "unit": "Atlas.Frames", "uri": "file:///…", "depth": 1,
///                   "library": false,
///                   "members": [{"name": "SaveState", "kind": "method", "visibility": "protected",
///                                "signature": "procedure SaveState; virtual; abstract;", "uri": "file:///…",
///                                "line": 20, "character": 14, "virtual": true, "abstract": true,
///                                "overridden": false}]}]}
///   - missing: Vorfahr, an dem die Kette abbrach (ohne Index oder Bibliothekspfad); '' = vollständig.
/// Die Auswertung steht in Lsp.Internals.InheritedMembers; der Text kommt aus dem offenen Dokument oder
/// von der Platte.</remarks>
unit Lsp.Adapters.InheritedMembers;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Metrics.Collector,
  Lsp.Internals.InheritedMembers,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Projects;

type
  TLspInheritedMembers = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.inheritedMembers';
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FIndex: ISymbolIndex;
    FReadText: TMetricsReadText;
    FEnsureUnit: TEnsureUnitFunc;
    FNamespaces: TLspDataAccessNamespacesFunc;
  public
    /// <summary>Befehl über AIndex, AReadText (Dateien), AEnsureUnit (fehlende Units) und ANamespaces (Namespaces des
    /// Projekts).</summary>
    constructor Create(const AIndex: ISymbolIndex; const AReadText: TMetricsReadText;
      const ASourceOf: TPascalSourceFunc;
      const AEnsureUnit: TEnsureUnitFunc; const ANamespaces: TLspDataAccessNamespacesFunc);
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Führt den Befehl aus; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort zu AMembers (siehe Kopf der Unit).</summary>
    class function ToJson(const AMembers: TInheritedTypeMembers): TJSONObject; static;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  System.Generics.Collections;

const
  cKindNames: array [TIndexSymbolKind] of string = ('class', 'object', 'record', 'interface', 'helper', 'enum',
    'alias', 'enumMember', 'constant', 'variable', 'field', 'property', 'method', 'constructor', 'routine');
  cVisibilityNames: array [TIndexVisibility] of string = ('public', 'published', 'protected', 'strict protected',
    'private', 'strict private');

function MemberJson(const AMember: TInheritedMember): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AMember.Name);
  Result.AddPair('kind', cKindNames[AMember.Kind]);
  Result.AddPair('visibility', cVisibilityNames[AMember.Visibility]);
  Result.AddPair('signature', AMember.Signature);
  Result.AddPair('uri', TDocumentUris.FromPath(AMember.FileName));
  Result.AddPair('line', TJSONNumber.Create(AMember.Range.StartPos.Line));
  Result.AddPair('character', TJSONNumber.Create(AMember.Range.StartPos.Character));
  Result.AddPair('virtual', TJSONBool.Create(AMember.IsVirtual));
  Result.AddPair('abstract', TJSONBool.Create(AMember.IsAbstract));
  Result.AddPair('overridden', TJSONBool.Create(AMember.Overridden));
end;

function AncestorJson(const AAncestor: TInheritedAncestor): TJSONObject;
var
  mMembers: TJSONArray;
  mMember: TInheritedMember;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AAncestor.Name);
  Result.AddPair('unit', AAncestor.UnitName);
  Result.AddPair('uri', TDocumentUris.FromPath(AAncestor.FileName));
  Result.AddPair('depth', TJSONNumber.Create(AAncestor.Depth));
  Result.AddPair('library', TJSONBool.Create(AAncestor.Library_));
  mMembers := TJSONArray.Create;
  Result.AddPair('members', mMembers);
  for mMember in AAncestor.Members do
  begin
    mMembers.AddElement(MemberJson(mMember));
  end;
end;

{ TLspInheritedMembers }

constructor TLspInheritedMembers.Create(const AIndex: ISymbolIndex; const AReadText: TMetricsReadText;
  const ASourceOf: TPascalSourceFunc;
  const AEnsureUnit: TEnsureUnitFunc; const ANamespaces: TLspDataAccessNamespacesFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FIndex := AIndex;
  FReadText := AReadText;
  FEnsureUnit := AEnsureUnit;
  FNamespaces := ANamespaces;
end;

procedure TLspInheritedMembers.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cCommand, Execute);
end;

function TLspInheritedMembers.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mFileName, mTypeName, mText: string;
  mTree: TSyntaxTree;
  mResolver: TNameResolver;
  mMembers: TInheritedTypeMembers;
begin
  mMembers := Default(TInheritedTypeMembers);
  mFileName := '';
  mTypeName := '';
  if (AArguments <> nil) and (AArguments.Count > 1) and (AArguments.Items[0] is TJSONString) then
  begin
    mFileName := TDocumentUris.ToPath(AArguments.Items[0].Value);
    mTypeName := AArguments.Items[1].Value;
  end;
  if (mFileName <> '') and (mTypeName <> '') and Assigned(FReadText) and FReadText(mFileName, mText) then
  begin
    mTree := TSyntaxTreeCache.ParseFile(mFileName, mText, FSourceOf);
    mResolver := TNameResolver.Create(FIndex, FEnsureUnit);
    try
      if Assigned(FNamespaces) then
      begin
        mResolver.Namespaces := FNamespaces();
      end;
      mMembers := TInheritedMembers.Collect(mResolver, TIndexExtractor.Extract(mTree, mFileName), mTypeName);
    finally
      mResolver.Free;
      mTree.Free;
    end;
  end;
  Result := ToJson(mMembers);
end;

class function TLspInheritedMembers.ToJson(const AMembers: TInheritedTypeMembers): TJSONObject;
var
  mAncestors: TJSONArray;
  mAncestor: TInheritedAncestor;
begin
  Result := TJSONObject.Create;
  Result.AddPair('found', TJSONBool.Create(AMembers.Found));
  Result.AddPair('missing', AMembers.Missing);
  mAncestors := TJSONArray.Create;
  Result.AddPair('ancestors', mAncestors);
  for mAncestor in AMembers.Ancestors do
  begin
    mAncestors.AddElement(AncestorJson(mAncestor));
  end;
end;

end.
