/// <summary>Zweigziele einer Unit für die Zweigabdeckung des Plugins (#2617); die Logik steht in
/// Atlas.Common.Testing.Branches, den Text liefert die Shell.</summary>
/// <remarks>
/// Zweigziele einer Unit für die Zweigabdeckung des Plugins (#2617). Logik in Atlas.Common.Testing.Branches; den
/// Text (offenes Dokument vor der Platte) liefert die Shell.
///
/// Befehl atlas.server.branches [uri, optionen?]; optionen ist ein Objekt mit
///   defines     Symbole der aktiven Zweige (DCC_Define des Projekts); fehlt = Vordefinitionen
/// Antwort: uri, count und branches: je Verzweigung kind ("if", "case", "while", "repeat"), line und character
/// (0-basiert, Schlüsselwort) und targets mit side ("then", "else", "case", "caseElse", "body"), line (erste
/// Anweisung der Seite), implicit (else-Seite aus der Anweisung hinter dem if) und exclusive (die Zeile enthält
/// nur Code dieser Seite: Ein Zeilenbericht sagt, ob die Seite lief).</remarks>
unit Lsp.Branches;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Testing.Branches,
  Lsp.Commands;

type
  TLspBranches = class
  public const
    cCommand = 'atlas.server.branches';
  public
    /// <summary>Meldet den Befehl an (nebenläufig: liest nur).</summary>
    class procedure Attach(ACommands: TLspCommands; const AReadText: TDocumentReadText); static;
    /// <summary>Antwort für APoints der Unit AUri; der Aufrufer übernimmt das Objekt.</summary>
    class function ToJson(const AUri: string; const APoints: TArray<TBranchPoint>): TJSONObject; static;
    /// <summary>Befehl mit dem Text des Dokuments AArguments[0].</summary>
    class function Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText): TJSONValue; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Lsp.TestCases;

{$SCOPEDENUMS ON}

type
  TLspBranchesText = (NeedsUri, NotReadable);

const
  cTexts: array[TLspBranchesText] of TAtlasText = (
    (De: '%s braucht eine URI'; En: '%s needs a URI'),
    (De: '%s ist nicht lesbar'; En: '%s cannot be read'));

{$SCOPEDENUMS OFF}

{ TLspBranches }

class procedure TLspBranches.Attach(ACommands: TLspCommands; const AReadText: TDocumentReadText);
begin
  TLspTestCases.AttachReading(ACommands, cCommand, Execute, AReadText);
end;

function TargetJson(const ATarget: TBranchTarget): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('side', TBranches.SideName(ATarget.Side));
  Result.AddPair('line', TJSONNumber.Create(ATarget.Line));
  Result.AddPair('implicit', TJSONBool.Create(ATarget.Implicit));
  Result.AddPair('exclusive', TJSONBool.Create(ATarget.Exclusive));
end;

function PointJson(const APoint: TBranchPoint): TJSONObject;
var
  mTargets: TJSONArray;
  mTarget: TBranchTarget;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', TBranches.KindName(APoint.Kind));
  Result.AddPair('line', TJSONNumber.Create(APoint.Line));
  Result.AddPair('character', TJSONNumber.Create(APoint.Character));
  mTargets := TJSONArray.Create;
  Result.AddPair('targets', mTargets);
  for mTarget in APoint.Targets do
  begin
    mTargets.AddElement(TargetJson(mTarget));
  end;
end;

class function TLspBranches.ToJson(const AUri: string; const APoints: TArray<TBranchPoint>): TJSONObject;
var
  mBranches: TJSONArray;
  mPoint: TBranchPoint;
begin
  Result := TJSONObject.Create;
  Result.AddPair('uri', AUri);
  Result.AddPair('count', TJSONNumber.Create(Length(APoints)));
  mBranches := TJSONArray.Create;
  Result.AddPair('branches', mBranches);
  for mPoint in APoints do
  begin
    mBranches.AddElement(PointJson(mPoint));
  end;
end;

class function TLspBranches.Execute(const AArguments: TJSONArray; const AReadText: TDocumentReadText): TJSONValue;
var
  mUri, mText: string;
  mDefines: TArray<string>;
  mTree: TSyntaxTree;
  mProcessed: TPreprocessorResult;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONString) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspBranchesText.NeedsUri].Fmt([cCommand]));
  end;
  mUri := AArguments.Items[0].Value;
  mDefines := nil;
  if (AArguments.Count > 1) and (AArguments.Items[1] is TJSONObject) then
  begin
    mDefines := TJsonRead.Strings(TJSONObject(AArguments.Items[1]), 'defines');
  end;
  if not AReadText(mUri, mText) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspBranchesText.NotReadable].Fmt([mUri]));
  end;
  mTree := TSyntaxTreeCache.ParseActive(mText, TPascalPreprocessor.EditorOptions(mDefines), nil, mProcessed);
  try
    Result := ToJson(mUri, TBranches.Collect(mTree));
  finally
    mTree.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Branches', cTexts);

end.
