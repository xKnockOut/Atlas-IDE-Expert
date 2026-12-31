/// <summary>Stellt die Rechnungen von „Einrückung beim Tippen“ als IAtlasSmartIndentRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.SmartIndent als IAtlasSmartIndentRules für den
/// Editorteil bereit (#1827); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.Typing.Hosting.SmartIndent und .Hosting.Ghost.
/// </remarks>
unit Atlas.IDE.Editor.Typing.Providers.SmartIndent;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Typing.Contract.SmartIndent;

type
  TAtlasSmartIndentRules = class(TInterfacedObject, IAtlasSmartIndentRules)
  public
    /// <inheritdoc/>
    function Applies(const APreviousText: string): Boolean;
    /// <inheritdoc/>
    function IsSource(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces, AColumnOnly: Boolean): string;
      overload;
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces: Boolean;
      const AMode: string): string; overload;
    /// <inheritdoc/>
    function TypedBegin(const ALineText: string; ACursorIndex: Integer): Boolean;
    /// <inheritdoc/>
    function StillTyped(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine, ACursorIndex: Integer): Boolean;
    /// <inheritdoc/>
    function ReadAnswer(const AValue: TJSONValue; out AAnswer: TAtlasSmartIndentAnswer): Boolean;
    /// <inheritdoc/>
    function ReadColumn(const AValue: TJSONValue; out AColumn: Integer): Boolean;
    /// <inheritdoc/>
    function StillValid(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine, ACursorCharacter: Integer): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasSmartIndentRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.SmartIndent;

{ TAtlasSmartIndentRules }

class function TAtlasSmartIndentRules.New: IAtlasSmartIndentRules;
begin
  Result := TAtlasSmartIndentRules.Create;
end;

function TAtlasSmartIndentRules.Applies(const APreviousText: string): Boolean;
begin
  Result := TAtlasSmartIndent.Applies(APreviousText);
end;

function TAtlasSmartIndentRules.IsSource(const AFileName: string): Boolean;
begin
  Result := TAtlasSmartIndent.IsSource(AFileName);
end;

function TAtlasSmartIndentRules.Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces,
  AColumnOnly: Boolean): string;
begin
  Result := TAtlasSmartIndent.Arguments(AUri, ALine, ATabSize, AInsertSpaces, AColumnOnly);
end;

function TAtlasSmartIndentRules.Arguments(const AUri: string; ALine, ATabSize: Integer; AInsertSpaces: Boolean;
  const AMode: string): string;
begin
  Result := TAtlasSmartIndent.Arguments(AUri, ALine, ATabSize, AInsertSpaces, AMode);
end;

function TAtlasSmartIndentRules.TypedBegin(const ALineText: string; ACursorIndex: Integer): Boolean;
begin
  Result := TAtlasSmartIndent.TypedBegin(ALineText, ACursorIndex);
end;

function TAtlasSmartIndentRules.StillTyped(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine,
  ACursorIndex: Integer): Boolean;
begin
  Result := TAtlasSmartIndent.StillTyped(AAsked, ANow, ACursorLine, ACursorIndex);
end;

function TAtlasSmartIndentRules.ReadAnswer(const AValue: TJSONValue; out AAnswer: TAtlasSmartIndentAnswer): Boolean;
begin
  Result := TAtlasSmartIndent.ReadAnswer(AValue, AAnswer);
end;

function TAtlasSmartIndentRules.ReadColumn(const AValue: TJSONValue; out AColumn: Integer): Boolean;
begin
  Result := TAtlasSmartIndent.ReadColumn(AValue, AColumn);
end;

function TAtlasSmartIndentRules.StillValid(const AAsked, ANow: TAtlasSmartIndentAsked; ACursorLine,
  ACursorCharacter: Integer): Boolean;
begin
  Result := TAtlasSmartIndent.StillValid(AAsked, ANow, ACursorLine, ACursorCharacter);
end;

end.
