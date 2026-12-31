/// <summary>Stellt die Rechnungen von Atlas.IDE.Editor.Wheel.Internals.Steps als IAtlasWheelRules bereit.</summary>
/// <remarks>
/// Stellt die Rechnungen von Atlas.IDE.Editor.Wheel.Internals.Steps als IAtlasWheelRules für den Editorteil bereit
/// (#3412); die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.Wheel.Hosting.Editor.</remarks>
unit Atlas.IDE.Editor.Wheel.Providers.Rules;

interface

uses
  Atlas.IDE.Editor.Wheel.Contract;

type
  TAtlasWheelRules = class(TInterfacedObject, IAtlasWheelRules)
  public
    /// <inheritdoc/>
    function Action(const AInput: TAtlasWheelInput): TAtlasWheelAction;
    /// <inheritdoc/>
    function Steps(var ARest: Integer; ADelta, APerNotch: Integer): Integer;
    /// <inheritdoc/>
    function LeftColumn(ALeft, ASteps: Integer): Integer;
    /// <inheritdoc/>
    function TopRow(ATop, ASteps, ALineCount: Integer): Integer;
    /// <inheritdoc/>
    function LinesPerNotch(ASystemLines: Cardinal; APageLines: Integer): Integer;
    /// <inheritdoc/>
    function CharsPerNotch(ASystemChars: Cardinal): Integer;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasWheelRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Wheel.Internals.Steps;

{ TAtlasWheelRules }

class function TAtlasWheelRules.New: IAtlasWheelRules;
begin
  Result := TAtlasWheelRules.Create;
end;

function TAtlasWheelRules.Action(const AInput: TAtlasWheelInput): TAtlasWheelAction;
begin
  Result := TAtlasWheelSteps.Action(AInput);
end;

function TAtlasWheelRules.Steps(var ARest: Integer; ADelta, APerNotch: Integer): Integer;
begin
  Result := TAtlasWheelSteps.Steps(ARest, ADelta, APerNotch);
end;

function TAtlasWheelRules.LeftColumn(ALeft, ASteps: Integer): Integer;
begin
  Result := TAtlasWheelSteps.LeftColumn(ALeft, ASteps);
end;

function TAtlasWheelRules.TopRow(ATop, ASteps, ALineCount: Integer): Integer;
begin
  Result := TAtlasWheelSteps.TopRow(ATop, ASteps, ALineCount);
end;

function TAtlasWheelRules.LinesPerNotch(ASystemLines: Cardinal; APageLines: Integer): Integer;
begin
  Result := TAtlasWheelSteps.LinesPerNotch(ASystemLines, APageLines);
end;

function TAtlasWheelRules.CharsPerNotch(ASystemChars: Cardinal): Integer;
begin
  Result := TAtlasWheelSteps.CharsPerNotch(ASystemChars);
end;

end.
