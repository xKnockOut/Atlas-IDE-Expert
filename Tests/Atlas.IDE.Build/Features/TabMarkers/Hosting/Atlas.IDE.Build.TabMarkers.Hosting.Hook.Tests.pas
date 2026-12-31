unit Atlas.IDE.Build.TabMarkers.Hosting.Hook.Tests;

// Haken an den Reitern (#563), ohne IDE: Nach der Meldung eines neuen Stands zählt der Haken je Reiter (Marke rot bei
// Fehlern, gelb bei Warnungen, sonst keine); „Aus“ zählt nichts. Zeigt die IDE einen Hinweis zum Reiter, hängt der Haken
// die Zahlen an. Er hängt sich beim Anlegen in die Kette des Steuerelements und stellt sie beim Freigeben wieder her;
// gibt die IDE das Steuerelement vorher frei, ist der Haken „Gone“. Das Zeichnen selbst braucht ein sichtbares Fenster
// und bleibt dem Handtest vorbehalten.

interface

uses
  DUnitX.TestFramework,
  System.Classes,
  System.Types,
  Atlas.IDE.Build.TabMarkers.Contract.Marks,
  Atlas.IDE.Build.TabMarkers.Contract,
  Atlas.IDE.Build.TabMarkers.Hosting.Strip.Tests;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTabMarkerHookTests = class
  private
    FControl: TFakeTabControl;
    FMode: TAtlasTabMarkMode;
    FCounts: TArray<TAtlasTabCounts>;
    FCountCalls: Integer;
    FLog: TStringList;
    function Services: TAtlasTabMarkerServices;
    function Counts(AErrors, AWarnings: Integer): TAtlasTabCounts;
    /// <summary>Hinweistext, den die IDE für den Reiter bei APoint zeigt, nachdem der Haken ihn erweitert hat.
    /// </summary>
    function HintAt(const APoint: TPoint; const AIdeHint: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SyncMarksTabsByTheirCounts;
    [Test]
    procedure OffModeCountsNothing;
    [Test]
    procedure UnchangedStateIsNotCountedAgain;
    [Test]
    procedure ChangedVersionCountsAgain;
    [Test]
    procedure HintGetsTheCountsAppended;
    [Test]
    procedure HintWithoutFindingsStaysAsTheIdeSaidIt;
    [Test]
    procedure FreeingRestoresTheWindowProcedure;
    [Test]
    procedure FreedControlMarksTheHookAsGone;
    [Test]
    procedure ColorsDifferByMark;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.TabMarkers.Hosting.Strip,
  Atlas.IDE.Build.TabMarkers.Hosting.Hook;

{ TAtlasTabMarkerHookTests }

procedure TAtlasTabMarkerHookTests.Setup;
begin
  FControl := TFakeTabControl.Create(nil);
  FControl.Tabs.Add('A.pas');
  FControl.Tabs.Add('B.pas');
  FControl.Tabs.Add('Willkommensseite');
  FMode := TAtlasTabMarkMode.All;
  FCounts := [Counts(2, 1), Counts(0, 3), Counts(0, 0)];
  FCountCalls := 0;
  FLog := TStringList.Create;
end;

procedure TAtlasTabMarkerHookTests.TearDown;
begin
  FreeAndNil(FControl);
  FreeAndNil(FLog);
  FCounts := nil;
end;

function TAtlasTabMarkerHookTests.Counts(AErrors, AWarnings: Integer): TAtlasTabCounts;
begin
  Result.Errors := AErrors;
  Result.Warnings := AWarnings;
end;

function TAtlasTabMarkerHookTests.Services: TAtlasTabMarkerServices;
begin
  Result := Default(TAtlasTabMarkerServices);
  Result.TabControl :=
    function: TComponent
    begin
      Result := FControl;
    end;
  Result.CountsFor :=
    function(const ACaptions: TArray<string>; AMode: TAtlasTabMarkMode): TArray<TAtlasTabCounts>
    begin
      Inc(FCountCalls);
      Result := FCounts;
    end;
  Result.Version :=
    function: Integer
    begin
      Result := 1;
    end;
  Result.Mode :=
    function: TAtlasTabMarkMode
    begin
      Result := FMode;
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      FLog.Add(AText);
    end;
end;

function TAtlasTabMarkerHookTests.HintAt(const APoint: TPoint; const AIdeHint: string): string;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
  mInfo: THintInfo;
  mMessage: TMessage;
begin
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  try
    mHook.Sync(1, FMode);
    mInfo := Default(THintInfo);
    mInfo.CursorPos := APoint;
    mInfo.HintStr := AIdeHint;
    mMessage := Default(TMessage);
    mMessage.Msg := CM_HINTSHOW;
    mMessage.LParam := LPARAM(@mInfo);
    FControl.WindowProc(mMessage);
    Result := mInfo.HintStr;
  finally
    mHook.Free;
  end;
end;

procedure TAtlasTabMarkerHookTests.SyncMarksTabsByTheirCounts;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  try
    mHook.Sync(1, TAtlasTabMarkMode.All);
    Assert.AreEqual(Ord(TAtlasTabMark.Error), Ord(mHook.MarkAt(0)), 'Fehler vor Warnungen');
    Assert.AreEqual(Ord(TAtlasTabMark.Warning), Ord(mHook.MarkAt(1)));
    Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(mHook.MarkAt(2)), 'Reiter ohne Befunde');
    Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(mHook.MarkAt(7)), 'außerhalb');
    Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(mHook.MarkAt(-1)));
  finally
    mHook.Free;
  end;
