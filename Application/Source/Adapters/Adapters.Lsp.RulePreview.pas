/// <summary>Adapter zwischen Rules und Lsp: Probelauf einer Regel für atlas.server.rulePreview und
/// atlas.baselineRule.</summary>
/// <remarks>
/// Host-Adapter zwischen Rules und Lsp: atlas.server.rulePreview und atlas.baselineRule fragen ILspRulePreview; den
/// Probelauf liefern die Prüfregeln über IRuleWorkspacePreview (#2602). Erzeugt nur in Shell.Composition.*; kennt nur
/// die beiden Contracts.</remarks>
unit Adapters.Lsp.RulePreview;

interface

uses
  Lsp.Contract,
  Rules.Contract.Api;

type
  /// <summary>ILspRulePreview über die API der Prüfregeln.</summary>
  TLspRulePreviewAdapter = class(TInterfacedObject, ILspRulePreview)
  private
    FPreview: IRuleWorkspacePreview;
  public
    /// <summary>Adapter um den Probelauf APreview der Prüfregeln.</summary>
    constructor Create(const APreview: IRuleWorkspacePreview);
    /// <inheritdoc/>
    function Preview(const AFileName, ARuleId, AEntryJson: string; out AFile: TLspRulePreviewFile;
      out AError: string): Boolean;
    /// <inheritdoc/>
    function Findings(const AFileName, ARuleId, AEntryJson: string; out AResult: TLspRuleOverlayFindings;
      out AError: string): Boolean;
    /// <summary>Adapter über APreview; nil ohne.</summary>
    class function Wrap(const APreview: IRuleWorkspacePreview): ILspRulePreview; static;
  end;

implementation

constructor TLspRulePreviewAdapter.Create(const APreview: IRuleWorkspacePreview);
begin
  inherited Create;
  FPreview := APreview;
end;

function TLspRulePreviewAdapter.Preview(const AFileName, ARuleId, AEntryJson: string;
  out AFile: TLspRulePreviewFile; out AError: string): Boolean;
var
  mFile: TRulePreviewFile;
  mIndex: Integer;
begin
  AFile := Default(TLspRulePreviewFile);
  Result := FPreview.Preview(AFileName, ARuleId, AEntryJson, mFile, AError);
  if not Result then
  begin
    Exit;
  end;
  AFile.Checked := mFile.Checked;
  AFile.Before := mFile.Before;
  AFile.After := mFile.After;
  AFile.Fixable := mFile.Fixable;
  AFile.InTests := mFile.InTests;
  AFile.InBaseline := mFile.InBaseline;
  SetLength(AFile.Samples, Length(mFile.Samples));
  for mIndex := 0 to High(mFile.Samples) do
  begin
    AFile.Samples[mIndex].FileName := mFile.Samples[mIndex].FileName;
    AFile.Samples[mIndex].Range := mFile.Samples[mIndex].Range;
    AFile.Samples[mIndex].Message := mFile.Samples[mIndex].Message;
  end;
end;

function TLspRulePreviewAdapter.Findings(const AFileName, ARuleId, AEntryJson: string;
  out AResult: TLspRuleOverlayFindings; out AError: string): Boolean;
var
  mResult: TRuleOverlayFindings;
begin
  AResult := Default(TLspRuleOverlayFindings);
  Result := FPreview.Findings(AFileName, ARuleId, AEntryJson, mResult, AError);
  if not Result then
  begin
    Exit;
  end;
  AResult.Checked := mResult.Checked;
  AResult.RelativePath := mResult.RelativePath;
  AResult.Text := mResult.Text;
  AResult.Findings := mResult.Findings;
end;

class function TLspRulePreviewAdapter.Wrap(const APreview: IRuleWorkspacePreview): ILspRulePreview;
begin
  Result := nil;
  if APreview <> nil then
  begin
    Result := TLspRulePreviewAdapter.Create(APreview);
  end;
end;

end.
