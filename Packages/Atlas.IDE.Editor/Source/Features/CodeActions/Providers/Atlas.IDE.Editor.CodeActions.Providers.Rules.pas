/// <summary>Regeln der Code-Aktionen für das Hosting (IAtlasCodeActionRules).</summary>
unit Atlas.IDE.Editor.CodeActions.Providers.Rules;

interface

uses
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.IDE.Editor.CodeActions.Contract;

type
  /// <summary>Reicht Reihenfolge, Suche und Client-Befehle aus den Internals weiter.</summary>
  TAtlasCodeActionRules = class(TInterfacedObject, IAtlasCodeActionRules)
  public
    /// <summary>Neue Instanz.</summary>
    class function New: IAtlasCodeActionRules; static;
    /// <inheritdoc/>
    function Ordered(const AFound: TArray<TLspCodeAction>): TArray<TLspCodeAction>;
    /// <inheritdoc/>
    function FindTagged(const AFound: TArray<TLspCodeAction>; const ATag: string;
      out AAction: TLspCodeAction): Boolean;
    /// <inheritdoc/>
    function IsUsesTag(const ATag: string): Boolean;
    /// <inheritdoc/>
    function ClientCommand(const ACommand, AArgumentsJson: string): TAtlasClientCommand;
  end;

implementation

uses
  Atlas.IDE.Editor.CodeActions.Internals.ClientCommand,
  Atlas.IDE.Editor.CodeActions.Internals.Ranking;

{ TAtlasCodeActionRules }

class function TAtlasCodeActionRules.New: IAtlasCodeActionRules;
begin
  Result := TAtlasCodeActionRules.Create;
end;

function TAtlasCodeActionRules.Ordered(const AFound: TArray<TLspCodeAction>): TArray<TLspCodeAction>;
begin
  Result := TAtlasCodeActionRanking.Ordered(AFound);
end;

function TAtlasCodeActionRules.FindTagged(const AFound: TArray<TLspCodeAction>; const ATag: string;
  out AAction: TLspCodeAction): Boolean;
begin
  Result := TAtlasCodeActionRanking.FindTagged(AFound, ATag, AAction);
end;

function TAtlasCodeActionRules.IsUsesTag(const ATag: string): Boolean;
begin
  Result := TAtlasCodeActionRanking.IsUsesTag(ATag);
end;

function TAtlasCodeActionRules.ClientCommand(const ACommand, AArgumentsJson: string): TAtlasClientCommand;
begin
  Result := TAtlasClientCommandReader.Read(ACommand, AArgumentsJson);
end;

end.
