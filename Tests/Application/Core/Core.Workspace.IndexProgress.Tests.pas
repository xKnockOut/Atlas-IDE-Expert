unit Core.Workspace.IndexProgress.Tests;

// Tests für Core.Workspace.IndexProgress: Der Aufbau des Symbolindex erscheint als Fortschritt des Clients, von Pfaden
// bleibt nur der Dateiname.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreIndexProgressTests = class
  public
    [Test]
    procedure ShowsFileNameOnly;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.WorkDoneProgress,
  Core.Workspace.IndexProgress,
  Atlas.Tests.RecordingTransport;

{ TCoreIndexProgressTests }

procedure TCoreIndexProgressTests.ShowsFileNameOnly;
var
  mTransport: TRecordingTransport;
  mKeep: IJsonRpcTransport;
  mProgress: TWorkDoneProgress;
  mEvent: TIndexProgressEvent;
begin
  mTransport := TRecordingTransport.Create;
  mKeep := mTransport;
  mProgress := TWorkDoneProgress.Create(mKeep, 't');
  try
    mEvent := TCoreIndexProgress.EventOf(mProgress);
    mEvent(TIndexProgressKind.Started, 'Index', 0);
    Assert.IsTrue(mProgress.Active);
    // lsp-ignore: dunitx-fixed-sleep -- Drosselzeit des Prüflings läuft in Echtzeit
    Sleep(TWorkDoneProgress.cMinReportIntervalMs + 50);
    mEvent(TIndexProgressKind.Report, 'C:\Projekt\Quellen\Haupt.pas', 25);
    Assert.AreEqual(3, Integer(mTransport.Messages.Count));
    Assert.Contains(mTransport.Messages[2], '"message":"Haupt.pas"');
    Assert.IsFalse(Pos('Projekt', mTransport.Messages[2]) > 0, 'Kein Pfad in der Meldung');
    mEvent(TIndexProgressKind.Finished, 'Fertig', 100);
    Assert.IsFalse(mProgress.Active);
    mEvent := nil;
  finally
    mProgress.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreIndexProgressTests);

end.
