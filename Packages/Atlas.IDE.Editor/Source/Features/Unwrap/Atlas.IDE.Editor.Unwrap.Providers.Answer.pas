/// <summary>Stellt die Rechnungen von Atlas.IDE.Editor.Unwrap.Internals.Answer als IAtlasUnwrapAnswers
/// bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Unwrap.Internals.Answer als IAtlasUnwrapAnswers für den Editorteil bereit
/// (#657); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Unwrap.Hosting.Command.</remarks>
unit Atlas.IDE.Editor.Unwrap.Providers.Answer;

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Unwrap.Contract;

type
  TAtlasUnwrapAnswers = class(TInterfacedObject, IAtlasUnwrapAnswers)
  public
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine, ACharacter, AIndentWidth: Integer): string;
    /// <inheritdoc/>
    function ReadEntries(const AAnswer: TJSONValue): TArray<TAtlasUnwrapEntry>;
    /// <inheritdoc/>
    function SingleEntry(const AEntries: TArray<TAtlasUnwrapEntry>): Boolean;
    /// <inheritdoc/>
    function NextAvailable(const AEntries: TArray<TAtlasUnwrapEntry>; AFrom, ADelta: Integer): Integer;
    /// <inheritdoc/>
    function SpansOnLine(const AEntry: TAtlasUnwrapEntry; ALine: Integer): TArray<TAtlasUnwrapSpan>;
    /// <inheritdoc/>
    function LineSpan(const AEntry: TAtlasUnwrapEntry; out AFirst, ALast: Integer): Boolean;
    /// <inheritdoc/>
    function EditOf(const AEntry: TAtlasUnwrapEntry; const AFileName: string): TLspWorkspaceEdit;
    /// <inheritdoc/>
    function Handles(const AFileName: string): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasUnwrapAnswers; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Unwrap.Internals.Answer;

{ TAtlasUnwrapAnswers }

class function TAtlasUnwrapAnswers.New: IAtlasUnwrapAnswers;
begin
  Result := TAtlasUnwrapAnswers.Create;
end;

function TAtlasUnwrapAnswers.Arguments(const AUri: string; ALine, ACharacter, AIndentWidth: Integer): string;
begin
  Result := TAtlasUnwrap.Arguments(AUri, ALine, ACharacter, AIndentWidth);
end;

function TAtlasUnwrapAnswers.ReadEntries(const AAnswer: TJSONValue): TArray<TAtlasUnwrapEntry>;
begin
  Result := TAtlasUnwrap.ReadEntries(AAnswer);
end;

function TAtlasUnwrapAnswers.SingleEntry(const AEntries: TArray<TAtlasUnwrapEntry>): Boolean;
begin
  Result := TAtlasUnwrap.SingleEntry(AEntries);
end;

function TAtlasUnwrapAnswers.NextAvailable(const AEntries: TArray<TAtlasUnwrapEntry>; AFrom, ADelta: Integer): Integer;
begin
  Result := TAtlasUnwrap.NextAvailable(AEntries, AFrom, ADelta);
end;

function TAtlasUnwrapAnswers.SpansOnLine(const AEntry: TAtlasUnwrapEntry; ALine: Integer): TArray<TAtlasUnwrapSpan>;
begin
  Result := TAtlasUnwrap.SpansOnLine(AEntry, ALine);
end;

function TAtlasUnwrapAnswers.LineSpan(const AEntry: TAtlasUnwrapEntry; out AFirst, ALast: Integer): Boolean;
begin
  Result := TAtlasUnwrap.LineSpan(AEntry, AFirst, ALast);
end;

function TAtlasUnwrapAnswers.EditOf(const AEntry: TAtlasUnwrapEntry; const AFileName: string): TLspWorkspaceEdit;
begin
  Result := TAtlasUnwrap.EditOf(AEntry, AFileName);
end;

function TAtlasUnwrapAnswers.Handles(const AFileName: string): Boolean;
begin
  Result := TAtlasUnwrap.Handles(AFileName);
end;

end.
