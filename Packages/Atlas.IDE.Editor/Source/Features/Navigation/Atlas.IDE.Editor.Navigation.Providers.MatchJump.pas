/// <summary>IAtlasMatchJump über die Rechnung in Atlas.IDE.Editor.Navigation.Internals.JumpToMatch.</summary>
/// <remarks>Die Composition des Features reicht die Instanz dem Hosting.</remarks>
unit Atlas.IDE.Editor.Navigation.Providers.MatchJump;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Navigation.Contract;

type
  /// <summary>Gegenstück zur Stelle am Cursor über die Internals.</summary>
  TAtlasMatchJumpProvider = class(TInterfacedObject, IAtlasMatchJump)
  public
    /// <inheritdoc/>
    function Target(const AText: string; ALine, ACharacter: Integer; out ATarget: TLspTextPosition): Boolean;
    /// <inheritdoc/>
    function Selection(const AText: string; ALine, ACharacter: Integer; out ARange: TLspRange): Boolean;
  end;

implementation

uses
  Atlas.IDE.Editor.Navigation.Internals.JumpToMatch;

{ TAtlasMatchJumpProvider }

function TAtlasMatchJumpProvider.Target(const AText: string; ALine, ACharacter: Integer;
  out ATarget: TLspTextPosition): Boolean;
var
  mSpot: TAtlasMatchSpot;
begin
  ATarget := Default(TLspTextPosition);
  Result := TAtlasJumpToMatch.Target(AText, ALine, ACharacter, mSpot);
  if Result then
  begin
    ATarget := TLspTextPosition.Create(mSpot.Line, mSpot.Character);
  end;
end;

function TAtlasMatchJumpProvider.Selection(const AText: string; ALine, ACharacter: Integer;
  out ARange: TLspRange): Boolean;
var
  mStart, mStop: TAtlasMatchSpot;
begin
  ARange := Default(TLspRange);
  Result := TAtlasJumpToMatch.Selection(AText, ALine, ACharacter, mStart, mStop);
  if Result then
  begin
    ARange := TLspRange.Create(mStart.Line, mStart.Character, mStop.Line, mStop.Character);
  end;
end;

end.
