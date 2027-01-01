/// <summary>Anweisungsdateien für KI-Assistenten mit den eingebauten Regeln (IRuleInstructionFiles).</summary>
unit Rules.Providers.InstructionFiles;

interface

uses
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Rules.Contract.Instructions;

type
  /// <summary>IRuleInstructionFiles über die Dateizugriffe des Hosts.</summary>
  TRuleInstructionFilesProvider = class(TInterfacedObject, IRuleInstructionFiles)
  private
    FRead: TRuleInstructionsRead;
    FWrite: TRuleInstructionsWrite;
  public
    /// <summary>Liest Dateien über ARead und schreibt sie über AWrite.</summary>
    constructor Create(const ARead: TRuleInstructionsRead; const AWrite: TRuleInstructionsWrite);
    /// <inheritdoc/>
    function Run(const ARoot: string; const ASettings: TServerSettings; const ALanguage: string;
      AWrite: Boolean): TArray<TInstructionsFile>;
    /// <inheritdoc/>
    function WriteRequested(const AArguments: TJSONArray): Boolean;
    /// <inheritdoc/>
    function UriOf(const AArguments: TJSONArray): string;
    /// <inheritdoc/>
    function ToJson(const AFiles: TArray<TInstructionsFile>): TJSONObject;
    /// <inheritdoc/>
    function StaleCount(const AFiles: TArray<TInstructionsFile>): Integer;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin,
  Rules.Internals.InstructionFiles;

{ TRuleInstructionFilesProvider }

constructor TRuleInstructionFilesProvider.Create(const ARead: TRuleInstructionsRead;
  const AWrite: TRuleInstructionsWrite);
begin
  inherited Create;
  FRead := ARead;
  FWrite := AWrite;
end;

function TRuleInstructionFilesProvider.Run(const ARoot: string; const ASettings: TServerSettings;
  const ALanguage: string; AWrite: Boolean): TArray<TInstructionsFile>;
var
  mInstructions: TRuleInstructionFiles;
  mLanguage: TTextLanguage;
begin
  TAtlasLocale.TryParse(ALanguage, mLanguage);
  mInstructions := TRuleInstructionFiles.Create(FRead, FWrite);
  try
    Result := mInstructions.Run(ARoot, ASettings, BuiltinRules, mLanguage, AWrite);
  finally
    mInstructions.Free;
  end;
end;

function TRuleInstructionFilesProvider.WriteRequested(const AArguments: TJSONArray): Boolean;
begin
  Result := TRuleInstructionFiles.WriteRequested(AArguments);
end;

function TRuleInstructionFilesProvider.UriOf(const AArguments: TJSONArray): string;
begin
  Result := TRuleInstructionFiles.UriOf(AArguments);
end;

function TRuleInstructionFilesProvider.ToJson(const AFiles: TArray<TInstructionsFile>): TJSONObject;
begin
  Result := TRuleInstructionFiles.ToJson(AFiles);
end;

function TRuleInstructionFilesProvider.StaleCount(const AFiles: TArray<TInstructionsFile>): Integer;
begin
  Result := TRuleInstructionFiles.StaleCount(AFiles);
end;

end.
