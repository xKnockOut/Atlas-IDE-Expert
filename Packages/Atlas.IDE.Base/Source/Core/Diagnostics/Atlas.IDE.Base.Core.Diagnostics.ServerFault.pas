/// <summary>Beendet den Server hart, wenn der Selbsttest das verlangt.</summary>
/// <remarks>
/// Störfall „Server stirbt“ (#4013, server.kill): Der Selbsttest prüft damit, ob Atlas das Ende bemerkt und den Server
/// neu startet. Solange niemand Störungen angemeldet hat (TAtlasFaultPoints.Active), lehnt der Vertrag ab. Jeder Aufruf
/// nimmt einen anderen Exit-Code: Nach zwei gleichen innerhalb von zehn Minuten hält Base an (TAtlasServerCrashes), und
/// ein zweites Szenario fände keinen Server mehr. Im Protokoll sind die Codes am Anfang 0x4154 zu erkennen.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.ServerFault;

interface

uses
  Atlas.IDE.Base.Foundation.FaultInjection;

type
  /// <summary>Beendet den laufenden Server mit AExitCode; False, wenn keiner läuft.</summary>
  TAtlasServerKill = reference to function(AExitCode: Cardinal): Boolean;

  /// <summary>Der Vertrag für den Selbsttest.</summary>
  TAtlasServerFault = class(TInterfacedObject, IAtlasServerFault)
  private
    FKill: TAtlasServerKill;
    /// <summary>Zahl der Aufrufe, die den Server trafen oder treffen sollten.</summary>
    FKills: Cardinal;
  public
    /// <summary>AKill: Zugriff auf den Server dieser IDE.</summary>
    constructor Create(const AKill: TAtlasServerKill);
    /// <inheritdoc/>
    function KillServer(out AError: string): Boolean;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.FaultPoints;

const
  /// <summary>Erster Exit-Code („AT“ in den oberen Bytes).</summary>
  cFirstExitCode = $41540000;
  /// <summary>Gründe der Ablehnung; sie stehen im Bericht des Selbsttests.</summary>
  cNotArmed = 'the server is only killed while the self-test injects faults';
  cNotRunning = 'the server is not running';

{ TAtlasServerFault }

constructor TAtlasServerFault.Create(const AKill: TAtlasServerKill);
begin
  inherited Create;
  FKill := AKill;
end;

function TAtlasServerFault.KillServer(out AError: string): Boolean;
begin
  AError := '';
  if not TAtlasFaultPoints.Active then
  begin
    AError := cNotArmed;
    Exit(False);
  end;
  Inc(FKills);
  Result := FKill(cFirstExitCode + FKills);
  if not Result then
  begin
    AError := cNotRunning;
  end;
end;

end.
