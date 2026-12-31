unit Core.CompileHost.Tests;

// Compilerläufe des Servers (#40, #186, #261): Workspace Trust, fehlendes Projekt, Merken des Grunds bis zum
// nächsten Laden und der Status ohne Lauf.

interface

uses
  DUnitX.TestFramework,
  Core.CompileHost;

type
  [TestFixture]
  TCoreCompileHostTests = class
  private
    FCalls: Integer;
    FHost: TCoreCompileHost;
    procedure CreateHost(const AError: string);
  public
    [TearDown]
    procedure TearDown;
    /// <summary>Im nicht vertrauenswürdigen Arbeitsbereich startet kein Lauf, auch nicht auf den Befehl.</summary>
    [Test]
    procedure RestrictedNeverCompiles;
    /// <summary>Ohne Projekt nennt der Befehl den Grund; nach dem Speichern wird bis zum nächsten Laden nicht
    /// erneut gesucht.</summary>
    [Test]
    procedure MissingProjectIsRemembered;
    [Test]
    procedure StatusWithoutProjectIsUnchecked;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.JsonRpc.ServerStatus,
  Core.Compiler;

{ TCoreCompileHostTests }

procedure TCoreCompileHostTests.CreateHost(const AError: string);
var
  mServices: TCoreCompileServices;
  mError: string;
begin
  mError := AError;
  mServices := Default(TCoreCompileServices);
  mServices.Logger := TLogger.Create;
  mServices.JobFor :=
    function(const AFileName: string; out AJob: TCoreCompileJob; out AErrorText: string): Boolean
    begin
      Inc(FCalls);
      AJob := Default(TCoreCompileJob);
      AErrorText := mError;
      Result := mError = '';
    end;
  mServices.Publish :=
    procedure(const AFiles: TArray<string>)
    begin
    end;
  FHost := TCoreCompileHost.Create(mServices);
end;

procedure TCoreCompileHostTests.TearDown;
begin
  if FHost <> nil then
  begin
    FHost.Stop;
  end;
  FreeAndNil(FHost);
  FCalls := 0;
end;

procedure TCoreCompileHostTests.RestrictedNeverCompiles;
var
  mChoice: TCompilerBackendChoice;
  mStatus: TServerStatus;
begin
  CreateHost('');
  FHost.Restricted := True;
  Assert.IsFalse(FHost.Start('', True, mChoice));
  Assert.IsFalse(mChoice.Usable);
  Assert.AreEqual(0, FCalls, 'kein Projekt gesucht');
  mStatus := Default(TServerStatus);
  FHost.StatusOf(mStatus);
  Assert.AreEqual(0, FCalls);
  Assert.AreNotEqual(TCompilerBackends.UncheckedStatus, mStatus.Compiler);
end;

procedure TCoreCompileHostTests.MissingProjectIsRemembered;
var
  mChoice: TCompilerBackendChoice;
begin
  CreateHost('Kein Ordner mit Projekt geöffnet');
  Assert.IsFalse(FHost.Start('', True, mChoice));
  Assert.AreEqual('Kein Ordner mit Projekt geöffnet', mChoice.Reason);
  Assert.AreEqual(1, FCalls);
  Assert.IsFalse(FHost.Start('A.pas', False, mChoice), 'nach dem Speichern');
  Assert.AreEqual(1, FCalls, 'bis zum nächsten Laden nicht erneut');
  Assert.AreEqual('Kein Ordner mit Projekt geöffnet', mChoice.Reason);
  FHost.Reset;
  Assert.IsFalse(FHost.Start('A.pas', False, mChoice));
  Assert.AreEqual(2, FCalls, 'nach dem Laden neue Chance');
end;

procedure TCoreCompileHostTests.StatusWithoutProjectIsUnchecked;
var
  mStatus: TServerStatus;
begin
  CreateHost('Kein Ordner mit Projekt geöffnet');
  mStatus := Default(TServerStatus);
  FHost.StatusOf(mStatus);
  Assert.AreEqual(TCompilerBackends.UncheckedStatus, mStatus.Compiler);
  Assert.AreEqual(1, FCalls);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreCompileHostTests);

end.
