/// <summary>Meldungen des Symbolindex als Fortschrittsanzeige des Clients.</summary>
/// <remarks>
/// Verbindet den Indexdienst (Atlas.Common.Index) mit der Anzeige (Atlas.Common.JsonRpc.WorkDoneProgress); die beiden
/// Features kennen sich nicht.</remarks>
unit Core.Workspace.IndexProgress;

interface

uses
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.WorkDoneProgress;

type
  /// <summary>Übersetzt TIndexProgressEvent in Aufrufe von TWorkDoneProgress.</summary>
  TCoreIndexProgress = class
  public
    /// <summary>Ereignis, das seine Meldungen an AProgress weitergibt; Pfade gekürzt auf den Dateinamen. AProgress
    /// muss länger leben als das Ereignis.</summary>
    class function EventOf(AProgress: TWorkDoneProgress): TIndexProgressEvent; static;
  end;

implementation

uses
  System.SysUtils;

{ TCoreIndexProgress }

class function TCoreIndexProgress.EventOf(AProgress: TWorkDoneProgress): TIndexProgressEvent;
begin
  Result :=
    procedure(AKind: TIndexProgressKind; const AMessage: string; APercent: Integer)
    var
      mName: string;
    begin
      case AKind of
        TIndexProgressKind.Started:
          AProgress.Start(AMessage);
        TIndexProgressKind.Report:
          begin
            // Nur den Dateinamen zeigen.
            mName := AMessage;
            if LastDelimiter('\/', mName) > 0 then
            begin
              mName := Copy(mName, LastDelimiter('\/', mName) + 1, MaxInt);
            end;
            AProgress.Report(mName, APercent);
          end;
        TIndexProgressKind.Finished:
          AProgress.Finish(AMessage);
      end;
    end;
end;

end.
