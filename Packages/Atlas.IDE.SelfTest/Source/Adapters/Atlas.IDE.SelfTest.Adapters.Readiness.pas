/// <summary>Ist Atlas bereit? Antwort samt Grund aus Zustand und Indexstand des Servers.</summary>
/// <remarks>
/// Ist Atlas bereit? (#3638) Ein Szenario liest, was Atlas anzeigt; das geht erst, wenn der Server läuft und seinen
/// Index aufgebaut hat. Hier wird aus Zustand und Indexstand des Servers die Antwort samt Grund in der Sprache der
/// Oberfläche („Der Server indexiert (62 %)“), den das Fenster in seiner Meldungszeile zeigt. Ohne VCL und ohne IDE.
/// </remarks>
unit Atlas.IDE.SelfTest.Adapters.Readiness;

interface

uses
  Atlas.Plugin.Status.Lines;

type
  /// <summary>Stand des Servers, wie die IDE ihn meldet: Zustand, Grund eines Ausfalls, ob er indexiert und wie weit
  /// (Percent kleiner als 0 = unbekannt).</summary>
  TAtlasSelfTestServerState = record
    Phase: TAtlasServerPhase;
    Error: string;
    Indexing: Boolean;
    Percent: Integer;
  end;

  TAtlasSelfTestReadiness = class
  public
    /// <summary>Ist der Server bereit: läuft er und indexiert nicht mehr? Sonst False und der Grund in AReason.
    /// </summary>
    class function Check(const AState: TAtlasSelfTestServerState; out AReason: string): Boolean; static;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Adapters.Texts;

type
  TId = TAtlasSelfTestAdapterTextId;

{ TAtlasSelfTestReadiness }

class function TAtlasSelfTestReadiness.Check(const AState: TAtlasSelfTestServerState; out AReason: string): Boolean;
begin
  AReason := '';
  case AState.Phase of
    TAtlasServerPhase.NotStarted:
      AReason := TAtlasSelfTestAdapterTexts.Text(TId.ServerNotStarted);
    TAtlasServerPhase.Starting:
      AReason := TAtlasSelfTestAdapterTexts.Text(TId.ServerStarting);
    TAtlasServerPhase.Stopped:
      AReason := TAtlasSelfTestAdapterTexts.Text(TId.ServerStopped);
    TAtlasServerPhase.Failed:
      AReason := TAtlasSelfTestAdapterTexts.Fmt(TId.ServerFailed, [AState.Error]);
    TAtlasServerPhase.Running:
      if AState.Indexing and (AState.Percent >= 0) then
      begin
        AReason := TAtlasSelfTestAdapterTexts.Fmt(TId.ServerIndexing, [AState.Percent]);
      end
      else if AState.Indexing then
      begin
        AReason := TAtlasSelfTestAdapterTexts.Text(TId.ServerIndexingUnknown);
      end;
  end;
  Result := AReason = '';
end;

end.