end;

procedure TAtlasTabMarkerHookTests.OffModeCountsNothing;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  FMode := TAtlasTabMarkMode.Off;
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  try
    mHook.Sync(1, TAtlasTabMarkMode.Off);
    Assert.AreEqual(0, FCountCalls, 'ausgeschaltet fragt niemand nach Zahlen');
    Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(mHook.MarkAt(0)));
  finally
    mHook.Free;
  end;
end;

procedure TAtlasTabMarkerHookTests.UnchangedStateIsNotCountedAgain;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  try
    mHook.Sync(1, TAtlasTabMarkMode.All);
    mHook.Sync(1, TAtlasTabMarkMode.All);
    mHook.Sync(1, TAtlasTabMarkMode.All);
    Assert.AreEqual(1, FCountCalls, 'gleicher Stand, gleiche Reiter, gleiche Einstellung: einmal zählen');
  finally
    mHook.Free;
  end;
end;

procedure TAtlasTabMarkerHookTests.ChangedVersionCountsAgain;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  try
    mHook.Sync(1, TAtlasTabMarkMode.All);
    FCounts := [Counts(0, 0), Counts(0, 0), Counts(1, 0)];
    mHook.Sync(2, TAtlasTabMarkMode.All);
    Assert.AreEqual(2, FCountCalls);
    Assert.AreEqual(Ord(TAtlasTabMark.None), Ord(mHook.MarkAt(0)));
    Assert.AreEqual(Ord(TAtlasTabMark.Error), Ord(mHook.MarkAt(2)));
    // Ein neuer Reiter zählt neu, auch ohne neuen Stand.
    FControl.Tabs.Add('C.pas');
    mHook.Sync(2, TAtlasTabMarkMode.All);
    Assert.AreEqual(3, FCountCalls);
  finally
    mHook.Free;
  end;
end;

procedure TAtlasTabMarkerHookTests.HintGetsTheCountsAppended;
var
  mSaved: TAtlasLanguage;
  mHint: string;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mHint := HintAt(Point(10, 5), 'C:\Quellen\A.pas');
    Assert.IsTrue(Pos('C:\Quellen\A.pas', mHint) > 0, 'Hinweis der IDE bleibt: ' + mHint);
    Assert.IsTrue(Pos('Errors: 2, Warnings: 1', mHint) > 0, 'Zahlen werden angehängt: ' + mHint);
    mHint := HintAt(Point(70, 5), '');
    Assert.AreEqual('Warnings: 3', mHint, 'ohne Hinweis der IDE nur die Zahlen');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasTabMarkerHookTests.HintWithoutFindingsStaysAsTheIdeSaidIt;
begin
  Assert.AreEqual('C:\Quellen\Willkommensseite', HintAt(Point(130, 5), 'C:\Quellen\Willkommensseite'),
    'Reiter ohne Befunde');
  Assert.AreEqual('C:\x', HintAt(Point(500, 5), 'C:\x'), 'außerhalb der Reiter');
end;

procedure TAtlasTabMarkerHookTests.FreeingRestoresTheWindowProcedure;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
  mBefore, mDuring, mAfter: TWndMethod;
begin
  mBefore := FControl.WindowProc;
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  mDuring := FControl.WindowProc;
  Assert.AreNotEqual(Int64(NativeInt(TMethod(mBefore).Data)), Int64(NativeInt(TMethod(mDuring).Data)),
    'der Haken steht in der Kette');
  mHook.Free;
  mAfter := FControl.WindowProc;
  Assert.AreEqual(Int64(NativeInt(TMethod(mBefore).Code)), Int64(NativeInt(TMethod(mAfter).Code)),
    'die Kette ist wie vorher (Code)');
  Assert.AreEqual(Int64(NativeInt(TMethod(mBefore).Data)), Int64(NativeInt(TMethod(mAfter).Data)),
    'die Kette ist wie vorher (Objekt)');
end;

procedure TAtlasTabMarkerHookTests.FreedControlMarksTheHookAsGone;
var
  mHook: TAtlasTabMarkerHook;
  mStrip: TAtlasTabStrip;
  mReason: string;
begin
  mStrip := TAtlasTabStrip.Probe(FControl, mReason);
  mHook := TAtlasTabMarkerHook.CreateHook(mStrip, Services);
  mHook.Attach;
  try
    Assert.IsFalse(mHook.Gone);
    FreeAndNil(FControl);
    Assert.IsTrue(mHook.Gone, 'die IDE hat das Steuerelement freigegeben');
  finally
    mHook.Free;
  end;
end;

procedure TAtlasTabMarkerHookTests.ColorsDifferByMark;
begin
  Assert.AreNotEqual(Integer(TAtlasTabMarkerHook.ColorOf(TAtlasTabMark.Error)),
    Integer(TAtlasTabMarkerHook.ColorOf(TAtlasTabMark.Warning)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTabMarkerHookTests);

end.
