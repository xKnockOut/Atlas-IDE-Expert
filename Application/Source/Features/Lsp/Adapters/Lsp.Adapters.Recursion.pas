/// <summary>Befehl atlas.server.recursion (#623): Aufrufe auf Rekursionskreisen bis zu einer Tiefe für die
/// Rekursionssymbole im Editorrand des IDE-Plugins, dazu atlas.server.unitCalls (#2580): Aufrufe je Methode.</summary>
/// <remarks>Argumente: [uri, depth]
///   - depth: höchstens so viele Routinen auf einem Kreis
///     (editor.recursionMarkers.depth, Vorgabe 4, begrenzt auf 1..16).
/// Antwort (Zeilen und Zeichen ab 0 wie im Protokoll):
///   {"calls": [{"line": 12, "character": 4, "endCharacter": 11,
///               "text": "Speichern → Pruefen → Speichern",
///               "chain": [{"name": "TFoo.Speichern", "line": 30, "character": 15}, …]}]}
/// Befehl atlas.server.unitCalls (#2580): Aufrufe je Methode für die Ordnung
/// „Aufrufe“ der Gliederung, ein Durchgang für die ganze Unit.
/// Argumente: [uri]
/// Antwort: {"methods": [{"owner": "TFoo", "name": "Start", "line": 30,
///            "character": 15, "calls": ["BuildArguments", "LaunchProcess"]}]}
///   - calls: Methoden derselben Klasse in der Reihenfolge des ersten Aufrufs.
/// Die Analyse steht in Atlas.Common.Semantics.Recursion; der Text kommt aus
/// dem offenen Dokument oder von der Platte.</remarks>
unit Lsp.Adapters.Recursion;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Text einer Datei (offenes Dokument oder Platte); False, wenn sie fehlt.</summary>
  TLspRecursionReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  TLspRecursion = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.recursion';
    cUnitCallsCommand = 'atlas.server.unitCalls';
  private
    /// <summary>Quelle der Symbole je Datei (Projekt); nil = Vordefinitionen.</summary>
    FSourceOf: TPascalSourceFunc;
    FReadText: TLspRecursionReadText;
  public
    /// <summary>Befehl mit AReadText (Dateien lesen).</summary>
    constructor Create(const AReadText: TLspRecursionReadText; const ASourceOf: TPascalSourceFunc);
    /// <summary>Meldet beide Befehle nebenläufig an; sie lesen nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Führt den Befehl aus; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Führt atlas.server.unitCalls aus; der Aufrufer übernimmt das Ergebnis.</summary>
    function ExecuteUnitCalls(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Antwort für ATree (siehe Kopf der Unit).</summary>
    class function Json(ATree: TSyntaxTree; ADepth: Integer): TJSONObject; static;
    /// <summary>Antwort von atlas.server.unitCalls für ATree.</summary>
    class function UnitCallsJson(ATree: TSyntaxTree): TJSONObject; static;
  end;

implementation

uses
  Atlas.Common.Semantics.Recursion,
  System.Generics.Collections,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.TreeCache;

{ TLspRecursion }

constructor TLspRecursion.Create(const AReadText: TLspRecursionReadText; const ASourceOf: TPascalSourceFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FReadText := AReadText;
end;

procedure TLspRecursion.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
  ARegistrar.RegisterConcurrent(cUnitCallsCommand, ExecuteUnitCalls);
end;

function TLspRecursion.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mFileName, mText: string;
  mDepth: Integer;
  mTree: TSyntaxTree;
begin
  mFileName := '';
  mDepth := TRecursionAnalysis.cDefaultDepth;
  if (AArguments <> nil) and (AArguments.Count > 0) and (AArguments.Items[0] is TJSONString) then
  begin
    mFileName := TDocumentUris.ToPath(AArguments.Items[0].Value);
  end;
  if (AArguments <> nil) and (AArguments.Count > 1) and (AArguments.Items[1] is TJSONNumber) then
  begin
    mDepth := TJSONNumber(AArguments.Items[1]).AsInt;
  end;
  if (mFileName = '') or not Assigned(FReadText) or not FReadText(mFileName, mText) then
  begin
    Result := TJSONObject.Create(TJSONPair.Create('calls', TJSONArray.Create));
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(mFileName, mText, FSourceOf);
  try
    Result := Json(mTree, mDepth);
  finally
    mTree.Free;
  end;
end;

function TLspRecursion.ExecuteUnitCalls(const AArguments: TJSONArray): TJSONValue;
var
  mFileName, mText: string;
  mTree: TSyntaxTree;
begin
  mFileName := '';
  if (AArguments <> nil) and (AArguments.Count > 0) and (AArguments.Items[0] is TJSONString) then
  begin
    mFileName := TDocumentUris.ToPath(AArguments.Items[0].Value);
  end;
  if (mFileName = '') or not Assigned(FReadText) or not FReadText(mFileName, mText) then
  begin
    Result := TJSONObject.Create(TJSONPair.Create('methods', TJSONArray.Create));
    Exit;
  end;
  mTree := TSyntaxTreeCache.ParseFile(mFileName, mText, FSourceOf);
  try
    Result := UnitCallsJson(mTree);
  finally
    mTree.Free;
  end;
end;

class function TLspRecursion.UnitCallsJson(ATree: TSyntaxTree): TJSONObject;
var
  mMethods, mCallees: TJSONArray;
  mItem: TJSONObject;
  mCalls: TMemberCalls;
  mCallee: string;
begin
  Result := TJSONObject.Create;
  mMethods := TJSONArray.Create;
  Result.AddPair('methods', mMethods);
  for mCalls in TRecursionAnalysis.MemberCalls(ATree) do
  begin
    mItem := TJSONObject.Create;
    mMethods.AddElement(mItem);
    mItem.AddPair('owner', mCalls.Owner);
    mItem.AddPair('name', mCalls.Name);
    mItem.AddPair('line', TJSONNumber.Create(mCalls.Range.StartPos.Line));
    mItem.AddPair('character', TJSONNumber.Create(mCalls.Range.StartPos.Character));
    mCallees := TJSONArray.Create;
    mItem.AddPair('calls', mCallees);
    for mCallee in mCalls.Callees do
    begin
      mCallees.Add(mCallee);
    end;
  end;
end;

class function TLspRecursion.Json(ATree: TSyntaxTree; ADepth: Integer): TJSONObject;
var
  mCalls, mChain: TJSONArray;
  mItem, mStep: TJSONObject;
  mCall: TRecursiveCall;
  mLink: TRecursionStep;
begin
  Result := TJSONObject.Create;
  mCalls := TJSONArray.Create;
  Result.AddPair('calls', mCalls);
  for mCall in TRecursionAnalysis.Calls(ATree, ADepth) do
  begin
    mItem := TJSONObject.Create;
    mCalls.AddElement(mItem);
    mItem.AddPair('line', TJSONNumber.Create(mCall.Range.StartPos.Line));
    mItem.AddPair('character', TJSONNumber.Create(mCall.Range.StartPos.Character));
    mItem.AddPair('endCharacter', TJSONNumber.Create(mCall.Range.EndPos.Character));
    mItem.AddPair('text', TRecursionAnalysis.ChainText(mCall));
    mChain := TJSONArray.Create;
    mItem.AddPair('chain', mChain);
    for mLink in mCall.Chain do
    begin
      mStep := TJSONObject.Create;
      mChain.AddElement(mStep);
      mStep.AddPair('name', mLink.Name);
      mStep.AddPair('line', TJSONNumber.Create(mLink.Range.StartPos.Line));
      mStep.AddPair('character', TJSONNumber.Create(mLink.Range.StartPos.Character));
    end;
  end;
end;

end.
