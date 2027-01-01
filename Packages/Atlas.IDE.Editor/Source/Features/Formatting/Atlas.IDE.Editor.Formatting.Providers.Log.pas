/// <summary>IAtlasFormatLog über die Texte in Atlas.IDE.Editor.Formatting.Internals.Log.</summary>
/// <remarks>Die Composition des Features reicht die Instanz dem Hosting.</remarks>
unit Atlas.IDE.Editor.Formatting.Providers.Log;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Formatting.Contract;

type
  /// <summary>Protokollzeilen beim Formatieren über die Internals.</summary>
  TAtlasFormatLogProvider = class(TInterfacedObject, IAtlasFormatLog)
  public
    /// <summary>Neue Instanz als Interface.</summary>
    class function New: IAtlasFormatLog; static;
    /// <inheritdoc/>
    function Request(ABlockValid: Boolean; ABlockSize: Integer; const ASelection: TLspRange): string;
    /// <inheritdoc/>
    function Answer(const AEdits: TArray<TLspTextEdit>; const ASelection: TLspRange): string;
  end;

implementation

uses
  Atlas.IDE.Editor.Formatting.Internals.Log;

{ TAtlasFormatLogProvider }

class function TAtlasFormatLogProvider.New: IAtlasFormatLog;
begin
  Result := TAtlasFormatLogProvider.Create;
end;

function TAtlasFormatLogProvider.Request(ABlockValid: Boolean; ABlockSize: Integer;
  const ASelection: TLspRange): string;
begin
  Result := TAtlasFormatLog.Request(ABlockValid, ABlockSize, ASelection);
end;

function TAtlasFormatLogProvider.Answer(const AEdits: TArray<TLspTextEdit>; const ASelection: TLspRange): string;
begin
  Result := TAtlasFormatLog.Answer(AEdits, ASelection);
end;

end.
