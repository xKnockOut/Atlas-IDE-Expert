unit Atlas.ToolsApi.CodeEdits.Rename.Tests;

// „Symbol umbenennen…“ ohne IDE: Die Sitzung wird erst nach dem Dialog geholt, weil der Server währenddessen neu
// gestartet und die vorige Sitzung freigegeben sein kann (#4694).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasIdeRenameTests = class
  private
    FMessages: TArray<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zwischen dem Prüfen und dem Anfordern wechselt die Sitzung: Die Anfrage geht an die neue.</summary>
    [Test]
    procedure RequestGoesToTheSessionRunningNow;
    [Test]
    procedure WithoutSessionItReportsNoServer;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Notifications.Center,
  Atlas.ToolsApi.CodeEdits.Rename,
  Atlas.Tests.LspSessionFake;

/// <summary>Stelle, an der die Tests umbenennen.</summary>
function Target: TAtlasRenameTarget;
begin
  Result.FileName := 'C:\P\A.pas';
  Result.Line := 2;
  Result.Character := 4;
  Result.OldName := 'Alt';
end;

{ TAtlasIdeRenameTests }

procedure TAtlasIdeRenameTests.Setup;
begin
  FMessages := nil;
end;

procedure TAtlasIdeRenameTests.TearDown;
begin
  TAtlasNotificationCenter.Default.Clear;
  FMessages := nil;
end;

procedure TAtlasIdeRenameTests.RequestGoesToTheSessionRunningNow;
var
  mBefore, mAfter: TAtlasLspSessionFake;
  mCurrent: TLspSession;
  mSource: TFunc<TLspSession>;
  mEdit: TLspWorkspaceEdit;
begin
  mAfter := nil;
  mBefore := TAtlasLspSessionFake.Create('"result":null');
  try
    mCurrent := mBefore.Session;
    mSource :=
      function: TLspSession
      begin
        Result := mCurrent;
      end;
    // Der Server startet neu, während der Dialog offen ist.
    mAfter := TAtlasLspSessionFake.Create('"result":null');
    mCurrent := mAfter.Session;
    FreeAndNil(mBefore);
    Assert.IsTrue(TAtlasIdeRename.FetchEdit(mSource, Target, 'Neu', nil, mEdit));
    Assert.Contains(mAfter.Sent, 'textDocument/rename');
    Assert.Contains(mAfter.Sent, '"newName":"Neu"');
  finally
    mSource := nil;
    mAfter.Free;
    mBefore.Free;
  end;
end;

procedure TAtlasIdeRenameTests.WithoutSessionItReportsNoServer;
var
  mEdit: TLspWorkspaceEdit;
begin
  Assert.IsFalse(TAtlasIdeRename.FetchEdit(TAtlasLspSessionFake.Running(nil), Target, 'Neu',
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end, mEdit));
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer), FMessages[0]);
  Assert.IsTrue(mEdit.IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeRenameTests);

end.
