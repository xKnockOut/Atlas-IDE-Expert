/// <summary>Module des Prozesses für Stacktraces, gelesen am laufenden Testprogramm.</summary>
/// <remarks>Install bleibt hier aus: Der Behandler gilt für den ganzen Prozess, und sein Puffer lebt bis zum Ende. Was
/// er ablegt und wie Rahmen beschrieben werden, prüft Atlas.Plugin.Diagnostics.StackRing.Tests.</remarks>
unit Atlas.Plugin.Diagnostics.StackCapture.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Modulliste und der Zustand ohne angemeldeten Behandler.</summary>
  [TestFixture]
  TAtlasIdeStackCaptureTests = class
  public
    /// <summary>Das Testprogramm steht in der Liste; sein Code liegt im Abbild, aber nicht am Anfang (PE-Kopf).
    /// </summary>
    [Test]
    procedure ModulesContainTheProgramWithItsCode;
    /// <summary>Ohne Install ist kein Behandler angemeldet, und es gibt keinen Stacktrace.</summary>
    [Test]
    procedure WithoutInstallThereIsNoTrace;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Diagnostics.StackCapture;

{ TAtlasIdeStackCaptureTests }

procedure TAtlasIdeStackCaptureTests.ModulesContainTheProgramWithItsCode;
var
  mModule: TAtlasModuleRange;
  mFound: Boolean;
  mCode: UInt64;
begin
  mFound := False;
  for mModule in TAtlasIdeStackCapture.Modules do
  begin
    if UInt64(mModule.Base) = UInt64(MainInstance) then
    begin
      mFound := True;
      mCode := UInt64(NativeUInt(@TAtlasIdeStackCapture.Installed)) - UInt64(mModule.Base);
      Assert.IsTrue(mModule.CodeStart > 0, 'PE-Kopf vor dem Code');
      Assert.IsTrue(mModule.CodeStart + mModule.CodeSize <= UInt64(mModule.Size), 'Code im Abbild');
      Assert.IsTrue((mCode >= mModule.CodeStart) and (mCode < mModule.CodeStart + mModule.CodeSize),
        'eigene Routine im Code');
    end;
  end;
  Assert.IsTrue(mFound, 'Testprogramm in der Liste');
end;

procedure TAtlasIdeStackCaptureTests.WithoutInstallThereIsNoTrace;
var
  mError: Exception;
begin
  Assert.IsFalse(TAtlasIdeStackCapture.Installed);
  Assert.AreEqual('', TAtlasIdeStackCapture.StackOf(nil));
  mError := Exception.Create('nie ausgelöst');
  try
    Assert.AreEqual('', TAtlasIdeStackCapture.StackOf(mError));
  finally
    mError.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeStackCaptureTests);

end.
