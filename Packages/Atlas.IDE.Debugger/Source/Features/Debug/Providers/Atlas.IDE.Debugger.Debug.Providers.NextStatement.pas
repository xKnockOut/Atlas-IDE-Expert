/// <summary>Logik der nächsten Anweisung für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.NextStatement;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.NextStatement;

type
  /// <summary>Setzt IAtlasNextStatementLogic um.</summary>
  TAtlasNextStatementLogic = class(TInterfacedObject, IAtlasNextStatementLogic)
  public
    /// <inheritdoc/>
    function NewCheck(AValue: string): IAtlasNextStatementCheck;
    /// <inheritdoc/>
    function Effect(AFrom, ATo: Integer; out AFirst, ALast: Integer): TAtlasNextStatementEffect;
    /// <inheritdoc/>
    function FindAddress(AAddress: UInt64; const ATarget: TAtlasNextStatementTarget;
      const ALineAt: TAtlasLineAtAddress; out AFound: UInt64): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.NextStatement;

{ TAtlasNextStatementLogic }

function TAtlasNextStatementLogic.NewCheck(AValue: string): IAtlasNextStatementCheck;
begin
  Result := TAtlasNextStatement.Create(AValue);
end;

function TAtlasNextStatementLogic.Effect(AFrom, ATo: Integer; out AFirst, ALast: Integer): TAtlasNextStatementEffect;
begin
  Result := TAtlasNextStatement.Effect(AFrom, ATo, AFirst, ALast);
end;

function TAtlasNextStatementLogic.FindAddress(AAddress: UInt64; const ATarget: TAtlasNextStatementTarget;
  const ALineAt: TAtlasLineAtAddress; out AFound: UInt64): Boolean;
begin
  Result := TAtlasNextStatement.FindAddress(AAddress, ATarget, ALineAt, AFound);
end;

end.
