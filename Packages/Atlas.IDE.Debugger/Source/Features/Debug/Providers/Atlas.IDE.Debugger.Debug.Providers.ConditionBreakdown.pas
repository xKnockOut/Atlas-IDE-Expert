/// <summary>Logik der zerlegten Bedingung am Halt für das Hosting, umgesetzt mit den Internals des Features (#3927,
/// #3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.ConditionBreakdown;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown;

type
  /// <summary>Setzt IAtlasDebugConditionLogic um.</summary>
  TAtlasDebugConditionLogic = class(TInterfacedObject, IAtlasDebugConditionLogic)
  public
    /// <inheritdoc/>
    function NewBreakdown: IAtlasConditionBreakdown;
    /// <inheritdoc/>
    function NewBuiltSources: IAtlasBuiltSources;
    /// <inheritdoc/>
    function Arguments(const AUri: string; ALine: Integer): string;
    /// <inheritdoc/>
    function ReadAnswer(const AText: string; out ACondition: TAtlasCondition): Boolean;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.BuiltSources,
  Atlas.IDE.Debugger.Debug.Internals.ConditionBreakdown;

{ TAtlasDebugConditionLogic }

function TAtlasDebugConditionLogic.NewBreakdown: IAtlasConditionBreakdown;
begin
  Result := TAtlasConditionBreakdown.Create;
end;

function TAtlasDebugConditionLogic.NewBuiltSources: IAtlasBuiltSources;
begin
  Result := TAtlasBuiltSources.Create;
end;

function TAtlasDebugConditionLogic.Arguments(const AUri: string; ALine: Integer): string;
begin
  Result := TAtlasConditionBreakdown.Arguments(AUri, ALine);
end;

function TAtlasDebugConditionLogic.ReadAnswer(const AText: string; out ACondition: TAtlasCondition): Boolean;
begin
  Result := TAtlasConditionBreakdown.ReadAnswer(AText, ACondition);
end;

end.
