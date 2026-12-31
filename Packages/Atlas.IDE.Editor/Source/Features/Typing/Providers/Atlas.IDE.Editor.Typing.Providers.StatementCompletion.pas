/// <summary>Stellt die Rechnungen von „Anweisung vervollständigen“ (#697) als IAtlasStatementCompletionRules
/// bereit.</summary>
/// <remarks>Die Rechnungen stehen in Atlas.IDE.Editor.Typing.Internals.StatementCompletion und .StatementFollowUp; hier
/// kommt die Sitzung dazu, die die Code-Aktionen liefert.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.StatementCompletion;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Editor.Typing.Contract.StatementCompletion;

type
  TAtlasStatementCompletionRules = class(TInterfacedObject, IAtlasStatementCompletionRules)
  private
    FSessionOf: TFunc<TLspSession>;
  public
    /// <summary>ASessionOf liefert die laufende Sitzung oder nil.</summary>
    constructor Create(const ASessionOf: TFunc<TLspSession>);
    /// <inheritdoc/>
    function Complete(const AText: string; ALine: Integer; const AOptions: TAtlasStatementOptions;
      out AEdit: TAtlasStatementEdit): Boolean;
    /// <inheritdoc/>
    function NeedsTryKind(const AText: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Apply(const ALines: TArray<string>; const AEdit: TAtlasStatementEdit): TArray<string>;
    /// <inheritdoc/>
    procedure FollowUp(const AEdit: TAtlasStatementEdit; var AText: TAtlasStatementText; out AError: string);
    /// <summary>Neue Instanz als Vertrag; ASessionOf wie bei Create.</summary>
    class function New(const ASessionOf: TFunc<TLspSession>): IAtlasStatementCompletionRules; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Typing.Internals.StatementCompletion,
  Atlas.IDE.Editor.Typing.Internals.StatementFollowUp;

{ TAtlasStatementCompletionRules }

constructor TAtlasStatementCompletionRules.Create(const ASessionOf: TFunc<TLspSession>);
begin
  inherited Create;
  FSessionOf := ASessionOf;
end;

class function TAtlasStatementCompletionRules.New(const ASessionOf: TFunc<TLspSession>):
  IAtlasStatementCompletionRules;
begin
  Result := TAtlasStatementCompletionRules.Create(ASessionOf);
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

procedure TAtlasStatementCompletionRules.FollowUp(const AEdit: TAtlasStatementEdit; var AText: TAtlasStatementText;
  out AError: string);
var
  mSession: TLspSession;
begin
  AError := '';
  mSession := nil;
  if AEdit.FollowUp <> TAtlasStatementFollowUp.None then
  begin
    mSession := TLspSession.From(FSessionOf);
  end;
  if mSession = nil then
  begin
    Exit;
  end;
  TAtlasStatementFollowUps.Run(
    function(const AFileName, ANewText: string; const APosition: TLspTextPosition): TArray<TLspCodeAction>
    begin
      mSession.Sync(AFileName, ANewText);
      Result := mSession.CodeActions(AFileName, TLspRange.Create(APosition.Line, APosition.Character,
        APosition.Line, APosition.Character));
    end, AEdit, AText, AError);
end;

end.
