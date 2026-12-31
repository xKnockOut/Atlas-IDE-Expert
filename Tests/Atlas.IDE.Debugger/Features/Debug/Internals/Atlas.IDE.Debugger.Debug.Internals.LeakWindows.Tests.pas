unit Atlas.IDE.Debugger.Debug.Internals.LeakWindows.Tests;

// Texte der Dialogfenster eines Prozesses (#1875), gelesen an einem Dialog des Testprogramms.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasLeakWindowsTests = class
  public
    /// <summary>Kindfenster eines sichtbaren Dialogs liefern ihren Text, leere nicht.</summary>
    [Test]
    procedure ReadsVisibleDialog;
    /// <summary>Versteckte Dialoge und fremde Prozesse zählen nicht.</summary>
    [Test]
    procedure LeavesOutHiddenAndForeign;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.LeakWindows;

const
  /// <summary>Fensterklasse der Dialoge von Windows.</summary>
  cDialogClass = '#32770';
  /// <summary>Position außerhalb der Bildschirme.</summary>
  cOffScreen = -20000;
  cSize = 10;

/// <summary>Dialogfenster mit einem beschrifteten und einem leeren Kind; AStyle ergänzt WS_POPUP.</summary>
function NewDialog(AStyle: DWORD): HWND;
begin
  Result := CreateWindowEx(WS_EX_TOOLWINDOW, cDialogClass, 'Titel', WS_POPUP or AStyle, cOffScreen, cOffScreen, cSize,
    cSize, 0, 0, HInstance, nil);
  Assert.IsTrue(Result <> 0);
  CreateWindowEx(0, 'STATIC', 'Unexpected Memory Leak: ä', WS_CHILD or WS_VISIBLE, 0, 0, cSize, cSize, Result, 0,
    HInstance, nil);
  CreateWindowEx(0, 'STATIC', '', WS_CHILD or WS_VISIBLE, 0, 0, cSize, cSize, Result, 0, HInstance, nil);
end;

/// <summary>Texte des Prozesses AProcessId, jeder zwischen Strichen.</summary>
function Joined(AProcessId: Cardinal): string;
begin
  Result := '|' + string.Join('|', TAtlasLeakWindows.Texts(AProcessId)) + '|';
end;

{ TAtlasLeakWindowsTests }

procedure TAtlasLeakWindowsTests.ReadsVisibleDialog;
var
  mDialog: HWND;
begin
  mDialog := NewDialog(WS_VISIBLE);
  try
    Assert.IsTrue(Joined(GetCurrentProcessId).Contains('|Unexpected Memory Leak: ä|'));
  finally
    DestroyWindow(mDialog);
  end;
  Assert.IsFalse(Joined(GetCurrentProcessId).Contains('Unexpected Memory Leak: ä'));
end;

procedure TAtlasLeakWindowsTests.LeavesOutHiddenAndForeign;
var
  mDialog: HWND;
begin
  mDialog := NewDialog(0);
  try
    Assert.IsFalse(Joined(GetCurrentProcessId).Contains('Unexpected Memory Leak: ä'));
    Assert.AreEqual(Integer(0), Integer(Length(TAtlasLeakWindows.Texts(0))));
  finally
    DestroyWindow(mDialog);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLeakWindowsTests);

end.
