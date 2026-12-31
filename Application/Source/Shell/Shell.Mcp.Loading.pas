/// <summary>MCP-Modus: Werkzeugaufrufe warten auf das Laden der Projektgruppe (#3099).</summary>
/// <remarks>
/// Host-Rolle Shell: übersetzt zwischen dem Laden im Hintergrund (Core.BackgroundLoading) und Mcp. Hier steht, welche
/// Werkzeuge geduldig warten; aus „wird noch geladen“ wird der Fehler des Werkzeugaufrufs.</remarks>
unit Shell.Mcp.Loading;

interface

uses
  Atlas.Common.JsonRpc.Contract,
  Core.BackgroundLoading;

type
  /// <summary>Wartet vor einem Werkzeugaufruf auf die Projektgruppe.</summary>
  TMcpLoadGate = class
  public
    /// <summary>Vor dem Werkzeug AName: Die Suchen nach dem Verursacher eines roten Tests warten geduldig und bis zum
    /// Abbruch über AToken (darf nil sein), wenn der Client Fortschritt hören will (AWantsProgress); alle anderen
    /// Aufrufe AToolWaitMs. EMcpToolError, wenn das Laden dann noch läuft.</summary>
    class procedure EnsureFor(ALoading: TCoreBackgroundLoading; const AName: string; AWantsProgress: Boolean;
      const AToken: IJsonRpcCancellationToken; AToolWaitMs: Cardinal = TCoreBackgroundLoading.cToolWaitMs); static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Mcp.Contract.Errors;

const
  /// <summary>Werkzeuge, die geduldig warten.</summary>
  cPatientTools: array[0..1] of string = ('find_breaking_commit', 'find_breaking_change');

{ TMcpLoadGate }

class procedure TMcpLoadGate.EnsureFor(ALoading: TCoreBackgroundLoading; const AName: string;
  AWantsProgress: Boolean; const AToken: IJsonRpcCancellationToken; AToolWaitMs: Cardinal);
begin
  try
    if AWantsProgress and MatchText(AName, cPatientTools) then
    begin
      ALoading.EnsurePatiently(AToken, TCoreBackgroundLoading.cPatientWaitMs);
    end
    else
    begin
      ALoading.Ensure(AToolWaitMs);
    end;
  except
    on E: ECoreStillLoading do
    begin
      Exception.RaiseOuterException(EMcpToolError.Create(E.Message));
    end;
  end;
end;

end.
