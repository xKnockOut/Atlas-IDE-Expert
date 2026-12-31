/// <summary>Stellt die Rechnungen zum Typ des Ausdrucks als IAtlasExpressionTypeAnswers für den Editorteil
/// bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.ExpressionType.Internals.Answer als IAtlasExpressionTypeAnswers für den
/// Editorteil bereit (#689); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.ExpressionType.Hosting.Command.</remarks>
unit Atlas.IDE.Editor.ExpressionType.Providers.Answer;

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.ExpressionType.Contract;

type
  TAtlasExpressionTypeAnswers = class(TInterfacedObject, IAtlasExpressionTypeAnswers)
  public
    /// <inheritdoc/>
    function Arguments(const AUri: string; const ARange: TLspRange; AExpand, AConversions,
      AConstValue: Boolean): string;
    /// <inheritdoc/>
    function Read(const AAnswer: TJSONValue; out AInfo: TAtlasExpressionTypeInfo): Boolean;
    /// <inheritdoc/>
    function Rows(const AInfo: TAtlasExpressionTypeInfo; const ATexts: TAtlasExpressionTypeTexts;
      ARadix: Boolean): TArray<TAtlasExpressionTypeRow>;
    /// <inheritdoc/>
    procedure NextRequest(const AShown: TAtlasExpressionTypeShown; const AFileName, AText: string;
      const ASelection: TLspRange; out ARange: TLspRange; out AExpand: Boolean);
    /// <inheritdoc/>
    function KeepShown(AExpand: Boolean; const AInfo: TAtlasExpressionTypeInfo): Boolean;
    /// <inheritdoc/>
    function SpanOnLine(const ARange: TLspRange; ALine, ALength: Integer; out ASpan: TAtlasExpressionTypeSpan): Boolean;
    /// <inheritdoc/>
    function Handles(const AFileName: string): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasExpressionTypeAnswers; static;
  end;

implementation

uses
  Atlas.IDE.Editor.ExpressionType.Internals.Answer;

{ TAtlasExpressionTypeAnswers }

class function TAtlasExpressionTypeAnswers.New: IAtlasExpressionTypeAnswers;
begin
  Result := TAtlasExpressionTypeAnswers.Create;
end;

function TAtlasExpressionTypeAnswers.Arguments(const AUri: string; const ARange: TLspRange; AExpand, AConversions,
  AConstValue: Boolean): string;
begin
  Result := TAtlasExpressionType.Arguments(AUri, ARange, AExpand, AConversions, AConstValue);
end;

function TAtlasExpressionTypeAnswers.Read(const AAnswer: TJSONValue; out AInfo: TAtlasExpressionTypeInfo): Boolean;
begin
  Result := TAtlasExpressionType.Read(AAnswer, AInfo);
end;

function TAtlasExpressionTypeAnswers.Rows(const AInfo: TAtlasExpressionTypeInfo;
  const ATexts: TAtlasExpressionTypeTexts; ARadix: Boolean): TArray<TAtlasExpressionTypeRow>;
begin
  Result := TAtlasExpressionType.Rows(AInfo, ATexts, ARadix);
end;

procedure TAtlasExpressionTypeAnswers.NextRequest(const AShown: TAtlasExpressionTypeShown; const AFileName,
  AText: string; const ASelection: TLspRange; out ARange: TLspRange; out AExpand: Boolean);
begin
  TAtlasExpressionType.NextRequest(AShown, AFileName, AText, ASelection, ARange, AExpand);
end;

function TAtlasExpressionTypeAnswers.KeepShown(AExpand: Boolean; const AInfo: TAtlasExpressionTypeInfo): Boolean;
begin
  Result := TAtlasExpressionType.KeepShown(AExpand, AInfo);
end;

function TAtlasExpressionTypeAnswers.SpanOnLine(const ARange: TLspRange; ALine, ALength: Integer;
  out ASpan: TAtlasExpressionTypeSpan): Boolean;
begin
  Result := TAtlasExpressionType.SpanOnLine(ARange, ALine, ALength, ASpan);
end;

function TAtlasExpressionTypeAnswers.Handles(const AFileName: string): Boolean;
begin
  Result := TAtlasExpressionType.Handles(AFileName);
end;

end.
