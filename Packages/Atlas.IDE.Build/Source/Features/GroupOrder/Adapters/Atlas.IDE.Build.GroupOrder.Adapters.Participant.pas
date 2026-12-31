/// <summary>Teilnehmer an den Compile-Ereignissen: prüft vor jedem Gruppen-Build die Kompilierreihenfolge.</summary>
/// <remarks>
/// Kompilierreihenfolge der Projektgruppe (#557): Beginnt ein Gruppenlauf mit Make oder Build und ist
/// build.checkGroupOrder an, stößt der Teilnehmer die Prüfung an; sie meldet nur und fragt nicht. Einstellung und
/// Prüfung kommen als Methodenreferenzen. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.GroupOrder.Adapters.Participant;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen; diese übernehmen ihn.</summary>
  TAtlasGroupOrderParticipant = class(TAtlasCompileParticipant)
  private
    FWanted: TFunc<Boolean>;
    FCheck: TProc;
  public
    /// <summary>AWanted liefert den jetzigen Stand der Einstellung, ACheck prüft ohne Rückfrage.</summary>
    constructor Create(const AWanted: TFunc<Boolean>; const ACheck: TProc);
    /// <inheritdoc/>
    procedure GroupStarted(AKind: TAtlasCompileKind); override;
  end;

implementation

{ TAtlasGroupOrderParticipant }

constructor TAtlasGroupOrderParticipant.Create(const AWanted: TFunc<Boolean>; const ACheck: TProc);
begin
  inherited Create;
  FWanted := AWanted;
  FCheck := ACheck;
end;

procedure TAtlasGroupOrderParticipant.GroupStarted(AKind: TAtlasCompileKind);
begin
  if FWanted() and (AKind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]) then
  begin
    FCheck();
  end;
end;

end.
