/// <summary>Tests der Dienste von Base für die Shell des Editor-Moduls.</summary>
unit Atlas.IDE.Editor.Shell.Workbench.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verbinden, Trennen und die Lage dazwischen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasEditorWorkbenchTests = class
  private
    /// <summary>Hält den Dienst über das Trennen hinaus am Leben.</summary>
    FService: IInterface;
  public
    /// <summary>Nichts behalten: wieder Verbindungen ohne Quelle.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Dienste gibt es jede Verbindung, und sie tut nichts.</summary>
    [Test]
    procedure BeforeTheStartEveryLinkIsThere;
    /// <summary>Connect fragt je Interface nach dem Dienst; die Aufrufe kommen dort an.</summary>
    [Test]
    procedure ConnectedLinksReachTheService;
    /// <summary>Wer eine Verbindung behalten hat, erreicht nach Disconnect nichts mehr; die Shell auch nicht.</summary>
    [Test]
    procedure KeptLinkIsSilentAfterDisconnect;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Editor.Shell.Workbench;

type
  /// <summary>Dienst für Rückgängig und Änderungsmarken, der seine Aufrufe mitschreibt.</summary>
  TServiceFake = class(TInterfacedObject, IAtlasUndoCommands, IAtlasLineChangesLookup, IAtlasLineChanges)
  private
    FCalls: string;
  public
    procedure UndoLast;
    procedure RedoLast;
    function Current: IAtlasLineChanges;
    function Enabled: Boolean;
    procedure GoToChange(AForward: Boolean);
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    procedure RefreshBlameTip;
    procedure HideBlameTip;
    procedure BlameHooksChanged;
    /// <summary>Aufrufe in Reihenfolge, je mit Semikolon.</summary>
    property Calls: string read FCalls;
  end;

{ TServiceFake }

procedure TServiceFake.UndoLast;
begin
  FCalls := FCalls + 'undo;';
end;

procedure TServiceFake.RedoLast;
begin
  FCalls := FCalls + 'redo;';
end;

function TServiceFake.Current: IAtlasLineChanges;
begin
  Result := Self;
end;

function TServiceFake.Enabled: Boolean;
begin
  Result := True;
end;

procedure TServiceFake.GoToChange(AForward: Boolean);
begin
  FCalls := FCalls + 'change ' + BoolToStr(AForward, True) + ';';
end;

function TServiceFake.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  AChanges := nil;
  ALineCount := 0;
  Result := False;
end;

function TServiceFake.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  ACommit := Default(TAtlasBlameCommit);
  Result := False;
end;

procedure TServiceFake.RefreshBlameTip;
begin
  FCalls := FCalls + 'refresh;';
end;

procedure TServiceFake.HideBlameTip;
begin
  FCalls := FCalls + 'hide;';
end;

procedure TServiceFake.BlameHooksChanged;
begin
  FCalls := FCalls + 'hooks;';
end;

/// <summary>Verbindet die Shell mit AService; nur was er umsetzt, hat danach eine Quelle.</summary>
procedure ConnectTo(const AService: IInterface);
begin
  TAtlasEditorWorkbench.Connect(
    function(const AIID: TGUID): IInterface
    begin
      if not Supports(AService, AIID, Result) then
      begin
        Result := nil;
      end;
    end);
end;

{ TAtlasEditorWorkbenchTests }

procedure TAtlasEditorWorkbenchTests.TearDown;
begin
  ConnectTo(nil);
  FService := nil;
end;

procedure TAtlasEditorWorkbenchTests.BeforeTheStartEveryLinkIsThere;
begin
  ConnectTo(nil);
  Assert.IsNotNull(TAtlasEditorWorkbench.Undo);
  Assert.IsNotNull(TAtlasEditorWorkbench.Results);
  Assert.IsNotNull(TAtlasEditorWorkbench.ProblemsWindow);
  Assert.IsNotNull(TAtlasEditorWorkbench.Problems);
  Assert.IsNotNull(TAtlasEditorWorkbench.Navigation);
  Assert.IsNotNull(TAtlasEditorWorkbench.Windows);
  Assert.IsNotNull(TAtlasEditorWorkbench.DebugValues);
  Assert.IsNotNull(TAtlasEditorWorkbench.LineChanges);
  Assert.IsNotNull(TAtlasEditorWorkbench.MenuState);
  Assert.IsNotNull(TAtlasEditorWorkbench.CodeEdits);
  Assert.IsNotNull(TAtlasEditorWorkbench.Elements);
  TAtlasEditorWorkbench.Undo.UndoLast;
  TAtlasEditorWorkbench.GoToChange(True);
  Assert.IsFalse(TAtlasEditorWorkbench.LineChangesEnabled);
end;

procedure TAtlasEditorWorkbenchTests.ConnectedLinksReachTheService;
var
  mFake: TServiceFake;
begin
  mFake := TServiceFake.Create;
  FService := mFake;
  ConnectTo(FService);
  TAtlasEditorWorkbench.Undo.UndoLast;
  TAtlasEditorWorkbench.GoToChange(False);
  Assert.IsTrue(TAtlasEditorWorkbench.LineChangesEnabled);
  Assert.AreEqual('undo;change False;', mFake.Calls);
end;

procedure TAtlasEditorWorkbenchTests.KeptLinkIsSilentAfterDisconnect;
var
  mFake: TServiceFake;
  mKept: IAtlasUndoCommands;
begin
  mFake := TServiceFake.Create;
  FService := mFake;
  ConnectTo(FService);
  mKept := TAtlasEditorWorkbench.Undo;
  TAtlasEditorWorkbench.Disconnect;
  mKept.UndoLast;
  TAtlasEditorWorkbench.Undo.RedoLast;
  TAtlasEditorWorkbench.GoToChange(True);
  Assert.IsFalse(TAtlasEditorWorkbench.LineChangesEnabled);
  Assert.AreEqual('', mFake.Calls);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEditorWorkbenchTests);

end.
