/// <summary>Umsetzung von IEditingSlashChecks über das gemeinsame Register der Schnellbefehle.</summary>
/// <remarks>
/// IEditingSlashChecks über das gemeinsame Register der Schnellbefehle und die Texte der Pflegebefehle.</remarks>
unit Editing.Providers.SlashCommands;

interface

uses
  Atlas.Common.Index.Contract,
  Editing.Contract,
  Editing.Contract.SlashCommands;

type
  TEditingSlashChecksProvider = class(TInterfacedObject, IEditingSlashChecks)
  public
    /// <inheritdoc/>
    function Problems(const AText: string; const AIndex: ISymbolIndex;
      const ADelphiVersion: string): TArray<TSlashProblem>;
    /// <inheritdoc/>
    function IgnoreWithoutHit(const ARuleId: string): string;
  end;

implementation

uses
  System.SysUtils,
  Editing.Internals.SlashCommands,
  Editing.Internals.MaintenanceCommands;

{ TEditingSlashChecksProvider }

function TEditingSlashChecksProvider.Problems(const AText: string; const AIndex: ISymbolIndex;
  const ADelphiVersion: string): TArray<TSlashProblem>;
begin
  Result := TSlashCommandRegistry.Shared.Problems(AText, nil, AIndex, ADelphiVersion);
end;

function TEditingSlashChecksProvider.IgnoreWithoutHit(const ARuleId: string): string;
begin
  Result := Format(IgnoreNoHitHint, [ARuleId]);
end;

end.
