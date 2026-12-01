unit Atlas.IDE.Editor.Unwrap.Providers.Answer;

// Stellt die Rechnungen von Atlas.IDE.Editor.Unwrap.Answer als IAtlasUnwrapAnswers für den Editorteil bereit
// (#657); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Unwrap.Hosting.Command.

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Editor.Unwrap.Contract;

type
  TAtlasUnwrapAnswers = class(TInterfacedObject, IAtlasUnwrapAnswers)
  public
    function Arguments(const AUri: string; ALine, ACharacter, AIndentWidth: Integer): string;
    function ReadEntries(const AAnswer: TJSONValue): TArray<TAtlasUnwrapEntry>;
    function SingleEntry(const AEntries: TArray<TAtlasUnwrapEntry>): Boolean;
    function NextAvailable(const AEntries: TArray<TAtlasUnwrapEntry>; AFrom, ADelta: Integer): Integer;
    function SpansOnLine(const AEntry: TAtlasUnwrapEntry; ALine: Integer): TArray<TAtlasUnwrapSpan>;
    function LineSpan(const AEntry: TAtlasUnwrapEntry; out AFirst, ALast: Integer): Boolean;
    function EditOf(const AEntry: TAtlasUnwrapEntry; const AFileName: string): TLspWorkspaceEdit;
    function Handles(const AFileName: string): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasUnwrapAnswers; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Unwrap.Answer;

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
