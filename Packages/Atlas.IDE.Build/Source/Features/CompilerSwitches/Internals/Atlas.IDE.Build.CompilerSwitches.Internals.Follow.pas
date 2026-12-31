/// <summary>Entprellung der Cursorbewegung für das Fenster „Compiler-Schalter“ (#558): Erst cDelayMs nach der letzten
/// Änderung von Datei, Zeile oder Spalte fragt Atlas den Server.</summary>
unit Atlas.IDE.Build.CompilerSwitches.Internals.Follow;

interface

uses
  Atlas.IDE.Build.CompilerSwitches.Contract;

type
  /// <summary>Entprellt die Cursorbewegung (#558: 150 ms). Zeiten in ms (GetTickCount64).</summary>
  TAtlasSwitchFollow = class(TInterfacedObject, IAtlasSwitchFollow)
  public const
    cDelayMs = 150;
  private
    FFileName: string;
    FLine: Integer;
    FCharacter: Integer;
    FChangedAt: UInt64;
    FPending: Boolean;
    FImmediate: Boolean;
    /// <inheritdoc/>
    function GetFileName: string;
    /// <inheritdoc/>
    function GetLine: Integer;
    /// <inheritdoc/>
    function GetCharacter: Integer;
  public
    /// <summary>Legt die Entprellung ohne Position an (Zeile und Spalte -1).</summary>
    constructor Create;
    /// <inheritdoc/>
    function Moved(const AFileName: string; ALine, ACharacter: Integer; ANow: UInt64): Boolean;
    /// <summary>Seit DelayMs ruhig und noch nicht abgefragt: True und ab dann nicht mehr fällig.</summary>
    function Due(ANow: UInt64): Boolean;
    /// <inheritdoc/>
    procedure Invalidate;
    /// <inheritdoc/>
    property FileName: string read GetFileName;
    /// <inheritdoc/>
    property Line: Integer read GetLine;
    /// <inheritdoc/>
    property Character: Integer read GetCharacter;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasSwitchFollow }

constructor TAtlasSwitchFollow.Create;
begin
  inherited Create;
  FLine := -1;
  FCharacter := -1;
end;

function TAtlasSwitchFollow.Moved(const AFileName: string; ALine, ACharacter: Integer; ANow: UInt64): Boolean;
begin
  Result := not TPathKeys.Same(AFileName, FFileName) or (ALine <> FLine) or (ACharacter <> FCharacter);
  if not Result then
  begin
    Exit;
  end;
  FFileName := AFileName;
  FLine := ALine;
  FCharacter := ACharacter;
  FChangedAt := ANow;
  FPending := True;
end;

function TAtlasSwitchFollow.Due(ANow: UInt64): Boolean;
begin
  Result := FPending and (FImmediate or (ANow < FChangedAt) or (ANow - FChangedAt >= cDelayMs));
  if Result then
  begin
    FPending := False;
    FImmediate := False;
  end;
end;

procedure TAtlasSwitchFollow.Invalidate;
begin
  FPending := True;
  FImmediate := True;
end;

function TAtlasSwitchFollow.GetFileName: string;
begin
  Result := FFileName;
end;

function TAtlasSwitchFollow.GetLine: Integer;
begin
  Result := FLine;
end;

function TAtlasSwitchFollow.GetCharacter: Integer;
begin
  Result := FCharacter;
end;

end.
