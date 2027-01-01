/// <summary>Aufzeichnung für Dialog-Dienste, die zuerst den Server fragen: eine offene Anfrage und die letzte
/// Meldung.</summary>
unit Atlas.Tests.DialogCalls;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract;

type
  /// <summary>Was ein Dialog-Dienst angefragt und gemeldet hat.</summary>
  TAtlasDialogCalls = class
  public
    /// <summary>Rückruf der offenen Anfrage.</summary>
    Done: TProc<string>;
    /// <summary>Startet der Befehl?</summary>
    Starts: Boolean;
    /// <summary>Letzte Meldung.</summary>
    Message: string;
    /// <summary>Der Dienst; geht mit der Aufzeichnung.</summary>
    Service: IAtlasDialogCommand;
    /// <summary>Neue Aufzeichnung, deren Dienst AInstall erzeugt hat und dessen Anfrage schon läuft.</summary>
    class function Asked(const AInstall: TProc<TAtlasDialogCalls>; AStarts: Boolean): TAtlasDialogCalls; static;
    /// <summary>Prüft: Eine Antwort nach dem Schließen des Dienstes aus AInstall meldet nichts mehr.</summary>
    class procedure CheckSilentAfterClose(const AInstall: TProc<TAtlasDialogCalls>); static;
  end;

implementation

uses
  DUnitX.TestFramework;

{ TAtlasDialogCalls }

class function TAtlasDialogCalls.Asked(const AInstall: TProc<TAtlasDialogCalls>; AStarts: Boolean): TAtlasDialogCalls;
begin
  Result := TAtlasDialogCalls.Create;
  Result.Starts := AStarts;
  AInstall(Result);
  Result.Service.Execute;
end;

class procedure TAtlasDialogCalls.CheckSilentAfterClose(const AInstall: TProc<TAtlasDialogCalls>);
var
  mCalls: TAtlasDialogCalls;
begin
  mCalls := Asked(AInstall, True);
  try
    mCalls.Service.Close;
    mCalls.Done('{}');
    Assert.AreEqual('', mCalls.Message, 'keine Meldung nach dem Abmelden');
  finally
    mCalls.Free;
  end;
end;

end.
