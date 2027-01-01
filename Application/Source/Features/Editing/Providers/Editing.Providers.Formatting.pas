/// <summary>Umsetzung von IEditingFormatting über TFormatCheck.Run und TFormatStyles.Resolve.</summary>
unit Editing.Providers.Formatting;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Formatting.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Contract.Formatting;

type
  TEditingFormattingProvider = class(TInterfacedObject, IEditingFormatting)
  public
    /// <inheritdoc/>
    function Check(const ARequest: TEditingFormatRequest): TEditingFormatResult;
    /// <inheritdoc/>
    function Run(const AText: string; const AStyle: TFormatStyle; const AScope: TFormatScope;
      const ASource: TPascalSource): TFormatOutcome;
    /// <inheritdoc/>
    function StyleOf(const AFileName: string; const AConfigured: TFormatStyle): TFormatStyle;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Formatting.EditorConfig,
  Editing.Internals.FormatCheck;

/// <summary>.editorconfig (immer UTF-8) von der Platte; False, wenn es die Datei nicht gibt oder sie
/// nicht lesbar ist.</summary>
function ReadConfigFile: TEditorConfigReadFile;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := FileExists(AFileName) and TFileEncoding.TryLoadText(AFileName, nil, AText);
    end;
end;

function ScopeOf(const ARequest: TEditingFormatRequest): TFormatScope;
begin
  if ARequest.WholeFile then
  begin
    Exit(TFormatScope.All);
  end;
  Result := TFormatScope.Lines([TFormatLineSpan.Create(ARequest.FirstLine, ARequest.LastLine)]);
end;

{ TEditingFormattingProvider }

function TEditingFormattingProvider.Check(const ARequest: TEditingFormatRequest): TEditingFormatResult;
var
  mOutcome: TFormatOutcome;
  mIndex: Integer;
begin
  mOutcome := Run(ARequest.Text, ARequest.Style, ScopeOf(ARequest), ARequest.Source);
  Result := Default(TEditingFormatResult);
  Result.Formatted := mOutcome.Formatted;
  Result.Changed := mOutcome.Changed;
  Result.HasSyntaxError := mOutcome.HasSyntaxError;
  Result.SyntaxErrorLine := mOutcome.SyntaxError.StartPos.Line;
  Result.SyntaxErrorMessage := mOutcome.SyntaxError.Message;
  Result.Stable := mOutcome.Stable;
  SetLength(Result.Deviations, Length(mOutcome.Deviations));
  for mIndex := 0 to High(mOutcome.Deviations) do
  begin
    Result.Deviations[mIndex].Line := mOutcome.Deviations[mIndex].Line;
    Result.Deviations[mIndex].Message := mOutcome.Deviations[mIndex].Message;
  end;
end;

function TEditingFormattingProvider.Run(const AText: string; const AStyle: TFormatStyle; const AScope: TFormatScope;
  const ASource: TPascalSource): TFormatOutcome;
begin
  Result := TFormatCheck.Run(AText, AStyle, AScope, TPascalPreprocessor.SourceOptions(ASource));
end;

function TEditingFormattingProvider.StyleOf(const AFileName: string; const AConfigured: TFormatStyle): TFormatStyle;
begin
  Result := TFormatStyles.Resolve(nil, AFileName, AConfigured, ReadConfigFile());
end;

end.
