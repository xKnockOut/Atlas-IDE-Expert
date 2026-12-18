/// <summary>Adapter zwischen Mcp und Rules: fix_findings holt die Sammelkorrektur der Prüfregeln.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und Rules: fix_findings holt die Sammelkorrektur über IMcpBulkFix, Rules bietet sie über
/// IRuleBulkFix an. Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts. Andere Dateien, die eine Datei
/// mit ändert (.dproj zur .dpr), werden eigene Einträge vor ihr (ohne Diff, der steht bei der Datei): Die
/// Projektdatei kommt so vor der .dpr an die Reihe, wie beim Anwenden im Plugin.</remarks>
unit Adapters.Mcp.BulkFix;

interface

uses
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.BulkFix,
  Rules.Contract.Api;

type
  TMcpBulkFixAdapter = class(TInterfacedObject, IMcpBulkFix)
  private
    FBulkFix: IRuleBulkFix;
  public
    /// <summary>Adapter um die Sammelkorrektur ABulkFix der Prüfregeln.</summary>
    constructor Create(const ABulkFix: IRuleBulkFix);
    /// <inheritdoc/>
    function Run(const AFiles: TArray<TMcpFixInput>; const AFixRules: TArray<string>; const AMinConfidence: string;
      const ASettings: TServerSettings; out ARun: TMcpFixRun; out AError: string): Boolean;
  end;

implementation

{ TMcpBulkFixAdapter }

constructor TMcpBulkFixAdapter.Create(const ABulkFix: IRuleBulkFix);
begin
  inherited Create;
  FBulkFix := ABulkFix;
end;

function TMcpBulkFixAdapter.Run(const AFiles: TArray<TMcpFixInput>; const AFixRules: TArray<string>;
  const AMinConfidence: string; const ASettings: TServerSettings; out ARun: TMcpFixRun; out AError: string): Boolean;
var
  mInputs: TArray<TRuleBulkFixInput>;
  mRun: TRuleBulkFixRun;
  mIndex: Integer;
  mOutput: TRuleBulkFixOutput;
  mOther: TRuleBulkFixOther;
  mFile: TMcpFixOutput;
begin
  ARun := Default(TMcpFixRun);
  mInputs := nil;
  SetLength(mInputs, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mInputs[mIndex].FileName := AFiles[mIndex].FileName;
    mInputs[mIndex].RelativePath := AFiles[mIndex].RelativePath;
    mInputs[mIndex].Text := AFiles[mIndex].Text;
  end;
  Result := FBulkFix.Run(mInputs, AFixRules, AMinConfidence, ASettings, mRun, AError);
  if not Result then
  begin
    Exit;
  end;
  for mOutput in mRun.Files do
  begin
    for mOther in mOutput.Others do
    begin
      mFile := Default(TMcpFixOutput);
      mFile.FileName := mOther.FileName;
      mFile.OldText := mOther.OldText;
      mFile.NewText := mOther.NewText;
      mFile.Changed := True;
      ARun.Files := ARun.Files + [mFile];
    end;
    mFile := Default(TMcpFixOutput);
    mFile.FileName := mOutput.FileName;
    mFile.OldText := mOutput.OldText;
    mFile.NewText := mOutput.NewText;
    mFile.Changed := mOutput.Changed;
    mFile.Diff := mOutput.Diff;
    ARun.Files := ARun.Files + [mFile];
  end;
  ARun.PreviewSummary := mRun.PreviewSummary;
  ARun.WrittenSummary := mRun.WrittenSummary;
end;

end.
