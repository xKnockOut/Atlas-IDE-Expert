/// <summary>Stellt die Rechnungen von „Anweisung vervollständigen“ als IAtlasStatementCompletionRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Typing.Internals.StatementCompletion als IAtlasStatementCompletionRules
/// für den Editorteil bereit (#697); die Composition reicht sie beim Anmelden an
/// Atlas.IDE.Editor.Typing.Hosting.StatementCompletion.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.StatementCompletion;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.StatementCompletion;

type
  TAtlasStatementCompletionRules = class(TInterfacedObject, IAtlasStatementCompletionRules)
  public
    /// <inheritdoc/>
    function Complete(const AText: string; ALine: Integer; const AOptions: TAtlasStatementOptions;
      out AEdit: TAtlasStatementEdit): Boolean;
    /// <inheritdoc/>
    function NeedsTryKind(const AText: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Apply(const ALines: TArray<string>; const AEdit: TAtlasStatementEdit): TArray<string>;
    /// <inheritdoc/>
    function AfterCaseBranches(var ALines: TArray<string>; var ACursorLine, ACursorCharacter: Integer): Boolean;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasStatementCompletionRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Typing.Internals.StatementCompletion;

{ TAtlasStatementCompletionRules }

class function TAtlasStatementCompletionRules.New: IAtlasStatementCompletionRules;
begin
  Result := TAtlasStatementCompletionRules.Create;
end;

function TAtlasStatementCompletionRules.Complete(const AText: string; ALine: Integer;
  const AOptions: TAtlasStatementOptions; out AEdit: TAtlasStatementEdit): Boolean;
begin
  Result := TAtlasStatementCompleter.Complete(AText, ALine, AOptions, AEdit);
end;

function TAtlasStatementCompletionRules.NeedsTryKind(const AText: string; ALine: Integer): Boolean;
begin
  Result := TAtlasStatementCompleter.NeedsTryKind(AText, ALine);
end;

function TAtlasStatementCompletionRules.Apply(const ALines: TArray<string>;
  const AEdit: TAtlasStatementEdit): TArray<string>;
begin
  Result := TAtlasStatementCompleter.Apply(ALines, AEdit);
end;

function TAtlasStatementCompletionRules.AfterCaseBranches(var ALines: TArray<string>; var ACursorLine,
  ACursorCharacter: Integer): Boolean;
begin
  Result := TAtlasStatementCompleter.AfterCaseBranches(ALines, ACursorLine, ACursorCharacter);
end;

end.
