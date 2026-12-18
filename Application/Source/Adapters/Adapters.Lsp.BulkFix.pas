/// <summary>Adapter zwischen Rules und Lsp: atlas.server.fixFindings holt die Sammelkorrektur der Prüfregeln.</summary>
/// <remarks>
/// Host-Adapter zwischen Rules und Lsp: atlas.server.fixFindings fragt ILspBulkFix; die Sammelkorrektur liefern die
/// Prüfregeln über IRuleWorkspaceBulkFix. Erzeugt nur in Shell.Composition.*; kennt nur die beiden Contracts.</remarks>
unit Adapters.Lsp.BulkFix;

interface

uses
  Lsp.Contract,
  Rules.Contract.Api;

type
  /// <summary>ILspBulkFix über die API der Prüfregeln.</summary>
  TLspBulkFixAdapter = class(TInterfacedObject, ILspBulkFix)
  private
    FBulkFix: IRuleWorkspaceBulkFix;
  public
    /// <summary>Adapter um die Sammelkorrektur ABulkFix der Prüfregeln.</summary>
    constructor Create(const ABulkFix: IRuleWorkspaceBulkFix);
    /// <inheritdoc/>
    function Run(const AFileNames: TArray<string>; const AFixRules: TArray<string>; const AMinConfidence: string;
      AIgnoreBaseline: Boolean; out ARun: TLspBulkFixRun; out AError: string): Boolean;
    /// <summary>Adapter über ABulkFix; nil ohne.</summary>
    class function Wrap(const ABulkFix: IRuleWorkspaceBulkFix): ILspBulkFix; static;
  end;

implementation

/// <summary>Ergebnis einer Datei für den Sprachserver.</summary>
function FileOf(const AOutput: TRuleBulkFixOutput): TLspBulkFixFile;
var
  mIndex: Integer;
begin
  Result := Default(TLspBulkFixFile);
  Result.FileName := AOutput.FileName;
  Result.OldText := AOutput.OldText;
  Result.NewText := AOutput.NewText;
  Result.Changed := AOutput.Changed;
  Result.Rejected := AOutput.Rejected;
  Result.Cycle := AOutput.Cycle;
  Result.FixCount := AOutput.FixCount;
  SetLength(Result.Applied, Length(AOutput.Applied));
  for mIndex := 0 to High(AOutput.Applied) do
  begin
    Result.Applied[mIndex].RuleId := AOutput.Applied[mIndex].RuleId;
    Result.Applied[mIndex].Count := AOutput.Applied[mIndex].Count;
  end;
  Result.Diff := AOutput.Diff;
  SetLength(Result.Others, Length(AOutput.Others));
  for mIndex := 0 to High(AOutput.Others) do
  begin
    Result.Others[mIndex].FileName := AOutput.Others[mIndex].FileName;
    Result.Others[mIndex].OldText := AOutput.Others[mIndex].OldText;
    Result.Others[mIndex].NewText := AOutput.Others[mIndex].NewText;
  end;
end;

constructor TLspBulkFixAdapter.Create(const ABulkFix: IRuleWorkspaceBulkFix);
begin
  inherited Create;
  FBulkFix := ABulkFix;
end;

function TLspBulkFixAdapter.Run(const AFileNames: TArray<string>; const AFixRules: TArray<string>;
  const AMinConfidence: string; AIgnoreBaseline: Boolean; out ARun: TLspBulkFixRun; out AError: string): Boolean;
var
  mRun: TRuleBulkFixRun;
  mIndex: Integer;
begin
  ARun := Default(TLspBulkFixRun);
  Result := FBulkFix.Run(AFileNames, AFixRules, AMinConfidence, AIgnoreBaseline, mRun, AError);
  if not Result then
  begin
    Exit;
  end;
  SetLength(ARun.Files, Length(mRun.Files));
  for mIndex := 0 to High(mRun.Files) do
  begin
    ARun.Files[mIndex] := FileOf(mRun.Files[mIndex]);
  end;
  ARun.Summary := mRun.PreviewSummary;
end;

class function TLspBulkFixAdapter.Wrap(const ABulkFix: IRuleWorkspaceBulkFix): ILspBulkFix;
begin
  Result := nil;
  if ABulkFix <> nil then
  begin
    Result := TLspBulkFixAdapter.Create(ABulkFix);
  end;
end;

end.
