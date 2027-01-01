/// <summary>Prüfung einer Datei für die Baseline mit den Regeln des Editors.</summary>
/// <remarks>
/// Host-Rolle Adapters: setzt ILspBaselineCheckSource aus Lsp.Contract.Baseline mit den Prüfungen von Rules um (#97).
/// </remarks>
unit Adapters.Lsp.BaselineCheck;

interface

uses
  Atlas.Common.Documents.Contract,
  Lsp.Contract.Baseline,
  Rules.Contract.CheckContext,
  Rules.Contract.Checks;

type
  /// <summary>Prüft eine Datei wie der Editor: Text aus dem Editor, Regelumfeld der Datei.</summary>
  TLspBaselineCheckAdapter = class(TInterfacedObject, ILspBaselineCheckSource)
  private
    FReadText: TDocumentReadText;
    FContextFor: TRuleContextProvider;
    FChecks: IRuleChecks;
  public
    /// <summary>Prüfung mit AChecks; Text über AReadText, Regelumfeld über AContextFor.</summary>
    constructor Create(const AReadText: TDocumentReadText; const AContextFor: TRuleContextProvider;
      const AChecks: IRuleChecks);
    /// <inheritdoc/>
    function CheckFor(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

{ TLspBaselineCheckAdapter }

constructor TLspBaselineCheckAdapter.Create(const AReadText: TDocumentReadText;
  const AContextFor: TRuleContextProvider; const AChecks: IRuleChecks);
begin
  inherited Create;
  FReadText := AReadText;
  FContextFor := AContextFor;
  FChecks := AChecks;
end;

function TLspBaselineCheckAdapter.CheckFor(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mExtension: string;
begin
  ACheck := Default(TLspBaselineCheck);
  mExtension := LowerCase(ExtractFileExt(AFileName));
  Result := ((mExtension = '.pas') or (mExtension = '.dpr') or (mExtension = '.dpk')) and
    FReadText(AFileName, ACheck.Text) and FContextFor(TDocumentUris.FromPath(AFileName), mContext) and
    (mContext.RelativePath <> '');
  if not Result then
  begin
    Exit;
  end;
  ACheck.RelativePath := mContext.RelativePath;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, ACheck.Text, mContext.Services.SourceOf);
  try
    ACheck.Findings := FChecks.Findings(mContext, ACheck.Text, TSyntaxTree.HandleOf(mTree));
  finally
    mTree.Free;
  end;
end;

end.
