unit Atlas.Common.JsonRpc.WorkDoneProgress.Tests;

// Tests für die Fortschrittsanzeige über window/workDoneProgress/create und
// $/progress (#415): Ablauf begin/report/end, Drosselung auf höchstens fünf
// Meldungen je Sekunde und Prozent trotz Drosselung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TWorkDoneProgressTests = class
  public
    [Test]
    procedure StartSendsCreateAndBegin;
    [Test]
    procedure ReportIsThrottled;
    [Test]
    procedure ReportWithoutPercentage;
    [Test]
    procedure FinishSendsEndOnce;
    [Test]
    procedure NothingBeforeStart;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.WorkDoneProgress,
  Atlas.Tests.RecordingTransport;

{ TWorkDoneProgressTests }

procedure TWorkDoneProgressTests.StartSendsCreateAndBegin;
var
  mTransport: TRecordingTransport;
  mKeep: IJsonRpcTransport;
  mProgress: TWorkDoneProgress;
begin
  mTransport := TRecordingTransport.Create;
  mKeep := mTransport;
  mProgress := TWorkDoneProgress.Create(mKeep, 'index');
  try
    Assert.IsFalse(mProgress.Active);
    mProgress.Start('Index aufbauen');
    Assert.IsTrue(mProgress.Active);
    Assert.AreEqual(0, mProgress.Percent);
    Assert.AreEqual(2, Integer(mTransport.Messages.Count));
    Assert.Contains(mTransport.Messages[0], '"method":"window/workDoneProgress/create"');
    Assert.Contains(mTransport.Messages[0], '"id":"atlas/index"');
    Assert.Contains(mTransport.Messages[0], '"token":"index"');
    Assert.Contains(mTransport.Messages[1], '"method":"$/progress"');
    Assert.Contains(mTransport.Messages[1], '"kind":"begin"');
    Assert.Contains(mTransport.Messages[1], '"title":"Index aufbauen"');
    Assert.Contains(mTransport.Messages[1], '"cancellable":false');
    Assert.Contains(mTransport.Messages[1], '"percentage":0');
  finally
    mProgress.Free;
  end;
end;

procedure TWorkDoneProgressTests.ReportIsThrottled;
var
  mTransport: TRecordingTransport;
  mKeep: IJsonRpcTransport;
  mProgress: TWorkDoneProgress;
begin
  mTransport := TRecordingTransport.Create;
  mKeep := mTransport;
  mProgress := TWorkDoneProgress.Create(mKeep, 't');
  try
    mProgress.Start('Titel');
    // Direkt nach begin: gedrosselt, der Prozentwert gilt trotzdem (#647).
    mProgress.Report('A.pas', 10);
    Assert.AreEqual(2, Integer(mTransport.Messages.Count));
    Assert.AreEqual(10, mProgress.Percent);
    // lsp-ignore: dunitx-fixed-sleep -- Drosselzeit des Prüflings läuft in Echtzeit
    Sleep(TWorkDoneProgress.cMinReportIntervalMs + 50);
    mProgress.Report('B.pas', 20);
    Assert.AreEqual(3, Integer(mTransport.Messages.Count));
    Assert.Contains(mTransport.Messages[2], '"kind":"report"');
    Assert.Contains(mTransport.Messages[2], '"message":"B.pas"');
    Assert.Contains(mTransport.Messages[2], '"percentage":20');
    // Gleich danach wieder gedrosselt.
    mProgress.Report('C.pas', 30);
    Assert.AreEqual(3, Integer(mTransport.Messages.Count));
    Assert.AreEqual(30, mProgress.Percent);
  finally
    mProgress.Free;
  end;
end;

procedure TWorkDoneProgressTests.ReportWithoutPercentage;
var
  mTransport: TRecordingTransport;
  mKeep: IJsonRpcTransport;
  mProgress: TWorkDoneProgress;
begin
  mTransport := TRecordingTransport.Create;
  mKeep := mTransport;
  mProgress := TWorkDoneProgress.Create(mKeep, 't');
  try
    mProgress.Start('Titel');
    mProgress.Report('', 40);
    // lsp-ignore: dunitx-fixed-sleep -- Drosselzeit des Prüflings läuft in Echtzeit
    Sleep(TWorkDoneProgress.cMinReportIntervalMs + 50);
    mProgress.Report('ohne Zahl', -1);
    Assert.AreEqual(3, Integer(mTransport.Messages.Count));
    Assert.IsFalse(Pos('percentage', mTransport.Messages[2]) > 0, mTransport.Messages[2]);
    // Ohne Prozentangabe bleibt der letzte Wert.
    Assert.AreEqual(40, mProgress.Percent);
  finally
    mProgress.Free;
  end;
end;

procedure TWorkDoneProgressTests.FinishSendsEndOnce;
var
  mTransport: TRecordingTransport;
  mKeep: IJsonRpcTransport;
  mProgress: TWorkDoneProgress;
begin
  mTransport := TRecordingTransport.Create;
  mKeep := mTransport;
  mProgress := TWorkDoneProgress.Create(mKeep, 't');
  try
    mProgress.Start('Titel');
    mProgress.Finish('Fertig');
    Assert.IsFalse(mProgress.Active);
    Assert.AreEqual(3, Integer(mTransport.Messages.Count));
    Assert.Contains(mTransport.Messages[2], '"kind":"end"');
    Assert.Contains(mTransport.Messages[2], '"message":"Fertig"');
    Assert.IsFalse(Pos('percentage', mTransport.Messages[2]) > 0, mTransport.Messages[2]);
    mProgress.Finish('Noch einmal');
    Assert.AreEqual(3, Integer(mTransport.Messages.Count));
  finally
    mProgress.Free;
  end;
end;

procedure TWorkDoneProgressTests.NothingBeforeStart;
var
  mTransport: TRecordingTransport;
  mKeep: IJsonRpcTransport;
  mProgress: TWorkDoneProgress;
begin
  mTransport := TRecordingTransport.Create;
  mKeep := mTransport;
  mProgress := TWorkDoneProgress.Create(mKeep, 't');
  try
    mProgress.Report('A.pas', 50);
    mProgress.Finish('Ende');
    Assert.AreEqual(0, Integer(mTransport.Messages.Count));
    Assert.AreEqual(0, mProgress.Percent);
  finally
    mProgress.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TWorkDoneProgressTests);

end.
